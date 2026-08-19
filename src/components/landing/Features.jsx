/* =============================================================================
   ISSEA Time Series Studio — Section « Principes » (site vitrine)
   -----------------------------------------------------------------------------
   Ce qui distingue la plateforme (TS-000) : mémoire d'analyse, test verrouillé,
   pédagogie active, garde-fous méthodologiques.
   ========================================================================== */

import { Brain, Lock, GraduationCap, ShieldCheck } from 'lucide-react'

const PRINCIPLES = [
  {
    icon: Brain,
    title: 'Mémoire d’analyse',
    copy: 'Anomalies, transformations, tests et décisions sont journalisés, et pilotent les recommandations de modèles et le rapport.',
  },
  {
    icon: Lock,
    title: 'Jeu de test verrouillé',
    copy: 'Réservé dès l’import, par découpage temporel. L’évaluer est une action explicite et irréversible : pas de fuite d’information.',
  },
  {
    icon: GraduationCap,
    title: 'Pédagogie active',
    copy: 'Chaque test affiche ses hypothèses H0/H1 et un verdict en français. Des questions socratiques développent le raisonnement.',
  },
  {
    icon: ShieldCheck,
    title: 'Garde-fous méthodologiques',
    copy: 'Validation à origine glissante, ruptures réinjectées dans les tests, comparaisons honnêtes sur le jeu de test.',
  },
]

export default function Features() {
  return (
    <section id="principes" className="relative py-20 lg:py-28 border-b border-border bg-canvas">
      <div className="max-w-[1200px] mx-auto px-5 lg:px-8">
        <div className="max-w-2xl mb-12">
          <div className="eyebrow mb-3">Principes</div>
          <h2 className="text-[28px] lg:text-[36px] font-semibold leading-tight tracking-[-0.02em] text-fg">
            Expliquer, justifier, questionner : pas seulement calculer.
          </h2>
        </div>

        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
          {PRINCIPLES.map((f) => {
            const Icon = f.icon
            return (
              <div key={f.title} className="rounded-token-md border border-border bg-surface p-5 shadow-token-sm">
                <span className="grid place-items-center w-10 h-10 rounded-token mb-4 bg-accent-weak text-accent">
                  <Icon size={19} strokeWidth={1.75} />
                </span>
                <h3 className="text-[16px] font-semibold tracking-tight text-fg mb-1.5">{f.title}</h3>
                <p className="text-[13px] text-muted leading-relaxed">{f.copy}</p>
              </div>
            )
          })}
        </div>

        {/* Credo méthodologique */}
        <figure className="mt-16 lg:mt-20 rounded-token-md border border-border bg-surface-2 p-8 lg:p-10">
          <blockquote className="text-[20px] lg:text-[26px] font-medium leading-snug tracking-tight text-fg max-w-3xl">
            « Tous les modèles sont faux, mais certains sont utiles. »
          </blockquote>
          <figcaption className="mt-4 text-[13px] text-muted">George E. P. Box</figcaption>
        </figure>
      </div>
    </section>
  )
}
