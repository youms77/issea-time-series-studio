/* =============================================================================
   ISSEA Time Series Studio — Volet ⑥ Synthèse & anomalies (candidats)
   -----------------------------------------------------------------------------
   Balayage LÉGER, aucun traitement : manquants, atypiques CANDIDATS (résidu de
   décomposition), ruptures CANDIDATES (supF), + reprise des verdicts ②→⑤. Puis
   carte de questions IA, résumé d'étape, et passage à la Préparation.
   ========================================================================== */

import { useEffect, useMemo, useState } from 'react'
import { useTranslation } from 'react-i18next'
import {
  ScanSearch, CircleSlash, AlertTriangle, Scissors, Waves, ArrowRightLeft,
  Waypoints, ShieldCheck, ArrowRight, Layers, Sigma, CalendarRange, TrendingUp,
} from 'lucide-react'
import { Section, Card, Button, Alert, Skeleton } from '../shared/ui.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import AiQuestionsCard from '../shared/AiQuestionsCard.jsx'
import { exploreInfo } from '../../content/exploreInfo.js'
import { asArray } from '../../lib/normalize.js'
import { api } from '../../lib/api.js'
import i18n from '../../i18n/index.js'

// I18N : icônes par type de constat (Finding) et par volet d'origine
// (SynthesisRow), résolues via des accesseurs — même patron que JOURNEY_STEPS
// (src/lib/journey.js) — pour rester correctes après une bascule de langue,
// alors que `label` n'est lu qu'au rendu (pas de useMemo qui figerait la valeur).
const TYPE_META = {
  missing: { Icon: CircleSlash, get label() { return i18n.t('explore:synthese.typeMissing') } },
  outlier: { Icon: AlertTriangle, get label() { return i18n.t('explore:synthese.typeOutlier') } },
  break: { Icon: Scissors, get label() { return i18n.t('explore:synthese.typeBreak') } },
  transform: { Icon: ArrowRightLeft, get label() { return i18n.t('explore:synthese.typeTransform') } },
  seasonality: { Icon: Waves, get label() { return i18n.t('explore:synthese.typeSeasonality') } },
  acf: { Icon: Waypoints, get label() { return i18n.t('explore:synthese.typeAcf') } },
}
const GRAVITE_COLOR = {
  high: 'var(--danger)', medium: 'var(--warning)', low: 'var(--info)', info: 'var(--fg-subtle)',
}
const TAG_INFO = { outlier_candidates: exploreInfo.outlier_candidates, break_candidates: exploreInfo.break_candidates }

function Finding({ f }) {
  const meta = TYPE_META[f.type] || { Icon: AlertTriangle, label: f.type }
  const color = GRAVITE_COLOR[f.gravite] || 'var(--fg-subtle)'
  const Icon = meta.Icon
  const info = f.tag && TAG_INFO[f.tag]
  return (
    <li className="flex items-start gap-3 py-2.5">
      <span className="grid place-items-center w-7 h-7 rounded-token shrink-0 mt-0.5"
            style={{ backgroundColor: `color-mix(in srgb, ${color} 14%, transparent)`, color }}>
        <Icon size={15} strokeWidth={1.9} />
      </span>
      <div className="min-w-0 flex-1">
        <div className="flex items-start gap-1.5">
          <div className="text-[13px] text-fg leading-snug flex-1">{f.message_fr}</div>
          {info && <InfoPopover entry={info} />}
        </div>
        {Array.isArray(f.dates) && f.dates.length > 0 && (
          <div className="flex flex-wrap gap-1.5 mt-1.5">
            {f.dates.slice(0, 12).map((d, i) => (
              <span key={i} className="font-mono text-[10.5px] text-muted bg-surface-2 border border-border rounded px-1.5 py-0.5">{d}</span>
            ))}
          </div>
        )}
      </div>
    </li>
  )
}

/* Icône par volet d'origine : le lecteur retrouve d'un coup d'œil d'où vient
   chaque phrase, sans avoir à la relire en entier. `item.volet` vient du
   backend et est rendu dans la langue de la requête (tr(), explore_helpers.R) :
   les deux jeux de clés (FR et EN) doivent donc rester ici, quelle que soit
   la langue active au moment de l'appel. */
const VOLET_ICON = {
  'Décomposition': Layers, 'Decomposition': Layers,
  'Variance': Sigma,
  'Saisonnalité': CalendarRange, 'Seasonality': CalendarRange,
  'Autocorrélations': Waypoints, 'Autocorrelations': Waypoints,
  'Tendance': TrendingUp, 'Trend': TrendingUp,
}

function SynthesisRow({ item }) {
  const Icon = VOLET_ICON[item.volet] || ScanSearch
  const color = item.tone === 'warning' ? 'var(--warning)' : 'var(--accent)'
  return (
    <li className="flex items-start gap-3 py-2.5">
      <span
        className="grid place-items-center w-7 h-7 rounded-token shrink-0 mt-0.5"
        style={{ backgroundColor: `color-mix(in srgb, ${color} 14%, transparent)`, color }}
      >
        <Icon size={14} strokeWidth={1.9} />
      </span>
      <div className="min-w-0 flex-1">
        <div className="text-[10.5px] uppercase tracking-wide text-subtle">{item.volet}</div>
        <p className="text-[13px] text-fg leading-relaxed">{item.text}</p>
      </div>
    </li>
  )
}

