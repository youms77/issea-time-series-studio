/* =============================================================================
   ISSEA Time Series Studio — Import · KPI du jeu de données final
   -----------------------------------------------------------------------------
   Remplace le « résumé » narratif générique (peu pertinent pour l'import) par
   des indicateurs chiffrés sur le jeu final : séries, observations/période,
   fréquence (+ cycle infra-annuel), valeurs manquantes, jeu de test. Rien
   n'est déduit au-delà de ce que le backend a effectivement calculé — pas de
   verdict de saisonnalité inventé (ça, c'est le rôle de l'étape Exploration).
   ========================================================================== */

import { useTranslation } from 'react-i18next'
import { Layers, Hash, CalendarClock, AlertTriangle, Lock } from 'lucide-react'
import { cn } from '../shared/ui.jsx'

const PERIODS_PER_YEAR = { annual: 1, quarterly: 4, monthly: 12, weekly: 52, daily: 365 }

function formatPeriodBound(dateStr, freq) {
  if (!dateStr) return dateStr
  const [y, m] = dateStr.split('-')
  if (freq === 'annual') return y
  if (freq === 'monthly') return `${y}-${m}`
  if (freq === 'quarterly') return `${y} T${Math.floor((Number(m) - 1) / 3) + 1}`
  return dateStr
}

export default function ImportKpiSummary({ configureResult, reserveResult }) {
  const { t } = useTranslation('import')
  if (!configureResult) return null

  const seriesEntries = Object.entries(configureResult.series)
  const nSeries = seriesEntries.length
  const cycle = PERIODS_PER_YEAR[configureResult.frequency]
  const nMissing = configureResult.n_missing ?? 0

  const tiles = [
    {
      icon: Layers,
      label: nSeries > 1 ? t('kpi.seriesRetainedMany') : t('kpi.seriesRetainedOne'),
      value: nSeries > 1 ? t('kpi.seriesCountShort', { count: nSeries }) : seriesEntries[0]?.[1],
      detail: nSeries > 1 && nSeries <= 4 ? seriesEntries.map(([, label]) => label).join(' · ') : null,
    },
    {
      icon: Hash,
      label: t('kpi.observationsLabel'),
      value: `${configureResult.n_obs}`,
      detail: `${formatPeriodBound(configureResult.start, configureResult.frequency)} → ${formatPeriodBound(configureResult.end, configureResult.frequency)}`,
    },
    {
      icon: CalendarClock,
      label: t('kpi.frequencyLabel'),
      value: configureResult.frequency_fr,
      detail: cycle && cycle > 1 ? t('kpi.cyclePerYear', { count: cycle }) : null,
    },
    {
      icon: AlertTriangle,
      label: t('kpi.missingLabel'),
      value: nMissing > 0 ? `${nMissing}` : t('kpi.missingNone'),
      detail: nMissing > 0 ? t('kpi.missingDetail') : null,
      tone: nMissing > 0 ? 'warning' : 'neutral',
    },
    {
      icon: Lock,
      label: t('kpi.testSetLabel'),
      value: !reserveResult
        ? t('kpi.testSetToDefine')
        : reserveResult.h > 0
          ? t('kpi.testSetObs', { count: reserveResult.h })
          : t('kpi.testSetNone'),
      detail: reserveResult?.h > 0 ? t('kpi.testSetFrom', { date: formatPeriodBound(reserveResult.test_start, configureResult.frequency) }) : null,
      tone: reserveResult ? 'accent' : 'neutral',
    },
  ]

  return (
    <div className="rounded-token-md border border-border bg-surface shadow-token-sm">
      <header className="px-5 py-3.5 border-b border-border">
        <h3 className="text-[14px] font-semibold text-fg">{t('kpi.title')}</h3>
      </header>
      <div className="p-5 grid grid-cols-2 lg:grid-cols-5 gap-3">
        {tiles.map((t, i) => (
          <KpiTile key={i} {...t} />
        ))}
      </div>
    </div>
  )
}

function KpiTile({ icon: Icon, label, value, detail, tone = 'neutral' }) {
  const toneColor = {
    neutral: 'text-subtle',
    warning: 'text-[var(--warning)]',
    accent: 'text-accent',
  }[tone]

  return (
    <div className="rounded-token border border-border bg-surface-2 p-3.5 min-w-0">
      <div className={cn('flex items-center gap-1.5 mb-1.5', toneColor)}>
        <Icon size={13} strokeWidth={1.8} />
        <span className="eyebrow truncate">{label}</span>
      </div>
      <div className="text-[16px] font-semibold text-fg font-mono tabular-nums leading-snug truncate" title={value}>
        {value}
      </div>
      {detail && <div className="text-[11px] text-muted mt-1 leading-snug truncate" title={detail}>{detail}</div>}
    </div>
  )
}
