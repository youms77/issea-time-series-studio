/* =============================================================================
   ISSEA Time Series Studio — Import · Bloc 4 « Jeu de test »
   -----------------------------------------------------------------------------
   Carte pédagogique (pourquoi réserver des observations finales) + choix
   none / h observations / pourcentage + mini visualisation (zone réservée
   grisée et cadenassée) + confirmation avant verrouillage (action structurante
   pour la suite du parcours).
   ========================================================================== */

import { useState } from 'react'
import { Lock, ShieldCheck, PencilLine } from 'lucide-react'
import { api } from '../../lib/api.js'
import { Button, Select, Label, Input, Alert, Modal } from '../shared/ui.jsx'

export default function TestReserveCard({ sid, nObs, start, end, suggestedH, onReserved, reserveResult }) {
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
      setError(e?.message || 'La réservation a échoué.')
    } finally {
      setConfirming(false)
    }
  }

  if (reserveResult && !editing) {
    return (
      <div className="space-y-3">
        <Alert tone="success" title="Jeu de test réservé">
          {reserveResult.h > 0
            ? `${reserveResult.h} observation(s) réservée(s) à partir du ${reserveResult.test_start} · ${reserveResult.n_train} en entraînement.`
            : "Aucune observation réservée (choix explicite) : le jeu complet sert à l'analyse."}
        </Alert>
        <TimelineBar nObs={reserveResult.n_obs} h={reserveResult.h} />
        <div className="flex justify-end">
          <Button variant="ghost" size="sm" icon={PencilLine} onClick={() => setEditing(true)}>
            Modifier la réservation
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
          Réserver les <strong>dernières observations</strong> comme jeu de test permet d'évaluer
          honnêtement un modèle : il sera jugé sur des données qu'il n'a jamais vues, comme une
          vraie prévision. Cette zone reste invisible (graphiques, statistiques, tests) jusqu'à
          l'étape Prévision & Comparaison.
        </p>
      </div>

      <div className="grid grid-cols-1 md:grid-cols-2 gap-4 items-end">
        <div>
          <Label>Réservation</Label>
          <Select value={mode} onChange={(e) => setMode(e.target.value)}>
            <option value="none">Aucune</option>
            <option value="h_obs">Nombre d'observations</option>
            <option value="percent">Pourcentage</option>
          </Select>
        </div>
        {mode !== 'none' && (
          <div>
            <Label>{mode === 'h_obs' ? "Nombre d'observations" : 'Pourcentage (%)'}</Label>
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
        {trainN} observation(s) pour l'analyse{h > 0 && `, ${h} réservée(s) en test`} · du {start} au {end}.
      </p>

      {error && <Alert tone="danger">{error}</Alert>}

      <div className="flex justify-end gap-2">
        {editing && <Button variant="ghost" onClick={() => setEditing(false)}>Annuler</Button>}
        <Button icon={Lock} onClick={() => setModalOpen(true)}>Réserver et verrouiller</Button>
      </div>

      <Modal
        open={modalOpen}
        onClose={() => setModalOpen(false)}
        title="Confirmer la réservation du jeu de test"
        footer={
          <>
            <Button variant="secondary" onClick={() => setModalOpen(false)}>Annuler</Button>
            <Button loading={confirming} onClick={confirmReserve}>Confirmer</Button>
          </>
        }
      >
        <p className="leading-relaxed">
          {h > 0 ? (
            <>Les <strong>{h}</strong> dernières observations seront réservées comme jeu de test et
            verrouillées : aucune statistique ni graphique des étapes suivantes ne les utilisera
            avant l'évaluation finale.</>
          ) : (
            <>Aucune observation ne sera réservée : toute la série servira à l'analyse. Vous pourrez
            revenir modifier ce choix depuis l'étape Importation.</>
          )}
        </p>
        {reserveResult && (
          <p className="mt-3 text-[12.5px] text-muted">
            Ce choix remplace la réservation précédente. Si des étapes suivantes avaient déjà des
            résultats, ils seront invalidés.
          </p>
        )}
      </Modal>
    </div>
  )
}

function TimelineBar({ nObs, h }) {
  if (!nObs) return null
  const testPct = nObs > 0 ? (h / nObs) * 100 : 0
  const trainPct = 100 - testPct
  return (
    <div className="h-9 w-full rounded-token overflow-hidden flex border border-border" role="img" aria-label="Répartition entraînement / test">
      <div
        style={{ width: `${trainPct}%` }}
        className="bg-accent-weak flex items-center justify-center text-[10.5px] text-accent font-mono tabular-nums truncate px-1"
      >
        {trainPct >= 15 && `${nObs - h} obs`}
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
