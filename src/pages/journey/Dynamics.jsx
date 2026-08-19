/* =============================================================================
   ISSEA Time Series Studio — Étape 8 : Analyse dynamique (P8 / TS-090)
   -----------------------------------------------------------------------------
   « Comment les variables interagissent-elles ? » — page à SOMMAIRE VERTICAL
   local : ① Réponses aux impulsions → ② Décomposition de la variance →
   ③ Causalité de Granger → ④ Scénarios & simulation → ⑤ Interprétation.
   L'ordre est pédagogique (flèches du sommaire), la navigation reste libre :
   aucun volet ne bloque les autres.

   Étape verrouillée tant qu'aucun VAR/VECM n'a été estimé (TS-002 §1) : un
   modèle univarié ne porte ni impulsion ni décomposition de variance, et un
   ARDL/ECM — pourtant multivarié — non plus.

   UNE SEULE hypothèse d'identification vaut pour toute la page : l'ordre de
   Cholesky, édité dans les options du volet ①, gouverne aussi ② et ④. Le changer
   ré-estime le modèle côté serveur ; les résultats déjà obtenus décrivant alors
   un autre système, ils sont EFFACÉS plutôt que laissés à l'écran (jamais de
   chiffre périmé sous un ordre qui n'est plus celui affiché).
   ========================================================================== */

import { useCallback, useEffect, useMemo, useRef, useState } from 'react'
import { ArrowRight } from 'lucide-react'
import PageShell from '../../components/shell/PageShell.jsx'
import ContextBanner from '../../components/shared/ContextBanner.jsx'
import { Alert, Skeleton, Button, ArrowLink, Select, Label, Badge, Card, CardBody } from '../../components/shared/ui.jsx'
import { useChartDims } from '../../components/shared/ChartFrame.jsx'
import { asText } from '../../lib/normalize.js'
import { useJourney } from '../../context/JourneyContext.jsx'
import { useTheme } from '../../context/ThemeContext.jsx'
import { findStepById } from '../../lib/journey.js'
import { api } from '../../lib/api.js'
import { asArray } from '../../components/econometrics/util.js'
import LocalToc from '../../components/dynamics/LocalToc.jsx'
import IrfSection from '../../components/dynamics/IrfSection.jsx'
import FevdSection from '../../components/dynamics/FevdSection.jsx'
import GrangerSection from '../../components/dynamics/GrangerSection.jsx'
import ScenarioSection from '../../components/dynamics/ScenarioSection.jsx'
import InterpretationSection from '../../components/dynamics/InterpretationSection.jsx'

/* Les trois graphiques de la page ont des proportions très différentes — une
   grille IRF réponse×impulsion est presque carrée, une aire de FEVD est plate,
   et la hauteur d'un scénario dépend du NOMBRE de variables, pas de la largeur.
   Une seule mesure de largeur les sert donc tous, chacun avec sa hauteur. */
const clampIn = (v, lo, hi) => Number(Math.min(hi, Math.max(lo, v)).toFixed(2))

const TOC = [
  { id: 'irf', mark: '①', label: 'Réponses aux impulsions', hint: 'Un choc sur X, que fait Y ?' },
  { id: 'fevd', mark: '②', label: 'Décomposition de la variance', hint: "D'où vient l'imprévisibilité ?" },
  { id: 'granger', mark: '③', label: 'Causalité de Granger', hint: 'Le passé de X prévoit-il Y ?' },
  { id: 'scenario', mark: '④', label: 'Scénarios & simulation', hint: 'Et si un choc survenait ?' },
  { id: 'interpretation', mark: '⑤', label: 'Interprétation', hint: 'Que faut-il en retenir ?' },
]

