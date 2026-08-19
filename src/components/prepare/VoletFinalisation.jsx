/* =============================================================================
   ISSEA Time Series Studio — Volet ⑤ Effets de calendrier (optionnel) + finish
   -----------------------------------------------------------------------------
   Dernier volet du sous-parcours : effets de calendrier (jours ouvrables, année
   bissextile) pour les séries mensuelles/trimestrielles — sinon « non applicable ».
   Puis résumé d'étape, carte questions IA, et finalisation (fige la préparation,
   déverrouille la Stationnarisation).
   ========================================================================== */

import { useEffect, useState } from 'react'
import {
  CalendarDays, Check, CircleSlash, ArrowRight,
  CalendarClock, Sigma, AlertTriangle, Scissors, ClipboardList,
} from 'lucide-react'
import { useTheme } from '../../context/ThemeContext.jsx'
import { Section, Card, Button, Alert, Badge } from '../shared/ui.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import { useChartDims } from '../shared/ChartFrame.jsx'
import AiQuestionsCard from '../shared/AiQuestionsCard.jsx'
import HiddenVoletsNote from '../shared/HiddenVoletsNote.jsx'
import SvgFrame from '../explore/SvgFrame.jsx'
import PrepareSeriesChips from './PrepareSeriesChips.jsx'
import { prepareInfo } from '../../content/prepareInfo.js'
import { asArray, asText } from '../../lib/normalize.js'
import { api } from '../../lib/api.js'

function fmtP(p) {
  if (p == null || !isFinite(p)) return '—'
  return p < 0.001 ? Number(p).toExponential(2) : Number(p).toFixed(3)
}

/* Une ligne du récit d'étape. Même grammaire visuelle que le bloc « Ce que
   l'exploration a observé » : l'utilisateur retrouve un repère connu, la
   différence étant qu'ici ce sont des ACTIONS et non des observations. */
const VOLET_ICON = {
  'Structure temporelle': CalendarClock,
  'Structure et manquants': CalendarClock,
  'Valeurs manquantes': CircleSlash,
  'Transformation': Sigma,
  'Points atypiques': AlertTriangle,
  'Ruptures': Scissors,
  'Effets de calendrier': CalendarDays,
}

function ActionRow({ item }) {
  const Icon = VOLET_ICON[item.volet] || ClipboardList
  const color = item.tone === 'warning' ? 'var(--warning)'
    : item.tone === 'neutral' ? 'var(--fg-subtle)' : 'var(--success)'
  return (
    <li className="flex items-start gap-3 py-2.5">
      <span className="grid place-items-center w-7 h-7 rounded-token shrink-0 mt-0.5"
            style={{ backgroundColor: `color-mix(in srgb, ${color} 14%, transparent)`, color }}>
        <Icon size={14} strokeWidth={1.9} />
      </span>
      <div className="min-w-0 flex-1">
        <div className="text-[10.5px] uppercase tracking-wide text-subtle">{item.volet}</div>
        <p className="text-[13px] text-fg leading-relaxed">{item.text}</p>
      </div>
    </li>
  )
}

