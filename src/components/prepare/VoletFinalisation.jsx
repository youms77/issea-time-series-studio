/* =============================================================================
   ISSEA Time Series Studio — Volet ⑤ Effets de calendrier (optionnel) + finish
   -----------------------------------------------------------------------------
   Dernier volet du sous-parcours : effets de calendrier (jours ouvrables, année
   bissextile) pour les séries mensuelles/trimestrielles — sinon « non applicable ».
   Puis résumé d'étape, carte questions IA, et finalisation (fige la préparation,
   déverrouille la Stationnarisation).
   ========================================================================== */

import { useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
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
   différence étant qu'ici ce sont des ACTIONS et non des observations.

   `item.volet` est un TEXTE venu du backend, déjà traduit selon la langue de la
   requête : la table porte donc les clés FR ET EN. C'est le seul endroit de ce
   volet où un texte serveur sert de clé de recherche côté client. */
const VOLET_ICON = {
  'Structure temporelle': CalendarClock, 'Time structure': CalendarClock,
  'Structure et manquants': CalendarClock, 'Structure and missing values': CalendarClock,
  'Valeurs manquantes': CircleSlash, 'Missing values': CircleSlash,
  'Transformation': Sigma,
  'Points atypiques': AlertTriangle, 'Outlier points': AlertTriangle,
  'Ruptures': Scissors, 'Breaks': Scissors,
  'Effets de calendrier': CalendarDays, 'Calendar effects': CalendarDays,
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
  const { t } = useTranslation('prepare')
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
      setError(e?.message || t('final.applyError'))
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
      eyebrow={t('final.eyebrow')}
      title={naMode ? t('final.titleNa') : t('final.titleCalendar')}
      subtitle={naMode ? t('final.subtitleNa') : t('final.subtitleCalendar')}
    >
      {!naMode && (
        <PrepareSeriesChips series={series} active={active} onChange={onActive} statusByName={statusByName} />
      )}

      {naMode && <HiddenVoletsNote hidden={[{
        id: 'calendrier', label: t('subSteps.calendrier'), reason_fr: calendarNaReason,
      }]} />}

      {error && <div className="mb-4"><Alert tone="danger" title={t('final.errorTitle')}>{error}</Alert></div>}

      {naMode ? null : loading ? (
        <div className="skeleton rounded-token-md h-32" />
      ) : notApplicable ? (
        <Card className="p-5">
          <div className="flex items-start gap-3">
            <CircleSlash size={18} strokeWidth={1.8} className="text-subtle mt-0.5" />
            <div>
              <div className="text-[14px] font-medium text-fg">{t('final.notApplicable')}</div>
              <p className="text-[13px] text-muted mt-1 leading-relaxed">{detect.message_fr}</p>
            </div>
          </div>
        </Card>
      ) : (
        <Card className="p-5">
          <div className="flex items-center gap-2 mb-3">
            <h3 className="text-[14px] font-semibold text-fg flex-1">{t('final.detectedEffects')}</h3>
            <InfoPopover entry={prepareInfo.calendar_effects} />
          </div>
          <p className="text-[12px] text-subtle mb-3">{t('final.method', { method: asText(detect?.method_fr) })}</p>
          <ul className="divide-y divide-border">
            {effects.map((e) => (
              <li key={e.name} className="flex items-center gap-3 py-2 text-[13px]">
                <span className="text-fg flex-1 capitalize">{e.name_fr}</span>
                <span className="font-mono tabular-nums text-muted">{t('final.coefP', { coef: Number(e.coef).toPrecision(3), p: fmtP(e.p_value) })}</span>
                {e.significant ? <Badge tone="warning">{t('final.significant')}</Badge> : <Badge tone="neutral">{t('final.notSignificant')}</Badge>}
              </li>
            ))}
          </ul>
          <div className="mt-4">
            <Button icon={CalendarDays} loading={busy} onClick={applyEffects} disabled={!detect?.any_significant}>
              {t('final.removeEffects')}
            </Button>
            {!detect?.any_significant && <span className="ml-3 text-[12px] text-subtle">{t('final.nothingToRemove')}</span>}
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
                  <span className="eyebrow">{t('final.whatPrepareDid')}</span>
                  {stepSummary.length > 1 && (
                    <span className="text-[12.5px] font-medium text-fg truncate">· {s.label}</span>
                  )}
                </div>
                {items.length === 0 ? (
                  <p className="mt-2 text-[13px] text-muted leading-relaxed">
                    {t('final.noActionYet')}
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

        {finishError && <div className="mt-6"><Alert tone="warning" title={t('final.incompleteTitle')}>{finishError}</Alert></div>}

        <div className="mt-8 flex items-center justify-end gap-3">
          {!allResolved && (
            <span className="text-[12px] text-subtle">{t('final.resolveAllFirst')}</span>
          )}
          <Button icon={ArrowRight} iconRight loading={finishing} disabled={!allResolved} onClick={onFinish}>
            {t('final.finishButton')}
          </Button>
        </div>
      </div>
    </Section>
  )
}
