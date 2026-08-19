/* =============================================================================
   ISSEA Time Series Studio — PageShell (gabarit d'étape)
   -----------------------------------------------------------------------------
   « Le parcours enseigne » : chaque étape affiche sa QUESTION SCIENTIFIQUE en
   exergue, sous le titre. C'est ce qui distingue la coquille guidée de l'app
   sœur modulaire.

   Props :
     - title       : intitulé de l'étape
     - question    : question scientifique (mise en exergue, accentuée)
     - description : phrase d'aide facultative
     - eyebrow     : petite étiquette (ex. « Étape 2 / 9 »)
     - actions     : boutons secondaires à droite du titre
     - children    : contenu de l'étape
   ========================================================================== */

export default function PageShell({ title, question, description, eyebrow, actions, children }) {
  return (
    <div className="mx-auto w-full max-w-[1280px] px-5 lg:px-8 py-6 lg:py-8">
      <header className="mb-6">
        <div className="flex flex-wrap items-start justify-between gap-4">
          <div className="min-w-0">
            {eyebrow && <div className="eyebrow mb-2">{eyebrow}</div>}
            <h1 className="text-[22px] lg:text-[26px] font-semibold tracking-tight text-fg">{title}</h1>
          </div>
          {actions && <div className="flex items-center gap-2 shrink-0">{actions}</div>}
        </div>

        {/* Question scientifique en exergue */}
        {question && (
          <div className="mt-3 flex items-start gap-2.5">
            <span className="mt-1.5 w-1 h-1 rounded-full bg-accent shrink-0" />
            <p className="text-[16px] lg:text-[17px] font-medium text-accent leading-snug">{question}</p>
          </div>
        )}

        {description && (
          <p className="mt-2.5 text-[14px] text-muted max-w-2xl leading-relaxed">{description}</p>
        )}
      </header>

      <div className="border-t border-border mb-6" />
      {children}
    </div>
  )
}
