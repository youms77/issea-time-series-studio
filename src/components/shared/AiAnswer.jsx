/* =============================================================================
   ISSEA Time Series Studio — Réponse de l'assistant en TROIS COUCHES (P10)
   -----------------------------------------------------------------------------
   L'ordre d'affichage EST le propos :

     ① CE QUE DIT VOTRE ANALYSE — les faits, extraits de la mémoire d'analyse.
        Déterministes, vérifiables, affichés en premier. Aucune IA n'intervient.
     ② LA RÉPONSE — rédigée par l'assistant, qui applique ③ à ①. Absente si
        l'assistant n'est pas configuré : la carte reste alors utile.
     ③ POUR ALLER PLUS LOIN — la fiche méthodologique, écrite à la main et
        sourcée. C'est elle qui porte le savoir, pas le modèle de langue.
        REPLIÉE par défaut : afficher d'un coup la rédaction ET le cours complet
        produisait un mur de texte, et « une profusion d'informations crée une
        pénurie d'attention » (Simon). Elle reste à un clic, et s'ouvre d'ELLE-MÊME
        quand la rédaction manque — sinon la carte ne montrerait qu'une excuse.

   L'utilisateur peut donc TOUJOURS vérifier la réponse : ses deux sources sont
   à sa portée. C'est ce qui distingue cet assistant d'un chatbot.
   ========================================================================== */

import { useEffect, useState } from 'react'
import { Sparkles, Database, BookOpen, ChevronDown } from 'lucide-react'
import { Alert } from './ui.jsx'

export default function AiAnswer({ result }) {
  const hasAnswer = typeof result?.answer_fr === 'string' && result.answer_fr.length > 0
  const [showNote, setShowNote] = useState(!hasAnswer)

  /* La carte est réutilisée d'une question à l'autre sans être remontée : sans
     cette remise à zéro, une fiche laissée ouverte le resterait pour la réponse
     suivante, et l'utilisateur retrouverait le mur de texte qu'on vient d'ôter. */
  useEffect(() => { setShowNote(!hasAnswer) }, [result?.id, result?.question_fr, hasAnswer])

  if (!result) return null
  const facts = Array.isArray(result.facts) ? result.facts : []

  return (
    <div className="space-y-4">
      {/* ① Les faits — toujours en premier, jamais générés */}
      {facts.length > 0 && (
        <section>
          <div className="flex items-center gap-2 mb-2">
            <Database size={13} strokeWidth={1.9} className="text-subtle" />
            <h4 className="eyebrow">Ce que dit votre analyse</h4>
          </div>
          <dl className="rounded-token border border-border bg-surface divide-y divide-[var(--border)]">
            {facts.map((f, i) => (
              <div key={i} className="flex flex-wrap gap-x-3 gap-y-0.5 px-3.5 py-2">
                <dt className="text-[12px] text-muted min-w-[40%] flex-1">{f.label_fr}</dt>
                <dd className="text-[12.5px] text-fg font-mono tabular-nums">{f.value_fr}</dd>
              </div>
            ))}
          </dl>
        </section>
      )}

      {/* ② La rédaction — distincte visuellement, et signalée comme générée */}
      <section>
        <div className="flex items-center gap-2 mb-2">
          <Sparkles size={13} strokeWidth={1.9} className="text-accent" />
          <h4 className="eyebrow">Réponse</h4>
        </div>
        {hasAnswer ? (
          <div
            className="rounded-token border px-4 py-3"
            style={{ borderColor: 'var(--accent-weak-border)', backgroundColor: 'var(--accent-weak)' }}
          >
            {result.answer_fr.split('\n').filter(Boolean).map((p, i) => (
              <p key={i} className="text-[13px] text-fg leading-relaxed mb-2 last:mb-0">
                {p}
              </p>
            ))}
            <p className="text-[11px] text-subtle mt-2.5 pt-2.5 border-t" style={{ borderColor: 'var(--accent-weak-border)' }}>
              Généré automatiquement à partir des éléments ci-dessus, à considérer avec esprit critique.
            </p>
          </div>
        ) : (
          <Alert tone="neutral">
            {result.llm_message_fr ||
              "La rédaction automatique n'est pas disponible. Les faits ci-dessus et la fiche ci-dessous répondent à la question."}
          </Alert>
        )}
      </section>

      {/* ③ La fiche méthodologique — le savoir, écrit à la main. Repliée. */}
      {result.note_fr && (
        <section>
          <button
            type="button"
            onClick={() => setShowNote((v) => !v)}
            aria-expanded={showNote}
            className="flex items-center gap-2 mb-2 text-left group"
          >
            <BookOpen size={13} strokeWidth={1.9} className="text-subtle" />
            <h4 className="eyebrow group-hover:text-fg transition-colors">
              {showNote ? 'Masquer la fiche méthodologique' : 'Pour aller plus loin'}
            </h4>
            <ChevronDown
              size={13}
              strokeWidth={2}
              className="text-subtle transition-transform"
              style={{ transform: showNote ? 'rotate(180deg)' : 'none' }}
            />
          </button>
          {showNote && (
          <div className="rounded-token border border-border bg-surface px-4 py-3">
            {String(result.note_fr)
              .split('\n\n')
              .map((p) => p.trim())
              .filter(Boolean)
              .map((p, i) => (
                <p key={i} className="text-[13px] text-muted leading-relaxed mb-2.5 last:mb-0">
                  {p}
                </p>
              ))}
            {result.sources_fr && typeof result.sources_fr === 'string' && (
              <p className="text-[11px] text-subtle mt-3 pt-2.5 border-t border-border">
                Sources : {result.sources_fr}
              </p>
            )}
          </div>
          )}
        </section>
      )}
    </div>
  )
}