export default function VoletSynthese({ sid, allSeries, onGoPrepare }) {
  const { t } = useTranslation('explore')
  const [loading, setLoading] = useState(false)
  const [result, setResult] = useState(null)
  const [error, setError] = useState(null)
  const [finishing, setFinishing] = useState(false)
  const [synth, setSynth] = useState(null)
  const [synthLoading, setSynthLoading] = useState(true)

  // La synthèse s'affiche À L'ARRIVÉE sur le volet, sans attendre de clic : elle
  // ne fait que relire ce que les volets précédents ont déjà écrit, aucun calcul
  // lourd n'est engagé. Le balayage d'anomalies, lui, reste sur action.
  useEffect(() => {
    let cancelled = false
    setSynthLoading(true)
    api.explore.synthesis(sid, allSeries)
      .then((r) => { if (!cancelled) setSynth(r) })
      .catch(() => { if (!cancelled) setSynth(null) })
      .finally(() => { if (!cancelled) setSynthLoading(false) })
    return () => { cancelled = true }
  }, [sid, allSeries])

  async function runScan() {
    setLoading(true); setError(null)
    try {
      const res = await api.explore.scanAnomalies(sid, allSeries)
      setResult(res)
    } catch (e) {
      setError(e?.message || t('synthese.scanFailed'))
    } finally {
      setLoading(false)
    }
  }

  async function finish() {
    setFinishing(true)
    try { await onGoPrepare() } finally { setFinishing(false) }
  }

  const synthSeries = useMemo(() => asArray(synth?.series), [synth])


  return (
    <Section
      eyebrow={t('synthese.eyebrow')} title={t('synthese.title')}
      subtitle={t('synthese.subtitle')}
    >
      {/* ---- Ce que l'exploration a observé (reprise des volets ②→⑤) ---- */}
      {synthLoading ? (
        <Skeleton className="w-full rounded-token-md mb-6" height={220} />
      ) : (
        <div className="mb-6 space-y-4">
          {synthSeries.map((s) => {
            const items = asArray(s.items)
            const missing = asArray(s.missing_volets)
            return (
              <Card key={s.series} className="p-5">
                <div className="flex items-center gap-2 mb-1">
                  <span className="eyebrow">{t('synthese.observedLabel')}</span>
                  {synthSeries.length > 1 && (
                    <span className="text-[12.5px] font-medium text-fg truncate">· {s.label}</span>
                  )}
                </div>

                {items.length === 0 ? (
                  <p className="mt-2 text-[13px] text-muted leading-relaxed">
                    {t('synthese.noDiagnosticYet')}
                  </p>
                ) : (
                  <ul className="mt-2 divide-y divide-border">
                    {items.map((it, i) => <SynthesisRow key={i} item={it} />)}
                  </ul>
                )}

                {missing.length > 0 && (
                  <p className="mt-3 pt-3 border-t border-border text-[12px] text-subtle leading-relaxed">
                    {t('synthese.missingVoletsBefore')} <span className="text-muted">{missing.join(', ')}</span>.{' '}
                    {t('synthese.missingVoletsAfter')}
                  </p>
                )}

                <p className="mt-3 pt-3 border-t border-border text-[12px] text-muted leading-relaxed">
                  {s.caveat_fr}
                </p>
              </Card>
            )
          })}
        </div>
      )}

      {/* ---- Balayage d'anomalies (sur action : c'est un calcul) ---- */}
      <Button icon={ScanSearch} size="lg" loading={loading} onClick={runScan} className="w-full">
        {t('synthese.scanButton')}
      </Button>

      {error && <div className="mt-4"><Alert tone="danger" title={t('synthese.scanImpossible')}>{error}</Alert></div>}

      {result && (
        <div className="mt-4 rounded-token-md border border-border bg-surface shadow-token-sm">
          <div className="px-5 py-3.5 border-b border-border">
            <h3 className="text-[14px] font-semibold text-fg">{t('synthese.preliminaryFindingsTitle')}</h3>
            <p className="text-[12px] text-muted mt-0.5">
              {t('synthese.findingsSummary', { count: result.n_findings_total, series: result.n_series })}{' '}
              <span className="text-fg font-medium">{t('synthese.candidatesWord')}</span>.
            </p>
          </div>
          <div className="p-5 space-y-5">
            {result.results.map((r) => (
              <div key={r.series}>
                <div className="text-[13px] font-semibold text-fg mb-1 truncate">{r.label}</div>
                {r.n_findings === 0 ? (
                  <div className="flex items-center gap-2 text-[13px] text-[var(--success)] py-1.5">
                    <ShieldCheck size={15} strokeWidth={1.9} /> {t('synthese.noObviousFinding')}
                  </div>
                ) : (
                  <ul className="divide-y divide-border">
                    {r.findings.map((f, i) => <Finding key={i} f={f} />)}
                  </ul>
                )}
              </div>
            ))}
          </div>
        </div>
      )}

      {/* Pas de « Résumé de l'étape » ici : il répéterait mot pour mot la carte
          « Ce que l'exploration a observé » ci-dessus. Deux blocs identiques à
          quelques lignes d'intervalle diluent l'attention au lieu de la guider. */}
      <div className="mt-6">
        <AiQuestionsCard step="explore" />
      </div>

      <div className="mt-8 flex justify-end">
        <Button icon={ArrowRight} iconRight loading={finishing} onClick={finish}>
          {t('synthese.proceedToPrepare')}
        </Button>
      </div>
    </Section>
  )
}
