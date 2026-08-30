/* =============================================================================
   ISSEA Time Series Studio — AppTopbar
   -----------------------------------------------------------------------------
   Barre supérieure de la coquille applicative :
     - repli du stepper (petit écran) ;
     - fil d'Ariane léger : étape courante du parcours ;
     - bascule de thème (persistante) ;
     - menu utilisateur (email · Se déconnecter) quand connecté.
   Mode clair : bleu foncé (--navbar-bg) ; mode sombre : surface sombre.
   ========================================================================== */

import { useEffect, useRef, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { Sun, Moon, PanelLeft, User, LogOut, ChevronDown } from 'lucide-react'
import { useTheme } from '../../context/ThemeContext.jsx'
import { useSession } from '../../context/SessionContext.jsx'
import { useJourney } from '../../context/JourneyContext.jsx'
import LanguageToggle from '../shared/LanguageToggle.jsx'
import { cn } from '../shared/ui.jsx'

export default function AppTopbar({ onToggleSidebar }) {
  const { theme, toggle } = useTheme()
  const { user, isAuthenticated, logout } = useSession()
  const { currentStep } = useJourney()
  const { t } = useTranslation()

  return (
    <header
      className="sticky top-0 z-30 h-14 flex items-center gap-3 px-3 lg:px-5 border-b border-white/10 shrink-0"
      style={{ backgroundColor: 'var(--navbar-bg)', color: 'var(--navbar-fg)' }}
    >
      <button
        onClick={onToggleSidebar}
        aria-label={t('topbar.toggleSidebar')}
        className="grid place-items-center w-9 h-9 rounded-token hover:bg-white/10 transition-colors duration-token lg:hidden"
        style={{ color: 'var(--navbar-fg)' }}
      >
        <PanelLeft size={18} strokeWidth={1.75} />
      </button>

      {/* Fil d'Ariane : étape courante */}
      <div className="flex items-center gap-2 min-w-0">
        {currentStep ? (
          <>
            <span className="font-mono text-[12px]" style={{ color: 'var(--navbar-fg-muted)' }}>
              {String(currentStep.num).padStart(2, '0')} / 09
            </span>
            <span className="h-4 w-px bg-white/20 mx-0.5 hidden sm:block" />
            <span className="font-semibold text-[14px] tracking-tight truncate">{currentStep.label}</span>
          </>
        ) : (
          <span className="font-semibold text-[14px] tracking-tight">{t('appName')}</span>
        )}
      </div>

      {/* La bascule de thème est le DERNIER élément de la barre, après le menu
          utilisateur : c'est un réglage d'affichage, pas une action du parcours,
          et sa place attendue est le coin. Le `px-5` de l'en-tête lui donne déjà
          l'écart voulu au bord droit (20 px, soit un demi-centimètre). */}
      <div className="ml-auto flex items-center gap-2">
        <LanguageToggle variant="navbar" />

        {isAuthenticated && <UserMenu email={user?.email} onLogout={logout} />}

        <button
          onClick={toggle}
          aria-label={t('theme.toggle')}
          title={theme === 'dark' ? t('theme.toLight') : t('theme.toDark')}
          className="grid place-items-center w-9 h-9 rounded-token bg-white/10 hover:bg-white/20 transition-colors duration-token"
          style={{ color: 'var(--navbar-fg)' }}
        >
          {theme === 'dark' ? <Sun size={16} strokeWidth={1.75} /> : <Moon size={16} strokeWidth={1.75} />}
        </button>
      </div>
    </header>
  )
}

/* -------- Menu utilisateur (dropdown léger, fermeture au clic extérieur) --- */
function UserMenu({ email, onLogout }) {
  const [open, setOpen] = useState(false)
  const ref = useRef(null)
  const { t } = useTranslation()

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
        className="flex items-center gap-2 h-9 pl-2 pr-2.5 rounded-token bg-white/10 hover:bg-white/20 transition-colors duration-token"
        style={{ color: 'var(--navbar-fg)' }}
      >
        <span className="grid place-items-center w-6 h-6 rounded-full bg-white/20 shrink-0">
          <User size={14} strokeWidth={1.9} />
        </span>
        <span className="text-[13px] font-medium max-w-[140px] truncate hidden sm:block">{email || t('userMenu.account')}</span>
        <ChevronDown size={14} strokeWidth={2} className={cn('transition-transform duration-token', open && 'rotate-180')} />
      </button>

      {open && (
        <div
          role="menu"
          className="absolute right-0 mt-2 w-60 rounded-token-md border border-border bg-surface shadow-token-lg overflow-hidden reveal"
        >
          <div className="px-4 py-3 border-b border-border">
            <div className="text-[11px] text-subtle">{t('userMenu.connectedAs')}</div>
            <div className="text-[13px] font-medium text-fg truncate">{email || '—'}</div>
          </div>
          <button
            role="menuitem"
            onClick={() => {
              setOpen(false)
              onLogout?.()
            }}
            className="w-full flex items-center gap-2.5 px-4 py-2.5 text-[13px] text-fg hover:bg-surface-2 transition-colors duration-token"
          >
            <LogOut size={15} strokeWidth={1.9} className="text-muted" />
            {t('userMenu.logout')}
          </button>
        </div>
      )}
    </div>
  )
}
