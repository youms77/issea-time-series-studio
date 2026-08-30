/* =============================================================================
   ISSEA Time Series Studio — AuthStatus (indicateur de connexion, vitrine)
   -----------------------------------------------------------------------------
   Affiché dans la navbar du site vitrine, à côté de la bascule de thème :
     - connecté    : bouton avec l'e-mail, menu déroulant → « Se déconnecter » ;
     - non connecté: lien discret « Se connecter ».
   Rend visible, en permanence, si une session d'authentification existe — pour
   éviter la confusion entre « être connecté à Claude Code » (contexte de la
   conversation) et « être connecté à l'application » (compte local propre à
   ISSEA Time Series Studio, indépendant de tout compte externe).
   ========================================================================== */

import { useEffect, useRef, useState } from 'react'
import { Link } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import { User, LogOut, ChevronDown, CircleUserRound } from 'lucide-react'
import { useSession } from '../../context/SessionContext.jsx'
import { cn } from '../shared/ui.jsx'

export default function AuthStatus() {
  const { isAuthenticated, user, logout } = useSession()
  const { t } = useTranslation('home')

  if (!isAuthenticated) {
    return (
      <Link
        to="/login"
        className="inline-flex items-center gap-1.5 h-9 px-3 rounded-token text-[13px] font-medium text-muted hover:text-fg border border-transparent hover:border-border transition-colors duration-token"
      >
        <CircleUserRound size={16} strokeWidth={1.75} />
        <span className="hidden sm:inline">{t('authStatus.login')}</span>
      </Link>
    )
  }

  return <ConnectedMenu email={user?.email} onLogout={logout} />
}

function ConnectedMenu({ email, onLogout }) {
  const [open, setOpen] = useState(false)
  const ref = useRef(null)
  const { t } = useTranslation('home')

  useEffect(() => {
    if (!open) return
    const onDoc = (e) => {
      if (ref.current && !ref.current.contains(e.target)) setOpen(false)
    }
    const onKey = (e) => e.key === 'Escape' && setOpen(false)
    document.addEventListener('mousedown', onDoc)
    document.addEventListener('keydown', onKey)
    return () => {
      document.removeEventListener('mousedown', onDoc)
      document.removeEventListener('keydown', onKey)
    }
  }, [open])

  return (
    <div className="relative" ref={ref}>
      <button
        onClick={() => setOpen((o) => !o)}
        aria-haspopup="menu"
        aria-expanded={open}
        title={t('authStatus.connectedTitle')}
        className="flex items-center gap-2 h-9 pl-2 pr-2.5 rounded-token border border-border text-fg hover:bg-surface-2 transition-colors duration-token"
      >
        <span className="grid place-items-center w-5 h-5 rounded-full bg-[color-mix(in_srgb,var(--success)_18%,transparent)] shrink-0">
          <span className="w-1.5 h-1.5 rounded-full bg-success" />
        </span>
        <span className="text-[13px] font-medium max-w-[140px] truncate hidden sm:block">{email || t('authStatus.connected')}</span>
        <ChevronDown size={13} strokeWidth={2} className={cn('text-subtle transition-transform duration-token', open && 'rotate-180')} />
      </button>

      {open && (
        <div
          role="menu"
          className="absolute right-0 mt-2 w-60 rounded-token-md border border-border bg-surface shadow-token-lg overflow-hidden reveal z-50"
        >
          <div className="px-4 py-3 border-b border-border">
            <div className="flex items-center gap-1.5 text-[11px] text-success font-medium mb-0.5">
              <span className="w-1.5 h-1.5 rounded-full bg-success" />
              {t('authStatus.connectedToApp')}
            </div>
            <div className="text-[13px] font-medium text-fg truncate">{email || '—'}</div>
          </div>
          <Link
            to="/import"
            onClick={() => setOpen(false)}
            className="w-full flex items-center gap-2.5 px-4 py-2.5 text-[13px] text-fg hover:bg-surface-2 transition-colors duration-token"
          >
            <User size={15} strokeWidth={1.9} className="text-muted" />
            {t('authStatus.resume')}
          </Link>
          <button
            role="menuitem"
            onClick={() => {
              setOpen(false)
              onLogout?.()
            }}
            className="w-full flex items-center gap-2.5 px-4 py-2.5 text-[13px] text-fg hover:bg-surface-2 transition-colors duration-token border-t border-border"
          >
            <LogOut size={15} strokeWidth={1.9} className="text-muted" />
            {t('authStatus.logout')}
          </button>
        </div>
      )}
    </div>
  )
}
