/* =============================================================================
   ISSEA Time Series Studio — Prévision du futur (P7 / TS-080)
   -----------------------------------------------------------------------------
   Section 3 : sélecteur du modèle (le meilleur présélectionné), horizon h,
   graphique en éventail + table exportable (CSV), panneau volatilité si GARCH.
   Les niveaux d'intervalle sont fixés à 80 % et 95 % (décision TS-080).
   ========================================================================== */

import { useMemo, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { TrendingUp, Download, Activity } from 'lucide-react'
import { Card, CardBody, CardHeader, Button, Select, Input, Alert, Badge } from '../shared/ui.jsx'
import DataGrid from '../shared/DataGrid.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import SvgFrame from '../explore/SvgFrame.jsx'
import { asArray, fmtNum } from '../econometrics/util.js'
import forecastInfo from '../../content/forecastInfo.js'

/* Fabrique, pas constante : une table de colonnes figée au chargement du module
   resterait dans la langue du premier rendu. */
const tableColumnsOf = (t) => [
  { key: 'date', label: t('future.colDate'), type: 'date' },
  { key: 'mean', label: t('future.colMean'), type: 'numeric' },
  { key: 'lower80', label: t('future.colLower80'), type: 'numeric' },
  { key: 'upper80', label: t('future.colUpper80'), type: 'numeric' },
  { key: 'lower95', label: t('future.colLower95'), type: 'numeric' },
  { key: 'upper95', label: t('future.colUpper95'), type: 'numeric' },
]

/* Le CSV suit lui aussi la langue : en-tête, séparateur ET séparateur décimal.
   Un en-tête anglais avec des virgules décimales produirait un fichier que ni
   Excel FR ni Excel EN ne lirait correctement. */
function toCsv(rows, t) {
  const sep = t('future.csvSeparator')
  const dec = t('future.csvDecimal')
  const body = rows.map((r) =>
    [r.date, r.mean, r.lower80, r.upper80, r.lower95, r.upper95]
      .map((v) => (v == null ? '' : String(v).replace('.', dec))).join(sep),
  )
  return [t('future.csvHeader'), ...body].join('\n')
}

function downloadCsv(rows, name, t) {
  const blob = new Blob(['﻿' + toCsv(rows, t)], { type: 'text/csv;charset=utf-8;' })
  const url = URL.createObjectURL(blob)
  const a = document.createElement('a')
  a.href = url
  a.download = `${t('future.csvFilePrefix')}_${name}.csv`
  a.click()
  URL.revokeObjectURL(url)
}

export default function FutureSection({ candidates, defaultRunId, onForecast, result, loading, error }) {
  const { t } = useTranslation('forecast')
  const runs = asArray(candidates)
  const [runId, setRunId] = useState(defaultRunId || runs[0]?.run_id || '')
  const [h, setH] = useState(12)

  const seriesKeys = useMemo(() => Object.keys(result?.series || {}), [result])
  const [activeSeries, setActiveSeries] = useState(null)
  const sKey = activeSeries && seriesKeys.includes(activeSeries) ? activeSeries : seriesKeys[0]
  const s = sKey ? result.series[sKey] : null

  const tableRows = useMemo(() => {
    if (!s) return []
    const dates = asArray(s.dates)
    const mean = asArray(s.mean)
    const l80 = asArray(s.lower80); const u80 = asArray(s.upper80)
    const l95 = asArray(s.lower95); const u95 = asArray(s.upper95)
    return dates.map((d, i) => ({
      date: d,
      mean: mean[i] ?? null,
      lower80: l80[i] ?? null, upper80: u80[i] ?? null,
      lower95: l95[i] ?? null, upper95: u95[i] ?? null,
    }))
  }, [s])

  return (
    <Card className="mb-6">
      <CardHeader aside={<InfoPopover entry={forecastInfo.future_forecast} />}>
        <span className="flex items-center gap-1.5"><TrendingUp size={13} strokeWidth={1.8} /> {t('future.title')}</span>
      </CardHeader>
      <CardBody className="space-y-4">
        {runs.length === 0 ? (
          <Alert tone="info" title={t('future.noModelTitle')}>{t('future.noModelBody')}</Alert>
        ) : (
          <>
            <div className="flex flex-wrap items-end gap-3">
              <label className="text-[12px] text-muted flex-1 min-w-[220px]">
                {t('future.model')}
                <Select value={runId} onChange={(e) => setRunId(e.target.value)} className="mt-1">
                  {runs.map((r) => (
                    <option key={r.run_id} value={r.run_id}>
                      {r.label_fr}{r.rank === 1 ? t('future.bestOnTest') : ''}
                    </option>
                  ))}
                </Select>
              </label>
              <label className="text-[12px] text-muted w-32">
                {t('future.horizon')}
                <Input
                  type="number" min={1} max={120} value={h}
                  onChange={(e) => setH(Math.max(1, Math.min(120, Number(e.target.value) || 1)))}
                  className="mt-1"
                />
              </label>
              <Button icon={TrendingUp} loading={loading} onClick={() => onForecast(runId, h)}>
                {t('future.run')}
              </Button>
              <span className="text-[11.5px] text-subtle">{t('future.intervals')}</span>
            </div>

            {error && <Alert tone="danger" title={t('future.errorTitle')}>{error}</Alert>}

            {result && s && (
              <div className="space-y-4 pt-1">
                {seriesKeys.length > 1 && (
                  <label className="flex items-center gap-2 text-[12.5px] text-muted">
                    {t('future.series')}
                    <Select value={sKey} onChange={(e) => setActiveSeries(e.target.value)} className="w-56">
                      {seriesKeys.map((k) => (
                        <option key={k} value={k}>{result.series[k]?.label || k}</option>
                      ))}
                    </Select>
                  </label>
                )}

                <div className="flex flex-wrap items-center gap-2">
                  <Badge tone="accent">{result.label_fr}</Badge>
                  <Badge tone="neutral">h = {result.h}</Badge>
                  {result.no_test_existed && (
                    <Badge tone="warning">{t('future.notEvaluated')}</Badge>
                  )}
                </div>

                <SvgFrame
                  svg={result.svgs?.[`fan_${sKey}`]}
                  height={320}
                  message={t('future.fanUnavailable')}
                />

                {result.detail_fr && (
                  <p className="text-[11.5px] text-subtle leading-relaxed">{result.detail_fr}</p>
                )}
                {asArray(result.warnings_fr).map((w, i) => (
                  <Alert key={i} tone="warning" title={t('future.warningTitle')}>{w}</Alert>
                ))}

                {asArray(result.sigma).length > 0 && (
                  <div>
                    <div className="eyebrow mb-2 flex items-center gap-1.5">
                      <Activity size={13} strokeWidth={1.8} /> {t('future.volatility')}
                      <InfoPopover entry={forecastInfo.volatility_forecast} />
                    </div>
                    <SvgFrame svg={result.svgs?.volatility} height={240} message={t('future.volatilityUnavailable')} />
                  </div>
                )}

                <div>
                  <div className="flex items-center justify-between gap-3 mb-2">
                    <div className="eyebrow">{t('future.values')}</div>
                    <Button
                      size="sm" variant="secondary" icon={Download}
                      onClick={() => downloadCsv(tableRows, sKey, t)}
                      disabled={tableRows.length === 0}
                    >
                      {t('future.exportCsv')}
                    </Button>
                  </div>
                  <DataGrid columns={tableColumnsOf(t)} rows={tableRows} maxHeight={300} dense />
                </div>
              </div>
            )}
          </>
        )}
      </CardBody>
    </Card>
  )
}
