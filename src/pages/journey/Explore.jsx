/* =============================================================================
   ISSEA Time Series Studio — Étape 2 : Exploration (P2 / TS-030 · VERSION 2)
   -----------------------------------------------------------------------------
   « Que raconte cette série ? » — tout porte sur le TRAIN uniquement.
   L'exploration OBSERVE et DIAGNOSTIQUE, elle ne modifie rien : elle produit des
   recommandations (transformation) et des CANDIDATS (atypiques, ruptures).
   Organisée en sous-parcours guidé de 6 volets (un seul à l'écran à la fois) :
     ① Lecture graphique → ② Décomposition → ③ Variance & transformation
     → ④ Saisonnalité → ⑤ Autocorrélations → ⑥ Synthèse & anomalies

   ORDRE : la décomposition passe AVANT le diagnostic de variance. On sépare
   d'abord la série en tendance / saison / résidu pour lire la nature du schéma
   (additif ou multiplicatif) ; cette lecture motive ensuite le choix de la
   transformation stabilisatrice et la valeur de λ. L'ordre inverse revenait à
   recommander une transformation avant d'avoir regardé ce qu'elle corrigeait.
   ========================================================================== */

import { useEffect, useMemo, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import {
  ArrowRight, LineChart, Sigma, Layers, CalendarRange, Waypoints, ScanSearch, Network,
} from 'lucide-react'
import PageShell from '../../components/shell/PageShell.jsx'
import { Alert, Skeleton, Button } from '../../components/shared/ui.jsx'
import SubJourney from '../../components/shared/SubJourney.jsx'
import HiddenVoletsNote from '../../components/shared/HiddenVoletsNote.jsx'
import { useJourney } from '../../context/JourneyContext.jsx'
import { findStepById, stepQuestion } from '../../lib/journey.js'
import { api } from '../../lib/api.js'
import { useVisibleSubSteps } from '../../lib/useApplicability.js'

import VoletLectureGraphique from '../../components/explore/VoletLectureGraphique.jsx'
import VoletVarianceTransform from '../../components/explore/VoletVarianceTransform.jsx'
import VoletDecomposition from '../../components/explore/VoletDecomposition.jsx'
import VoletSaisonnalite from '../../components/explore/VoletSaisonnalite.jsx'
import VoletAutocorrelations from '../../components/explore/VoletAutocorrelations.jsx'
import VoletSynthese from '../../components/explore/VoletSynthese.jsx'
import VoletRelations from '../../components/explore/VoletRelations.jsx'

// Les volets sans objet pour le jeu courant sont RETIRÉS de cette liste (voir
// `useVisibleSubSteps`) : en fréquence annuelle, la Saisonnalité disparaît, car
// il n'y a pas de cycle intra-annuel à observer. Le libellé du volet ② dépend
// aussi de la fréquence : sans saison à extraire, il décompose en tendance et
// cycle (filtre de Hodrick-Prescott) plutôt qu'en tendance, saison et résidu.
// Fabrique déclarée hors du composant : sa référence doit être stable, sinon le
// useMemo qui l'appelle se réévalue à chaque rendu.
const SUB_STEPS_FACTORY = (app) => {
  const seasonal = app ? Boolean(app.seasonal_possible) : true
  // Le volet « Relations entre series » n'existe QUE si plusieurs series ont ete
  // retenues : avec une seule, il n'y a pas de systeme a regarder.
  const multi = app ? Boolean(app.multivariate) : false
  return [
    { id: 'lecture', label: 'Lecture graphique', icon: LineChart },
    ...(multi ? [{ id: 'relations', label: 'Relations entre séries', icon: Network }] : []),
    { id: 'decomposition', label: seasonal ? 'Décomposition' : 'Tendance & cycle', icon: Layers },
    { id: 'variance', label: 'Variance & transformation', icon: Sigma },
    { id: 'saisonnalite', label: 'Saisonnalité', icon: CalendarRange },
    { id: 'acf', label: 'Autocorrélations', icon: Waypoints },
    { id: 'synthese', label: 'Synthèse', icon: ScanSearch },
  ]
}

export default function Explore() {
  const { sid, refresh } = useJourney()
  const navigate = useNavigate()
  const step = findStepById('explore')

  const [ctx, setCtx] = useState(null)
  const [loadError, setLoadError] = useState(null)
  const [selected, setSelected] = useState([])
  const [active, setActive] = useState(null)

  useEffect(() => {
    let cancelled = false
    if (!sid) { setLoadError('empty'); return }
    api.context.get(sid)
      .then((c) => {
        if (cancelled) return
        if (!c?.meta?.n_obs) { setLoadError('empty'); return }
        setCtx(c)
        const names = Object.keys(c.series || {})
        setSelected(names.slice(0, Math.min(4, names.length)))
        setActive(names[0] || null)
      })
      .catch((e) => { if (!cancelled) setLoadError(e?.message || 'Chargement impossible.') })
    return () => { cancelled = true }
  }, [sid])

  const seriesList = useMemo(
    () => Object.entries(ctx?.series || {}).map(([name, info]) => ({ name, label: info?.label || name })),
    [ctx]
  )
  const labels = useMemo(() => Object.fromEntries(seriesList.map((s) => [s.name, s.label])), [seriesList])
  const bounds = ctx?.meta ? { min: ctx.meta.start, max: ctx.meta.end } : null
  const allNames = useMemo(() => seriesList.map((s) => s.name), [seriesList])

  const { steps: visibleSteps, hidden, resetKey, app } = useVisibleSubSteps(
    SUB_STEPS_FACTORY, sid, 'explore'
  )

  async function goToPrepare() {
    try { await api.explore.complete(sid) } catch { /* non bloquant */ }
    await refresh()
    navigate('/prepare')
  }

  const header = (children) => (
    <PageShell
      title={step.label}
      question={stepQuestion(step, ctx?.meta?.n_series)}
      eyebrow={`Étape ${step.num} / 9`}
      description={
        ctx
          ? `${ctx.meta.dataset_name} · ${ctx.meta.n_series} série(s) · ${ctx.meta.frequency_fr} · du ${ctx.meta.start} au ${ctx.meta.end}. Exploration sur le train uniquement (le jeu de test reste réservé).`
          : 'Que raconte cette série ?'
      }
    >
      {children}
    </PageShell>
  )

  if (loadError === 'empty') {
    return header(
      <Alert tone="info" title="Aucune donnée à explorer">
        Importez d'abord un jeu de données à l'étape Importation, puis revenez ici.
        <div className="mt-3">
          <Button icon={ArrowRight} iconRight variant="secondary" size="sm" onClick={() => navigate('/import')}>
            Aller à l'importation
          </Button>
        </div>
      </Alert>
    )
  }
  if (loadError) {
    return header(<Alert tone="danger" title="Chargement impossible">{loadError}</Alert>)
  }
  if (!ctx || !active) {
    return header(<Skeleton className="w-full rounded-token-md" height={360} />)
  }

  return header(
    <>
      {/* Le volet est RETIRÉ, pas affiché vide. Mais un outil d'enseignement doit
          dire pourquoi une question ne se pose pas : une ligne discrète, pas une
          carte d'alerte qui reviendrait à chaque visite. */}
      <HiddenVoletsNote hidden={hidden} />
      <SubJourney steps={visibleSteps} storageKey={`explore:${sid}`} resetKey={resetKey}>
      {(stepId) => {
        switch (stepId) {
          case 'lecture':
            return (
              <VoletLectureGraphique
                sid={sid} seriesList={seriesList} labels={labels} bounds={bounds}
                selected={selected} onSelectedChange={setSelected}
              />
            )
          case 'variance':
            return <VoletVarianceTransform sid={sid} series={seriesList} active={active} onActive={setActive} />
          case 'decomposition':
            return <VoletDecomposition sid={sid} series={seriesList} active={active} onActive={setActive} />
          case 'saisonnalite':
            return <VoletSaisonnalite sid={sid} series={seriesList} active={active} onActive={setActive} />
          case 'acf':
            return <VoletAutocorrelations sid={sid} series={seriesList} active={active} onActive={setActive} />
          case 'relations':
            return (
              <VoletRelations
                sid={sid} seriesList={seriesList}
                selected={selected} onSelectedChange={setSelected}
              />
            )
          case 'synthese':
            return <VoletSynthese sid={sid} allSeries={allNames} onGoPrepare={goToPrepare} />
          default:
            return null
        }
      }}
      </SubJourney>
    </>
  )
}
