/* =============================================================================
   ISSEA Time Series Studio — ⑤ Interprétation économique (P8 / TS-090)
   -----------------------------------------------------------------------------
   StepSummary alimenté par /dynamics/interpretation-scaffold + AiQuestionsCard.

   Le squelette ne RELIT que ce que les volets ①→④ ont effectivement journalisé :
   un volet non consulté apparaît comme un manque explicite, jamais comblé par une
   phrase générique (règle d'or n° 4). D'où le bouton de rafraîchissement : la
   synthèse suit l'avancement réel de la page.
   ========================================================================== */

import { RefreshCw } from 'lucide-react'
import { Card, CardBody, CardHeader, Button, Alert, Badge } from '../shared/ui.jsx'
import StepSummary from '../shared/StepSummary.jsx'
import AiQuestionsCard from '../shared/AiQuestionsCard.jsx'
import { asArray } from '../econometrics/util.js'

export default function InterpretationSection({ scaffold, loading, error, onRefresh }) {
  const sections = asArray(scaffold?.sections)
  const gaps = asArray(scaffold?.gaps_fr)

  /* Constats du StepSummary : un point par ligne de synthèse, la tonalité
     distinguant un résultat établi d'une section restée vide. */
  const findings = []
  sections.forEach((s) => {
    asArray(s.points_fr).forEach((p) => findings.push({ text: p, tone: s.empty ? 'info' : 'neutral' }))
  })
  gaps.forEach((g) => findings.push({ text: g, tone: 'warning' }))

  return (
    <div className="space-y-5">
      <Card>
        <CardHeader aside={scaffold?.model_fr && <Badge tone="neutral">{scaffold.model_fr}</Badge>}>
          <span className="inline-flex items-center gap-2">Synthèse pour l’interprétation économique</span>
        </CardHeader>
        <CardBody className="space-y-4">
          {error && <Alert tone="danger" title="Synthèse indisponible">{error}</Alert>}

          {scaffold?.representation_fr && (
            <p className="text-[12.5px] text-muted leading-relaxed">{scaffold.representation_fr}</p>
          )}

          <div className="flex flex-wrap items-center gap-2">
            <Button variant="secondary" size="sm" icon={RefreshCw} loading={loading} onClick={onRefresh}>
              Actualiser la synthèse
            </Button>
            {scaffold?.order_fr && (
              <span className="text-[11.5px] text-subtle">
                Identification : <span className="font-mono">{scaffold.order_fr}</span>
              </span>
            )}
          </div>

          {sections.length > 0 && (
            <div className="space-y-3">
              {sections.map((s) => (
                <div key={s.id} className="rounded-token border border-border bg-surface-2 p-3.5">
                  <h4 className="text-[13px] font-semibold text-fg mb-1.5">{s.title_fr}</h4>
                  <ul className="space-y-1">
                    {asArray(s.points_fr).map((p, i) => (
                      <li key={i} className="text-[12.5px] text-muted leading-relaxed">{p}</li>
                    ))}
                  </ul>
                  {s.note_fr && <p className="text-[11.5px] text-subtle leading-snug mt-2">{s.note_fr}</p>}
                </div>
              ))}
            </div>
          )}

          {gaps.length > 0 && (
            <Alert tone="info" title="Synthèse partielle">
              {gaps.map((g, i) => <span key={i}>{g}</span>)}
            </Alert>
          )}
        </CardBody>
      </Card>

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
        <StepSummary
          title="Résumé de l’analyse dynamique"
          findings={findings}
          rationale={
            sections.length > 0
              ? "Ces constats ne reprennent que des résultats calculés dans cette étape. Les réponses aux impulsions et la décomposition de la variance reposent sur l'ordre d'identification affiché : si vos conclusions changent en le modifiant, elles tiennent à cette hypothèse et non aux données : le rapport doit le dire."
              : "Parcourez les volets ① à ④ : la synthèse se remplira des résultats effectivement obtenus, et signalera ce qui manque."
          }
        />
        <AiQuestionsCard step="dynamics" />
      </div>
    </div>
  )
}
