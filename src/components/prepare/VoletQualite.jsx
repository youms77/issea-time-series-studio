/* =============================================================================
   ISSEA Time Series Studio — Volet ① Qualité des données
   -----------------------------------------------------------------------------
   Fusion des anciens volets « Structure temporelle » et « Valeurs manquantes ».
   Ils traitent la même question — la série est-elle exploitable telle quelle ? —
   et s'enchaînent mécaniquement : combler un trou de calendrier CRÉE une valeur
   manquante, qu'il faut ensuite imputer. Les séparer obligeait l'utilisateur à
   faire l'aller-retour lui-même.

   Deux temps, dans l'ordre, sur la même page :
     A. le calendrier  (doublons, trous, dates hors grille) — action GLOBALE,
        elle porte sur la grille de dates commune à toutes les séries ;
     B. les valeurs manquantes (détection puis imputation) — action PAR SÉRIE.

   Le volet est résolu quand les deux le sont. Corriger, ou décider explicitement
   de ne rien faire : les deux résolvent.
   ========================================================================== */

import { useEffect, useState } from 'react'
import { CalendarClock, CircleSlash, Copy, Rows3, Check, Ban, Wand2 } from 'lucide-react'
import { useTheme } from '../../context/ThemeContext.jsx'
import { Section, Card, Button, Alert, Badge, Select, Label } from '../shared/ui.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import SvgFrame from '../explore/SvgFrame.jsx'
import useExplore from '../explore/useExplore.js'
import PrepareSeriesChips from './PrepareSeriesChips.jsx'
import { prepareInfo } from '../../content/prepareInfo.js'
import { api } from '../../lib/api.js'

const METHODS = [
  { value: 'linear', label: 'Interpolation linéaire (courtes plages)' },
  { value: 'spline', label: 'Interpolation spline (courbure douce)' },
  { value: 'stine', label: 'Interpolation de Stineman (préserve la forme)' },
  { value: 'kalman_struct', label: 'Kalman, modèle structurel (plages longues)' },
  { value: 'kalman_arima', label: 'Kalman, modèle ARIMA (plages longues)' },
  { value: 'locf', label: 'Report de la dernière valeur (LOCF)' },
  { value: 'nocb', label: 'Report de la valeur suivante (NOCB)' },
  { value: 'ma', label: 'Moyenne mobile (lissage local)' },
  { value: 'seadec', label: 'Désaisonnalisation (si saisonnalité forte)' },
]