export default function Dynamics() {
  const { sid, requestGoTo } = useJourney()
  const { theme } = useTheme()
  const step = findStepById('dynamics')

  const [ctx, setCtx] = useState(null)
  const [status, setStatus] = useState(null)
  const [loadError, setLoadError] = useState(null)

  const [runId, setRunId] = useState(null)
  const [order, setOrder] = useState([])

  /* Sonde de largeur : les graphiques naissent d'une action et vivent dans une
     CardBody `p-5` de la colonne principale (la page a un sommaire de 260 px à
     gauche), d'où `insetPx` à 40. `measured` sert au volet ① seul, qui est le
     seul à partir TOUT SEUL au montage — voir plus bas. */
  const [probeRef, dims, measured] = useChartDims(0.42, { insetPx: 40 })

  const [irfOpts, setIrfOpts] = useState({
    impulse: 'all', response: 'all', n_ahead: 12, ortho: true, cumulative: false, runs: 100,
  })
  const [irf, setIrf] = useState(null)
  const [irfLoading, setIrfLoading] = useState(false)
  const [irfError, setIrfError] = useState(null)

  const [fevdH, setFevdH] = useState(12)
  const [fevd, setFevd] = useState(null)
  const [fevdLoading, setFevdLoading] = useState(false)
  const [fevdError, setFevdError] = useState(null)

  const [granger, setGranger] = useState(null)
  const [grangerLoading, setGrangerLoading] = useState(false)
  const [grangerError, setGrangerError] = useState(null)
  const [selectedPair, setSelectedPair] = useState(null)
  const [pairResult, setPairResult] = useState(null)
  const [pairLoading, setPairLoading] = useState(false)

  const [scenH, setScenH] = useState(12)
  const [shocks, setShocks] = useState([])
  const [scenario, setScenario] = useState(null)
  const [scenLoading, setScenLoading] = useState(false)
  const [scenError, setScenError] = useState(null)

  const [scaffold, setScaffold] = useState(null)
  const [scaffoldLoading, setScaffoldLoading] = useState(false)
  const [scaffoldError, setScaffoldError] = useState(null)

  /* ---- Chargement : contexte + runs éligibles ---- */
  useEffect(() => {
    let cancel = false
    if (!sid) { setLoadError('empty'); return }
    Promise.all([api.context.get(sid), api.dynamics.status(sid)])
      .then(([c, s]) => {
        if (cancel) return
        if (!c?.meta?.n_obs) { setLoadError('empty'); return }
        setCtx(c); setStatus(s)
        const rs = asArray(s.runs)
        if (rs.length > 0) setRunId(rs[0].run_id)
      })
      .catch((e) => { if (!cancel) setLoadError(e?.message || 'Chargement impossible.') })
    return () => { cancel = true }
  }, [sid])

  const runs = useMemo(() => asArray(status?.runs), [status])
  const run = useMemo(() => runs.find((r) => r.run_id === runId) || null, [runs, runId])
  const series = useMemo(() => asArray(run?.series), [run])
  const labels = useMemo(() => {
    const ls = asArray(run?.series_labels)
    return Object.fromEntries(series.map((s, i) => [s, ls[i] || s]))
  }, [series, run])
  const futureDates = useMemo(() => asArray(run?.future_dates).slice(0, scenH), [run, scenH])

  const dimsIrf = useMemo(
    () => ({ width_in: dims.width_in, height_in: clampIn(dims.width_in * 0.667, 3.5, 9) }),
    [dims.width_in])
  const dimsFevd = useMemo(
    () => ({ width_in: dims.width_in, height_in: clampIn(dims.width_in * 0.467, 2.4, 6) }),
    [dims.width_in])
  const dimsScen = useMemo(
    () => ({ width_in: dims.width_in, height_in: Math.max(4, 2.2 * series.length + 1) }),
    [dims.width_in, series.length])

  /* Le modèle sélectionné fixe l'ordre d'estimation, ordre de Cholesky par défaut. */
  useEffect(() => {
    if (series.length > 0) setOrder(series)
  }, [runId]) // eslint-disable-line react-hooks/exhaustive-deps

  const orderKey = order.join('|')

  const runIrf = useCallback(async (o = order, opts = irfOpts) => {
    if (!runId || o.length === 0) return
    setIrfLoading(true); setIrfError(null)
    try {
      const r = await api.dynamics.irf({
        sid, run_id: runId, order: o,
        impulse: opts.impulse === 'all' ? null : [opts.impulse],
        response: opts.response === 'all' ? null : [opts.response],
        n_ahead: opts.n_ahead, ortho: opts.ortho, cumulative: opts.cumulative, runs: opts.runs,
        theme, ...dimsIrf,
      })
      setIrf(r)
    } catch (e) {
      setIrfError(e?.message || 'Le calcul des réponses a échoué.'); setIrf(null)
    } finally { setIrfLoading(false) }
  }, [sid, runId, order, irfOpts, theme, dimsIrf])

  const runFevd = useCallback(async () => {
    if (!runId) return
    setFevdLoading(true); setFevdError(null)
    try {
      const r = await api.dynamics.fevd({
        sid, run_id: runId, order, n_ahead: fevdH, theme, ...dimsFevd,
      })
      setFevd(r)
    } catch (e) {
      setFevdError(e?.message || 'La décomposition a échoué.'); setFevd(null)
    } finally { setFevdLoading(false) }
  }, [sid, runId, order, fevdH, theme, dimsFevd])

  const runGranger = useCallback(async () => {
    if (!runId) return
    setGrangerLoading(true); setGrangerError(null)
    try {
      setGranger(await api.dynamics.grangerAll({ sid, run_id: runId, order }))
    } catch (e) {
      setGrangerError(e?.message || 'Le test a échoué.'); setGranger(null)
    } finally { setGrangerLoading(false) }
  }, [sid, runId, order])

  const runScenario = useCallback(async () => {
    if (!runId || shocks.length === 0) return
    setScenLoading(true); setScenError(null)
    try {
      const r = await api.dynamics.scenario({
        sid, run_id: runId, order, h: scenH,
        shocks: shocks.map((s) => ({ ...s, size: Number(s.size) })),
        theme, ...dimsScen,
      })
      setScenario(r)
      loadScaffold()
    } catch (e) {
      setScenError(e?.message || 'La simulation a échoué.'); setScenario(null)
    } finally { setScenLoading(false) }
  }, [sid, runId, order, scenH, shocks, theme, dimsScen]) // eslint-disable-line react-hooks/exhaustive-deps

  /* La synthèse est rechargée à chaque nouveau résultat : deux appels peuvent
     donc se chevaucher. Sans garde, c'est le PLUS LENT qui écrit en dernier —
     un échec périmé effacerait une synthèse à jour. Seul le dernier appel émis
     a le droit d'écrire. */
  const scaffoldSeq = useRef(0)
  const loadScaffold = useCallback(async () => {
    if (!sid) return
    const seq = ++scaffoldSeq.current
    setScaffoldLoading(true); setScaffoldError(null)
    try {
      const r = await api.dynamics.interpretationScaffold(sid)
      if (seq === scaffoldSeq.current) setScaffold(r)
    } catch (e) {
      if (seq === scaffoldSeq.current) setScaffoldError(e?.message || 'La synthèse a échoué.')
    } finally {
      if (seq === scaffoldSeq.current) setScaffoldLoading(false)
    }
  }, [sid])

  /* Modèle ou ordre d'identification changé : les résultats déjà affichés
     décrivent un autre système. On les efface, et on relance le seul volet ①
     (celui qui donne à voir l'effet du changement).

     Ce lancement est le SEUL de l'application à partir sans clic : il faut donc
     attendre `measured`. Sans cela l'IRF — le calcul le plus cher de la page —
     partirait à la largeur de repli, et le redessin ne pourrait rien rattraper :
     au moment où la mesure tombe, le calcul n'est pas encore en cache. */
  useEffect(() => {
    if (!runId || order.length === 0 || !measured) return
    setFevd(null); setGranger(null); setSelectedPair(null); setPairResult(null); setScenario(null)
    runIrf(order, irfOpts)
  }, [runId, orderKey, measured]) // eslint-disable-line react-hooks/exhaustive-deps

  /* Le thème est CUIT dans le SVG par le backend : au basculement clair/sombre,
     un graphique déjà obtenu garderait les couleurs de l'ancien thème. Il faut
     donc le REDESSINER — mais surtout pas le RECALCULER, ce que faisait cette
     page : relancer `runIrf/runFevd/runScenario` ré-estimait le VAR une centaine
     de fois pour le bootstrap, et `runScenario` AJOUTAIT un scénario de plus à
     `context.dynamics` — donc à la synthèse ⑤ et au rapport — à chaque coup
     d'interrupteur. Les portes `replot` du backend re-rendent les mêmes données,
     sans rien recalculer ni journaliser. Même effet pour un redimensionnement. */
  useEffect(() => {
    if (!runId) return
    let cancelled = false
    const merge = (setter) => (r) => {
      if (cancelled || r?.ok === false) return
      const svg = asText(r?.svg)
      if (svg) setter((prev) => (prev ? { ...prev, svg } : prev))
    }
    const base = { sid, run_id: runId, replot: true, theme }
    if (irf) api.dynamics.irf({ ...base, ...dimsIrf }).then(merge(setIrf)).catch(() => {})
    if (fevd) api.dynamics.fevd({ ...base, ...dimsFevd }).then(merge(setFevd)).catch(() => {})
    if (scenario) api.dynamics.scenario({ ...base, ...dimsScen }).then(merge(setScenario)).catch(() => {})
    return () => { cancelled = true }
  }, [theme, dims.width_in]) // eslint-disable-line react-hooks/exhaustive-deps

  /* Détail d'une paire de Granger au clic sur une cellule du tableau croisé. */
  useEffect(() => {
    let cancel = false
    if (!selectedPair || !runId) { setPairResult(null); return }
    setPairLoading(true)
    api.dynamics.granger({ sid, run_id: runId, order, cause: selectedPair.cause, effect: selectedPair.effect })
      .then((r) => { if (!cancel) setPairResult(r) })
      .catch(() => { if (!cancel) setPairResult(null) })
      .finally(() => { if (!cancel) setPairLoading(false) })
    return () => { cancel = true }
  }, [selectedPair, runId, orderKey]) // eslint-disable-line react-hooks/exhaustive-deps

  /* Premier choc pré-rempli dès que l'horizon est connu : un constructeur vide
     obligerait à deviner la forme attendue. */
  useEffect(() => {
    if (shocks.length === 0 && series.length > 0 && futureDates.length > 0) {
      setShocks([{
        variable: series[0],
        date_future: futureDates[Math.min(2, futureDates.length - 1)],
        size: 1, unit: 'sd',
      }])
    }
  }, [series, futureDates]) // eslint-disable-line react-hooks/exhaustive-deps

  useEffect(() => { if (sid) loadScaffold() }, [sid, loadScaffold])

  const header = (children) => (
    <PageShell
      title={step.label}
      question={step.question}
      eyebrow={`Étape ${step.num} / 9`}
      description={
        ctx
          ? `${ctx.meta.dataset_name} · ${ctx.meta.n_series} série(s) · ${ctx.meta.frequency_fr || ctx.meta.frequency}. Les interactions se lisent sur un modèle de système (VAR ou VECM) estimé à l'étape 5.`
          : 'Comment les variables interagissent-elles ?'
      }
    >
      {children}
    </PageShell>
  )

  if (loadError === 'empty') {
    return header(
      <Alert tone="info" title="Rien à analyser pour l'instant">
        Importez d'abord un jeu de données pour démarrer le parcours.
      </Alert>,
    )
  }
  if (loadError) return header(<Alert tone="danger" title="Chargement impossible">{loadError}</Alert>)
  if (!ctx || !status) return header(<Skeleton className="w-full rounded-token-md" height={360} />)

  /* ---- Étape verrouillée : aucun VAR/VECM estimé ---- */
  if (runs.length === 0) {
    return header(
      <>
        <ContextBanner />
        <Alert tone="info" title="Cette étape attend un modèle multivarié">
          {status.locked_reason_fr}
          <div className="mt-3 flex flex-wrap gap-2">
            <Button icon={ArrowRight} iconRight variant="secondary" size="sm"
                    onClick={() => requestGoTo('econometrics')}>
              Aller au module Multivarié
            </Button>
          </div>
        </Alert>
        <Card className="mt-5">
          <CardBody>
            <h3 className="text-[14px] font-semibold text-fg mb-2">Ce que cette étape apportera</h3>
            <ul className="space-y-1.5">
              {TOC.map((t) => (
                <li key={t.id} className="flex items-start gap-2.5 text-[12.5px] text-muted leading-relaxed">
                  <span className="font-mono text-[11px] text-subtle mt-0.5">{t.mark}</span>
                  <span><span className="text-fg font-medium">{t.label}</span> : {t.hint}</span>
                </li>
              ))}
            </ul>
          </CardBody>
        </Card>
      </>,
    )
  }

  return header(
    <>
      <ContextBanner />

      <div className="grid grid-cols-1 lg:grid-cols-[260px_1fr] gap-6 items-start">
        <aside className="lg:sticky lg:top-4 space-y-4">
          <LocalToc
            items={TOC.map((t) => ({
              ...t,
              done: (t.id === 'irf' && !!irf) || (t.id === 'fevd' && !!fevd) ||
                    (t.id === 'granger' && !!granger) || (t.id === 'scenario' && !!scenario),
            }))}
          />

          <Card>
            <CardBody className="space-y-3">
              <div>
                <Label htmlFor="dyn-run" hint="Estimé à l’étape 5">Modèle analysé</Label>
                <Select id="dyn-run" value={runId || ''} onChange={(e) => setRunId(e.target.value)}>
                  {runs.map((r) => (
                    <option key={r.run_id} value={r.run_id}>{r.label_fr} : {r.spec_fr}</option>
                  ))}
                </Select>
              </div>
              {run && (
                <div className="space-y-1.5">
                  <div className="flex flex-wrap gap-1.5">
                    {series.map((s) => <Badge key={s} tone="neutral">{labels[s]}</Badge>)}
                  </div>
                  {irf?.representation_fr && (
                    <p className="text-[11.5px] text-subtle leading-snug">{irf.representation_fr}</p>
                  )}
                </div>
              )}
            </CardBody>
          </Card>
        </aside>

        <div className="min-w-0 space-y-8">
          {/* Sonde de mesure : toujours montée, de hauteur nulle. PREMIÈRE de la
              pile `space-y-8` à dessein — un enfant suivant recevrait la marge
              de l'espacement vertical et creuserait un vide de 32 px. */}
          <div ref={probeRef} className="h-0" aria-hidden="true" />

          <section id="irf" className="scroll-mt-20">
            <IrfSection
              series={series} labels={labels} order={order} defaultOrder={series}
              onOrderChange={setOrder}
              options={irfOpts} onOptionsChange={setIrfOpts}
              onRun={() => runIrf()} result={irf} loading={irfLoading} error={irfError}
            />
          </section>

          <section id="fevd" className="scroll-mt-20">
            <FevdSection
              nAhead={fevdH} onNAheadChange={setFevdH}
              onRun={runFevd} result={fevd} loading={fevdLoading} error={fevdError}
              orderFr={irf?.order_fr}
            />
          </section>

          <section id="granger" className="scroll-mt-20">
            <GrangerSection
              onRun={runGranger} result={granger} loading={grangerLoading} error={grangerError}
              selectedPair={selectedPair} onSelectPair={setSelectedPair}
              pairResult={pairResult} pairLoading={pairLoading}
            />
          </section>

          <section id="scenario" className="scroll-mt-20">
            <ScenarioSection
              series={series} labels={labels} futureDates={futureDates}
              h={scenH} onHChange={setScenH}
              shocks={shocks} onShocksChange={setShocks}
              onRun={runScenario} result={scenario} loading={scenLoading} error={scenError}
            />
          </section>

          <section id="interpretation" className="scroll-mt-20">
            <InterpretationSection
              scaffold={scaffold} loading={scaffoldLoading} error={scaffoldError}
              onRefresh={loadScaffold}
            />
          </section>
        </div>
      </div>

      <div className="mt-8 flex flex-wrap items-center justify-between gap-3 border-t border-border pt-5">
        <ArrowLink onClick={() => requestGoTo('forecast')}>Revenir à la prévision</ArrowLink>
        <Button icon={ArrowRight} iconRight onClick={() => requestGoTo('report')}>
          Générer le rapport
        </Button>
      </div>
    </>,
  )
}
