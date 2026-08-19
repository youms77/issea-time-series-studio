/* =============================================================================
   ISSEA Time Series Studio — Étape 1 : Importation (P1 / TS-020)
   -----------------------------------------------------------------------------
   4 blocs empilés (pas d'onglets — l'import est court) :
     1. Fichier          — dépôt, aperçu, orientation devinée
     2. Orientation      — pivot large -> long (si nécessaire seulement)
     3. Calendrier & séries — date, fréquence, séries retenues
     4. Jeu de test      — réservation temporelle, verrouillage

   Chaque bloc appelle le backend et fait progresser l'état local ; la
   confirmation finale (bloc 3) écrit l'Analysis Context côté backend, et la
   réservation (bloc 4) verrouille le parcours. Rien n'est inventé : tant
   qu'un bloc n'a pas répondu, le suivant reste masqué.
   ========================================================================== */

import { useEffect, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { ArrowRight } from 'lucide-react'
import StepScaffold from '../../components/shell/StepScaffold.jsx'
import { Section, Button, Alert } from '../../components/shared/ui.jsx'
import FileDropzone from '../../components/import/FileDropzone.jsx'
import OrientationCard from '../../components/import/OrientationCard.jsx'
import CalendarSeriesCard from '../../components/import/CalendarSeriesCard.jsx'
import TestReserveCard from '../../components/import/TestReserveCard.jsx'
import ImportKpiSummary from '../../components/import/ImportKpiSummary.jsx'
import { useJourney } from '../../context/JourneyContext.jsx'
import { api } from '../../lib/api.js'

export default function Import() {
  const { sid, setSid, refresh } = useJourney()
  const navigate = useNavigate()

  const [existingCtx, setExistingCtx] = useState(null)
  const [uploadResult, setUploadResult] = useState(null)
  const [pivotResult, setPivotResult] = useState(null)
  const [configureResult, setConfigureResult] = useState(null)
  const [reserveResult, setReserveResult] = useState(null)

  // Signale, sans rien imposer, qu'une analyse existe déjà pour cette session
  // (utile si l'utilisateur revient sur /import après coup).
  useEffect(() => {
    let cancelled = false
    if (!sid) return
    api.context
      .get(sid)
      .then((ctx) => {
        if (!cancelled && ctx?.meta?.n_obs) setExistingCtx(ctx.meta)
      })
      .catch(() => {})
    return () => {
      cancelled = true
    }
  }, [sid])

  function handleUploaded(res) {
    setUploadResult(res)
    setPivotResult(null)
    setConfigureResult(null)
    setReserveResult(null)
    setExistingCtx(null)
  }

  function handleReset() {
    setUploadResult(null)
    setPivotResult(null)
    setConfigureResult(null)
    setReserveResult(null)
  }

  async function handleProceed() {
    // On sait déjà (réponse du backend à la réservation) que l'étape Exploration
    // est déverrouillée : on navigue directement plutôt que de passer par
    // requestGoTo(), dont l'état "verrouillé/disponible" ne serait rafraîchi
    // qu'au rendu suivant (fenêtre où il refléterait encore l'ancien état).
    await refresh()
    navigate('/explore')
  }

  const isWide = uploadResult?.orientation_guess === 'wide'
  const orientationDone = !isWide || Boolean(pivotResult)
  const workingColumns = pivotResult ? pivotResult.preview_after.columns : uploadResult?.preview?.columns
  const dateColGuess = pivotResult ? 'period' : uploadResult?.date_col_guess

  const showOrientation = Boolean(uploadResult?.preview) && isWide
  const showCalendar = Boolean(uploadResult?.preview) && orientationDone
  const showTest = Boolean(configureResult)

  return (
    <StepScaffold
      stepId="import"
      description="Chargez vos séries (CSV, Excel ou format large), identifiez la variable de date et la fréquence, puis réservez le jeu de test, dès l'import et de façon temporelle."
      showSummary={false}
      nextAction={
        <Button icon={ArrowRight} iconRight disabled={!reserveResult} onClick={handleProceed}>
          Passer à l'exploration
        </Button>
      }
    >
      {existingCtx && !uploadResult && (
        <Alert tone="info" title="Une analyse est déjà en mémoire pour cette session">
          {existingCtx.dataset_name} · {existingCtx.n_series} série(s) · {existingCtx.frequency_fr} · du{' '}
          {existingCtx.start} au {existingCtx.end}
          {existingCtx.test_reserved && ` · jeu de test réservé (${existingCtx.test_h} obs.)`}.
          Déposer un nouveau fichier ci-dessous la remplacera.
        </Alert>
      )}

      <Section num={1} total={4} eyebrow="Bloc 1" title="Fichier" subtitle="CSV, Excel ou format large : détection automatique.">
        <FileDropzone sid={sid} onSid={setSid} onUploaded={handleUploaded} result={uploadResult} onReset={handleReset} />
      </Section>

      {showOrientation && (
        <Section
          num={2}
          total={4}
          eyebrow="Bloc 2"
          title="Orientation"
          subtitle="Format large détecté : basculez-le en format long avant de continuer."
        >
          <OrientationCard
            sid={sid}
            columns={uploadResult.preview.columns}
            onPivoted={setPivotResult}
            pivotResult={pivotResult}
          />
        </Section>
      )}

      {showCalendar && (
        <Section num={3} total={4} eyebrow="Bloc 3" title="Calendrier & séries" subtitle="Date, fréquence et séries à analyser.">
          <CalendarSeriesCard
            sid={sid}
            columns={workingColumns}
            dateColGuess={dateColGuess}
            onConfigured={setConfigureResult}
            configureResult={configureResult}
          />
        </Section>
      )}

      {showTest && (
        <Section num={4} total={4} eyebrow="Bloc 4" title="Jeu de test" subtitle="Réservez des observations finales pour une évaluation honnête.">
          <TestReserveCard
            sid={sid}
            nObs={configureResult.n_obs}
            start={configureResult.start}
            end={configureResult.end}
            suggestedH={configureResult.suggested_test_h}
            onReserved={setReserveResult}
            reserveResult={reserveResult}
          />
        </Section>
      )}

      {configureResult && (
        <div className="mb-14 lg:mb-20">
          <ImportKpiSummary configureResult={configureResult} reserveResult={reserveResult} />
        </div>
      )}
    </StepScaffold>
  )
}