export default function VoletQualite({ sid, series, active, onActive, statusByName, onChanged }) {
  const { theme } = useTheme()
  const [calKey, setCalKey] = useState(0)
  const [missKey, setMissKey] = useState(0)
  const [calDims, setCalDims] = useState({ width_in: 8, height_in: 2.4 })
  const [missDims, setMissDims] = useState({ width_in: 8, height_in: 3.4 })
  const [busyFix, setBusyFix] = useState(null)
  const [calError, setCalError] = useState(null)
  const [method, setMethod] = useState('linear')
  const [imputing, setImputing] = useState(false)
  const [result, setResult] = useState(null)
  const [missError, setMissError] = useState(null)

  // Le panneau « série complétée » appartient à la série courante : il doit
  // disparaître quand on change de série, jamais quand un graphique est redemandé
  // à une autre largeur.
  useEffect(() => { setResult(null); setMissError(null) }, [active])

  const cal = useExplore(
    (t) => api.prepare.calendarCheck({ sid, series: active, theme: t, ...calDims }),
    [sid, active, calKey, calDims.width_in]
  )
  const miss = useExplore(
    (t) => api.prepare.missingDetect({ sid, series: active, theme: t, ...missDims }),
    [sid, active, missKey, missDims.width_in]
  )

  // Les deux diagnostics résolvent le volet à eux seuls quand il n'y a rien à
  // corriger : on rafraîchit le statut global (pastilles + « Continuer »).
  useEffect(() => { if (cal.data) onChanged?.() }, [cal.data]) // eslint-disable-line react-hooks/exhaustive-deps
  useEffect(() => { if (miss.data) onChanged?.() }, [miss.data]) // eslint-disable-line react-hooks/exhaustive-deps

  async function applyFix(action, verb) {
    setBusyFix(verb); setCalError(null)
    try {
      await api.prepare.calendarFix({ sid, series: active, action, theme, ...calDims })
      setCalKey((k) => k + 1)
      // Combler les trous crée des manquants : le second diagnostic est périmé.
      setMissKey((k) => k + 1)
      setResult(null)
      onChanged?.()
    } catch (e) {
      setCalError(e?.message || "La correction n'a pas abouti.")
    } finally {
      setBusyFix(null)
    }
  }

  async function impute() {
    setImputing(true); setMissError(null)
    try {
      const r = await api.prepare.missingImpute({ sid, series: active, method, theme, ...missDims })
      if (r.available === false || r.ok === false) { setMissError(r.message_fr); return }
      setResult(r)
      setMissKey((k) => k + 1)
      onChanged?.()
    } catch (e) {
      setMissError(e?.message || "L'imputation n'a pas abouti.")
    } finally {
      setImputing(false)
    }
  }

  const dup = cal.data?.duplicates
  const gaps = cal.data?.gaps
  const irr = cal.data?.irregular
  const calClean = cal.data?.clean
  const missComplete = miss.data?.complete && !result

  return (
    <Section
      eyebrow="Volet" title="Qualité des données"
      subtitle="Avant toute analyse, la série doit tenir sur un calendrier propre et ne comporter aucun trou : ni date en double, ni période absente, ni valeur manquante. Les deux vont ensemble, car insérer une période absente crée une valeur à imputer."
    >
      <PrepareSeriesChips series={series} active={active} onChange={onActive} statusByName={statusByName} />

      {/* ---- A. Calendrier (action globale, toutes séries) -------------------- */}
      <div className="eyebrow mb-2">A · Calendrier</div>
      {cal.error && <Alert tone="danger" title="Diagnostic impossible">{cal.error}</Alert>}
      {calError && <div className="mb-4"><Alert tone="danger" title="Correction impossible">{calError}</Alert></div>}

      <Card className="p-4">
        <div className="flex items-center gap-2 mb-3">
          <h3 className="text-[14px] font-semibold text-fg flex-1">Frise du calendrier</h3>
          <InfoPopover entry={prepareInfo.calendar_hygiene} />
        </div>
        <SvgFrame svg={cal.data?.svg} loading={cal.loading} height={130} emptyIcon={CalendarClock}
                  name="frise_calendrier" onDims={setCalDims} aspect={0.3} minHeightIn={1.6} />
        {cal.data && (
          <p className="mt-3 text-[13px] leading-relaxed" style={{ color: calClean ? 'var(--success)' : 'var(--fg)' }}>
            {cal.data.verdict_fr}
          </p>
        )}
        {cal.data && (
          <p className="mt-1 text-[12px] text-subtle">
            {cal.data.freq_fr} · {cal.data.n} observation(s) · du {cal.data.start} au {cal.data.end}
          </p>
        )}
      </Card>

      {cal.data && !calClean && (
        <Card className="p-5 mt-4">
          <span className="eyebrow">Corriger le calendrier</span>
          <div className="mt-3 space-y-4">
            {dup?.n > 0 && (
              <div className="flex flex-wrap items-center gap-2">
                <Badge tone="danger"><Copy size={12} strokeWidth={2} /> {dup.n} date(s) en double</Badge>
                <span className="text-[12.5px] text-muted mr-1">→ conserver :</span>
                <Button size="sm" variant="secondary" loading={busyFix === 'first'} onClick={() => applyFix({ type: 'duplicates', keep: 'first' }, 'first')}>Première</Button>
                <Button size="sm" variant="secondary" loading={busyFix === 'last'} onClick={() => applyFix({ type: 'duplicates', keep: 'last' }, 'last')}>Dernière</Button>
                <Button size="sm" variant="secondary" loading={busyFix === 'mean'} onClick={() => applyFix({ type: 'duplicates', keep: 'mean' }, 'mean')}>Moyenne</Button>
              </div>
            )}
            {gaps?.n_dates > 0 && (
              <div className="flex flex-wrap items-center gap-2">
                <Badge tone="warning"><Rows3 size={12} strokeWidth={2} /> {gaps.n_dates} période(s) manquante(s), {gaps.n_ranges} plage(s)</Badge>
                <Button size="sm" variant="secondary" loading={busyFix === 'gaps'} onClick={() => applyFix({ type: 'gaps' }, 'gaps')}>
                  Insérer les dates manquantes (à imputer juste en dessous)
                </Button>
              </div>
            )}
            {irr?.is_irregular && (
              <Alert tone="warning" title="Dates hors du pas régulier">
                {irr.n} date(s) ne tombent pas sur le pas de fréquence attendu. Une agrégation de fréquence peut être nécessaire à l'importation.
              </Alert>
            )}
            <div className="pt-1 border-t border-border">
              <Button size="sm" variant="ghost" icon={Ban} loading={busyFix === 'none'} onClick={() => applyFix({ type: 'none' }, 'none')}>
                Ne rien corriger (décision explicite)
              </Button>
            </div>
          </div>
        </Card>
      )}

      {cal.data && calClean && (
        <div className="mt-4 flex items-center gap-2 text-[13px] text-[var(--success)]">
          <Check size={16} strokeWidth={2} /> Calendrier régulier.
        </div>
      )}

      {/* ---- B. Valeurs manquantes (action par série) ------------------------- */}
      <div className="eyebrow mt-8 mb-2">B · Valeurs manquantes</div>
      {miss.error && <Alert tone="danger" title="Diagnostic impossible">{miss.error}</Alert>}
      {missError && <div className="mb-4"><Alert tone="warning" title="Imputation">{missError}</Alert></div>}

      <Card className="p-4">
        <div className="flex items-center gap-2 mb-3">
          <h3 className="text-[14px] font-semibold text-fg flex-1">
            {result ? 'Série complétée' : 'Valeurs manquantes'}
          </h3>
          <InfoPopover entry={prepareInfo.missing_imputation} />
        </div>
        <SvgFrame svg={result?.svg || miss.data?.svg} loading={miss.loading && !result} height={240}
                  emptyIcon={CircleSlash} name="valeurs_manquantes" onDims={setMissDims} aspect={0.42} />
        {(result || miss.data) && (
          <p className="mt-3 text-[13px] leading-relaxed" style={{ color: (result?.complete || missComplete) ? 'var(--success)' : 'var(--fg)' }}>
            {result ? result.verdict_fr : miss.data.verdict_fr}
          </p>
        )}
        {!result && miss.data?.ranges?.length > 0 && (
          <div className="flex flex-wrap gap-1.5 mt-2">
            {miss.data.ranges.slice(0, 16).map((r, i) => (
              <span key={i} className="font-mono text-[10.5px] text-muted bg-surface-2 border border-border rounded px-1.5 py-0.5">
                {r.from === r.to ? r.from : `${r.from} → ${r.to}`}
              </span>
            ))}
          </div>
        )}
      </Card>

      {miss.data && !missComplete && (
        <Card className="p-5 mt-4">
          <span className="eyebrow">Imputer</span>
          <div className="mt-3 grid sm:grid-cols-[1fr_auto] gap-3 sm:items-end">
            <div>
              <Label htmlFor="impute-method">Méthode d'imputation</Label>
              <Select id="impute-method" value={method} onChange={(e) => setMethod(e.target.value)}>
                {METHODS.map((m) => <option key={m.value} value={m.value}>{m.label}</option>)}
              </Select>
            </div>
            <Button icon={Wand2} loading={imputing} onClick={impute}>Imputer les manquants</Button>
          </div>
          {result && result.n_remaining > 0 && (
            <p className="mt-3 text-[12.5px] text-[var(--warning)]">
              {result.n_remaining} valeur(s) restent manquantes : imputez-les (méthode différente) avant de poursuivre.
            </p>
          )}
        </Card>
      )}

      {missComplete && (
        <div className="mt-4 flex items-center gap-2 text-[13px] text-[var(--success)]">
          <Check size={16} strokeWidth={2} /> Série complète.
        </div>
      )}
      {result?.complete && (
        <div className="mt-4 flex items-center gap-2 text-[13px] text-[var(--success)]">
          <Check size={16} strokeWidth={2} /> {result.n_imputed} valeur(s) imputée(s) · série complète.
        </div>
      )}

      {cal.data && calClean && (result?.complete || missComplete) && (
        <div className="mt-6 flex items-center gap-2 text-[13px] text-[var(--success)]">
          <Check size={16} strokeWidth={2} /> Calendrier propre et série complète : ce volet est résolu.
        </div>
      )}
    </Section>
  )
}
