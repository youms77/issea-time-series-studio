/* =============================================================================
   ISSEA Time Series Studio — SubJourney (sous-parcours guidé, RÉUTILISABLE)
   -----------------------------------------------------------------------------
   Mini-stepper HORIZONTAL en tête, UN SEUL volet rendu à l'écran à la fois
   (jamais deux, jamais des onglets — qui suggéreraient des modules indépendants).
     - états locaux par volet : à faire / en cours / fait ;
     - bouton « Continuer » en pied (avance + marque fait) ;
     - retour libre par clic sur un point déjà visité ; un volet non atteint
       n'est pas cliquable (séquence respectée, pas de saut) ;
     - transition discrète (≈150 ms, fondu), prefers-reduced-motion respecté ;
     - l'état local est conservé (localStorage) si l'on quitte puis revient.

   Props :
     - steps        : [{ id, label, icon? }]
     - storageKey   : clé de persistance (ex. `explore:${sid}`)
     - continueLabel: libellé du bouton d'avancement (défaut « Continuer »)
     - canContinue  : (stepId) => bool — verrouille le bouton
     - blockedHint  : texte OU fonction (stepId) => texte, affiché à côté du
       bouton verrouillé. La forme fonction permet de nommer ce qui manque
       exactement (quelle série, quelle action) au lieu d'un message générique
       que l'utilisateur ne peut pas exploiter.
     - resetKey     : quand sa valeur change, le sous-parcours revient au volet ①
       et oublie sa progression. Sert quand le CONTENU change de nature sous le
       même sous-parcours (changer de module d'économétrie, par exemple) : rester
       au volet « Diagnostics » d'un modèle qui n'existe plus n'aurait aucun sens.
     - children     : (currentId, api) => node   — contenu du volet courant.
       api = { index, isLast, isDone, goNext, goTo, markDone, done }
       Le dernier volet ne montre pas « Continuer » : il fournit ses propres
       actions (ex. « Passer à la préparation »).
   ========================================================================== */

