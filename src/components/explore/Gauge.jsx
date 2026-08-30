/* =============================================================================
   ISSEA Time Series Studio — Jauges d'exploration
   -----------------------------------------------------------------------------
   Gauge01     : force 0 → 1 (tendance Ft, saisonnalité Fs). Barre + valeur.
   LambdaGauge : λ de Box-Cox sur [-1, 2] avec repères 0 (log), 0,5 (racine),
                 1 (aucune) et un curseur à la valeur estimée.
   Tout par tokens CSS (clair/sombre sans effort).
   ========================================================================== */

import { useTranslation } from 'react-i18next'
import { cn } from '../shared/ui.jsx'

export function Gauge01({ label, value, hint }) {
  const v = typeof value === 'number' && isFinite(value) ? Math.max(0, Math.min(1, value)) : null
  return (
    <div>
      <div className="flex items-baseline justify-between mb-1">
        <span className="text-[12px] text-muted">{label}</span>
        <span className="font-mono tabular-nums text-[13px] text-fg">{v == null ? '—' : v.toFixed(2)}</span>
      </div>
      <div className="h-2 rounded-full bg-surface-2 overflow-hidden" role="meter" aria-valuenow={v ?? undefined} aria-valuemin={0} aria-valuemax={1} aria-label={label}>
        <div
          className="h-full rounded-full transition-all duration-token"
          style={{ width: `${(v ?? 0) * 100}%`, backgroundColor: 'var(--accent)' }}
        />
      </div>
      {hint && <p className="text-[11px] text-subtle mt-1 leading-snug">{hint}</p>}
    </div>
  )
}

const LAM_MIN = -1
const LAM_MAX = 2
const pct = (x) => ((Math.max(LAM_MIN, Math.min(LAM_MAX, x)) - LAM_MIN) / (LAM_MAX - LAM_MIN)) * 100

export function LambdaGauge({ lambda }) {
  const { t } = useTranslation('explore')
  const MARKS = [
    { at: 0, label: t('gauge.mark0') },
    { at: 0.5, label: t('gauge.mark05') },
    { at: 1, label: t('gauge.mark1') },
  ]
  const has = typeof lambda === 'number' && isFinite(lambda)
  return (
    <div>
      <div className="flex items-baseline justify-between mb-1.5">
        <span className="text-[12px] text-muted">{t('gauge.lambdaLabel')}</span>
        <span className="font-mono tabular-nums text-[15px] font-semibold text-fg">
          {has ? lambda.toFixed(2) : '—'}
        </span>
      </div>
      <div className="relative h-2 rounded-full bg-surface-2">
        {/* repères */}
        {MARKS.map((m) => (
          <span
            key={m.at}
            className="absolute top-1/2 -translate-y-1/2 w-px h-3 bg-border"
            style={{ left: `${pct(m.at)}%` }}
          />
        ))}
        {/* curseur */}
        {has && (
          <span
            className="absolute top-1/2 -translate-y-1/2 -translate-x-1/2 w-3.5 h-3.5 rounded-full border-2 shadow-token-sm"
            style={{ left: `${pct(lambda)}%`, backgroundColor: 'var(--accent)', borderColor: 'var(--surface)' }}
          />
        )}
      </div>
      <div className="relative h-4 mt-1">
        {MARKS.map((m) => (
          <span
            key={m.at}
            className="absolute -translate-x-1/2 text-[10px] font-mono text-subtle whitespace-nowrap"
            style={{ left: `${pct(m.at)}%` }}
          >
            {m.label}
          </span>
        ))}
      </div>
    </div>
  )
}
