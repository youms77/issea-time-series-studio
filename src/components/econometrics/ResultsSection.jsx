/* =============================================================================
   ISSEA Time Series Studio — Résultats d'un modèle estimé (P5 / TS-060)
   -----------------------------------------------------------------------------
   Rend la sortie de POST /api/econometrics/train : critères d'information en
   stat-cards, tableau des coefficients (DataGrid mono), graphiques (ajusté vs
   observé, racines inverses, volatilité, régimes, stabilité VAR) et éléments
   spécifiques au modèle (demi-vie, persistance α+β, équations du VAR, relation
   de cointégration normalisée). Aucune métrique de test ici (réservée à l'étape 7).
   ========================================================================== */

import { useTranslation } from 'react-i18next'
import { Sigma, Activity, GitBranch } from 'lucide-react'
import { Card, CardHeader, CardBody, Badge } from '../shared/ui.jsx'
import DataGrid from '../shared/DataGrid.jsx'
import SvgFrame from '../explore/SvgFrame.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import { econometricsInfo } from '../../content/econometricsInfo.js'
import { asArray, fmtNum, fmtP } from './util.js'

function StatTile({ label, value, info }) {
  return (
    <div className="rounded-token border border-border bg-surface p-3 min-w-[110px]">
      <div className="flex items-center gap-1 text-subtle mb-1">
        <span className="eyebrow">{label}</span>
        {info}
      </div>
      <div className="font-mono tabular-nums text-[15px] text-fg">{value}</div>
    </div>
  )
}

function CoefTable({ coefs }) {
  const { t } = useTranslation('econometrics')
  const rows = asArray(coefs).map((c) => ({
    term: c.term_fr || c.term,
    estimate: c.estimate,
    std_error: c.std_error,
    statistic: c.statistic,
    p_value: c.p_value == null || !isFinite(c.p_value) ? null : c.p_value,
  }))
  return (
    <DataGrid
      columns={[
        { key: 'term', label: t('results.colTerm'), type: 'text' },
        { key: 'estimate', label: t('results.colEstimate'), type: 'numeric' },
        { key: 'std_error', label: t('results.colStdError'), type: 'numeric' },
        { key: 'statistic', label: t('results.colStatistic'), type: 'numeric' },
        { key: 'p_value', label: 'p-value', type: 'numeric' },
      ]}
      rows={rows}
      maxHeight={280}
      dense
      empty={t('results.coefEmpty')}
    />
  )
}

