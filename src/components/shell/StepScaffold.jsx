/* =============================================================================
   ISSEA Time Series Studio — StepScaffold (gabarit commun d'une étape)
   -----------------------------------------------------------------------------
   Assemble la structure standard d'une étape du parcours :
     - en-tête PageShell (titre + question scientifique + « Étape N / 9 ») ;
     - bandeau « Mémoire d'analyse » (étapes 3 → 9) ;
     - zone de contenu (children) — pour l'instant un état vide propre :
       l'interface de l'étape est construite dans sa phase dédiée (TS-020 → 100) ;
     - réceptacles de fin d'étape : StepSummary + AiQuestionsCard.

   Les pages du parcours n'ont qu'à fournir leur stepId ; le contenu réel viendra
   remplacer le placeholder phase par phase.
   ========================================================================== */

import PageShell from './PageShell.jsx'
import ContextBanner from '../shared/ContextBanner.jsx'
import StepSummary from '../shared/StepSummary.jsx'
import AiQuestionsCard from '../shared/AiQuestionsCard.jsx'
import { findStepById } from '../../lib/journey.js'
import { Construction } from 'lucide-react'
import { cn } from '../shared/ui.jsx'

export default function StepScaffold({
  stepId,
  description,
  children,
  summaryFindings = [],
  summaryRationale = null,
  // Certaines étapes (Import) n'ont pas de résumé narratif pertinent : leur
  // propre contenu (ex. des KPI) en tient lieu. Dans ce cas, on masque la
  // carte plutôt que d'afficher indéfiniment son état "vide" une fois
  // l'étape réellement terminée.
  showSummary = true,
  nextAction = null,
}) {
  const step = findStepById(stepId)
  if (!step) return null
  const Icon = step.icon

  return (
    <PageShell
      title={step.label}
      question={step.question}
      eyebrow={`Étape ${step.num} / 9`}
      description={description}
    >
      {step.hasContext && <ContextBanner />}

      {/* Contenu de l'étape (placeholder tant que la phase dédiée n'est pas construite) */}
      {children ?? (
        <div className="rounded-token-md border border-dashed border-border bg-surface py-16 px-8 text-center shadow-token-sm">
          <span className="grid place-items-center w-12 h-12 rounded-token-md mx-auto mb-4 bg-accent-weak text-accent">
            <Icon size={22} strokeWidth={1.75} />
          </span>
          <h2 className="text-[18px] font-semibold tracking-tight text-fg">
            {step.label} : interface à venir
          </h2>
          <p className="mt-2 text-[14px] text-muted max-w-md mx-auto leading-relaxed">
            La coquille guidée et le design system sont en place. Les outils de cette étape
            seront construits dans la phase dédiée du parcours.
          </p>
        </div>
      )}

      {/* Réceptacles de fin d'étape */}
      <div className={cn('mt-6 grid gap-6 items-start', showSummary ? 'grid-cols-1 lg:grid-cols-2' : 'grid-cols-1')}>
        {showSummary && <StepSummary findings={summaryFindings} rationale={summaryRationale} />}
        <AiQuestionsCard step={stepId} />
      </div>

      {nextAction && <div className="mt-6 flex justify-end">{nextAction}</div>}
    </PageShell>
  )
}
