/* =============================================================================
   ISSEA Time Series Studio — PlotControls (interactivité du graphique de série)
   -----------------------------------------------------------------------------
   Barre d'outils compacte pour la courbe principale : couleur (4 teintes + auto,
   pour une série unique), échelle logarithmique, points, moyenne mobile centrée,
   et plage de dates (zoom sur une période). Tout re-déclenche un rendu backend.

   value : { color, log_y, show_points, ma_order, range:{start,end} }
   ========================================================================== */

import { useTranslation } from 'react-i18next'
import { Palette, LineChart, Baseline, Dot, ZoomIn } from 'lucide-react'
import { cn } from '../shared/ui.jsx'

function ToggleBtn({ active, onClick, icon: Icon, children, title }) {
  return (
    <button
      type="button"
      onClick={onClick}
      aria-pressed={active}
      title={title}
      className={cn(
        'inline-flex items-center gap-1.5 px-2.5 py-1.5 rounded-token text-[12px] font-medium border',
        'transition-colors duration-token',
        active
          ? 'border-[var(--accent-weak-border)] text-accent bg-accent-weak'
          : 'border-border text-muted hover:text-fg hover:bg-surface-2'
      )}
    >
      <Icon size={13} strokeWidth={1.9} />
      {children}
    </button>
  )
}

export default function PlotControls({ value, onChange, allowColor = true, bounds = null }) {
  const { t } = useTranslation('explore')
  const set = (patch) => onChange({ ...value, ...patch })
  const range = value.range || {}

  /* Quatre couleurs choisissables (miroir des tokens backend issea_pick_color).
     Rendu du swatch via tokens CSS : vert=succès, rouge=danger, bleu=accent,
     noir=premier plan. « Auto » laisse la palette catégorielle décider. */
  const PICK_COLORS = [
    { name: null, label: t('plotControls.colorAuto'), swatch: null },
    { name: 'green', label: t('plotControls.colorGreen'), swatch: 'var(--success)' },
    { name: 'red', label: t('plotControls.colorRed'), swatch: 'var(--danger)' },
    { name: 'blue', label: t('plotControls.colorBlue'), swatch: 'var(--accent)' },
    { name: 'black', label: t('plotControls.colorBlack'), swatch: 'var(--fg)' },
  ]
  const MA_OPTIONS = [
    { v: 0, l: t('plotControls.maNone') },
    { v: 3, l: '3' },
    { v: 4, l: '4' },
    { v: 6, l: '6' },
    { v: 12, l: '12' },
  ]

  return (
    <div className="flex flex-wrap items-center gap-2 mb-3">
      {allowColor && (
        <div className="inline-flex items-center gap-1.5">
          <Palette size={14} strokeWidth={1.8} className="text-subtle" />
          {PICK_COLORS.map((c) => {
            const active = (value.color || null) === c.name
            return (
              <button
                key={c.label}
                type="button"
                onClick={() => set({ color: c.name })}
                title={c.label}
                aria-pressed={active}
                className={cn(
                  'w-6 h-6 grid place-items-center rounded-token border transition-all duration-token',
                  active ? 'border-[var(--accent)] ring-2 ring-[var(--accent-weak)]' : 'border-border hover:border-border-strong'
                )}
              >
                {c.swatch ? (
                  <span className="w-3.5 h-3.5 rounded-full" style={{ backgroundColor: c.swatch }} />
                ) : (
                  <span className="text-[10px] font-mono text-muted">A</span>
                )}
              </button>
            )
          })}
          <span className="w-px h-6 bg-border mx-1" />
        </div>
      )}

      <ToggleBtn active={value.log_y} onClick={() => set({ log_y: !value.log_y })} icon={LineChart} title={t('plotControls.logScaleTitle')}>
        {t('plotControls.logLabel')}
      </ToggleBtn>
      <ToggleBtn active={value.show_points} onClick={() => set({ show_points: !value.show_points })} icon={Dot} title={t('plotControls.showPointsTitle')}>
        {t('plotControls.pointsLabel')}
      </ToggleBtn>

      <label className="inline-flex items-center gap-1.5 text-[12px] text-muted">
        <Baseline size={13} strokeWidth={1.8} className="text-subtle" />
        {t('plotControls.movingAverageLabel')}
        <select
          value={value.ma_order || 0}
          onChange={(e) => set({ ma_order: Number(e.target.value) })}
          className="bg-surface border border-border rounded-token px-2 py-1 text-[12px] text-fg focus:outline-none focus:border-[var(--accent)]"
        >
          {MA_OPTIONS.map((o) => (
            <option key={o.v} value={o.v}>{o.l}</option>
          ))}
        </select>
      </label>

      {bounds && (
        <label className="inline-flex items-center gap-1.5 text-[12px] text-muted">
          <ZoomIn size={13} strokeWidth={1.8} className="text-subtle" />
          {t('plotControls.periodLabel')}
          <input
            type="date"
            min={bounds.min}
            max={bounds.max}
            value={range.start || ''}
            onChange={(e) => set({ range: { ...range, start: e.target.value || null } })}
            className="bg-surface border border-border rounded-token px-2 py-1 text-[12px] text-fg focus:outline-none focus:border-[var(--accent)]"
          />
          <span className="text-subtle">→</span>
          <input
            type="date"
            min={bounds.min}
            max={bounds.max}
            value={range.end || ''}
            onChange={(e) => set({ range: { ...range, end: e.target.value || null } })}
            className="bg-surface border border-border rounded-token px-2 py-1 text-[12px] text-fg focus:outline-none focus:border-[var(--accent)]"
          />
          {(range.start || range.end) && (
            <button
              type="button"
              onClick={() => set({ range: {} })}
              className="text-[11px] text-accent hover:underline"
            >
              {t('plotControls.reset')}
            </button>
          )}
        </label>
      )}
    </div>
  )
}
