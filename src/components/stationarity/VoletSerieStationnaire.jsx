/* =============================================================================
   ISSEA Time Series Studio — Volet ⑥ Série stationnarisée (moments + identification)
   -----------------------------------------------------------------------------
   La série est enfin stationnaire : ses moments redeviennent interprétables
   (absents depuis l'Exploration par construction). L'ACF/PACF servent désormais
   à IDENTIFIER un modèle ARMA (Box-Jenkins) — les ordres (p, q) suggérés seront
   proposés par défaut à la Modélisation. Pied de page : résumé, IA, finalisation.
   ========================================================================== */

import { useCallback, useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { ScatterChart, Activity, ArrowRight, Lock } from 'lucide-react'
import { useTheme } from '../../context/ThemeContext.jsx'
import { Section, Card, Button, Alert, Badge } from '../shared/ui.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import StepSummary from '../shared/StepSummary.jsx'
import AiQuestionsCard from '../shared/AiQuestionsCard.jsx'
import SystemDecisionCard from '../shared/SystemDecisionCard.jsx'
import SvgFrame from '../explore/SvgFrame.jsx'
import PrepareSeriesChips from '../prepare/PrepareSeriesChips.jsx'
import { stationarityInfo } from '../../content/stationarityInfo.js'
import { asArray } from '../../lib/normalize.js'
import { verdictFr, isStationaryVerdict } from '../../lib/verdicts.js'
import { api } from '../../lib/api.js'

const fmt = (x, d = 4) => (x == null || !isFinite(x) ? '—' : Number(x).toFixed(d))

function Moment({ label, value, hint }) {
  return (
    <div className="rounded-token border border-border bg-surface px-3.5 py-2.5">
      <div className="text-[10.5px] uppercase tracking-wide text-subtle">{label}</div>
      <div className="font-mono tabular-nums text-[16px] text-fg mt-0.5">{value}</div>
      {hint && <div className="text-[10.5px] text-subtle mt-0.5 leading-tight">{hint}</div>}
    </div>
  )
}

// Valeurs d'ENUM de nature saisonnière : jamais traduites, seul le libellé
// affiché change (table partagée `seasonality.natures`).
const NATURES = ['déterministe', 'stochastique']

export default function VoletSerieStationnaire({
  sid, series, active, onActive, statusByName, summary, readyToFinish, onFinish, finishing, finishError,
}) {
  const { t } = useTranslation('stationarity')
  const { theme } = useTheme()
  const [row, setRow] = useState(null)
  const [moments, setMoments] = useState(null)
  const [momentsErr, setMomentsErr] = useState(null)
  const [ident, setIdent] = useState(null)
  const [loading, setLoading] = useState(true)
  // Dimensions mesurées du conteneur (remontées par SvgFrame) : le graphique
  // est redemandé à la bonne largeur quand la fenêtre change, au lieu de
  // rester figé à la taille en dur du premier appel.
  const [dims, setDims] = useState({ width_in: 5, height_in: 3.2 })

  const load = useCallback(async () => {
    setLoading(true); setMoments(null); setMomentsErr(null); setIdent(null)
    try {
      const c = await api.context.get(sid)
      setRow(c?.stationarity?.[active] || {})
    } catch { setRow({}) }
    // Moments (peuvent être refusés si la série n'est pas validée stationnaire).
    // Le refus porte sur la SÉRIE ACTIVE, jamais sur l'ensemble : le message doit
    // la nommer, sans quoi il se lit comme un constat global — c'est ce qui le
    // faisait contredire, en apparence, le tableau des ordres d'intégration
    // affiché juste en dessous, où toutes les séries ont bien un verdict.
    try {
      const m = await api.stationarity.revealMoments({ sid, series: active })
      setMoments(m.moments)
    } catch (e) { setMomentsErr(e?.message || t('final.momentsUnavailable')) }
    // Identification ARMA (nécessite la série stationnarisée).
    try {
      const idf = await api.stationarity.acfPacfIdentification({ sid, series: active, theme, ...dims })
      setIdent(idf)
    } catch { /* silencieux : affichage conditionnel */ }
    setLoading(false)
  }, [sid, active, theme, dims.width_in])

  useEffect(() => { load() }, [load])

  /* `detail.validation` est vrai des qu'un verdict EXISTE, meme « a_revoir ».
     `finish`, lui, exige « stationnaire » ou « assume ». S'aligner sur le plus
     laxiste laissait cliquer pour recevoir un 400, sans dire quoi faire. */
  const activeLabel = (series || []).find((x) => x.name === active)?.label || active
  const rows = summary || []
  const notReady = rows.filter((ps) => ps.ready_to_finish === false)
  const allValidated = readyToFinish ?? (rows.length > 0 && notReady.length === 0)

  // Constats du résumé (depuis le contexte de la série active).
  const natureLabel = (v) => (NATURES.includes(v) ? t(`seasonality.natures.${v}`) : v)
  const findings = []
  if (row?.verdict) {
    const vf = verdictFr(row.verdict, { assumed: row.assumed })
    findings.push({
      text: t('final.findingVerdict', {
        label: vf.label,
        concl: row.unitroot?.conclusion ? ` (${row.unitroot.conclusion})` : '',
      }),
      tone: isStationaryVerdict(row.verdict, row.assumed) ? 'neutral' : 'warning',
    })
  }
  if (row?.integration_order) findings.push({ text: t('final.findingIntegration', { d: row.integration_order.d ?? 0, D: row.integration_order.D ?? 0 }), tone: 'info' })
  if (row?.seasonality_nature_temporal?.value) findings.push({ text: t('final.findingSeasonality', { nature: natureLabel(row.seasonality_nature_temporal.value) }), tone: 'info' })
  if (ident) findings.push({ text: t('final.findingArma', { p: ident.p, q: ident.q }), tone: 'info' })

  return (
    <Section
      eyebrow={t('final.eyebrow')} title={t('final.title')}
      subtitle={t('final.subtitle')}
    >
      <PrepareSeriesChips series={series} active={active} onChange={onActive} statusByName={statusByName} />

      {loading ? (
        <div className="skeleton rounded-token-md h-48" />
      ) : (
        <>
          {/* Moments révélés */}
          <Card className="p-5">
            <div className="flex items-center gap-2 mb-3">
              <ScatterChart size={16} strokeWidth={2} className="text-accent" />
              <h3 className="text-[14px] font-semibold text-fg flex-1">{t('final.momentsTitle')}</h3>
              <InfoPopover entry={stationarityInfo.moments_revealed} />
            </div>
            {momentsErr ? (
              <Alert tone="warning" title={t('final.momentsErrTitle', { label: activeLabel })}>
                {momentsErr}
                <p className="mt-1 text-[12px]">
                  {t('final.momentsErrNote')}
                </p>
              </Alert>
            ) : moments ? (
              <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-5 gap-2.5">
                <Moment label={t('final.mean')} value={fmt(moments.mean)} />
                <Moment label={t('final.variance')} value={fmt(moments.variance)} />
                <Moment label={t('final.sd')} value={fmt(moments.sd)} />
                <Moment label={t('final.skewness')} value={fmt(moments.skewness, 3)} hint={t('final.skewnessHint')} />
                {/* moments::kurtosis renvoie l'aplatissement BRUT : une loi normale
                    y vaut 3, pas 0. Sans ce repère, « 3,01 » se lit comme une queue
                    très épaisse alors qu'il décrit une série parfaitement normale. */}
                <Moment label={t('final.kurtosis')} value={fmt(moments.kurtosis, 3)} hint={t('final.kurtosisHint')} />
              </div>
            ) : null}
          </Card>

          {/* Identification ARMA */}
          <Card className="p-5 mt-4">
            <div className="flex items-center gap-2 mb-3">
              <Activity size={16} strokeWidth={2} className="text-accent" />
              <h3 className="text-[14px] font-semibold text-fg flex-1">{t('final.identTitle')}</h3>
              <InfoPopover entry={stationarityInfo.acf_pacf_identification} />
            </div>
            {ident ? (
              <>
                <div className="flex flex-wrap items-center gap-2 mb-4">
                  <Badge tone="accent">{t('final.badgeAr', { p: ident.p })}</Badge>
                  <Badge tone="accent">{t('final.badgeMa', { q: ident.q })}</Badge>
                </div>

                {/* Les deux corrélogrammes côte à côte, séparés de leur
                    interprétation : mêler graphique et commentaire dans le même
                    bloc saturait la lecture. */}
                <div className="grid gap-4 lg:grid-cols-2">
                  <div>
                    <div className="text-[12px] font-medium text-muted mb-1.5">{t('final.acfCaption')}</div>
                    <SvgFrame svg={ident.svg_acf} height={210} name="acf_identification" onDims={setDims} aspect={0.62} />
                  </div>
                  <div>
                    <div className="text-[12px] font-medium text-muted mb-1.5">{t('final.pacfCaption')}</div>
                    <SvgFrame svg={ident.svg_pacf} height={210} name="pacf_identification" />
                  </div>
                </div>

                {asArray(ident.readings_fr).length > 0 && (
                  <div className="mt-4 pt-4 border-t border-border">
                    <span className="eyebrow">{t('final.readingsEyebrow')}</span>
                    <ul className="mt-2.5 space-y-2">
                      {asArray(ident.readings_fr).map((r, i) => (
                        <li key={i} className="flex items-start gap-2.5 text-[12.5px] leading-relaxed">
                          <span className="mt-1.5 w-1.5 h-1.5 rounded-full bg-accent shrink-0" />
                          <span className="text-muted">{r}</span>
                        </li>
                      ))}
                    </ul>
                  </div>
                )}

                <div className="mt-4 rounded-token bg-accent-weak px-3.5 py-2.5 text-[12.5px] text-fg">
                  {t('final.ordersNote', { p: ident.p, q: ident.q })}
                </div>
              </>
            ) : (
              <p className="text-[13px] text-muted">{t('final.identMissing')}</p>
            )}
          </Card>

          {/* Pied de page : système → résumé → IA → finalisation.
              EMPILEMENT, et non deux colonnes : les cartes n'ont pas la même
              hauteur (un tableau de k séries face à un résumé de trois lignes),
              et la grille creusait donc de larges vides à droite. Chacune prend
              maintenant toute la largeur, dans l'ordre de lecture : ce que les
              séries autorisent ensemble, puis ce que l'étape a établi, puis
              l'assistant. */}
          <div className="mt-10 pt-8 border-t border-border">
            <div className="space-y-6">
              {/* Ce que les k series autorisent ENSEMBLE : ordres d'intégration
                  puis liaisons entre séries stationnarisées. La carte se retire
                  d'elle-meme quand une seule serie est retenue. */}
              <SystemDecisionCard sid={sid} />
              <StepSummary
                findings={findings.length ? findings : [{ text: t('final.findingInProgress'), tone: 'neutral' }]}
                rationale={t('final.rationale')}
              />
              <AiQuestionsCard step="stationarity" />
            </div>

            {finishError && <div className="mt-6"><Alert tone="warning" title={t('final.incompleteTitle')}>{finishError}</Alert></div>}

            <div className="mt-8 flex items-center justify-end gap-3">
              {!allValidated && (
                <span className="inline-flex items-start gap-1.5 text-[12px] text-subtle text-right max-w-[min(100%,44rem)] leading-relaxed">
                  <Lock size={12} className="mt-0.5 shrink-0" />
                  <span>
                    {notReady.length > 0
                      ? `${t('final.remainingBefore')} · ${notReady.slice(0, 2).map((ps) => t('final.remainingItem', { label: ps.label, action: ps.finish_action_fr || t('final.defaultAction') })).join(' · ')}${notReady.length > 2 ? ` · ${t('final.remainingOtherSeries', { count: notReady.length - 2 })}` : ''}`
                      : t('final.eachSeriesVerdict')}
                  </span>
                </span>
              )}
              <Button icon={ArrowRight} iconRight loading={finishing} disabled={!allValidated} onClick={onFinish}>
                {t('final.finishButton')}
              </Button>
            </div>
          </div>
        </>
      )}
    </Section>
  )
}
