/* =============================================================================
   ISSEA Time Series Studio — Navbar (site vitrine)
   ========================================================================== */

import { Link } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import { Sun, Moon, ArrowRight } from 'lucide-react'
import { useTheme } from '../../context/ThemeContext.jsx'
import { useSession } from '../../context/SessionContext.jsx'
import LanguageToggle from '../shared/LanguageToggle.jsx'
import AuthStatus from './AuthStatus.jsx'

export default function Navbar() {
  const { theme, toggle } = useTheme()
  const { isAuthenticated } = useSession()
  const { t } = useTranslation()
  const startTo = isAuthenticated ? '/import' : '/login'

  const ANCHORS = [
    { label: t('nav.journey'), href: '#parcours' },
    { label: t('nav.principles'), href: '#principes' },
  ]

  return (
    <header className="sticky top-0 z-40 border-b glass">
      <div className="max-w-[1200px] mx-auto pl-5 lg:pl-8 pr-5 sm:pr-16 xl:pr-8 h-14 flex items-center justify-between gap-6">
        <Link to="/" className="flex items-center gap-2.5">
          <span className="grid place-items-center w-8 h-8 rounded-token overflow-hidden border border-border shadow-token-sm">
            <img src="/logo.jpeg" alt="ISSEA" className="w-full h-full object-cover" />
          </span>
          <span className="flex items-baseline gap-1.5">
            <span className="font-semibold text-[15px] tracking-tight text-fg">ISSEA</span>
            <span className="eyebrow hidden sm:inline">{t('brand')}</span>
          </span>
        </Link>

        <nav className="hidden md:flex items-center gap-1">
          {ANCHORS.map((a) => (
            <a
              key={a.href}
              href={a.href}
              className="px-3 py-1.5 text-[13px] font-medium text-muted hover:text-fg transition-colors duration-token"
            >
              {a.label}
            </a>
          ))}
          <Link
            to="/about"
            className="px-3 py-1.5 text-[13px] font-medium text-muted hover:text-fg transition-colors duration-token"
          >
            {t('nav.about')}
          </Link>
        </nav>

        <div className="flex items-center gap-2">
          <AuthStatus />
          <LanguageToggle variant="outline" />
          {/* Sous `sm`, la rangée occupe déjà toute la largeur : la bascule reste
              dans le flux, sinon elle recouvrirait l'appel à l'action. */}
          <ThemeButton theme={theme} toggle={toggle} t={t} className="grid sm:hidden" />
          <Link
            to={startTo}
            className="group inline-flex items-center gap-1.5 h-9 px-4 rounded-token text-[13px] font-medium bg-accent text-accent-fg shadow-token-sm hover:bg-accent-hover transition-colors duration-token active:scale-[0.98]"
          >
            {t('nav.startAnalysis')}
            <ArrowRight size={15} strokeWidth={2} className="transition-transform group-hover:translate-x-0.5" />
          </Link>
        </div>
      </div>

      {/* Même règle que dans la barre de l'application : la bascule de thème
          ferme la rangée, après l'appel à l'action. Elle règle l'affichage,
          elle n'entre pas dans le parcours, donc elle sort du conteneur centré
          et se cale au bord droit de la fenêtre. Le `pr` du conteneur lui
          réserve la place quand la fenêtre est trop étroite pour l'écarter. */}
      <ThemeButton
        theme={theme}
        toggle={toggle}
        t={t}
        className="hidden sm:grid absolute right-4 top-1/2 -translate-y-1/2"
      />
    </header>
  )
}

function ThemeButton({ theme, toggle, t, className = '' }) {
  return (
    <button
      onClick={toggle}
      aria-label={t('theme.toggle')}
      title={theme === 'dark' ? t('theme.toLight') : t('theme.toDark')}
      className={`place-items-center w-9 h-9 rounded-token border border-border text-muted hover:text-fg hover:border-border-strong transition-colors duration-token ${className}`}
    >
      {theme === 'dark' ? <Sun size={16} strokeWidth={1.75} /> : <Moon size={16} strokeWidth={1.75} />}
    </button>
  )
}
