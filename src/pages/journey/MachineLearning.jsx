/* =============================================================================
   ISSEA Time Series Studio — Étape 6 : Machine Learning (P6 / TS-070)
   -----------------------------------------------------------------------------
   « Un modèle algorithmique fait-il mieux ? » — quatre sections EMPILÉES sur une
   seule page, comme à l'étape 5 :
     ① Features → ② Choisir le modèle → ③ Validation glissante
     → ④ Résultats & diagnostics
   Étape OPTIONNELLE du parcours (identique à P5 pour le déverrouillage : verdict
   de stationnarité posé ou assumé). L'état vit dans la page : les sections se
   suivent à l'écran mais décrivent UN seul entraînement.

   Comme à l'étape 5, la colonne latérale et le résumé d'étape ont disparu : le
   panneau « Modèles entraînés » passe en bas sur toute la largeur, l'assistant
   aussi, et la page se lit d'une traite.
   ========================================================================== */

import { useCallback, useEffect, useMemo, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { ArrowRight, Sparkles, ShieldAlert, Table2, Boxes, Repeat, BarChart3 } from 'lucide-react'
import PageShell from '../../components/shell/PageShell.jsx'
import ContextBanner from '../../components/shared/ContextBanner.jsx'
import AiQuestionsCard from '../../components/shared/AiQuestionsCard.jsx'
import { Alert, Skeleton, Button, Card, CardBody, ArrowLink, cn } from '../../components/shared/ui.jsx'
import { useChartDims } from '../../components/shared/ChartFrame.jsx'
import { useJourney } from '../../context/JourneyContext.jsx'
import { useTheme } from '../../context/ThemeContext.jsx'
import { findStepById } from '../../lib/journey.js'
import { api } from '../../lib/api.js'
import RunsPanel from '../../components/econometrics/RunsPanel.jsx'
import { asArray as asArrayEcon } from '../../components/econometrics/util.js'
import FeaturesPanel from '../../components/ml/FeaturesPanel.jsx'
import ModelPicker from '../../components/ml/ModelPicker.jsx'
import RollingOriginSchema from '../../components/ml/RollingOriginSchema.jsx'
import ResultsSection from '../../components/ml/ResultsSection.jsx'
import DiagnosticsSection from '../../components/ml/DiagnosticsSection.jsx'

/* Deux lignes, pas deux paragraphes : le détail est dans les ⓘ des volets. */
function OverviewCard() {
  return (
    <Card className="mb-6">
      <CardBody className="py-3 grid grid-cols-1 md:grid-cols-2 gap-x-6 gap-y-2">
        <p className="text-[12.5px] text-muted leading-relaxed flex items-start gap-2">
          <Sparkles size={13} strokeWidth={1.8} className="text-accent mt-0.5 shrink-0" />
          Capte des non-linéarités et des interactions sans qu'on ait à les écrire.
        </p>
        <p className="text-[12.5px] text-muted leading-relaxed flex items-start gap-2">
          <ShieldAlert size={13} strokeWidth={1.8} className="text-[var(--warning)] mt-0.5 shrink-0" />
          N'extrapole aucune tendance : un arbre plafonne, silencieusement.
        </p>
      </CardBody>
    </Card>
  )
}

/* En-tête de section : le numéro et le titre. Les sections se suivent à l'écran,
   ces repères disent où l'on en est sans exiger un stepper. */
function SectionHead({ n, title, icon: Icon, subtitle }) {
  return (
    <div className="mb-4">
      <span className="eyebrow">Section {n}</span>
      <h2 className="text-[17px] font-semibold text-fg leading-snug mt-0.5 flex items-center gap-2">
        {Icon && <Icon size={16} strokeWidth={1.9} className="text-accent shrink-0" />}
        {title}
      </h2>
      {subtitle && <p className="text-[13px] text-muted leading-relaxed mt-1.5 max-w-3xl">{subtitle}</p>}
    </div>
  )
}

export default function MachineLearning() {
  const { sid, requestGoTo, refresh } = useJourney()
  const navigate = useNavigate()
  const { theme } = useTheme()
  const step = findStepById('ml')

  const [ctx, setCtx] = useState(null)
  const [registry, setRegistry] = useState(null)
  const [runs, setRuns] = useState([])
  const [loadError, setLoadError] = useState(null)

  const [series, setSeries] = useState(null)
  const [config, setConfig] = useState(null)
  const [preview, setPreview] = useState(null)
  const [modelId, setModelId] = useState(null)
  const [params, setParams] = useState({})
  const [presetId, setPresetId] = useState('')
  const [cv, setCv] = useState({ horizon: 12 })

  const [run, setRun] = useState(null)
  const [training, setTraining] = useState(false)
  const [trainError, setTrainError] = useState(null)

  // Les graphiques naissent du bouton « Entraîner » : leur largeur doit être
  // connue AVANT l'appel. La sonde est posée dans la colonne principale (la page
  // a un panneau latéral de 300 px) ; `insetPx` retire le rembourrage de la
  // CardBody `p-5` qui accueillera les dessins.
  const [probeRef, dims] = useChartDims(0.45, { insetPx: 40 })

  useEffect(() => {
    let cancel = false
    if (!sid) { setLoadError('empty'); return }
    Promise.all([api.context.get(sid), api.ml.registry()])
      .then(([c, reg]) => {
        if (cancel) return
        if (!c?.meta?.n_obs) { setLoadError('empty'); return }
        const stDone = c?.stationarity?.done === true || !!c?.stationarity?.verdict
        if (!stDone) { setLoadError('unstationarized'); return }
        setCtx(c); setRegistry(reg)
        const firstSeries = Object.keys(c.series || {})[0] || null
        setSeries(firstSeries)
        setCv({ horizon: c?.meta?.test_h > 0 ? c.meta.test_h : 12 })
        const firstAvail = asArrayEcon(reg?.models).find((m) => m.available)
        setModelId((firstAvail || asArrayEcon(reg?.models)[0])?.id || null)
      })
      .catch((e) => { if (!cancel) setLoadError(e?.message || 'Chargement impossible.') })
    return () => { cancel = true }
  }, [sid])

  const loadRuns = useCallback(() => {
    if (!sid) return
    api.ml.runs(sid).then((r) => setRuns(asArrayEcon(r.models))).catch(() => {})
  }, [sid])
  useEffect(() => { if (ctx) loadRuns() }, [ctx, loadRuns])

  const seriesList = useMemo(
    () => Object.entries(ctx?.series || {}).map(([name, info]) => ({ name, label: info?.label || name })),
    [ctx],
  )

  const onSeriesChange = (name) => {
    setSeries(name); setConfig(null); setPreview(null); setRun(null); setTrainError(null)
  }

  // Redessin quand la fenêtre (ou le thème) change. `replot` reconstruit les
  // graphiques depuis le run stocké : il ne relance NI la validation à origine
  // glissante (un ajustement du modèle par origine) NI la journalisation, donc
  // aucun run fantôme dans le panneau partagé avec l'économétrie. Pas de `run`
  // en dépendance : un entraînement frais est déjà à la bonne taille.
  useEffect(() => {
    if (!run?.run_id) return
    let cancelled = false
    api.ml.train({ sid, run_id: run.run_id, series, replot: true, theme, ...dims })
      .then((r) => {
        if (cancelled || r?.ok === false || !r?.svgs) return
        setRun((prev) => (prev && prev.run_id === r.run_id ? { ...prev, svgs: r.svgs } : prev))
      })
      .catch(() => {})
    return () => { cancelled = true }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [dims.width_in, theme])

  async function train() {
    setTraining(true); setTrainError(null); setRun(null)
    try {
      const r = await api.ml.train({
        sid, model_id: modelId, series, config, preset: presetId || undefined, params, cv,
        theme, ...dims,
      })
      setRun(r)
      loadRuns(); refresh()
    } catch (e) { setTrainError(e?.message || "L'entraînement a échoué.") }
    finally { setTraining(false) }
  }

  const header = (children) => (
    <PageShell
      title={step.label}
      question={step.question}
      eyebrow={`Étape ${step.num} / 9`}
      description={
        ctx
          ? `${ctx.meta.dataset_name} · ${ctx.meta.n_series} série(s) · ${ctx.meta.frequency_fr || ctx.meta.frequency}. Étape optionnelle : compare, sur les mêmes bases, un modèle algorithmique aux modèles économétriques.`
          : 'Un modèle algorithmique fait-il mieux ?'
      }
    >
      {children}
    </PageShell>
  )

  if (loadError === 'empty') {
    return header(<Alert tone="info" title="Rien à modéliser pour l'instant">Importez d’abord un jeu de données pour démarrer le parcours.</Alert>)
  }
  if (loadError === 'unstationarized') {
    return header(
      <Alert tone="info" title="Posez d'abord un verdict de stationnarité">
        Le Machine Learning, comme la Modélisation économétrique, part de la mémoire d'analyse (série préparée, verdict de stationnarité).
        <div className="mt-3">
          <Button icon={ArrowRight} iconRight variant="secondary" size="sm" onClick={() => navigate('/stationarity')}>
            Aller à la stationnarisation
          </Button>
        </div>
      </Alert>,
    )
  }
  if (loadError) return header(<Alert tone="danger" title="Chargement impossible">{loadError}</Alert>)
  if (!ctx || !registry) return header(<Skeleton className="w-full rounded-token-md" height={360} />)

  return header(
    <>
      <ContextBanner />
      <OverviewCard />

      <div className="mb-5 flex flex-wrap gap-2">
        {seriesList.map((s) => (
          <button key={s.name} onClick={() => onSeriesChange(s.name)}
            className={cn('px-3 py-1.5 rounded-token text-[12.5px] border transition-colors duration-token',
              series === s.name ? 'border-[var(--accent)] bg-accent-weak text-accent' : 'border-border text-muted hover:border-border-strong')}>
            {s.label}
          </button>
        ))}
      </div>

      <div className="min-w-0 space-y-12">
        {/* Sonde de mesure : toujours montée, de hauteur nulle, dans le flux même
            où naîtront les graphiques. */}
        <div ref={probeRef} className="h-0" aria-hidden="true" />

        <section>
          <SectionHead n="①" title="Features" icon={Table2} />
          {series ? (
            <FeaturesPanel sid={sid} series={series} seriesList={seriesList}
              config={config} onConfigChange={setConfig} onPreview={setPreview} />
          ) : <Alert tone="info">Sélectionnez une série.</Alert>}
        </section>

        <section>
          <SectionHead n="②" title="Choisir le modèle" icon={Boxes} />
          <ModelPicker registry={registry} modelId={modelId} onModelChange={setModelId}
            params={params} onParamsChange={setParams} presetId={presetId} onPresetChange={setPresetId} />
        </section>

        <section>
          <SectionHead n="③" title="Validation glissante" icon={Repeat} />
          {config ? (
            <RollingOriginSchema cv={cv} onCvChange={setCv} nRows={preview?.n_rows}
              onTrain={train} training={training} error={trainError}
              beatsNaive={run?.beats_naive} beatsSnaive={run?.beats_snaive} trained={!!run} />
          ) : (
            <Alert tone="info">Construisez d'abord la matrice de features (section ①) : c'est elle que le modèle apprendra.</Alert>
          )}
        </section>

        <section>
          <SectionHead n="④" title="Résultats & diagnostics" icon={BarChart3} />
          {run ? (
            <div className="space-y-5">
              <ResultsSection run={run} />
              <DiagnosticsSection sid={sid} runId={run.run_id} theme={theme} />
            </div>
          ) : (
            <Alert tone="info">
              Lancez l'entraînement à la section ③ : les résultats et les diagnostics portent sur cette validation glissante.
            </Alert>
          )}
        </section>
      </div>

      <div className="mt-10 flex flex-wrap items-center justify-between gap-3 border-t border-border pt-5">
        <ArrowLink onClick={() => requestGoTo('econometrics')}>Revenir à la modélisation économétrique</ArrowLink>
        <Button icon={ArrowRight} iconRight onClick={() => requestGoTo('forecast')}>
          Passer à la prévision et à la comparaison
        </Button>
      </div>

      <div className="mt-8">
        <RunsPanel models={runs} layout="horizontal" />
      </div>

      <div className="mt-6">
        <AiQuestionsCard step="ml" />
      </div>
    </>,
  )
}
