/* =============================================================================
   ISSEA Time Series Studio — Comparaison & classement (P7 / TS-080)
   -----------------------------------------------------------------------------
   Section 2 : LEADERBOARD (rang, modèle, famille, RMSE/MAE/MAPE/SMAPE/Theil,
   AIC/BIC, badge d'hypothèses ; baselines naïves toujours visibles en lignes de
   référence), grand graphique de la zone de test (observé vs prévisions
   superposées), carte Diebold-Mariano (sélecteur de deux modèles) et carte
   « Recommandations » — le retour nuancé quand le ML bat l'économétrie.
   ========================================================================== */

import { useMemo, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { Trophy, Lightbulb } from 'lucide-react'
import { Card, CardBody, CardHeader, Badge, Select, Alert, cn } from '../shared/ui.jsx'
import DataGrid from '../shared/DataGrid.jsx'
import TestCard from '../shared/TestCard.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import SvgFrame from '../explore/SvgFrame.jsx'
import { asArray, fmtNum, hypothesisStatusLabel } from '../econometrics/util.js'
import forecastInfo from '../../content/forecastInfo.js'

/* I18N : ces deux tables étaient des constantes de module, donc figées dans la
   langue du premier rendu. Ce sont désormais des FABRIQUES appelées à chaque
   rendu avec le `t` courant — même piège, même parade que les tableaux mémoïsés
   du parcours (journey.js). Les sigles de métriques ne se traduisent pas. */
const columnsOf = (t) => [
  { key: 'rank', label: '#', type: 'numeric' },
  { key: 'model', label: t('leaderboard.colModel') },
  { key: 'family', label: t('leaderboard.colFamily') },
  { key: 'rmse', label: 'RMSE', type: 'numeric' },
  { key: 'mae', label: 'MAE', type: 'numeric' },
  { key: 'mape', label: 'MAPE %', type: 'numeric' },
  { key: 'smape', label: 'SMAPE %', type: 'numeric' },
  { key: 'theil', label: t('leaderboard.colTheil'), type: 'numeric' },
  { key: 'aic', label: t('leaderboard.colAicTrain'), type: 'numeric' },
  { key: 'bic', label: t('leaderboard.colBicTrain'), type: 'numeric' },
  { key: 'hyp', label: t('leaderboard.colHypotheses') },
]

/* `family` est un ENUM du backend : jamais traduit, seul son libellé change. */
const familyLabel = (t, family) => {
  if (family === 'econometrics') return t('leaderboard.familyEconometrics')
  if (family === 'ml') return t('leaderboard.familyMl')
  if (family === 'baseline') return t('leaderboard.familyBaseline')
  return family
}

/* Pastille de filtre du graphique. Volontairement discrète : elle règle un
   affichage, elle ne décide de rien dans l'analyse. */
function FilterChip({ active, onClick, children }) {
  return (
    <button
      type="button"
      onClick={onClick}
      aria-pressed={active}
      className={cn(
        'px-2.5 py-1 rounded-full border text-[12px] transition-colors duration-token',
        active
          ? 'border-[var(--accent)] bg-accent-weak text-accent'
          : 'border-border text-muted hover:text-fg hover:border-border-strong',
      )}
    >
      {children}
    </button>
  )
}

export default function LeaderboardSection({
  result, metric, showRuns = [], onShowRunsChange, histFull = false, onHistFullChange,
}) {
  const { t } = useTranslation('forecast')
  const primary = result?.primary_series
  const seriesKeys = useMemo(() => Object.keys(result?.by_series || {}), [result])
  const [activeSeries, setActiveSeries] = useState(primary || seriesKeys[0] || null)
  const bs = result?.by_series?.[activeSeries] || result?.by_series?.[primary]

  const ranking = asArray(bs?.ranking)
  const dmTests = asArray(bs?.dm_tests)
  const hints = bs?.improve_hints

  const rows = ranking.map((r) => ({
    rank: r.rank,
    model: r.label_fr || r.model_id,
    family: familyLabel(t, r.family),
    rmse: r.metrics?.rmse ?? null,
    mae: r.metrics?.mae ?? null,
    mape: r.metrics?.mape ?? null,
    smape: r.metrics?.smape ?? null,
    theil: r.metrics?.theil_u ?? null,
    aic: typeof r.aic === 'number' && isFinite(r.aic) ? r.aic : null,
    bic: typeof r.bic === 'number' && isFinite(r.bic) ? r.bic : null,
    hyp: typeof r.hypotheses_status === 'string' && r.hypotheses_status !== 'NA'
      ? hypothesisStatusLabel(r.hypotheses_status) : '—',
  }))

  const nonBaseline = ranking.filter((r) => !r.is_baseline)
  // Une pastille par courbe réellement tracée. Les références naïves n'en ont
  // pas : elles vivent dans le classement (où elles servent de ligne de
  // flottaison) mais pas sur ce graphique, faute de run_id.
  const chartModels = useMemo(
    () => ranking.filter((r) => r.run_id && r.run_id !== 'NA')
      .map((r) => ({ run_id: r.run_id, label_fr: r.label_fr || r.model_id })),
    [ranking],
  )
  const [dmA, setDmA] = useState(nonBaseline[0]?.run_id || '')
  const [dmB, setDmB] = useState(nonBaseline[1]?.run_id || '')
  // `d`, pas `t` : le paramètre masquerait le hook de traduction sur tout le
  // corps de la lambda — le piège `tr`/train du backend, transposé en JSX.
  const dm = dmTests.find(
    (d) => (d.run_id_a === dmA && d.run_id_b === dmB) || (d.run_id_a === dmB && d.run_id_b === dmA),
  )

  const best = nonBaseline[0]
  const bestBeatsNaive = useMemo(() => {
    const baselines = ranking.filter((r) => r.is_baseline)
    if (!best || baselines.length === 0) return null
    const bestBaseline = Math.min(...baselines.map((b) => b.metrics?.[metric] ?? Infinity))
    return (best.metrics?.[metric] ?? Infinity) < bestBaseline
  }, [ranking, best, metric])

  if (!bs) return null

  return (
    <div className="space-y-5 mb-6">
      <Card>
        <CardHeader
          aside={
            <span className="flex items-center gap-2">
              <InfoPopover entry={forecastInfo.metrics} label={t('leaderboard.metricsInfoLabel')} />
              <InfoPopover entry={forecastInfo.theil_u} label={t('leaderboard.theilInfoLabel')} />
            </span>
          }
        >
          <span className="flex items-center gap-1.5"><Trophy size={13} strokeWidth={1.8} /> {t('leaderboard.title')}</span>
        </CardHeader>
        <CardBody className="space-y-4">
          {seriesKeys.length > 1 && (
            <label className="flex items-center gap-2 text-[12.5px] text-muted">
              {t('leaderboard.series')}
              <Select value={activeSeries} onChange={(e) => setActiveSeries(e.target.value)} className="w-56">
                {seriesKeys.map((k) => (
                  <option key={k} value={k}>{result.by_series[k]?.label || k}</option>
                ))}
              </Select>
            </label>
          )}

          {best && (
            <div className="flex flex-wrap items-center gap-2 text-[13px]">
              <span className="text-muted">{t('leaderboard.bestModel')}</span>
              <strong className="text-fg">{best.label_fr}</strong>
              <Badge tone="accent">{metric.toUpperCase()} = {fmtNum(best.metrics?.[metric], 4)}</Badge>
              {bestBeatsNaive === true && <Badge tone="success">{t('leaderboard.beatsNaive')}</Badge>}
              {bestBeatsNaive === false && <Badge tone="warning">{t('leaderboard.notBeatsNaive')}</Badge>}
            </div>
          )}

          <DataGrid columns={columnsOf(t)} rows={rows} maxHeight={320} />
          <p className="text-[11.5px] text-subtle leading-relaxed">{t('leaderboard.tableNote')}</p>
        </CardBody>
      </Card>

      <Card>
        <CardHeader aside={t('leaderboard.chartAside', { count: result.test_h })}>
          {t('leaderboard.chartTitle')}
        </CardHeader>
        <CardBody className="space-y-3.5">
          {/* Superposer huit prévisions ne compare rien : on choisit ce qu'on
              regarde. Le filtre ne touche QUE le dessin — le classement et le
              Diebold-Mariano ci-dessus restent calculés sur tous les modèles. */}
          <div className="flex flex-wrap items-center gap-x-4 gap-y-2.5">
            <div className="flex flex-wrap items-center gap-1.5">
              <span className="text-[12px] text-muted mr-0.5">{t('leaderboard.show')}</span>
              <FilterChip
                active={showRuns.length === 0}
                onClick={() => onShowRunsChange?.([])}
              >
                {t('leaderboard.showAll')}
              </FilterChip>
              {chartModels.map((m) => (
                <FilterChip
                  key={m.run_id}
                  active={showRuns.includes(m.run_id)}
                  onClick={() => onShowRunsChange?.(
                    showRuns.includes(m.run_id)
                      ? showRuns.filter((x) => x !== m.run_id)
                      : [...showRuns, m.run_id],
                  )}
                >
                  {m.label_fr}
                </FilterChip>
              ))}
            </div>

            <label className="inline-flex items-center gap-2 text-[12px] text-muted cursor-pointer ml-auto">
              <input
                type="checkbox"
                className="accent-[var(--accent)]"
                checked={histFull}
                onChange={(e) => onHistFullChange?.(e.target.checked)}
              />
              {t('leaderboard.fullHistory')}
            </label>
          </div>

          <SvgFrame
            svg={bs.chart_svg}
            height={340}
            message={t('leaderboard.chartUnavailable')}
          />
          <p className="text-[11.5px] text-subtle leading-relaxed">{t('leaderboard.chartNote')}</p>
        </CardBody>
      </Card>

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-5 items-start">
        <Card>
          <CardHeader aside={<InfoPopover entry={forecastInfo.diebold_mariano} />}>
            {t('leaderboard.dmTitle')}
          </CardHeader>
          <CardBody className="space-y-3">
            {nonBaseline.length < 2 ? (
              <Alert tone="info" title={t('leaderboard.dmNeedTwoTitle')}>{t('leaderboard.dmNeedTwoBody')}</Alert>
            ) : (
              <>
                <div className="grid grid-cols-2 gap-3">
                  <label className="text-[12px] text-muted">
                    {t('leaderboard.dmModelA')}
                    <Select value={dmA} onChange={(e) => setDmA(e.target.value)} className="mt-1">
                      {nonBaseline.map((r) => <option key={r.run_id} value={r.run_id}>{r.label_fr}</option>)}
                    </Select>
                  </label>
                  <label className="text-[12px] text-muted">
                    {t('leaderboard.dmModelB')}
                    <Select value={dmB} onChange={(e) => setDmB(e.target.value)} className="mt-1">
                      {nonBaseline.map((r) => <option key={r.run_id} value={r.run_id}>{r.label_fr}</option>)}
                    </Select>
                  </label>
                </div>
                {dmA === dmB ? (
                  <Alert tone="info" title={t('leaderboard.dmSameTitle')}>{t('leaderboard.dmSameBody')}</Alert>
                ) : dm ? (
                  <TestCard
                    name={t('leaderboard.dmTestName')}
                    h0={dm.h0_fr}
                    h1={dm.h1_fr}
                    stats={asArray(dm.stats)}
                    pValue={dm.p_value}
                    reject={dm.reject}
                    verdict={dm.message_fr}
                  />
                ) : (
                  <Alert tone="info" title={t('leaderboard.dmUnavailableTitle')}>{t('leaderboard.dmUnavailableBody')}</Alert>
                )}
              </>
            )}
          </CardBody>
        </Card>

        <Card>
          <CardHeader aside={<InfoPopover entry={forecastInfo.improve_hints} />}>
            <span className="flex items-center gap-1.5"><Lightbulb size={13} strokeWidth={1.8} /> {t('leaderboard.hintsTitle')}</span>
          </CardHeader>
          <CardBody className="space-y-2.5">
            {hints?.headline_fr && (
              <p className="text-[13px] font-medium text-fg leading-relaxed">{hints.headline_fr}</p>
            )}
            {asArray(hints?.hints_fr).map((h, i) => (
              <div
                key={i}
                className="rounded-token bg-surface-2 px-3 py-2.5 text-[12.5px] text-muted leading-relaxed"
                style={{ borderLeft: '3px solid var(--accent)' }}
              >
                {h}
              </div>
            ))}
          </CardBody>
        </Card>
      </div>
    </div>
  )
}
