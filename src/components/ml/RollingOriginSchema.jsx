/* =============================================================================
   ISSEA Time Series Studio — Bloc 3 : Validation à origine glissante (P6 / TS-070)
   -----------------------------------------------------------------------------
   Schéma SVG illustratif (fenêtres d'entraînement successives + horizon de
   prévision, décalées d'un pas) + réglages (horizon, fenêtre initiale, pas) +
   bouton « Entraîner ». Le schéma est purement pédagogique (pas de données
   réelles) : il matérialise le principe avant que l'utilisateur ne lance le
   calcul, qui lui s'exécute sur les vraies origines (cf. ResultsSection).
   ========================================================================== */

import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { Play, ChevronDown } from 'lucide-react'
import { Card, CardHeader, CardBody, Button, Input, cn } from '../shared/ui.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import { mlInfo } from '../../content/mlInfo.js'

const ROWS = 4
const W = 640
const ROW_H = 26
const GAP = 10
const TOP = 10

function SchemaSvg() {
  const { t } = useTranslation('ml')
  const trainStart = 0
  const bars = Array.from({ length: ROWS }, (_, i) => {
    const shift = i * 70
    const trainW = 300
    const horizonW = 70
    return { x: trainStart + shift, trainW, horizonW, y: TOP + i * (ROW_H + GAP) }
  })
  const height = TOP * 2 + ROWS * ROW_H + (ROWS - 1) * GAP

  return (
    <svg viewBox={`0 0 ${W} ${height}`} className="w-full h-auto" role="img" aria-label={t('cv.schemaAria')}>
      {bars.map((b, i) => (
        <g key={i}>
          <rect x={b.x} y={b.y} width={b.trainW} height={ROW_H} rx={4} fill="var(--accent)" opacity={0.85} />
          <rect x={b.x + b.trainW} y={b.y} width={b.horizonW} height={ROW_H} rx={4}
            fill="none" stroke="var(--warning)" strokeWidth={2} strokeDasharray="4 3" />
          <text x={b.x + b.trainW / 2} y={b.y + ROW_H / 2 + 4} textAnchor="middle" fontSize="10.5"
            fill="var(--accent-fg)" fontFamily="inherit">{t('cv.origin', { n: i + 1 })}</text>
          <text x={b.x + b.trainW + b.horizonW + 8} y={b.y + ROW_H / 2 + 4} fontSize="10.5" fill="var(--fg-muted)">
            {t('cv.forecastHSteps')}
          </text>
        </g>
      ))}
      <text x={0} y={height - 2} fontSize="10" fill="var(--fg-subtle)">{t('cv.timeAxis')}</text>
    </svg>
  )
}

export default function RollingOriginSchema({ cv, onCvChange, nRows, onTrain, training, error, beatsNaive, beatsSnaive, trained }) {
  const { t } = useTranslation('ml')
  const [showAdv, setShowAdv] = useState(false)

  return (
    <Card>
      <CardHeader aside={<InfoPopover entry={mlInfo.rolling_origin_cv} />}>{t('cv.title')}</CardHeader>
      <CardBody className="space-y-4">
        <div className="rounded-token border border-border bg-surface-2 p-4">
          <SchemaSvg />
        </div>
        <p className="text-[12.5px] text-muted leading-relaxed">{t('cv.explain')}</p>

        <div className="grid grid-cols-1 sm:grid-cols-3 gap-x-5 gap-y-3">
          <div>
            <label className="text-[12px] font-medium text-muted mb-1 block">{t('cv.horizon')}</label>
            <Input type="number" min={1} max={60} value={cv.horizon}
              onChange={(e) => onCvChange({ ...cv, horizon: Math.max(1, Number(e.target.value) || 1) })} />
          </div>
          <div className="sm:col-span-2 flex items-end">
            <button onClick={() => setShowAdv((v) => !v)} className="inline-flex items-center gap-1.5 text-[12.5px] text-muted hover:text-fg pb-2">
              <ChevronDown size={14} className={cn('transition-transform', showAdv && 'rotate-180')} /> {t('cv.advancedToggle')}
            </button>
          </div>
          {showAdv && (
            <>
              <div>
                <label className="text-[12px] font-medium text-muted mb-1 block">{t('cv.initial')}</label>
                <Input type="number" min={5} placeholder={t('cv.auto')} value={cv.initial ?? ''}
                  onChange={(e) => onCvChange({ ...cv, initial: e.target.value === '' ? undefined : Number(e.target.value) })} />
              </div>
              <div>
                <label className="text-[12px] font-medium text-muted mb-1 block">{t('cv.step')}</label>
                <Input type="number" min={1} placeholder={t('cv.auto')} value={cv.step ?? ''}
                  onChange={(e) => onCvChange({ ...cv, step: e.target.value === '' ? undefined : Number(e.target.value) })} />
              </div>
            </>
          )}
        </div>
        {nRows != null && <p className="text-[11.5px] text-subtle">{t('cv.rowsAvailable', { count: nRows })}</p>}

        <div className="flex items-center gap-3 pt-1">
          <Button icon={Play} onClick={onTrain} loading={training}>{t('cv.train')}</Button>
          {error && <span className="text-[12.5px] text-[var(--danger)]">{error}</span>}
        </div>

        {trained && !beatsSnaive && (
          <div className="rounded-token bg-surface-2 px-3 py-2 text-[12.5px] text-fg leading-relaxed"
            style={{ borderLeft: '3px solid var(--warning)' }}>
            <span className="font-semibold" style={{ color: 'var(--warning)' }}>{t('cv.warnLabel')}</span>
            <span className="text-muted">
              {beatsNaive ? t('cv.warnNoSnaiveButNaive') : t('cv.warnNoSnaive')}
            </span>
          </div>
        )}
      </CardBody>
    </Card>
  )
}
