/* =============================================================================
   ISSEA Time Series Studio — SeriesActiveChips (sélecteur MONO-série)
   -----------------------------------------------------------------------------
   Les diagnostics des volets ②→⑤ sont intrinsèquement mono-série (chaque série
   a sa propre recommandation de transformation, sa propre nature de saisonnalité,
   sa propre ACF). On analyse donc UNE série à la fois ; ce sélecteur permet d'en
   changer instantanément, l'état étant mémorisé au niveau de la page.
   ========================================================================== */

import { useTranslation } from 'react-i18next'
import { cn } from '../shared/ui.jsx'

export default function SeriesActiveChips({ series, active, onChange }) {
  const { t } = useTranslation('explore')
  if (!series || series.length <= 1) return null
  return (
    <div className="flex flex-wrap items-center gap-2 mb-5">
      <span className="text-[12px] text-subtle mr-0.5">{t('seriesActiveChips.label')}</span>
      {series.map((s) => {
        const isActive = s.name === active
        return (
          <button
            key={s.name}
            type="button"
            onClick={() => onChange(s.name)}
            aria-pressed={isActive}
            title={s.label}
            className={cn(
              'inline-flex items-center px-3 py-1.5 rounded-full text-[12.5px] font-medium border max-w-[220px]',
              'transition-colors duration-token',
              isActive
                ? 'border-[var(--accent)] text-accent bg-accent-weak'
                : 'border-border text-muted hover:text-fg hover:bg-surface-2'
            )}
          >
            <span className="truncate">{s.label}</span>
          </button>
        )
      })}
    </div>
  )
}
