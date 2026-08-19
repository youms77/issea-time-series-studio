/* =============================================================================
   ISSEA Time Series Studio — JourneyContext (source de vérité du parcours)
   -----------------------------------------------------------------------------
   L'application est GUIDÉE : la navigation principale est un stepper d'étapes
   avec états. Ce contexte :
     - expose la liste des 9 étapes (JOURNEY_STEPS) et leur état courant ;
     - hydrate ces états depuis GET /api/journey/{sid} quand une session
       d'analyse existe, avec un repli sûr si le backend n'est pas joignable ;
     - fournit requestGoTo(step) : navigue si l'étape est accessible, sinon
       signale le prérequis manquant (info-bulle / toast) — jamais de blocage
       silencieux ;
     - détermine l'étape courante à partir de l'URL.

   États d'étape : "locked" | "available" | "in_progress" | "done".

   Repli par défaut (aucun backend / aucune analyse) : seule l'Importation est
   "available", les autres sont "locked". Rien n'est marqué "done" sans preuve
   venant du backend (on n'invente pas de progression).
   ========================================================================== */

import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useState,
} from 'react'
import { useLocation, useNavigate } from 'react-router-dom'
import { JOURNEY_STEPS, findStepByPath } from '../lib/journey.js'
import { api } from '../lib/api.js'
import { useSession } from './SessionContext.jsx'
import { useToast } from '../components/shared/ui.jsx'

const SID_KEY = 'issea-ts-sid'
const JourneyContext = createContext(null)

/** État par défaut : Importation disponible, le reste verrouillé. */
function defaultStates() {
  const out = {}
  for (const s of JOURNEY_STEPS) out[s.id] = s.id === 'import' ? 'available' : 'locked'
  return out
}

export function JourneyProvider({ children }) {
  const navigate = useNavigate()
  const { pathname } = useLocation()
  const { isAuthenticated } = useSession()
  const toast = useToast()

  // Identifiant de session d'analyse (créé côté backend à l'import — phase P1).
  const [sid, setSidState] = useState(() => {
    try {
      return localStorage.getItem(SID_KEY) || null
    } catch {
      return null
    }
  })

  const [states, setStates] = useState(defaultStates)
  const [loading, setLoading] = useState(false)

  const setSid = useCallback((next) => {
    setSidState(next)
    try {
      if (next) localStorage.setItem(SID_KEY, next)
      else localStorage.removeItem(SID_KEY)
    } catch {
      /* sans gravité */
    }
  }, [])

  // Hydrate les états d'étape depuis le backend quand une session existe.
  const refresh = useCallback(async () => {
    if (!sid) {
      setStates(defaultStates())
      return
    }
    setLoading(true)
    try {
      const data = await api.journey.get(sid)
      // Le backend renvoie une liste d'étapes {id, state}. On la projette sur
      // notre dictionnaire ; toute étape absente retombe sur le défaut.
      const base = defaultStates()
      const incoming = Array.isArray(data?.steps) ? data.steps : []
      for (const st of incoming) {
        if (st && st.id in base && typeof st.state === 'string') base[st.id] = st.state
      }
      setStates(base)
    } catch {
      // Backend indisponible : on conserve un repli cohérent plutôt que de
      // fabriquer une progression.
      setStates(defaultStates())
    } finally {
      setLoading(false)
    }
  }, [sid])

  useEffect(() => {
    refresh()
  }, [refresh])

  const stateOf = useCallback((id) => states[id] || 'locked', [states])

  const currentStep = useMemo(() => findStepByPath(pathname) || null, [pathname])

  /**
   * Tente de rejoindre une étape.
   *  - accessible (non verrouillée) → navigation.
   *  - verrouillée → message expliquant le prérequis manquant (aucun accès).
   */
  const requestGoTo = useCallback(
    (step) => {
      const target = typeof step === 'string' ? JOURNEY_STEPS.find((s) => s.id === step) : step
      if (!target) return
      const state = states[target.id] || 'locked'
      if (state === 'locked') {
        toast.show(target.prereq, { tone: 'warning' })
        return false
      }
      navigate(target.route)
      return true
    },
    [states, navigate, toast],
  )

  const value = useMemo(
    () => ({
      steps: JOURNEY_STEPS,
      states,
      stateOf,
      currentStep,
      sid,
      setSid,
      loading,
      refresh,
      requestGoTo,
      isAuthenticated,
    }),
    [states, stateOf, currentStep, sid, setSid, loading, refresh, requestGoTo, isAuthenticated],
  )

  return <JourneyContext.Provider value={value}>{children}</JourneyContext.Provider>
}

export function useJourney() {
  const ctx = useContext(JourneyContext)
  if (!ctx) throw new Error('useJourney doit être utilisé dans <JourneyProvider>.')
  return ctx
}