import { useCallback, useEffect, useMemo, useRef, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { Check, ArrowRight } from 'lucide-react'
import { cn, Button } from './ui.jsx'

function loadState(key, nSteps, resetKey) {
  try {
    const raw = localStorage.getItem(key)
    if (!raw) return null
    const s = JSON.parse(raw)
    if (typeof s?.current !== 'number') return null
    // La progression enregistrée décrit un CONTENU. Si ce contenu a changé
    // depuis (autre module, autre modèle recommandé), elle ne veut plus rien
    // dire : on repart du volet ①. Le test vit ici, et pas seulement dans un
    // effet, parce que le composant est souvent REMONTÉ entre deux contenus.
    if (resetKey !== undefined && s.rk !== resetKey) return null
    return {
      current: Math.min(Math.max(0, s.current), nSteps - 1),
      unlocked: Math.min(Math.max(0, s.unlocked ?? 0), nSteps - 1),
      done: Array.isArray(s.done) ? s.done : [],
    }
  } catch {
    return null
  }
}

const prefersReduced = () =>
  typeof window !== 'undefined' &&
  window.matchMedia?.('(prefers-reduced-motion: reduce)').matches

export default function SubJourney({ steps, storageKey, continueLabel, canContinue, blockedHint, resetKey, children }) {
  const { t } = useTranslation()
  const resolvedContinueLabel = continueLabel ?? t('subJourney.continue')
  const n = steps.length
  const [state, setState] = useState(() => loadState(storageKey, n, resetKey) || { current: 0, unlocked: 0, done: [] })
  const { current, unlocked, done } = state

  // Retour au volet ① quand le contenu change de nature. On saute le premier
  // rendu, sinon toute reprise de session repartirait de zéro.
  const resetRef = useRef(resetKey)
  useEffect(() => {
    if (resetRef.current === resetKey) return
    resetRef.current = resetKey
    setState({ current: 0, unlocked: 0, done: [] })
  }, [resetKey])

  // Persistance locale, estampillée du contenu auquel elle se rapporte.
  useEffect(() => {
    try { localStorage.setItem(storageKey, JSON.stringify({ ...state, rk: resetKey })) } catch { /* quota / privé */ }
  }, [state, storageKey, resetKey])

  const isDone = useCallback((id) => done.includes(id), [done])

  const goTo = useCallback((index) => {
    setState((s) => (index <= s.unlocked ? { ...s, current: index } : s))
  }, [])

  const markDone = useCallback((index = null) => {
    setState((s) => {
      const i = index == null ? s.current : index
      const id = steps[i]?.id
      const nextDone = id && !s.done.includes(id) ? [...s.done, id] : s.done
      return { ...s, done: nextDone, unlocked: Math.max(s.unlocked, Math.min(i + 1, n - 1)) }
    })
  }, [steps, n])

  const goNext = useCallback(() => {
    setState((s) => {
      const id = steps[s.current]?.id
      const nextDone = id && !s.done.includes(id) ? [...s.done, id] : s.done
      const next = Math.min(s.current + 1, n - 1)
      return { current: next, unlocked: Math.max(s.unlocked, next), done: nextDone }
    })
  }, [steps, n])

  // Fondu discret au changement de volet.
  const [shown, setShown] = useState(true)
  const firstRef = useRef(true)
  useEffect(() => {
    if (firstRef.current) { firstRef.current = false; return }
    if (prefersReduced()) return
    setShown(false)
    const id = requestAnimationFrame(() => setShown(true))
    return () => cancelAnimationFrame(id)
  }, [current])

  // Garde-fou : le nombre de volets peut varier (un module sans pré-tests en
  // compte un de moins). Sans ce plafond, un index restauré viserait le vide.
  const safeIndex = Math.min(current, n - 1)
  const currentStep = steps[safeIndex]
  const isLast = safeIndex === n - 1
  // `blockedHint` accepte une chaîne (message figé) ou une fonction du volet
  // courant, pour un motif calculé à partir de l'état réel.
  const hint = typeof blockedHint === 'function' ? blockedHint(currentStep.id) : blockedHint

  const childApi = useMemo(
    () => ({ index: safeIndex, isLast, isDone, goNext, goTo, markDone, done }),
    [safeIndex, isLast, isDone, goNext, goTo, markDone, done]
  )

  return (
    <div>
      {/* Mini-stepper horizontal */}
      <nav aria-label={t('subJourney.ariaLabel')} className="mb-8 overflow-x-auto">
        <ol className="flex items-center gap-1 min-w-max">
          {steps.map((st, i) => {
            const stDone = isDone(st.id)
            const isCurrent = i === safeIndex
            const reachable = i <= unlocked
            const Icon = st.icon
            return (
              <li key={st.id} className="flex items-center">
                <button
                  type="button"
                  onClick={() => goTo(i)}
                  disabled={!reachable}
                  aria-current={isCurrent ? 'step' : undefined}
                  className={cn(
                    'group inline-flex items-center gap-2 px-2.5 py-1.5 rounded-token transition-colors duration-token',
                    'focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[var(--ring)]',
                    reachable ? 'cursor-pointer' : 'cursor-not-allowed',
                    isCurrent ? 'bg-accent-weak' : reachable ? 'hover:bg-surface-2' : 'opacity-50'
                  )}
                >
                  <span
                    className={cn(
                      'grid place-items-center w-6 h-6 rounded-full text-[11px] font-mono font-semibold shrink-0 border',
                      isCurrent
                        ? 'border-[var(--accent)] text-accent'
                        : stDone
                        ? 'border-transparent bg-accent text-[var(--accent-fg)]'
                        : 'border-border text-subtle'
                    )}
                  >
                    {stDone && !isCurrent ? <Check size={13} strokeWidth={2.6} /> : i + 1}
                  </span>
                  <span
                    className={cn(
                      'text-[12.5px] font-medium whitespace-nowrap',
                      isCurrent ? 'text-fg' : reachable ? 'text-muted group-hover:text-fg' : 'text-subtle'
                    )}
                  >
                    {Icon && <Icon size={13} strokeWidth={1.9} className="inline mr-1.5 -mt-0.5" />}
                    {st.label}
                  </span>
                </button>
                {i < n - 1 && (
                  <span
                    aria-hidden="true"
                    className={cn('w-6 h-px mx-0.5 shrink-0', i < unlocked ? 'bg-accent' : 'bg-border')}
                  />
                )}
              </li>
            )
          })}
        </ol>
      </nav>

      {/* Volet courant (un seul à l'écran) */}
      <div
        key={currentStep.id}
        style={{ opacity: shown ? 1 : 0, transition: 'opacity 150ms ease-out' }}
      >
        {children(currentStep.id, childApi)}
      </div>

      {/* Pied : « Continuer » (sauf dernier volet, qui porte ses propres actions).
         Peut être verrouillé tant que le volet n'est pas résolu (canContinue). */}
      {!isLast && (
        <div className="mt-8 flex flex-wrap items-center justify-end gap-x-3 gap-y-2">
          {typeof canContinue === 'function' && !canContinue(currentStep.id) && hint && (
            <span className="text-[12px] text-subtle text-right max-w-[min(100%,52rem)] leading-relaxed">
              {hint}
            </span>
          )}
          <Button
            icon={ArrowRight}
            iconRight
            onClick={goNext}
            disabled={typeof canContinue === 'function' ? !canContinue(currentStep.id) : false}
          >
            {resolvedContinueLabel}
          </Button>
        </div>
      )}
    </div>
  )
}
