/* =============================================================================
   ISSEA Time Series Studio — Section « Le parcours en 9 étapes »
   -----------------------------------------------------------------------------
   Remplace la section « Modules » de l'app sœur. Ici, pas de modules
   indépendants : un PARCOURS ordonné où chaque étape répond à une question
   scientifique (TS-000 §3). Les cartes sont dérivées de la définition unique du
   parcours (lib/journey.js).
   ========================================================================== */

import { JOURNEY_STEPS } from '../../lib/journey.js'

export default function Journey() {
  return (
    <section id="parcours" className="relative py-20 lg:py-28 border-b border-border bg-canvas">
      <div className="max-w-[1200px] mx-auto px-5 lg:px-8">
        <div className="max-w-2xl mb-12">
          <div className="eyebrow mb-3">Le parcours</div>
          <h2 className="text-[28px] lg:text-[36px] font-semibold leading-tight tracking-[-0.02em] text-fg">
            Neuf étapes ordonnées. Chacune répond à une question scientifique.
          </h2>
          <p className="mt-3 text-[15px] text-muted leading-relaxed">
            Ce n'est pas une suite de modules indépendants : chaque étape s'appuie sur les
            conclusions des précédentes, et se déverrouille lorsque ses prérequis sont remplis.
          </p>
        </div>

        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
          {JOURNEY_STEPS.map((step) => {
            const Icon = step.icon
            return (
              <div
                key={step.id}
                className="group relative flex flex-col rounded-token-md border border-border bg-surface p-6 shadow-token-sm transition-all duration-token hover:shadow-token-md hover:-translate-y-0.5 hover:border-border-strong"
              >
                <div className="flex items-start justify-between mb-5">
                  <span className="grid place-items-center w-10 h-10 rounded-token bg-accent-weak text-accent">
                    <Icon size={20} strokeWidth={1.75} />
                  </span>
                  <span className="font-mono text-[11px] text-subtle">
                    {String(step.num).padStart(2, '0')} / 09
                  </span>
                </div>

                <h3 className="text-[17px] font-semibold tracking-tight text-fg">{step.label}</h3>
                <p className="mt-2 text-[13.5px] leading-relaxed text-muted italic">« {step.question} »</p>
              </div>
            )
          })}
        </div>
      </div>
    </section>
  )
}
