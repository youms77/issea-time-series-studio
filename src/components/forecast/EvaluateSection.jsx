/* =============================================================================
   ISSEA Time Series Studio — Évaluation sur le jeu de test (P7 / TS-080)
   -----------------------------------------------------------------------------
   Section 1 de la page Prévision : liste des runs (économétriques ET ML mêlés,
   badge de famille + badge d'hypothèses), carte d'avertissement solennelle, et
   bouton « Évaluer sur le jeu de test » avec modale de confirmation —
   l'évaluation est IRRÉVERSIBLE (elle fige les modèles).
   ========================================================================== */

import { useState } from 'react'
import { AlertTriangle, ShieldCheck, Lock } from 'lucide-react'
import { Card, CardBody, CardHeader, Button, Badge, Alert, Modal, Select } from '../shared/ui.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import { asArray, statusTone } from '../econometrics/util.js'
import forecastInfo from '../../content/forecastInfo.js'

const METRICS = [
  { value: 'rmse', label: 'RMSE' },
  { value: 'mae', label: 'MAE' },
  { value: 'mape', label: 'MAPE' },
  { value: 'smape', label: 'SMAPE' },
]

function familyBadge(m) {
  if (m.module === 'ml') return <Badge tone="info">ML</Badge>
  return <Badge tone="accent">économétrie</Badge>
}

export default function EvaluateSection({
  models, hasTest, testH, evaluated, selected, onToggle, metric, onMetricChange,
  onEvaluate, evaluating, error,
}) {
  const [confirmOpen, setConfirmOpen] = useState(false)
  const runs = asArray(models)
  const selectableCount = selected.length

  if (!hasTest) {
    return (
      <Card className="mb-6">
        <CardHeader aside={<InfoPopover entry={forecastInfo.test_evaluation} />}>
          Évaluation sur le jeu de test
        </CardHeader>
        <CardBody>
          <Alert tone="warning" title="Aucun jeu de test n'a été réservé à l'importation">
            La comparaison honnête sur des données jamais vues est donc impossible. Repli honnête : comparez
            les modèles ML par leur validation glissante (étape 6) et les modèles économétriques par AIC/BIC
            (étape 5), mais ce ne sont pas des mesures comparables entre familles, à interpréter avec prudence.
            Vous pouvez tout de même projeter le futur d'un modèle ci-dessous (signalé comme non évalué).
          </Alert>
        </CardBody>
      </Card>
    )
  }

  return (
    <Card className="mb-6">
      <CardHeader aside={<InfoPopover entry={forecastInfo.test_evaluation} />}>
        Évaluation sur le jeu de test réservé ({testH} observation{testH > 1 ? 's' : ''})
      </CardHeader>
      <CardBody className="space-y-4">
        <div
          className="flex items-start gap-3 rounded-token-md border border-border bg-surface-2 px-4 py-3"
          style={{ borderLeft: '3px solid var(--danger)' }}
        >
          <AlertTriangle size={18} strokeWidth={1.9} style={{ color: 'var(--danger)', marginTop: 1, flexShrink: 0 }} />
          <div className="text-[13px] leading-relaxed">
            <div className="font-semibold text-fg mb-0.5">Action irréversible</div>
            <p className="text-muted">
              Après l'évaluation, les modèles sélectionnés seront <strong>figés</strong> : ils ne pourront plus
              être réestimés (on ne règle jamais un modèle après avoir vu le test). Vous pourrez toujours créer
              de <em>nouveaux</em> modèles et les évaluer séparément.
            </p>
          </div>
        </div>

        {runs.length === 0 ? (
          <Alert tone="info" title="Aucun modèle à évaluer">
            Estimez au moins un modèle à l'étape 5 (Économétrie) ou 6 (Machine Learning) avant de comparer.
          </Alert>
        ) : (
          <>
            <ul className="space-y-2">
              {runs.map((m, i) => {
                const isFrozen = evaluated.includes(m.run_id)
                const checked = selected.includes(m.run_id)
                return (
                  <li
                    key={m.run_id || i}
                    className="flex items-center gap-3 rounded-token border border-border bg-surface px-3 py-2.5"
                  >
                    <input
                      type="checkbox"
                      className="w-4 h-4 accent-[var(--accent)] shrink-0"
                      checked={checked}
                      disabled={isFrozen}
                      onChange={() => onToggle(m.run_id)}
                      aria-label={`Sélectionner ${m.label_fr}`}
                    />
                    <div className="min-w-0 flex-1">
                      <div className="flex items-center gap-2 flex-wrap">
                        <span className="text-[13px] font-medium text-fg truncate">{m.label_fr || m.model_id}</span>
                        {familyBadge(m)}
                        {typeof m.hypotheses_status === 'string' && m.hypotheses_status !== 'NA' && (
                          <Badge tone={statusTone(m.hypotheses_status)}>{m.hypotheses_status}</Badge>
                        )}
                        {isFrozen && (
                          <Badge tone="neutral"><Lock size={10} strokeWidth={2} /> figé</Badge>
                        )}
                      </div>
                      <div className="text-[11.5px] text-subtle font-mono mt-0.5 truncate">
                        {m.spec_fr} · {asArray(m.series).join(', ')}
                      </div>
                    </div>
                  </li>
                )
              })}
            </ul>

            <div className="flex flex-wrap items-center justify-between gap-3 pt-1">
              <label className="flex items-center gap-2 text-[12.5px] text-muted">
                Classer par
                <Select value={metric} onChange={(e) => onMetricChange(e.target.value)} className="w-28">
                  {METRICS.map((m) => <option key={m.value} value={m.value}>{m.label}</option>)}
                </Select>
              </label>
              <Button
                variant="danger"
                icon={ShieldCheck}
                disabled={selectableCount === 0}
                onClick={() => setConfirmOpen(true)}
              >
                Évaluer sur le jeu de test{selectableCount > 0 ? ` (${selectableCount})` : ''}
              </Button>
            </div>

            {error && <Alert tone="danger" title="Évaluation impossible">{error}</Alert>}
          </>
        )}
      </CardBody>

      <Modal
        open={confirmOpen}
        onClose={() => setConfirmOpen(false)}
        title="Confirmer l'évaluation sur le test"
        footer={
          <>
            <Button variant="secondary" onClick={() => setConfirmOpen(false)}>Annuler</Button>
            <Button
              variant="danger"
              loading={evaluating}
              onClick={async () => { await onEvaluate(); setConfirmOpen(false) }}
            >
              Oui, évaluer et figer
            </Button>
          </>
        }
      >
        <p className="leading-relaxed">
          Vous vous apprêtez à évaluer <strong>{selectableCount}</strong> modèle{selectableCount > 1 ? 's' : ''} sur
          le jeu de test réservé. Cette action est <strong>irréversible</strong> : ces modèles seront figés et ne
          pourront plus être modifiés. Continuer ?
        </p>
      </Modal>
    </Card>
  )
}