export default function VoletFinalisation({
  sid, series, active, onActive, statusByName, summary, allResolved, onFinish, finishing, finishError,
  // Motif, s'il y en a un, pour lequel les effets de calendrier sont sans objet
  // sur ce jeu (fréquence annuelle). Le volet ne peut pas être masqué : il porte
  // la finalisation de l'étape. On en retire donc SEULEMENT la section calendrier,
  // et l'intitulé du volet devient « Finalisation » (voir Prepare.jsx).
  calendarNaReason = null,
}) {
  const { theme } = useTheme()
  const [detect, setDetect] = useState(null)
  const [loading, setLoading] = useState(!calendarNaReason)
  const [applyResult, setApplyResult] = useState(null)
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState(null)
  // Le graphique avant/après naît de l'action « Retirer les effets » : la sonde
  // (toujours montée dans la Card, cf. rendu) donne sa largeur avant l'appel.
  // Elle est posée à l'intérieur même de la Card : aucun rembourrage à retirer.
  const [probeRef, dims] = useChartDims(0.55)

  useEffect(() => {
    // Section sans objet : on n'interroge même pas le backend. Il refuserait, et
    // ce refus n'a rien à apprendre à l'utilisateur ici.
    if (calendarNaReason) { setLoading(false); setDetect(null); return }
    let cancelled = false
    setLoading(true); setDetect(null); setApplyResult(null); setError(null)
    api.prepare.calendarEffectsDetect({ sid, series: active })
      .then((r) => { if (!cancelled) setDetect(r) })
      .catch((e) => { if (!cancelled) setError(e?.message) })
      .finally(() => { if (!cancelled) setLoading(false) })
    return () => { cancelled = true }
  }, [sid, active, calendarNaReason])

  // Redessin quand la fenêtre (ou le thème) change — `replot` relit l'état
  // stocké, il ne retire pas les effets une seconde fois.
  useEffect(() => {
    if (!applyResult) return
    let cancelled = false
    api.prepare.calendarEffectsApply({ sid, series: active, replot: true, theme, ...dims })
      .then((r) => {
        const svg = asText(r?.svg)
        if (!cancelled && svg) setApplyResult((prev) => (prev ? { ...prev, svg } : prev))
      })
      .catch(() => {})
    return () => { cancelled = true }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [dims.width_in, theme])

  async function applyEffects() {
    setBusy(true); setError(null)
    try {
      const r = await api.prepare.calendarEffectsApply({ sid, series: active, theme, ...dims })
      setApplyResult(r)
    } catch (e) {
      setError(e?.message || "Le retrait n'a pas abouti.")
    } finally {
      setBusy(false)
    }
  }

  const notApplicable = detect && detect.available === false
  const effects = detect?.effects || []

  const stepSummary = asArray(summary)

  const naMode = Boolean(calendarNaReason)

  return (
    <Section
      eyebrow="Volet"
      title={naMode ? 'Finalisation' : 'Effets de calendrier'}
      subtitle={naMode
        ? 'Récapitulatif de ce que la préparation a fait, puis figeage de la version préparée qui servira de base à la Stationnarisation.'
        : 'Une série mensuelle ou trimestrielle peut varier pour de simples raisons de calendrier (jours ouvrables, année bissextile). On les isole ici (étape optionnelle).'}
    >
      {!naMode && (
        <PrepareSeriesChips series={series} active={active} onChange={onActive} statusByName={statusByName} />
      )}

      {naMode && <HiddenVoletsNote hidden={[{
        id: 'calendrier', label: 'Effets de calendrier', reason_fr: calendarNaReason,
      }]} />}

      {error && <div className="mb-4"><Alert tone="danger" title="Effets de calendrier">{error}</Alert></div>}

      {naMode ? null : loading ? (
        <div className="skeleton rounded-token-md h-32" />
      ) : notApplicable ? (
        <Card className="p-5">
          <div className="flex items-start gap-3">
            <CircleSlash size={18} strokeWidth={1.8} className="text-subtle mt-0.5" />
            <div>
              <div className="text-[14px] font-medium text-fg">Non applicable pour cette fréquence</div>
              <p className="text-[13px] text-muted mt-1 leading-relaxed">{detect.message_fr}</p>
            </div>
          </div>
        </Card>
      ) : (
        <Card className="p-5">
          <div className="flex items-center gap-2 mb-3">
            <h3 className="text-[14px] font-semibold text-fg flex-1">Effets détectés</h3>
            <InfoPopover entry={prepareInfo.calendar_effects} />
          </div>
          <p className="text-[12px] text-subtle mb-3">Méthode : {detect?.method_fr}.</p>
          <ul className="divide-y divide-border">
            {effects.map((e) => (
              <li key={e.name} className="flex items-center gap-3 py-2 text-[13px]">
                <span className="text-fg flex-1 capitalize">{e.name_fr}</span>
                <span className="font-mono tabular-nums text-muted">coef {Number(e.coef).toPrecision(3)} · p {fmtP(e.p_value)}</span>
                {e.significant ? <Badge tone="warning">significatif</Badge> : <Badge tone="neutral">non significatif</Badge>}
              </li>
            ))}
          </ul>
          <div className="mt-4">
            <Button icon={CalendarDays} loading={busy} onClick={applyEffects} disabled={!detect?.any_significant}>
              Retirer les effets significatifs
            </Button>
            {!detect?.any_significant && <span className="ml-3 text-[12px] text-subtle">Aucun effet significatif à retirer.</span>}
          </div>
          {/* Sonde de largeur : mesure la place du futur graphique avant l'appel. */}
          <div ref={probeRef} aria-hidden className="h-0" />
          {applyResult && (
            <div className="mt-4">
              {applyResult.svg && (
                <SvgFrame svg={applyResult.svg} height={240} name="effets_calendrier" aspect={0.55} />
              )}
              <p className="mt-2 text-[13px] text-[var(--success)]">{applyResult.verdict_fr}</p>
            </div>
          )}
        </Card>
      )}

      {/* Pied de page : ce qui a été FAIT + IA + finalisation */}
      <div className={naMode ? '' : 'mt-10 pt-8 border-t border-border'}>
        <div className="space-y-4">
          {stepSummary.map((s) => {
            const items = asArray(s.items)
            return (
              <Card key={s.series} className="p-5">
                <div className="flex items-center gap-2 mb-1">
                  <span className="eyebrow">Ce que la préparation a fait</span>
                  {stepSummary.length > 1 && (
                    <span className="text-[12.5px] font-medium text-fg truncate">· {s.label}</span>
                  )}
                </div>
                {items.length === 0 ? (
                  <p className="mt-2 text-[13px] text-muted leading-relaxed">
                    Aucune action n'a encore été enregistrée sur cette série. Chaque volet inscrira
                    ici ce qu'il a effectivement modifié.
                  </p>
                ) : (
                  <ul className="mt-2 divide-y divide-border">
                    {items.map((it, i) => <ActionRow key={i} item={it} />)}
                  </ul>
                )}
                <p className="mt-3 pt-3 border-t border-border text-[12px] text-muted leading-relaxed">
                  {s.note_fr}
                </p>
              </Card>
            )
          })}
        </div>

        <div className="mt-6">
          <AiQuestionsCard step="prepare" />
        </div>

        {finishError && <div className="mt-6"><Alert tone="warning" title="Préparation incomplète">{finishError}</Alert></div>}

        <div className="mt-8 flex items-center justify-end gap-3">
          {!allResolved && (
            <span className="text-[12px] text-subtle">Résolvez chaque volet (①→⑤) pour toutes les séries avant de terminer.</span>
          )}
          <Button icon={ArrowRight} iconRight loading={finishing} disabled={!allResolved} onClick={onFinish}>
            Terminer la préparation
          </Button>
        </div>
      </div>
    </Section>
  )
}
