/* =============================================================================
   ISSEA Time Series Studio — AuthShell
   -----------------------------------------------------------------------------
   Mise en page centrée pour les écrans d'authentification (connexion,
   inscription) : marque, bascule de thème, carte de formulaire.
   ========================================================================== */

import { Link } from 'react-router-dom'
import { Sun, Moon } from 'lucide-react'
import { useTheme } from '../../context/ThemeContext.jsx'
import { Card } from './ui.jsx'

export default function AuthShell({ title, subtitle, children }) {
  const { theme, toggle } = useTheme()

  return (
    <div className="min-h-screen bg-canvas flex flex-col">
      {/* En-tête minimal */}
      <header className="h-14 flex items-center justify-between px-5 lg:px-8 border-b border-border">
        <Link to="/" className="flex items-center gap-2.5">
          <span className="grid place-items-center w-8 h-8 rounded-token overflow-hidden border border-border shadow-token-sm">
            <img src="/logo.jpeg" alt="ISSEA" className="w-full h-full object-cover" />
          </span>
          <span className="flex items-baseline gap-1.5">
            <span className="font-semibold text-[15px] tracking-tight text-fg">ISSEA</span>
            <span className="eyebrow hidden sm:inline">Time Series Studio</span>
          </span>
        </Link>
        <button
          onClick={toggle}
          aria-label="Changer le thème"
          title={theme === 'dark' ? 'Passer en clair' : 'Passer en sombre'}
          className="grid place-items-center w-9 h-9 rounded-token border border-border text-muted hover:text-fg hover:border-border-strong transition-colors duration-token"
        >
          {theme === 'dark' ? <Sun size={16} strokeWidth={1.75} /> : <Moon size={16} strokeWidth={1.75} />}
        </button>
      </header>

      {/* Carte centrée */}
      <main className="flex-1 grid place-items-center px-5 py-12">
        <div className="w-full max-w-[400px]">
          <div className="text-center mb-6">
            <h1 className="text-[24px] font-semibold tracking-tight text-fg">{title}</h1>
            {subtitle && <p className="mt-2 text-[14px] text-muted leading-relaxed">{subtitle}</p>}
          </div>
          <Card elevated className="p-6 lg:p-7">
            {children}
          </Card>
        </div>
      </main>
    </div>
  )
}
