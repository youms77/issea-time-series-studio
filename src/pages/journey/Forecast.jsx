/* =============================================================================
   ISSEA Time Series Studio — Étape 7 : Prévision & Comparaison (P7 / TS-080)
   -----------------------------------------------------------------------------
   « Puis-je faire confiance à ces modèles, et que va-t-il probablement se
   passer ? » — page FUSIONNÉE (décision figée TS-002) à 3 sections linéaires :
   ① Évaluation sur le jeu de test réservé (action explicite et IRRÉVERSIBLE :
   elle fige les modèles évalués) → ② Comparaison (leaderboard, graphique de la
   zone de test, Diebold-Mariano, recommandations) → ③ Prévision du futur
   (éventail + table exportable, panneau volatilité si GARCH).

   La comparaison est honnête par construction : elle a lieu sur des données que
   AUCUN modèle n'a vues (test réservé dès l'import), à l'échelle D'ORIGINE
   (transformations inversées), avec les baselines naïves toujours visibles.
   ========================================================================== */

import { useCallback, useEffect, useMemo, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { ArrowRight } from 'lucide-react'
import PageShell from '../../components/shell/PageShell.jsx'
import ContextBanner from '../../components/shared/ContextBanner.jsx'
import AiQuestionsCard from '../../components/shared/AiQuestionsCard.jsx'
import { Alert, Skeleton, Button, ArrowLink } from '../../components/shared/ui.jsx'
import { useChartDims } from '../../components/shared/ChartFrame.jsx'
import { asText } from '../../lib/normalize.js'
import { useJourney } from '../../context/JourneyContext.jsx'
import { useTheme } from '../../context/ThemeContext.jsx'
import { findStepById } from '../../lib/journey.js'
import { api } from '../../lib/api.js'
import RunsPanel from '../../components/econometrics/RunsPanel.jsx'
import { asArray } from '../../components/econometrics/util.js'
import EvaluateSection from '../../components/forecast/EvaluateSection.jsx'
import LeaderboardSection from '../../components/forecast/LeaderboardSection.jsx'
import FutureSection from '../../components/forecast/FutureSection.jsx'

export default function Forecast() {
  const { sid, requestGoTo, refresh } = useJourney()
  const navigate = useNavigate()
  const { theme } = useTheme()
  const step = findStepById('forecast')

  const [ctx, setCtx] = useState(null)
  const [models, setModels] = useState([])
  const [loadError, setLoadError] = useState(null)

  const [selected, setSelected] = useState([])
  const [metric, setMetric] = useState('rmse')
  const [evaluation, setEvaluation] = useState(null)
  const [evaluating, setEvaluating] = useState(false)
  const [evalError, setEvalError] = useState(null)

  const [future, setFuture] = useState(null)
  const [futureLoading, setFutureLoading] = useState(false)
  const [futureError, setFutureError] = useState(null)

  /* Réglages d'AFFICHAGE du graphique de comparaison : quels modèles tracer,
     et sur quelle profondeur d'historique. Ils ne touchent que le dessin — la
     porte `replot` du backend re-rend les données mémorisées et ne ré-évalue
     rien. Les métriques et le classement restent ceux de l'évaluation. */
  const [showRuns, setShowRuns] = useState([])
  const [histFull, setHistFull] = useState(false)

  // Les deux graphiques de la page naissent d'une action (« Évaluer », «
  // Prévoir ») : leur largeur doit être connue AVANT l'appel. Une seule sonde
  // suffit — les deux vivent dans la colonne principale, chacun dans une
  // CardBody `p-5`, d'où `insetPx` à 40.
  const [probeRef, dims] = useChartDims(0.45, { insetPx: 40 })

  useEffect(() => {
    let cancel = false
    if (!sid) { setLoadError('empty'); return }
    api.context.get(sid)
      .then((c) => {
        if (cancel) return
        if (!c?.meta?.n_obs) { setLoadError('empty'); return }
        const m = asArray(c.models)
        if (m.length === 0) { setLoadError('nomodel'); return }
        setCtx(c)
        setModels(m)
        setSelected(m.map((x) => x.run_id))
      })
      .catch((e) => { if (!cancel) setLoadError(e?.message || 'Chargement impossible.') })
    return () => { cancel = true }
  }, [sid])

  const hasTest = (ctx?.meta?.test_h ?? 0) > 0

  const primaryRanking = useMemo(
    () => asArray(evaluation?.by_series?.[evaluation?.primary_series]?.ranking).filter((r) => !r.is_baseline),
    [evaluation],
  )
  const evaluatedIds = useMemo(() => primaryRanking.map((r) => r.run_id), [primaryRanking])

  const toggle = useCallback((runId) => {
    setSelected((s) => (s.includes(runId) ? s.filter((x) => x !== runId) : [...s, runId]))
  }, [])

  /* Redessin au redimensionnement / changement de thème. Les deux portes
     `replot` du backend re-rendent des données mémorisées : elles ne
     ré-évaluent PAS (l'évaluation fige les modèles et écrit une ligne
     d'historique en base) et ne re-prévoient PAS (la prévision remplace
     `context.forecast`). Pas d'`evaluation`/`future` en dépendance : un
     résultat frais est déjà dessiné à la bonne taille. */
  useEffect(() => {
    if (!evaluation) return
    let cancelled = false
    api.forecast.evaluateTest({
      sid, replot: true, theme, ...dims,
      show_runs: showRuns, hist_full: histFull,
    })
      .then((r) => {
        if (cancelled || r?.ok === false || !r?.charts) return
        setEvaluation((prev) => {
          if (!prev) return prev
          const by = { ...(prev.by_series || {}) }
          for (const [s, svg] of Object.entries(r.charts)) {
            const markup = asText(svg)
            if (markup && by[s]) by[s] = { ...by[s], chart_svg: markup }
          }
          return { ...prev, by_series: by }
        })
      })
      .catch(() => {})
    return () => { cancelled = true }
    // `showRuns`/`histFull` sont bien en dépendance : ce sont eux qui redessinent
    // à la demande. `evaluation` reste dehors — un résultat frais est déjà tracé.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [dims.width_in, theme, showRuns, histFull])

  useEffect(() => {
    if (!future?.run_id) return
    let cancelled = false
    api.forecast.future({ sid, run_id: future.run_id, replot: true, theme, ...dims })
      .then((r) => {
        if (cancelled || r?.ok === false || !r?.svgs) return
        setFuture((prev) => (prev && prev.run_id === r.run_id ? { ...prev, svgs: r.svgs } : prev))
      })
      .catch(() => {})
    return () => { cancelled = true }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [dims.width_in, theme])

  async function evaluate() {
    setEvaluating(true); setEvalError(null)
    try {
      const r = await api.forecast.evaluateTest({
        sid, run_ids: selected, metric, theme, ...dims,
      })
      setEvaluation(r)
      setFuture(null)
      // Une nouvelle évaluation change la liste des modèles : un filtre hérité
      // de la précédente désignerait des runs qui n'y figurent plus.
      setShowRuns([])
      const c = await api.context.get(sid).catch(() => null)
      if (c) { setCtx(c); setModels(asArray(c.models)) }
      refresh()
    } catch (e) {
      setEvalError(e?.message || "L'évaluation a échoué.")
    } finally {
      setEvaluating(false)
    }
  }

  async function forecastFuture(runId, h) {
    setFutureLoading(true); setFutureError(null)
    try {
      const r = await api.forecast.future({
        sid, run_id: runId, h, theme, ...dims,
      })
      setFuture(r)
    } catch (e) {
      setFutureError(e?.message || 'La prévision a échoué.')
    } finally {
      setFutureLoading(false)
    }
  }

  const header = (children) => (
    <PageShell
      title={step.label}
      question={step.question}
      eyebrow={`Étape ${step.num} / 9`}
      description={
        ctx
          ? `${ctx.meta.dataset_name} · ${ctx.meta.n_series} série(s) · ${ctx.meta.frequency_fr || ctx.meta.frequency}. La comparaison honnête se fait sur le jeu de test réservé à l'importation, à l'échelle d'origine.`
          : 'Puis-je faire confiance à ces modèles, et que va-t-il probablement se passer ?'
      }
    >
      {children}
    </PageShell>
  )

  if (loadError === 'empty') {
    return header(
      <Alert tone="info" title="Rien à prévoir pour l'instant">
        Importez d'abord un jeu de données pour démarrer le parcours.
      </Alert>,
    )
  }
  if (loadError === 'nomodel') {
    return header(
      <Alert tone="info" title="Estimez d'abord au moins un modèle">
        Cette étape compare des modèles déjà estimés : passez par la Modélisation économétrique (étape 5) et,
        si vous le souhaitez, par le Machine Learning (étape 6).
        <div className="mt-3 flex flex-wrap gap-2">
          <Button icon={ArrowRight} iconRight variant="secondary" size="sm" onClick={() => navigate('/econometrics')}>
            Aller à la modélisation économétrique
          </Button>
          <Button variant="ghost" size="sm" onClick={() => navigate('/ml')}>
            Aller au Machine Learning
          </Button>
        </div>
      </Alert>,
    )
  }
  if (loadError) return header(<Alert tone="danger" title="Chargement impossible">{loadError}</Alert>)
  if (!ctx) return header(<Skeleton className="w-full rounded-token-md" height={360} />)

  /* Candidats à la prévision du futur : les modèles évalués (figés) si une
     évaluation a eu lieu ; tous les modèles si aucun test n'a jamais existé
     (le backend l'autorise alors directement, en le signalant). */
  const futureCandidates = evaluation
    ? primaryRanking
    : (hasTest ? [] : models.map((m) => ({ run_id: m.run_id, label_fr: m.label_fr })))

  const best = primaryRanking[0]
  const hasMultivariate = models.some((m) => m.multivariate)

  return header(
    <>
      <ContextBanner />

      <div className="min-w-0">
        {/* Sonde de mesure : toujours montée, de hauteur nulle, dans le flux
            même où naîtront les deux graphiques. */}
        <div ref={probeRef} className="h-0" aria-hidden="true" />

        <EvaluateSection
          models={models}
          hasTest={hasTest}
          testH={ctx?.meta?.test_h ?? 0}
          evaluated={evaluatedIds}
          selected={selected}
          onToggle={toggle}
          metric={metric}
          onMetricChange={setMetric}
          onEvaluate={evaluate}
          evaluating={evaluating}
          error={evalError}
        />

        {evaluation && (
          <LeaderboardSection
            result={evaluation}
            metric={metric}
            showRuns={showRuns}
            onShowRunsChange={setShowRuns}
            histFull={histFull}
            onHistFullChange={setHistFull}
          />
        )}

        {(evaluation || !hasTest) && (
          <FutureSection
            candidates={futureCandidates}
            defaultRunId={best?.run_id}
            onForecast={forecastFuture}
            result={future}
            loading={futureLoading}
            error={futureError}
          />
        )}
      </div>

      <div className="mt-6 flex flex-wrap items-center justify-between gap-3 border-t border-border pt-5">
        <ArrowLink onClick={() => requestGoTo('ml')}>Revenir au Machine Learning</ArrowLink>
        <div className="flex flex-wrap gap-2">
          {hasMultivariate && (
            <Button variant="secondary" icon={ArrowRight} iconRight onClick={() => requestGoTo('dynamics')}>
              Analyse dynamique
            </Button>
          )}
          <Button icon={ArrowRight} iconRight onClick={() => requestGoTo('report')}>
            Générer le rapport
          </Button>
        </div>
      </div>

      {/* Note de pied surchargée : la note par défaut renvoie vers l'étape 7,
          or nous y sommes — c'est ici que la comparaison a lieu. */}
      <div className="mt-8">
        <RunsPanel
          models={models}
          layout="horizontal"
          footerNote={
            evaluation
              ? "Les modèles évalués sont figés. Vous pouvez estimer de NOUVEAUX modèles aux étapes 5 et 6 : ils devront être évalués séparément, et le rapport le tracera."
              : "Cochez ci-dessus les modèles à confronter au jeu de test réservé. L'évaluation est irréversible."
          }
        />
      </div>

      <div className="mt-6">
        <AiQuestionsCard step="forecast" />
      </div>
    </>,
  )
}
