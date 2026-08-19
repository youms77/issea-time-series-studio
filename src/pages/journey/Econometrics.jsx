/* =============================================================================
   ISSEA Time Series Studio — Étape 5 : Modélisation économétrique (P5 / TS-060)
   -----------------------------------------------------------------------------
   « Quel modèle est le plus adapté ? » — UNE page, lue de haut en bas :
   recommandations → choix du modèle (dont les 5 types de modélisation) →
   pré-tests → configuration → estimation → diagnostics → navigation →
   modèles estimés → assistant.

   Le bandeau « Modèles recommandés » matérialise « l'analyse guide le modèle » :
   cliquer ouvre le bon type, modèle présélectionné et paramètres pré-remplis
   depuis la mémoire d'analyse. Tout est estimé SUR LE TRAIN ; aucune métrique de
   test ici (réservée à l'étape 7).

   La colonne latérale « Modèles estimés » et le résumé d'étape ont disparu : le
   récapitulatif des runs EST le résumé, et le mettre en bas sur toute la largeur
   le rend enfin lisible d'un coup d'œil au lieu de le comprimer à 300 px.
   ========================================================================== */

import { useCallback, useEffect, useMemo, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { ArrowRight, Waves, Sigma, Network, Activity, Boxes } from 'lucide-react'
import PageShell from '../../components/shell/PageShell.jsx'
import ContextBanner from '../../components/shared/ContextBanner.jsx'
import AiQuestionsCard from '../../components/shared/AiQuestionsCard.jsx'
import { Alert, Skeleton, Button, Tabs, ArrowLink } from '../../components/shared/ui.jsx'
import { useJourney } from '../../context/JourneyContext.jsx'
import { useTheme } from '../../context/ThemeContext.jsx'
import { findStepById } from '../../lib/journey.js'
import { api } from '../../lib/api.js'
import RecommendationBanner from '../../components/econometrics/RecommendationBanner.jsx'
import ModulePanel from '../../components/econometrics/ModulePanel.jsx'
import RunsPanel from '../../components/econometrics/RunsPanel.jsx'
import { asArray } from '../../components/econometrics/util.js'

const MODULE_ICON = { lissage: Waves, univarie: Sigma, multivarie: Network, volatilite: Activity, avance: Boxes }

export default function Econometrics() {
  const { sid, requestGoTo, refresh } = useJourney()
  const navigate = useNavigate()
  const { theme } = useTheme()
  const step = findStepById('econometrics')

  const [ctx, setCtx] = useState(null)
  const [registry, setRegistry] = useState(null)
  const [recos, setRecos] = useState(null)
  const [runs, setRuns] = useState([])
  const [loadError, setLoadError] = useState(null)
  const [active, setActive] = useState('univarie')
  const [selection, setSelection] = useState(null)
  const [pickNonce, setPickNonce] = useState(0)

  useEffect(() => {
    let cancel = false
    if (!sid) { setLoadError('empty'); return }
    Promise.all([api.context.get(sid), api.econometrics.registry()])
      .then(([c, reg]) => {
        if (cancel) return
        if (!c?.meta?.n_obs) { setLoadError('empty'); return }
        const stDone = c?.stationarity?.done === true || !!c?.stationarity?.verdict
        if (!stDone) { setLoadError('unstationarized'); return }
        setCtx(c); setRegistry(reg)
      })
      .catch((e) => { if (!cancel) setLoadError(e?.message || 'Chargement impossible.') })
    return () => { cancel = true }
  }, [sid])

  const loadRecos = useCallback(() => {
    if (!sid) return
    api.econometrics.recommendations(sid).then(setRecos).catch(() => setRecos(null))
  }, [sid])
  const loadRuns = useCallback(() => {
    if (!sid) return
    api.econometrics.runs(sid).then((r) => setRuns(asArray(r.models))).catch(() => {})
  }, [sid])

  useEffect(() => { if (ctx) { loadRecos(); loadRuns() } }, [ctx, loadRecos, loadRuns])

  const seriesList = useMemo(
    () => Object.entries(ctx?.series || {}).map(([name, info]) => ({ name, label: info?.label || name })),
    [ctx],
  )
  const modules = useMemo(() => asArray(registry?.modules), [registry])
  const activeModule = useMemo(() => modules.find((m) => m.id === active) || null, [modules, active])

  const onPick = useCallback((rec) => {
    setActive(rec.module)
    setSelection({ module: rec.module, model_id: rec.model_id, ...(rec.prefill || {}) })
    setPickNonce((n) => n + 1)
    // remonte en haut du choix du modèle
    requestAnimationFrame(() => document.getElementById('module-panel')?.scrollIntoView({ behavior: 'smooth', block: 'start' }))
  }, [])

  const onRunCreated = useCallback(() => { loadRuns(); refresh() }, [loadRuns, refresh])

  const header = (children) => (
    <PageShell
      title={step.label}
      question={step.question}
      eyebrow={`Étape ${step.num} / 9`}
      description={
        ctx
          ? `${ctx.meta.dataset_name} · ${ctx.meta.n_series} série(s) · ${ctx.meta.frequency_fr || ctx.meta.frequency}. L'analyse guide le modèle : les recommandations dérivent de la mémoire d'analyse, chaque hypothèse est vérifiée sur les résidus.`
          : 'Quel modèle est le plus adapté ?'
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
        La modélisation lit le verdict de stationnarité (nature de la série, ordres d/D, ruptures confirmées) pour recommander et pré-remplir les modèles.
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

  const tabItems = modules.map((m) => ({ value: m.id, label: m.label_fr, icon: MODULE_ICON[m.id] }))

  // Les types de modélisation sont rendus PAR le panneau, sous le titre « Choix du
  // modèle » : ils découpent ce choix, ils ne naviguent pas dans la page.
  const moduleTabs = (
    <div className="overflow-x-auto">
      <Tabs items={tabItems} value={active} onChange={(v) => { setActive(v); setSelection(null) }} />
    </div>
  )

  return header(
    <>
      <ContextBanner />
      <RecommendationBanner data={recos} onPick={onPick} />

      <div id="module-panel" className="min-w-0">
        {activeModule && (
          <ModulePanel
            key={`${active}-${pickNonce}`}
            sid={sid}
            module={activeModule}
            moduleTabs={moduleTabs}
            seriesList={seriesList}
            theme={theme}
            initialSelection={selection?.module === active ? selection : null}
            recommendations={asArray(recos?.recommendations)}
            onRunCreated={onRunCreated}
          />
        )}
      </div>

      <div className="mt-10 flex flex-wrap items-center justify-between gap-3 border-t border-border pt-5">
        <ArrowLink onClick={() => requestGoTo('forecast')}>Aller directement à la prévision</ArrowLink>
        <Button icon={ArrowRight} iconRight onClick={() => requestGoTo('ml')}>
          Passer au Machine Learning
        </Button>
      </div>

      {/* Le récapitulatif des runs tient lieu de résumé d'étape : sur toute la
          largeur, en rangée défilante, il se lit d'un coup d'œil. */}
      <div className="mt-8">
        <RunsPanel models={runs} layout="horizontal" />
      </div>

      <div className="mt-6">
        <AiQuestionsCard step="econometrics" />
      </div>
    </>,
  )
}