export default function ResultsSection({ run }) {
  const { t } = useTranslation('econometrics')
  if (!run) return null
  const cr = run.criteria || {}
  const ex = run.extras || {}
  const svgs = run.svgs || {}
  const equations = asArray(run.equations)
  const coint = asArray(ex.cointegration)
  const trace = asArray(ex.trace)

  return (
    <div className="space-y-5">
      <Card>
        <CardHeader aside={run.spec_fr}>{t('results.title')}</CardHeader>
        <CardBody className="space-y-5">
          <p className="text-[12.5px] text-muted leading-relaxed">
            {run.note_fr} <span className="text-subtle">{t('results.scale', { scale: run.scale_fr })}</span>
          </p>

          {/* Critères d'information */}
          <div className="flex flex-wrap gap-2.5">
            <StatTile label="AIC" value={fmtNum(cr.aic, 2)} />
            <StatTile label="AICc" value={fmtNum(cr.aicc, 2)} />
            <StatTile label="BIC" value={fmtNum(cr.bic, 2)} />
            <StatTile label={t('results.tileLoglik')} value={fmtNum(cr.loglik, 2)} />
            {cr.sigma2 != null && isFinite(cr.sigma2) && <StatTile label="σ²" value={fmtNum(cr.sigma2, 5)} />}
            {ex.half_life != null && isFinite(ex.half_life) && (
              <StatTile label={t('results.tileHalfLife')} value={fmtNum(ex.half_life, 2)}
                info={<InfoPopover entry={econometricsInfo.half_life} />} />
            )}
            {ex.persistence != null && isFinite(ex.persistence) && (
              <StatTile label={t('results.tilePersistence')} value={fmtNum(ex.persistence, 4)}
                info={<InfoPopover entry={econometricsInfo.garch_persistence} />} />
            )}
            {ex.unconditional_variance != null && isFinite(ex.unconditional_variance) && (
              <StatTile label={t('results.tileUncondVariance')} value={fmtNum(ex.unconditional_variance, 6)} />
            )}
          </div>

          {/* Coefficients (univarié / lissage / ECM) */}
          {equations.length === 0 && <CoefTable coefs={run.coefs} />}

          {/* xreg utilisées */}
          {asArray(run.xreg?.labels).length > 0 && (
            <div className="text-[12px] text-muted">
              <span className="eyebrow">{t('results.xregEyebrow')}</span>
              <div className="mt-1.5 flex flex-wrap gap-1.5">
                {asArray(run.xreg.labels).map((l, i) => <Badge key={i} tone="accent">{l}</Badge>)}
              </div>
            </div>
          )}
          {asArray(run.xreg?.dropped).length > 0 && (
            <p className="text-[12px] text-[var(--warning)]">
              {t('results.xregDropped', { count: asArray(run.xreg.dropped).length })}
            </p>
          )}
        </CardBody>
      </Card>

      {/* Équations du VAR */}
      {equations.length > 0 && (
        <Card>
          <CardHeader aside={t('results.varEquationsAside', { count: equations.length })}>{t('results.varEquations')}</CardHeader>
          <CardBody className="space-y-4">
            {ex.stability_roots && (
              <p className="text-[12.5px] text-muted flex items-center gap-2">
                <GitBranch size={14} strokeWidth={1.8} />
                {t('results.stabilityLabel')}{ex.stable ? t('results.stabilityStable') : t('results.stabilityUnstable')}
                <InfoPopover entry={econometricsInfo.var_model} />
              </p>
            )}
            {equations.map((eq, i) => (
              <div key={i}>
                <div className="text-[12.5px] font-medium text-fg mb-1.5">{t('results.equationOf', { name: eq.label || eq.series })}</div>
                <CoefTable coefs={eq.coefs} />
              </div>
            ))}
          </CardBody>
        </Card>
      )}

      {/* Relation de cointégration (VECM) */}
      {coint.length > 0 && (
        <Card>
          <CardHeader aside="Johansen">{t('results.cointTitle')}
          </CardHeader>
          <CardBody className="space-y-3">
            {coint.map((rel, i) => (
              <div key={i} className="rounded-token bg-surface-2 px-3 py-2 font-mono text-[12.5px] text-fg overflow-x-auto">
                {asArray(rel.names).map((nm, j) => {
                  const c = asArray(rel.coefs)[j]
                  return <span key={j}>{j > 0 ? (c >= 0 ? ' + ' : ' − ') : ''}{j === 0 ? '' : fmtNum(Math.abs(c), 3) + '·'}{nm}</span>
                })}
                <span className="text-subtle"> = 0</span>
              </div>
            ))}
            {trace.length > 0 && (
              <DataGrid
                columns={[
                  { key: 'hypothese', label: t('results.colHypothesis'), type: 'text' },
                  { key: 'statistique', label: t('results.colTrace'), type: 'numeric' },
                  { key: 'cv5', label: t('results.colCv5'), type: 'numeric' },
                ]}
                rows={trace.map((r) => ({ hypothese: r.hypothese, statistique: r.statistique, cv5: r.cv5 }))}
                dense maxHeight={200}
              />
            )}
          </CardBody>
        </Card>
      )}

      {/* Graphiques */}
      {(svgs.fitted_observed || svgs.inverse_roots || svgs.volatility || svgs.regime_probs || svgs.stability) && (
        <Card>
          <CardHeader>{t('results.chartsTitle')}</CardHeader>
          <CardBody className="space-y-5">
            {svgs.fitted_observed && (
              <figure>
                <figcaption className="text-[12px] text-muted mb-1.5">{t('results.capFittedObserved')}</figcaption>
                <SvgFrame svg={svgs.fitted_observed} height={260} />
              </figure>
            )}
            {svgs.volatility && (
              <figure>
                <figcaption className="text-[12px] text-muted mb-1.5 flex items-center gap-1.5">
                  <Activity size={13} strokeWidth={1.8} /> {t('results.capVolatility')}
                </figcaption>
                <SvgFrame svg={svgs.volatility} height={240} />
              </figure>
            )}
            <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
              {svgs.inverse_roots && (
                <figure>
                  <figcaption className="text-[12px] text-muted mb-1.5 flex items-center gap-1.5">
                    <Sigma size={13} strokeWidth={1.8} /> {t('results.capInverseRoots')}
                    <InfoPopover entry={econometricsInfo.inverse_roots} />
                  </figcaption>
                  <SvgFrame svg={svgs.inverse_roots} height={240} />
                </figure>
              )}
              {svgs.stability && (
                <figure>
                  <figcaption className="text-[12px] text-muted mb-1.5">{t('results.capStability')}</figcaption>
                  <SvgFrame svg={svgs.stability} height={240} />
                </figure>
              )}
              {svgs.regime_probs && (
                <figure className="lg:col-span-2">
                  <figcaption className="text-[12px] text-muted mb-1.5 flex items-center gap-1.5">
                    {t('results.capRegimeProbs')}
                    <InfoPopover entry={econometricsInfo.markov_switching} />
                  </figcaption>
                  <SvgFrame svg={svgs.regime_probs} height={240} />
                </figure>
              )}
            </div>
          </CardBody>
        </Card>
      )}
    </div>
  )
}
