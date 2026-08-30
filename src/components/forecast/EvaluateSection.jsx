/* =============================================================================
   ISSEA Time Series Studio — Évaluation sur le jeu de test (P7 / TS-080)
   -----------------------------------------------------------------------------
   Section 1 de la page Prévision : liste des runs (économétriques ET ML mêlés,
   badge de famille + badge d'hypothèses), carte d'avertissement solennelle, et
   bouton « Évaluer sur le jeu de test » avec modale de confirmation —
   l'évaluation est IRRÉVERSIBLE (elle fige les modèles).
   ========================================================================== */

import { useState } from 'react'
import { Trans, useTranslation } from 'react-i18next'
import { AlertTriangle, ShieldCheck, Lock } from 'lucide-react'
import { Card, CardBody, CardHeader, Button, Badge, Alert, Modal, Select } from '../shared/ui.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import { asArray, statusTone, hypothesisStatusLabel } from '../econometrics/util.js'
import forecastInfo from '../../content/forecastInfo.js'

/* Sigles identiques dans les deux langues : aucune clé de traduction. */
const METRIC_VALUES = ['rmse', 'mae', 'mape', 'smape']

function FamilyBadge({ m }) {
  const { t } = useTranslation('forecast')
  if (m.module === 'ml') return <Badge tone="info">{t('evaluate.familyMl')}</Badge>
  return <Badge tone="accent">{t('evaluate.familyEcon')}</Badge>
}

export default function EvaluateSection({
  models, hasTest, testH, evaluated, selected, onToggle, metric, onMetricChange,
  onEvaluate, evaluating, error,
}) {
  const { t } = useTranslation('forecast')
  const [confirmOpen, setConfirmOpen] = useState(false)
  const runs = asArray(models)
  const selectableCount = selected.length

  if (!hasTest) {
    return (
      <Card className="mb-6">
        <CardHeader aside={<InfoPopover entry={forecastInfo.test_evaluation} />}>
          {t('evaluate.titleNoTest')}
        </CardHeader>
        <CardBody>
          <Alert tone="warning" title={t('evaluate.noTestTitle')}>{t('evaluate.noTestBody')}</Alert>
        </CardBody>
      </Card>
    )
  }

  return (
    <Card className="mb-6">
      <CardHeader aside={<InfoPopover entry={forecastInfo.test_evaluation} />}>
        {t('evaluate.title', { count: testH })}
      </CardHeader>
      <CardBody className="space-y-4">
        <div
          className="flex items-start gap-3 rounded-token-md border border-border bg-surface-2 px-4 py-3"
          style={{ borderLeft: '3px solid var(--danger)' }}
        >
          <AlertTriangle size={18} strokeWidth={1.9} style={{ color: 'var(--danger)', marginTop: 1, flexShrink: 0 }} />
          <div className="text-[13px] leading-relaxed">
            <div className="font-semibold text-fg mb-0.5">{t('evaluate.irreversibleTitle')}</div>
            <p className="text-muted">
              <Trans
                t={t}
                i18nKey="evaluate.irreversibleBody"
                components={{ b: <strong />, i: <em /> }}
              />
            </p>
          </div>
        </div>

        {runs.length === 0 ? (
          <Alert tone="info" title={t('evaluate.noModelTitle')}>{t('evaluate.noModelBody')}</Alert>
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
                      aria-label={t('evaluate.selectAria', { model: m.label_fr })}
                    />
                    <div className="min-w-0 flex-1">
                      <div className="flex items-center gap-2 flex-wrap">
                        <span className="text-[13px] font-medium text-fg truncate">{m.label_fr || m.model_id}</span>
                        <FamilyBadge m={m} />
                        {typeof m.hypotheses_status === 'string' && m.hypotheses_status !== 'NA' && (
                          <Badge tone={statusTone(m.hypotheses_status)}>{hypothesisStatusLabel(m.hypotheses_status)}</Badge>
                        )}
                        {isFrozen && (
                          <Badge tone="neutral"><Lock size={10} strokeWidth={2} /> {t('evaluate.frozen')}</Badge>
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
                {t('evaluate.rankBy')}
                <Select value={metric} onChange={(e) => onMetricChange(e.target.value)} className="w-28">
                  {METRIC_VALUES.map((v) => <option key={v} value={v}>{v.toUpperCase()}</option>)}
                </Select>
              </label>
              <Button
                variant="danger"
                icon={ShieldCheck}
                disabled={selectableCount === 0}
                onClick={() => setConfirmOpen(true)}
              >
                {selectableCount > 0 ? t('evaluate.runCount', { count: selectableCount }) : t('evaluate.run')}
              </Button>
            </div>

            {error && <Alert tone="danger" title={t('evaluate.errorTitle')}>{error}</Alert>}
          </>
        )}
      </CardBody>

      <Modal
        open={confirmOpen}
        onClose={() => setConfirmOpen(false)}
        title={t('evaluate.confirmTitle')}
        footer={
          <>
            <Button variant="secondary" onClick={() => setConfirmOpen(false)}>{t('evaluate.cancel')}</Button>
            <Button
              variant="danger"
              loading={evaluating}
              onClick={async () => { await onEvaluate(); setConfirmOpen(false) }}
            >
              {t('evaluate.confirmYes')}
            </Button>
          </>
        }
      >
        <p className="leading-relaxed">
          <Trans
            t={t}
            i18nKey="evaluate.confirmBody"
            count={selectableCount}
            values={{ count: selectableCount }}
            components={{ b: <strong /> }}
          />
        </p>
      </Modal>
    </Card>
  )
}
