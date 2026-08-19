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
import { Trophy, Lightbulb } from 'lucide-react'
import { Card, CardBody, CardHeader, Badge, Select, Alert, cn } from '../shared/ui.jsx'
import DataGrid from '../shared/DataGrid.jsx'
import TestCard from '../shared/TestCard.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import SvgFrame from '../explore/SvgFrame.jsx'
import { asArray, fmtNum } from '../econometrics/util.js'
import forecastInfo from '../../content/forecastInfo.js'

const COLUMNS = [
  { key: 'rank', label: '#', type: 'numeric' },
  { key: 'model', label: 'Modèle' },
  { key: 'family', label: 'Famille' },
  { key: 'rmse', label: 'RMSE', type: 'numeric' },
  { key: 'mae', label: 'MAE', type: 'numeric' },
  { key: 'mape', label: 'MAPE %', type: 'numeric' },
  { key: 'smape', label: 'SMAPE %', type: 'numeric' },
  { key: 'theil', label: 'U Theil', type: 'numeric' },
  { key: 'aic', label: 'AIC (train)', type: 'numeric' },
  { key: 'bic', label: 'BIC (train)', type: 'numeric' },
  { key: 'hyp', label: 'Hypothèses' },
]

const FAMILY_FR = { econometrics: 'Économétrie', ml: 'Machine Learning', baseline: 'Référence naïve' }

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
    family: FAMILY_FR[r.family] || r.family,
    rmse: r.metrics?.rmse ?? null,
    mae: r.metrics?.mae ?? null,
    mape: r.metrics?.mape ?? null,
    smape: r.metrics?.smape ?? null,
    theil: r.metrics?.theil_u ?? null,
    aic: typeof r.aic === 'number' && isFinite(r.aic) ? r.aic : null,
    bic: typeof r.bic === 'number' && isFinite(r.bic) ? r.bic : null,
    hyp: typeof r.hypotheses_status === 'string' && r.hypotheses_status !== 'NA' ? r.hypotheses_status : '—',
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
  const dm = dmTests.find(
    (t) => (t.run_id_a === dmA && t.run_id_b === dmB) || (t.run_id_a === dmB && t.run_id_b === dmA),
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
              <InfoPopover entry={forecastInfo.metrics} label="À propos des métriques" />
              <InfoPopover entry={forecastInfo.theil_u} label="À propos du U de Theil" />
            </span>
          }
        >
          <span className="flex items-center gap-1.5"><Trophy size={13} strokeWidth={1.8} /> Classement sur le jeu de test</span>
        </CardHeader>
        <CardBody className="space-y-4">
          {seriesKeys.length > 1 && (
            <label className="flex items-center gap-2 text-[12.5px] text-muted">
              Série
              <Select value={activeSeries} onChange={(e) => setActiveSeries(e.target.value)} className="w-56">
                {seriesKeys.map((k) => (
                  <option key={k} value={k}>{result.by_series[k]?.label || k}</option>
                ))}
              </Select>
            </label>
          )}

          {best && (
            <div className="flex flex-wrap items-center gap-2 text-[13px]">
              <span className="text-muted">Meilleur modèle :</span>
              <strong className="text-fg">{best.label_fr}</strong>
              <Badge tone="accent">{metric.toUpperCase()} = {fmtNum(best.metrics?.[metric], 4)}</Badge>
              {bestBeatsNaive === true && <Badge tone="success">bat les références naïves</Badge>}
              {bestBeatsNaive === false && <Badge tone="warning">ne bat aucune référence naïve</Badge>}
            </div>
          )}

          <DataGrid columns={COLUMNS} rows={rows} maxHeight={320} />
          <p className="text-[11.5px] text-subtle leading-relaxed">
            Les références naïves apparaissent dans le classement comme lignes de comparaison : un modèle qui ne
            les bat pas n'apporte rien. Les AIC/BIC sont rappelés pour mémoire : ils sont calculés sur le TRAIN et
            ne sont comparables qu'entre modèles économétriques de même échelle, jamais avec le Machine Learning.
          </p>
        </CardBody>
      </Card>

      <Card>
        <CardHeader aside={`Zone de test · ${result.test_h} observation${result.test_h > 1 ? 's' : ''}`}>
          Observé vs prévisions des modèles
        </CardHeader>
        <CardBody className="space-y-3.5">
          {/* Superposer huit prévisions ne compare rien : on choisit ce qu'on
              regarde. Le filtre ne touche QUE le dessin — le classement et le
              Diebold-Mariano ci-dessus restent calculés sur tous les modèles. */}
          <div className="flex flex-wrap items-center gap-x-4 gap-y-2.5">
            <div className="flex flex-wrap items-center gap-1.5">
              <span className="text-[12px] text-muted mr-0.5">Afficher</span>
              <FilterChip
                active={showRuns.length === 0}
                onClick={() => onShowRunsChange?.([])}
              >
                Tous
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
              Historique complet
            </label>
          </div>

          <SvgFrame
            svg={bs.chart_svg}
            height={340}
            message="Le graphique de comparaison n'a pas pu être produit."
          />
          <p className="text-[11.5px] text-subtle leading-relaxed">
            En rouge, la vérité observée sur le test : c'est à elle que tout se compare. Une couleur par modèle,
            en traits fins. Le ruban indique l'intervalle à 95 % : celui du meilleur modèle quand ils sont
            plusieurs, celui du modèle retenu quand vous n'en affichez qu'un. La ligne pointillée marque le début
            du jeu de test.
          </p>
        </CardBody>
      </Card>

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-5 items-start">
        <Card>
          <CardHeader aside={<InfoPopover entry={forecastInfo.diebold_mariano} />}>
            Diebold-Mariano : l'écart est-il significatif ?
          </CardHeader>
          <CardBody className="space-y-3">
            {nonBaseline.length < 2 ? (
              <Alert tone="info" title="Deux modèles nécessaires">
                Évaluez au moins deux modèles pour comparer leurs précisions de prévision.
              </Alert>
            ) : (
              <>
                <div className="grid grid-cols-2 gap-3">
                  <label className="text-[12px] text-muted">
                    Modèle A
                    <Select value={dmA} onChange={(e) => setDmA(e.target.value)} className="mt-1">
                      {nonBaseline.map((r) => <option key={r.run_id} value={r.run_id}>{r.label_fr}</option>)}
                    </Select>
                  </label>
                  <label className="text-[12px] text-muted">
                    Modèle B
                    <Select value={dmB} onChange={(e) => setDmB(e.target.value)} className="mt-1">
                      {nonBaseline.map((r) => <option key={r.run_id} value={r.run_id}>{r.label_fr}</option>)}
                    </Select>
                  </label>
                </div>
                {dmA === dmB ? (
                  <Alert tone="info" title="Choisissez deux modèles différents">
                    Comparer un modèle à lui-même n'a pas de sens.
                  </Alert>
                ) : dm ? (
                  <TestCard
                    name="Test de Diebold-Mariano"
                    h0={dm.h0_fr}
                    h1={dm.h1_fr}
                    stats={asArray(dm.stats)}
                    pValue={dm.p_value}
                    reject={dm.reject}
                    verdict={dm.message_fr}
                  />
                ) : (
                  <Alert tone="info" title="Test indisponible">
                    Le test n'a pas pu être calculé pour cette paire (jeu de test trop court ou erreurs dégénérées).
                  </Alert>
                )}
              </>
            )}
          </CardBody>
        </Card>

        <Card>
          <CardHeader aside={<InfoPopover entry={forecastInfo.improve_hints} />}>
            <span className="flex items-center gap-1.5"><Lightbulb size={13} strokeWidth={1.8} /> Recommandations</span>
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
