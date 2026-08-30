/* =============================================================================
   ISSEA Time Series Studio — Étape 3 : Préparation (P3 / TS-040 · VERSION 2)
   -----------------------------------------------------------------------------
   « Quels problèmes dois-je corriger ? » — la Préparation MODIFIE les séries (sur
   une copie de travail figée au « finish »), dans un ordre méthodologique
   contraint. Sous-parcours guidé de 5 volets (un seul à l'écran) :
     ① Qualité des données (calendrier + valeurs manquantes) → ② Transformation
     → ③ Points atypiques (Chen-Liu) → ④ Ruptures (candidates) → ⑤ Effets de calendrier
   Le bouton « Continuer » d'un volet ne s'active que lorsque TOUTES les séries y
   sont résolues (traitées, ou décision explicite de ne rien faire) — et il DIT
   laquelle manque et ce qu'il y reste à faire, au lieu d'un message générique.
   ========================================================================== */

import { useCallback, useEffect, useMemo, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import {
  ArrowRight, ShieldCheck, Sigma, AlertTriangle, Scissors, CalendarDays, ClipboardCheck,
} from 'lucide-react'
import PageShell from '../../components/shell/PageShell.jsx'
import { Alert, Skeleton, Button } from '../../components/shared/ui.jsx'
import SubJourney from '../../components/shared/SubJourney.jsx'
import { useJourney } from '../../context/JourneyContext.jsx'
import { findStepById, stepQuestion } from '../../lib/journey.js'
import { api } from '../../lib/api.js'
import { useVisibleSubSteps } from '../../lib/useApplicability.js'
import i18n from '../../i18n/index.js'

import VoletQualite from '../../components/prepare/VoletQualite.jsx'
import VoletTransformation from '../../components/prepare/VoletTransformation.jsx'
import VoletAtypiques from '../../components/prepare/VoletAtypiques.jsx'
import VoletRuptures from '../../components/prepare/VoletRuptures.jsx'
import VoletFinalisation from '../../components/prepare/VoletFinalisation.jsx'

// Le dernier volet porte DEUX choses : les effets de calendrier (optionnels) et
// la finalisation de l'étape. Il ne peut donc jamais être masqué, même quand les
// effets de calendrier sont sans objet (fréquence annuelle) : on change alors son
// intitulé, et le volet n'affiche plus que la finalisation.
// I18N : mêmes accesseurs (get label) que SUB_STEPS_FACTORY d'Explore.jsx —
// `declared` (useApplicability.js) mémoïse le résultat tant que `app` ne
// change pas, donc une bascule de langue seule ne le recalculerait jamais
// avec des champs littéraux.
const SUB_STEPS_FACTORY = (app) => {
  const calendarNa = app ? !app.seasonal_possible : false
  return [
    { id: 'qualite', get label() { return i18n.t('prepare:subSteps.qualite') }, icon: ShieldCheck },
    { id: 'transformation', get label() { return i18n.t('prepare:subSteps.transformation') }, icon: Sigma },
    { id: 'atypiques', get label() { return i18n.t('prepare:subSteps.atypiques') }, icon: AlertTriangle },
    { id: 'ruptures', get label() { return i18n.t('prepare:subSteps.ruptures') }, icon: Scissors },
    {
      id: 'calendrier',
      get label() { return i18n.t(calendarNa ? 'prepare:subSteps.finalisation' : 'prepare:subSteps.calendrier') },
      icon: calendarNa ? ClipboardCheck : CalendarDays,
    },
  ]
}
// Volets à conserver malgré un verdict « sans objet » (ils portent autre chose).
const PREPARE_KEEP = ['calendrier']
const VOLET_KEY = {
  qualite: 'quality', transformation: 'transform',
  atypiques: 'outliers', ruptures: 'breaks',
}

export default function Prepare() {
  const { sid, refresh } = useJourney()
  const navigate = useNavigate()
  const { t } = useTranslation('prepare')
  const step = findStepById('prepare')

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
        setCtx(c)
        setActive(Object.keys(c.series || {})[0] || null)
      })
      .catch((e) => { if (!cancelled) setLoadError(e?.message || t('page.loadErrorFallback')) })
    return () => { cancelled = true }
  }, [sid])

  const refreshStatus = useCallback(() => {
    if (!sid) return
    api.prepare.status(sid).then(setStatus).catch(() => {})
  }, [sid])

  useEffect(() => { refreshStatus() }, [refreshStatus])

  const seriesList = useMemo(
    () => Object.entries(ctx?.series || {}).map(([name, info]) => ({ name, label: info?.label || name })),
    [ctx]
  )

  const { steps: visibleSteps, resetKey, naReasons } = useVisibleSubSteps(
    SUB_STEPS_FACTORY, sid, 'prepare', PREPARE_KEEP
  )
  const calendarNaReason = naReasons.get('calendrier') || null

  const statusFor = useCallback((voletId) => {
    const key = VOLET_KEY[voletId]
    if (!status || !key) return {}
    const raw = status.raw_status || {}
    const out = {}
    for (const ps of status.per_series || []) {
      const resolved = ps.detail?.[key]
      let st = 'todo'
      if (resolved) st = 'done'
      else {
        // « en cours » : quelque chose a déjà été tenté sans résoudre le volet.
        // Le calendrier est un statut GLOBAL, les autres sont par série.
        const rawV = key === 'quality'
          ? (raw.calendar ?? raw.missing?.[ps.series])
          : raw[key]?.[ps.series]
        if (rawV != null && rawV !== false) st = 'pending'
      }
      out[ps.series] = st
    }
    return out
  }, [status])

  const canContinue = useCallback((voletId) => {
    if (voletId === 'calendrier') return true
    const key = VOLET_KEY[voletId]
    if (!status) return false
    return (status.per_series || []).every((ps) => ps.detail?.[key])
  }, [status])

  // Un « Continuer » grisé sans motif est ce qui a perdu l'utilisateur au test.
  // On nomme la série ET l'action qui manque, phrase fournie par le backend, qui
  // seul connaît le compte exact (3 valeurs manquantes, 2 dates en double…).
  const blockedHint = useCallback((voletId) => {
    const key = VOLET_KEY[voletId]
    if (!status || !key) return t('page.blockedGeneric')
    const pending = (status.per_series || []).filter((ps) => !ps.detail?.[key])
    if (pending.length === 0) return null
    const shown = pending.slice(0, 2).map(
      (ps) => t('page.seriesAction', { label: ps.label, action: ps.actions_fr?.[key] || t('page.toResolve') })
    )
    const rest = pending.length - shown.length
    return `${t('page.remainingBefore')} · ${shown.join(' · ')}${rest > 0 ? ` · ${t('page.remainingOtherSeries', { count: rest })}` : ''}`
  }, [status, t])

  async function doFinish() {
    setFinishing(true); setFinishError(null)
    try {
      await api.prepare.finish(sid)
      await refresh()
      navigate('/stationarity')
    } catch (e) {
      setFinishError(e?.message || t('page.finishFailed'))
      refreshStatus()
    } finally {
      setFinishing(false)
    }
  }

  const header = (children) => (
    <PageShell
      title={step.label}
      question={stepQuestion(step, ctx?.meta?.n_series)}
      eyebrow={t('common:step.ofNine', { num: step.num })}
      description={
        ctx
          ? t('page.description', { dataset: ctx.meta.dataset_name, count: ctx.meta.n_series, freq: ctx.meta.frequency_fr })
          : t('page.defaultQuestion')
      }
    >
      {children}
    </PageShell>
  )

  if (loadError === 'empty') {
    return header(
      <Alert tone="info" title={t('page.emptyTitle')}>
        {t('page.emptyBody')}
        <div className="mt-3">
          <Button icon={ArrowRight} iconRight variant="secondary" size="sm" onClick={() => navigate('/explore')}>
            {t('page.goToExplore')}
          </Button>
        </div>
      </Alert>
    )
  }
  if (loadError) return header(<Alert tone="danger" title={t('page.loadErrorTitle')}>{loadError}</Alert>)
  if (!ctx || !active) return header(<Skeleton className="w-full rounded-token-md" height={360} />)

  const common = { sid, series: seriesList, active, onActive: setActive, onChanged: refreshStatus }

  return header(
    <SubJourney
      steps={visibleSteps}
      storageKey={`prepare:${sid}`}
      resetKey={resetKey}
      canContinue={canContinue}
      blockedHint={blockedHint}
    >
      {(stepId) => {
        switch (stepId) {
          case 'qualite':
            return <VoletQualite {...common} statusByName={statusFor('qualite')} />
          case 'transformation':
            return <VoletTransformation {...common} statusByName={statusFor('transformation')} />
          case 'atypiques':
            return <VoletAtypiques {...common} statusByName={statusFor('atypiques')} />
          case 'ruptures':
            return (
              <VoletRuptures {...common} statusByName={statusFor('ruptures')}
                             multivariate={(seriesList || []).length >= 2} />
            )
          case 'calendrier':
            return (
              <VoletFinalisation
                {...common}
                calendarNaReason={calendarNaReason}
                statusByName={statusFor('calendrier')}
                summary={status?.step_summary || []}
                allResolved={!!status?.all_resolved}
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
  )
}
