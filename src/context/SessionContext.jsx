/* =============================================================================
   ISSEA Time Series Studio — SessionContext (authentification légère)
   -----------------------------------------------------------------------------
   - Conserve le jeton JWT et le profil utilisateur dans localStorage.
   - Injecte le jeton dans api.js (setAuthToken) au montage et à chaque connexion.
   - Expose login / register / logout et l'état de session.

   Le backend d'authentification (R/plumber) est construit en phase P0-3 ; en son
   absence, login()/register() relancent une erreur claire (aucune session n'est
   fabriquée côté frontend).
   ========================================================================== */

import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useState,
} from 'react'
import { useNavigate } from 'react-router-dom'
import { api, AUTH_EXPIRED_EVENT, setAuthToken } from '../lib/api.js'

const TOKEN_KEY = 'issea-ts-token'
const USER_KEY = 'issea-ts-user'

const SessionContext = createContext(null)

function readStoredUser() {
  try {
    const raw = localStorage.getItem(USER_KEY)
    return raw ? JSON.parse(raw) : null
  } catch {
    return null
  }
}

export function SessionProvider({ children }) {
  const navigate = useNavigate()
  const [token, setToken] = useState(() => {
    try {
      return localStorage.getItem(TOKEN_KEY) || null
    } catch {
      return null
    }
  })
  const [user, setUser] = useState(readStoredUser)

  // Au montage : réinjecte le jeton stocké dans le client API.
  useEffect(() => {
    setAuthToken(token)
  }, [token])

  const persist = useCallback((nextToken, nextUser) => {
    setToken(nextToken)
    setUser(nextUser)
    setAuthToken(nextToken)
    try {
      if (nextToken) localStorage.setItem(TOKEN_KEY, nextToken)
      else localStorage.removeItem(TOKEN_KEY)
      if (nextUser) localStorage.setItem(USER_KEY, JSON.stringify(nextUser))
      else localStorage.removeItem(USER_KEY)
    } catch {
      /* stockage indisponible : sans gravité, la session reste en mémoire */
    }
  }, [])

  const login = useCallback(
    async (email, password) => {
      const res = await api.auth.login(email, password)
      persist(res.token, res.user)
      return res.user
    },
    [persist],
  )

  const register = useCallback(
    async (email, password) => {
      const res = await api.auth.register(email, password)
      persist(res.token, res.user)
      return res.user
    },
    [persist],
  )

  const logout = useCallback(() => {
    persist(null, null)
    navigate('/', { replace: true })
  }, [persist, navigate])

  // Un jeton refusé par le backend ne doit pas apparaître comme une erreur
  // d'importation : on vide l'état local et on demande une nouvelle connexion.
  useEffect(() => {
    const handleAuthExpired = () => {
      persist(null, null)
      navigate('/login', { replace: true, state: { sessionExpired: true } })
    }
    window.addEventListener(AUTH_EXPIRED_EVENT, handleAuthExpired)
    return () => window.removeEventListener(AUTH_EXPIRED_EVENT, handleAuthExpired)
  }, [navigate, persist])

  const value = useMemo(
    () => ({
      token,
      user,
      isAuthenticated: Boolean(token),
      login,
      register,
      logout,
    }),
    [token, user, login, register, logout],
  )

  return <SessionContext.Provider value={value}>{children}</SessionContext.Provider>
}

export function useSession() {
  const ctx = useContext(SessionContext)
  if (!ctx) throw new Error('useSession doit être utilisé dans <SessionProvider>.')
  return ctx
}
