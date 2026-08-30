/* =============================================================================
   ISSEA Time Series Studio — Import · Bloc 4 « Jeu de test »
   -----------------------------------------------------------------------------
   Carte pédagogique (pourquoi réserver des observations finales) + choix
   none / h observations / pourcentage + mini visualisation (zone réservée
   grisée et cadenassée) + confirmation avant verrouillage (action structurante
   pour la suite du parcours).
   ========================================================================== */

import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { Lock, ShieldCheck, PencilLine } from 'lucide-react'
import { api } from '../../lib/api.js'
import { Button, Select, Label, Input, Alert, Modal } from '../shared/ui.jsx'

export default function TestReserveCard({ sid, nObs, start, end, suggestedH, onReserved, reserveResult }) {
  const { t } = useTranslation('import')
  const [mode, setMode] = useState('h_obs')
  const [value, setValue] = useState(suggestedH || Math.round(nObs * 0.2))
  const [confirming, setConfirming] = useState(false)
  const [error, setError] = useState(null)
  const [modalOpen, setModalOpen] = useState(false)
  const [editing, setEditing] = useState(false)

  const h = mode === 'none' ? 0 : mode === 'h_obs' ? Number(value) || 0 : Math.round((nObs * (Number(value) || 0)) / 100)
  const trainN = Math.max(nObs - h, 0)

  async function confirmReserve() {
    setConfirming(true)
    setError(null)
    try {
      const res = await api.import.reserveTest(sid, mode, mode === 'none' ? undefined : Number(value))
      onReserved(res)
      setModalOpen(false)
      setEditing(false)
    } catch (e) {
      setError(e?.message || t('testReserve.reserveFailed'))
    } finally {
      setConfirming(false)
    }
  }

  if (reserveResult && !editing) {
    return (
      <div className="space-y-3">
        <Alert tone="success" title={t('testReserve.reservedTitle')}>
          {reserveResult.h > 0
            ? t('testReserve.reservedSummary', { h: reserveResult.h, start: reserveResult.test_start, train: reserveResult.n_train })
            : t('testReserve.reservedNone')}
        </Alert>
        <TimelineBar nObs={reserveResult.n_obs} h={reserveResult.h} />
        <div className="flex justify-end">
          <Button variant="ghost" size="sm" icon={PencilLine} onClick={() => setEditing(true)}>
            {t('testReserve.edit')}
          </Button>
        </div>
      </div>
    )
  }

  return (
    <div className="space-y-5">
      <div className="rounded-token-md border border-border bg-surface-2 p-4 flex items-start gap-2.5">
        <ShieldCheck size={16} strokeWidth={1.8} className="text-info mt-0.5 shrink-0" />
        <p className="text-[13px] text-fg leading-relaxed">
          {t('testReserve.explainerBefore')} <strong>{t('testReserve.explainerHighlight')}</strong> {t('testReserve.explainerAfter')}
        </p>
      </div>

      <div className="grid grid-cols-1 md:grid-cols-2 gap-4 items-end">
        <div>
          <Label>{t('testReserve.reservationLabel')}</Label>
          <Select value={mode} onChange={(e) => setMode(e.target.value)}>
            <option value="none">{t('testReserve.modeNone')}</option>
            <option value="h_obs">{t('testReserve.modeHObs')}</option>
            <option value="percent">{t('testReserve.modePercent')}</option>
          </Select>
        </div>
        {mode !== 'none' && (
          <div>
            <Label>{mode === 'h_obs' ? t('testReserve.modeHObs') : t('testReserve.percentLabel')}</Label>
            <Input
              type="number"
              min={1}
              max={mode === 'h_obs' ? nObs - 1 : 99}
              value={value}
              onChange={(e) => setValue(e.target.value)}
            />
          </div>
        )}
      </div>

      <TimelineBar nObs={nObs} h={h} />
      <p className="text-[12px] text-muted">
        {h > 0 ? t('testReserve.trainSummaryWithTest', { train: trainN, h }) : t('testReserve.trainSummary', { train: trainN })}
        {t('testReserve.trainSummaryPeriod', { start, end })}
      </p>

      {error && <Alert tone="danger">{error}</Alert>}

      <div className="flex justify-end gap-2">
        {editing && <Button variant="ghost" onClick={() => setEditing(false)}>{t('testReserve.cancel')}</Button>}
        <Button icon={Lock} onClick={() => setModalOpen(true)}>{t('testReserve.reserveAndLock')}</Button>
      </div>

      <Modal
        open={modalOpen}
        onClose={() => setModalOpen(false)}
        title={t('testReserve.confirmModalTitle')}
        footer={
          <>
            <Button variant="secondary" onClick={() => setModalOpen(false)}>{t('testReserve.cancel')}</Button>
            <Button loading={confirming} onClick={confirmReserve}>{t('testReserve.confirm')}</Button>
          </>
        }
      >
        <p className="leading-relaxed">
          {h > 0 ? (
            <>{t('testReserve.confirmBodyWithHBefore')} <strong>{h}</strong> {t('testReserve.confirmBodyWithHAfter')}</>
          ) : (
            t('testReserve.confirmBodyNone')
          )}
        </p>
        {reserveResult && (
          <p className="mt-3 text-[12.5px] text-muted">
            {t('testReserve.confirmBodyReplaces')}
          </p>
        )}
      </Modal>
    </div>
  )
}

function TimelineBar({ nObs, h }) {
  const { t } = useTranslation('import')
  if (!nObs) return null
  const testPct = nObs > 0 ? (h / nObs) * 100 : 0
  const trainPct = 100 - testPct
  return (
    <div className="h-9 w-full rounded-token overflow-hidden flex border border-border" role="img" aria-label={t('testReserve.timelineAriaLabel')}>
      <div
        style={{ width: `${trainPct}%` }}
        className="bg-accent-weak flex items-center justify-center text-[10.5px] text-accent font-mono tabular-nums truncate px-1"
      >
        {trainPct >= 15 && t('testReserve.obsShort', { count: nObs - h })}
      </div>
      {h > 0 && (
        <div
          style={{ width: `${testPct}%` }}
          className="bg-surface-2 flex items-center justify-center gap-1 text-[10.5px] text-subtle font-mono tabular-nums border-l-2 border-dashed border-border-strong truncate px-1"
        >
          <Lock size={10} strokeWidth={2} />
          {testPct >= 10 && h}
        </div>
      )}
    </div>
  )
}
