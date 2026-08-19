/* =============================================================================
   ISSEA Time Series Studio — SeriesChips (sélecteur des séries à afficher)
   -----------------------------------------------------------------------------
   Chips au-dessus de la grille : l'utilisateur choisit lesquelles afficher ; la
   grille se réorganise. Au moins une série reste toujours sélectionnée.
   ========================================================================== */

import { Check } from 'lucide-react'
import { cn } from '../shared/ui.jsx'

export default function SeriesChips({ series, selected, onChange }) {
  function toggle(name) {
    const has = selected.includes(name)
    if (has && selected.length === 1) return // garder au moins une série
    onChange(has ? selected.filter((s) => s !== name) : [...selected, name])
  }

  return (
    <div className="flex flex-wrap gap-2">
      {series.map((s) => {
        const active = selected.includes(s.name)
        return (
          <button
            key={s.name}
            type="button"
            onClick={() => toggle(s.name)}
            aria-pressed={active}
            className={cn(
              'inline-flex items-center gap-1.5 px-3 py-1.5 rounded-full text-[12.5px] font-medium border',
              'transition-colors duration-token max-w-full',
              active
                ? 'border-[var(--accent-weak-border)] text-accent bg-accent-weak'
                : 'border-border text-muted hover:text-fg hover:bg-surface-2'
            )}
            title={s.label}
          >
            {active && <Check size={13} strokeWidth={2.4} className="shrink-0" />}
            <span className="truncate">{s.label}</span>
          </button>
        )
      })}
    </div>
  )
}
