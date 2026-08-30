/* =============================================================================
   ISSEA Time Series Studio — PrepareSeriesChips (sélecteur de série + statut)
   -----------------------------------------------------------------------------
   Sélecteur global de série (chips) commun à chaque volet de la Préparation, avec
   une pastille de statut par série pour le volet courant :
     · gris   « à faire »            (jamais traité)
     · ambré  « action requise »     (détecté / en cours, pas encore résolu)
     · vert   « résolu »             (traité, ou décision explicite de ne rien faire)
   Contrairement à l'exploration, on l'affiche même pour une seule série (le
   statut compte). L'action du volet ① (calendrier) est globale : le statut y est
   identique pour toutes les séries.
   ========================================================================== */

import { useTranslation } from 'react-i18next'
import { cn } from '../shared/ui.jsx'

const DOT = {
  done: 'var(--success)',
  pending: 'var(--warning)',
  todo: 'var(--fg-subtle)',
}

export default function PrepareSeriesChips({ series, active, onChange, statusByName = {} }) {
  const { t } = useTranslation('prepare')
  // Construit à chaque rendu (et non en constante de module) pour suivre la langue.
  const DOT_LABEL = { done: t('chips.statusDone'), pending: t('chips.statusPending'), todo: t('chips.statusTodo') }
  if (!series || series.length === 0) return null
  return (
    <div className="flex flex-wrap items-center gap-2 mb-5">
      <span className="text-[12px] text-subtle mr-0.5">{t('chips.seriesLabel')}</span>
      {series.map((s) => {
        const isActive = s.name === active
        const st = statusByName[s.name] || 'todo'
        return (
          <button
            key={s.name}
            type="button"
            onClick={() => onChange(s.name)}
            aria-pressed={isActive}
            title={t('chips.seriesStatus', { label: s.label, status: DOT_LABEL[st] })}
            className={cn(
              'inline-flex items-center gap-2 px-3 py-1.5 rounded-full text-[12.5px] font-medium border max-w-[220px]',
              'transition-colors duration-token',
              isActive
                ? 'border-[var(--accent)] text-accent bg-accent-weak'
                : 'border-border text-muted hover:text-fg hover:bg-surface-2'
            )}
          >
            <span
              className="w-1.5 h-1.5 rounded-full shrink-0"
              style={{ backgroundColor: DOT[st] }}
              aria-hidden="true"
            />
            <span className="truncate">{s.label}</span>
          </button>
        )
      })}
    </div>
  )
}
