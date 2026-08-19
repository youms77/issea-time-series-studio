/* =============================================================================
   ISSEA Time Series Studio — Résultats d'un modèle estimé (P5 / TS-060)
   -----------------------------------------------------------------------------
   Rend la sortie de POST /api/econometrics/train : critères d'information en
   stat-cards, tableau des coefficients (DataGrid mono), graphiques (ajusté vs
   observé, racines inverses, volatilité, régimes, stabilité VAR) et éléments
   spécifiques au modèle (demi-vie, persistance α+β, équations du VAR, relation
   de cointégration normalisée). Aucune métrique de test ici (réservée à l'étape 7).
   ========================================================================== */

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
        { key: 'term', label: 'Terme', type: 'text' },
        { key: 'estimate', label: 'Estimation', type: 'numeric' },
        { key: 'std_error', label: 'Écart-type', type: 'numeric' },
        { key: 'statistic', label: 'Statistique', type: 'numeric' },
        { key: 'p_value', label: 'p-value', type: 'numeric' },
      ]}
      rows={rows}
      maxHeight={280}
      dense
      empty="Ce modèle n'expose pas de tableau de coefficients (lissage descriptif)."
    />
  )
}

export default function ResultsSection({ run }) {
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
        <CardHeader aside={run.spec_fr}>Résultats de l’estimation</CardHeader>
        <CardBody className="space-y-5">
          <p className="text-[12.5px] text-muted leading-relaxed">
            {run.note_fr} <span className="text-subtle">Échelle : {run.scale_fr}.</span>
          </p>

          {/* Critères d'information */}
          <div className="flex flex-wrap gap-2.5">
            <StatTile label="AIC" value={fmtNum(cr.aic, 2)} />
            <StatTile label="AICc" value={fmtNum(cr.aicc, 2)} />
            <StatTile label="BIC" value={fmtNum(cr.bic, 2)} />
            <StatTile label="log-vraisemblance" value={fmtNum(cr.loglik, 2)} />
            {cr.sigma2 != null && isFinite(cr.sigma2) && <StatTile label="σ²" value={fmtNum(cr.sigma2, 5)} />}
            {ex.half_life != null && isFinite(ex.half_life) && (
              <StatTile label="demi-vie (périodes)" value={fmtNum(ex.half_life, 2)}
                info={<InfoPopover entry={econometricsInfo.half_life} />} />
            )}
            {ex.persistence != null && isFinite(ex.persistence) && (
              <StatTile label="persistance α+β" value={fmtNum(ex.persistence, 4)}
                info={<InfoPopover entry={econometricsInfo.garch_persistence} />} />
            )}
            {ex.unconditional_variance != null && isFinite(ex.unconditional_variance) && (
              <StatTile label="variance non cond." value={fmtNum(ex.unconditional_variance, 6)} />
            )}
          </div>

          {/* Coefficients (univarié / lissage / ECM) */}
          {equations.length === 0 && <CoefTable coefs={run.coefs} />}

          {/* xreg utilisées */}
          {asArray(run.xreg?.labels).length > 0 && (
            <div className="text-[12px] text-muted">
              <span className="eyebrow">Variables explicatives incluses</span>
              <div className="mt-1.5 flex flex-wrap gap-1.5">
                {asArray(run.xreg.labels).map((l, i) => <Badge key={i} tone="accent">{l}</Badge>)}
              </div>
            </div>
          )}
          {asArray(run.xreg?.dropped).length > 0 && (
            <p className="text-[12px] text-[var(--warning)]">
              {asArray(run.xreg.dropped).length} indicatrice(s) hors de la fenêtre d’estimation, écartée(s).
            </p>
          )}
        </CardBody>
      </Card>

      {/* Équations du VAR */}
      {equations.length > 0 && (
        <Card>
          <CardHeader aside={`${equations.length} équation(s)`}>Équations du VAR</CardHeader>
          <CardBody className="space-y-4">
            {ex.stability_roots && (
              <p className="text-[12.5px] text-muted flex items-center gap-2">
                <GitBranch size={14} strokeWidth={1.8} />
                Stabilité : {ex.stable ? 'toutes les racines sont dans le cercle unité (VAR stable).' : 'une racine ≥ 1 : VAR instable.'}
                <InfoPopover entry={econometricsInfo.var_model} />
              </p>
            )}
            {equations.map((eq, i) => (
              <div key={i}>
                <div className="text-[12.5px] font-medium text-fg mb-1.5">Équation de « {eq.label || eq.series} »</div>
                <CoefTable coefs={eq.coefs} />
              </div>
            ))}
          </CardBody>
        </Card>
      )}

      {/* Relation de cointégration (VECM) */}
      {coint.length > 0 && (
        <Card>
          <CardHeader aside="Johansen">Relation(s) de cointégration normalisée(s)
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
                  { key: 'hypothese', label: 'Hypothèse', type: 'text' },
                  { key: 'statistique', label: 'Trace', type: 'numeric' },
                  { key: 'cv5', label: 'Valeur critique 5%', type: 'numeric' },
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
          <CardHeader>Graphiques</CardHeader>
          <CardBody className="space-y-5">
            {svgs.fitted_observed && (
              <figure>
                <figcaption className="text-[12px] text-muted mb-1.5">Ajusté vs observé (échantillon d’estimation)</figcaption>
                <SvgFrame svg={svgs.fitted_observed} height={260} />
              </figure>
            )}
            {svgs.volatility && (
              <figure>
                <figcaption className="text-[12px] text-muted mb-1.5 flex items-center gap-1.5">
                  <Activity size={13} strokeWidth={1.8} /> Volatilité conditionnelle estimée (σₜ)
                </figcaption>
                <SvgFrame svg={svgs.volatility} height={240} />
              </figure>
            )}
            <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
              {svgs.inverse_roots && (
                <figure>
                  <figcaption className="text-[12px] text-muted mb-1.5 flex items-center gap-1.5">
                    <Sigma size={13} strokeWidth={1.8} /> Racines inverses (cercle unité)
                    <InfoPopover entry={econometricsInfo.inverse_roots} />
                  </figcaption>
                  <SvgFrame svg={svgs.inverse_roots} height={240} />
                </figure>
              )}
              {svgs.stability && (
                <figure>
                  <figcaption className="text-[12px] text-muted mb-1.5">Modules des racines (stabilité VAR)</figcaption>
                  <SvgFrame svg={svgs.stability} height={240} />
                </figure>
              )}
              {svgs.regime_probs && (
                <figure className="lg:col-span-2">
                  <figcaption className="text-[12px] text-muted mb-1.5 flex items-center gap-1.5">
                    Probabilités lissées des régimes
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
