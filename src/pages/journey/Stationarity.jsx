/* =============================================================================
   ISSEA Time Series Studio — Étape 4 : Stationnarisation (P4 / TS-050 · V2)
   -----------------------------------------------------------------------------
   « Quelle est la nature de cette série ? » — travaille sur la version PRÉPARÉE
   FIGÉE (P3). Sous-parcours guidé de 6 volets (un seul à l'écran) :
     ① Forme de tendance → ② Nature de la saisonnalité → ③ Racine unitaire &
     verdict des ruptures → ④ Mise en stationnarité → ⑤ Validation croisée →
     ⑥ Série stationnarisée (moments + ACF/PACF d'identification)
   Le bouton « Continuer » d'un volet ne s'active que lorsque TOUTES les séries y
   sont résolues (volet ⑥ optionnel).
   ========================================================================== */

import { useCallback, useEffect, useMemo, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { ArrowRight, TrendingUp, CalendarRange, Sigma, Wand2, CheckCircle2, ScatterChart } from 'lucide-react'
import PageShell from '../../components/shell/PageShell.jsx'
import { Alert, Skeleton, Button } from '../../components/shared/ui.jsx'
import ContextBanner from '../../components/shared/ContextBanner.jsx'
import SubJourney from '../../components/shared/SubJourney.jsx'
import HiddenVoletsNote from '../../components/shared/HiddenVoletsNote.jsx'
import { useJourney } from '../../context/JourneyContext.jsx'
import { findStepById, stepQuestion } from '../../lib/journey.js'
import { api } from '../../lib/api.js'
import { useVisibleSubSteps } from '../../lib/useApplicability.js'

import VoletTrend from '../../components/stationarity/VoletTrend.jsx'
import VoletSaisonnalite from '../../components/stationarity/VoletSaisonnalite.jsx'
import VoletRacineUnitaire from '../../components/stationarity/VoletRacineUnitaire.jsx'
import VoletMiseEnStationnarite from '../../components/stationarity/VoletMiseEnStationnarite.jsx'
import VoletValidation from '../../components/stationarity/VoletValidation.jsx'
import VoletSerieStationnaire from '../../components/stationarity/VoletSerieStationnaire.jsx'

// Le volet « Nature saisonnière » (HEGY) est RETIRÉ en fréquence annuelle : il n'y
// a pas de racine unitaire saisonnière à tester quand il n'y a pas de saison.
// Voir `journey_applicability()` (backend), source unique de la règle.
const SUB_STEPS_FACTORY = () => [
  { id: 'tendance', label: 'Forme de tendance', icon: TrendingUp },
  { id: 'saisonnalite', label: 'Nature saisonnière', icon: CalendarRange },
  { id: 'racine', label: 'Racine unitaire', icon: Sigma },
  { id: 'stationnarisation', label: 'Mise en stationnarité', icon: Wand2 },
  { id: 'validation', label: 'Validation', icon: CheckCircle2 },
  { id: 'serie', label: 'Série stationnarisée', icon: ScatterChart },
]
const VOLET_KEY = {
  tendance: 'trend', saisonnalite: 'seasonality', racine: 'unitroot',
  stationnarisation: 'transform', validation: 'validation',
}

export default function Stationarity() {
  const { sid, refresh } = useJourney()
  const navigate = useNavigate()
  const step = findStepById('stationarity')

  const [ctx, setCtx] = useState(null)
  const [loadError, setLoadError] = useState(null)
  const [active, setActive] = useState(null)
  const [status, setStatus] = useState(null)
  const [finishing, setFinishing] = useState(false)
  const [finishError, setFinishError] = useState(null)

  useEffect(() => {
    let cancelled = false
    if (!sid) { setLoadError('empty'); return }
    api.context.get(sid)
      .then((c) => {
        if (cancelled) return
        if (!c?.meta?.n_obs) { setLoadError('empty'); return }
        if (!c?.prepare?.done) { setLoadError('unprepared'); return }
        setCtx(c)
        setActive(Object.keys(c.series || {})[0] || null)
      })
      .catch((e) => { if (!cancelled) setLoadError(e?.message || 'Chargement impossible.') })
    return () => { cancelled = true }
  }, [sid])

  const refreshStatus = useCallback(() => {
    if (!sid) return
    api.stationarity.status(sid).then(setStatus).catch(() => {})
  }, [sid])

  useEffect(() => { refreshStatus() }, [refreshStatus])

  const seriesList = useMemo(
    () => Object.entries(ctx?.series || {}).map(([name, info]) => ({ name, label: info?.label || name })),
    [ctx]
  )

  const { steps: visibleSteps, hidden, resetKey } = useVisibleSubSteps(
    SUB_STEPS_FACTORY, sid, 'stationarity'
  )

  const statusFor = useCallback((voletId) => {
    const key = VOLET_KEY[voletId]
    if (!status || !key) return {}
    const out = {}
    for (const ps of status.per_series || []) {
      out[ps.series] = ps.detail?.[key] ? 'done' : 'todo'
    }
    return out
  }, [status])

  const canContinue = useCallback((voletId) => {
    if (voletId === 'serie') return true
    const key = VOLET_KEY[voletId]
    if (!status) return false
    return (status.per_series || []).every((ps) => ps.detail?.[key])
  }, [status])

  async function doFinish() {
    setFinishing(true); setFinishError(null)
    try {
      await api.stationarity.finish(sid)
      await refresh()
      navigate('/econometrics')
    } catch (e) {
      setFinishError(e?.message || "La stationnarisation n'a pas pu être finalisée.")
      refreshStatus()
    } finally {
      setFinishing(false)
    }
  }

  const header = (children) => (
    <PageShell
      title={step.label}
      question={stepQuestion(step, ctx?.meta?.n_series)}
      eyebrow={`Étape ${step.num} / 9`}
      description={
        ctx
          ? `${ctx.meta.dataset_name} · ${ctx.meta.n_series} série(s) · ${ctx.meta.frequency_fr}. Tranchez la nature de la série (TS/DS), rendez-la stationnaire, révélez enfin ses moments.`
          : 'Quelle est la nature de cette série ?'
      }
    >
      {children}
    </PageShell>
  )

  if (loadError === 'empty') {
    return header(
      <Alert tone="info" title="Rien à stationnariser pour l'instant">
        Importez d'abord un jeu de données pour démarrer le parcours.
      </Alert>
    )
  }
  if (loadError === 'unprepared') {
    return header(
      <Alert tone="info" title="Terminez d'abord la Préparation">
        La Stationnarisation lit la version <em>préparée figée</em> : revenez à la Préparation et cliquez sur « Terminer la préparation ».
        <div className="mt-3">
          <Button icon={ArrowRight} iconRight variant="secondary" size="sm" onClick={() => navigate('/prepare')}>
            Aller à la préparation
          </Button>
        </div>
      </Alert>
    )
  }
  if (loadError) return header(<Alert tone="danger" title="Chargement impossible">{loadError}</Alert>)
  if (!ctx || !active) return header(<Skeleton className="w-full rounded-token-md" height={360} />)

  const common = { sid, series: seriesList, active, onActive: setActive, onChanged: refreshStatus }

  return header(
    <>
    <ContextBanner />
    <HiddenVoletsNote hidden={hidden} />
    <SubJourney
      steps={visibleSteps}
      storageKey={`stationarity:${sid}`}
      resetKey={resetKey}
      canContinue={canContinue}
      blockedHint="Toutes les séries doivent être résolues pour ce volet."
    >
      {(stepId) => {
        switch (stepId) {
          case 'tendance':
            return <VoletTrend {...common} statusByName={statusFor('tendance')} />
          case 'saisonnalite':
            return <VoletSaisonnalite {...common} statusByName={statusFor('saisonnalite')} />
          case 'racine':
            return <VoletRacineUnitaire {...common} statusByName={statusFor('racine')} />
          case 'stationnarisation':
            return <VoletMiseEnStationnarite {...common} statusByName={statusFor('stationnarisation')} />
          case 'validation':
            return <VoletValidation {...common} statusByName={statusFor('validation')} />
          case 'serie':
            return (
              <VoletSerieStationnaire
                {...common}
                statusByName={statusFor('serie')}
                summary={status?.per_series || []}
                readyToFinish={status?.ready_to_finish === true}
                onFinish={doFinish}
                finishing={finishing}
                finishError={finishError}
              />
            )
          default:
            return null
        }
      }}
    </SubJourney>
    </>
  )
}
