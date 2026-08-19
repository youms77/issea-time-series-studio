/* =============================================================================
   ISSEA Time Series Studio — Bloc 4 : Résultats (P6 / TS-070)
   -----------------------------------------------------------------------------
   Métriques (modèle vs baselines) en tableau, graphique des prévisions par
   origine, importance des variables avec le garde-fou visible en permanence
   (pas seulement en infobulle : « mesure l'utilité prédictive, pas le sens ni
   la force d'un effet »). Aucune métrique de TEST ici (réservée à l'étape 7).
   ========================================================================== */

import { Sigma } from 'lucide-react'
import { Card, CardHeader, CardBody, Badge } from '../shared/ui.jsx'
import DataGrid from '../shared/DataGrid.jsx'
import SvgFrame from '../explore/SvgFrame.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import { mlInfo } from '../../content/mlInfo.js'
import { asArray, fmtNum } from './util.js'

function metricsRows(metrics) {
  const labelOf = { model: 'Modèle', naive: 'Naïve', snaive: 'Naïve saisonnière' }
  return ['model', 'naive', 'snaive'].map((key) => {
    const m = metrics?.[key] || {}
    return {
      methode: labelOf[key],
      rmse: m.rmse?.mean, rmse_sd: m.rmse?.sd,
      mae: m.mae?.mean, mape: m.mape?.mean, smape: m.smape?.mean,
    }
  })
}

export default function ResultsSection({ run }) {
  if (!run) return null
  const svgs = run.svgs || {}
  const rows = metricsRows(run.metrics)

  return (
    <div className="space-y-5">
      <Card>
        <CardHeader aside={run.spec_fr}>Résultats de la validation glissante</CardHeader>
        <CardBody className="space-y-5">
          <div className="flex flex-wrap items-center gap-2.5">
            <Badge tone={run.beats_snaive ? 'success' : 'warning'}>
              {run.beats_snaive ? 'bat la naïve saisonnière' : 'ne bat pas la naïve saisonnière'}
            </Badge>
            <Badge tone={run.beats_naive ? 'success' : 'warning'}>
              {run.beats_naive ? 'bat la naïve' : 'ne bat pas la naïve'}
            </Badge>
            <span className="text-[12px] text-subtle">
              {run.cv_info?.n_origins} origine(s) · horizon {run.cv_info?.h} · pas {run.cv_info?.step}
            </span>
          </div>

          <div>
            <div className="eyebrow mb-1.5">Métriques (moyenne sur les origines) : modèle vs baselines</div>
            <DataGrid
              columns={[
                { key: 'methode', label: 'Méthode', type: 'text' },
                { key: 'rmse', label: 'RMSE', type: 'numeric' },
                { key: 'mae', label: 'MAE', type: 'numeric' },
                { key: 'mape', label: 'MAPE (%)', type: 'numeric' },
                { key: 'smape', label: 'SMAPE (%)', type: 'numeric' },
              ]}
              rows={rows.map((r) => ({ ...r, rmse: fmtNum(r.rmse, 3), mae: fmtNum(r.mae, 3), mape: fmtNum(r.mape, 2), smape: fmtNum(r.smape, 2) }))}
              dense maxHeight={200}
            />
          </div>

          {svgs.forecasts_by_origin && (
            <figure>
              <figcaption className="text-[12px] text-muted mb-1.5">Prévisions par origine superposées à l’observé</figcaption>
              <SvgFrame svg={svgs.forecasts_by_origin} height={260} />
            </figure>
          )}
        </CardBody>
      </Card>

      {svgs.importance && (
        <Card>
          <CardHeader aside={<InfoPopover entry={mlInfo.variable_importance} />}>
            <span className="inline-flex items-center gap-1.5"><Sigma size={14} strokeWidth={1.8} /> Importance des variables</span>
          </CardHeader>
          <CardBody className="space-y-3">
            <p className="text-[12.5px] text-muted leading-relaxed rounded-token bg-surface-2 px-3 py-2"
              style={{ borderLeft: '3px solid var(--info)' }}>
              L’importance mesure l’utilité prédictive, pas le sens ni la force d’un effet, à ne pas confondre avec un coefficient économétrique.
            </p>
            <SvgFrame svg={svgs.importance} height={280} />
          </CardBody>
        </Card>
      )}
    </div>
  )
}
