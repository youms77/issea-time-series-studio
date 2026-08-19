/* =============================================================================
   ISSEA Time Series Studio — AiInterpretButton (bouton ⓘ✨ d'interprétation IA)
   -----------------------------------------------------------------------------
   Petit bouton FACULTATIF posé sur un résultat déjà calculé et déjà affiché
   (TestCard, carte de modèle, IRF/FEVD…) : au clic, POST /api/ai/interpret et
   affiche l'explication dans un popover DISTINCT du résultat — jamais à sa
   place, jamais avant lui (TS-001 §4.10 : les résultats calculés sont toujours
   premiers, l'IA accompagne sans remplacer).

   AUCUN déclenchement automatique : rien ne part avant le clic. L'IA reçoit
   uniquement les `facts` transmis par l'appelant (label_fr/value_fr) — jamais
   de données brutes — et ne peut donc pas inventer un chiffre absent d'ici.

   Repose sur le même patron de positionnement que InfoPopover.jsx (portail,
   ancrage au bouton, bascule panneau plein écran sur mobile), mais l'interaction
   diffère : ici le clic déclenche un appel réseau, pas un simple affichage.

   Props :
     - kind    : "test" | "model_run" | "irf" | "fevd" | "comparison"
     - id      : identifiant stable de la cible (sert au cache ; pour "test",
                 un slug lisible suffit — les facts en dérivée l'unicité réelle)
     - facts   : [{ label_fr, value_fr }] — OBLIGATOIRE pour kind="test" (le
                 backend n'a aucun moyen de relire un test isolé du contexte) ;
                 facultatif pour les autres kinds (le backend sait les relire).
     - label   : texte du bouton (accessibilité ; défaut : « Interpréter »)
   ========================================================================== */

import { useEffect, useLayoutEffect, useRef, useState } from 'react'
import { createPortal } from 'react-dom'
import { Sparkles, X } from 'lucide-react'
import { cn, Skeleton, Alert } from './ui.jsx'
import { useJourney } from '../../context/JourneyContext.jsx'
import { api } from '../../lib/api.js'

export default function AiInterpretButton({ kind, id, facts = null, label = 'Interpréter avec l’assistant', className = '' }) {
  const { sid } = useJourney()
  const [open, setOpen] = useState(false)
  const [status, setStatus] = useState('idle') // idle | loading | done | error
  const [text, setText] = useState(null)
  const [error, setError] = useState(null)
  const btnRef = useRef(null)
  const panelRef = useRef(null)
  const [pos, setPos] = useState(null)

  const isMobile = () => typeof window !== 'undefined' && window.innerWidth < 640

  useLayoutEffect(() => {
    if (!open) return
    if (isMobile()) { setPos({ mobile: true }); return }
    const r = btnRef.current?.getBoundingClientRect()
    if (!r) return
    const width = Math.min(380, window.innerWidth - 24)
    let left = Math.min(r.right - width, window.innerWidth - width - 12)
    left = Math.max(12, left)
    const below = window.innerHeight - r.bottom
    const placeAbove = below < 280 && r.top > below
    // Le panneau est borné à la place disponible, et son corps défile : une
    // interprétation longue restait sinon coupée sans moyen de la lire.
    const room = placeAbove ? r.top - 16 : below - 16
    setPos({
      left,
      top: placeAbove ? undefined : r.bottom + 8,
      bottom: placeAbove ? window.innerHeight - r.top + 8 : undefined,
      width,
      maxHeight: Math.max(200, Math.min(room, Math.round(window.innerHeight * 0.7))),
    })
  }, [open])

  useEffect(() => {
    if (!open) return
    const onKey = (e) => { if (e.key === 'Escape') close() }
    const onClick = (e) => {
      if (panelRef.current?.contains(e.target) || btnRef.current?.contains(e.target)) return
      close()
    }
    window.addEventListener('keydown', onKey)
    window.addEventListener('mousedown', onClick)
    const raf = requestAnimationFrame(() => panelRef.current?.focus())
    return () => {
      window.removeEventListener('keydown', onKey)
      window.removeEventListener('mousedown', onClick)
      cancelAnimationFrame(raf)
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [open])

  function close() {
    setOpen(false)
    btnRef.current?.focus()
  }

  async function toggle() {
    if (open) { close(); return }
    setOpen(true)
    // Un résultat déjà obtenu (même session de survol) n'est pas rechargé :
    // le cache backend le ferait de toute façon, mais autant épargner l'appel.
    if (status === 'done' || status === 'loading') return
    if (!sid) {
      setStatus('error')
      setError("Aucune session active.")
      return
    }
    setStatus('loading')
    setError(null)
    try {
      const r = await api.ai.interpret({ sid, target: { kind, id }, facts: facts || undefined })
      setText(r?.text_fr || null)
      setStatus('done')
    } catch (e) {
      setStatus('error')
      setError(e?.message || "L'interprétation n'a pas pu être obtenue.")
    }
  }

  const panel = pos && (
    <div className="fixed inset-0 z-[70]">
      <div className={cn('absolute inset-0', pos.mobile ? 'bg-[color-mix(in_srgb,var(--fg)_28%,transparent)]' : '')} />
      <div
        ref={panelRef}
        role="dialog"
        aria-modal="true"
        aria-label="Interprétation de l’assistant"
        tabIndex={-1}
        className={cn(
          'absolute border rounded-token-lg shadow-token-lg focus:outline-none reveal flex flex-col',
          pos.mobile ? 'left-0 right-0 bottom-0 rounded-b-none max-h-[75vh]' : ''
        )}
        style={{
          ...(pos.mobile
            ? {}
            : { left: pos.left, top: pos.top, bottom: pos.bottom, width: pos.width, maxHeight: pos.maxHeight }),
          borderColor: 'var(--accent-weak-border)',
          backgroundColor: 'var(--surface)',
        }}
      >
        <div
          className="flex items-start justify-between gap-3 px-4 py-3 border-b shrink-0"
          style={{ borderColor: 'var(--accent-weak-border)', backgroundColor: 'var(--accent-weak)' }}
        >
          <div className="flex items-center gap-2 min-w-0">
            <Sparkles size={14} strokeWidth={1.9} className="text-accent shrink-0" />
            <h4 className="text-[13px] font-semibold text-fg leading-snug">Interprétation</h4>
          </div>
          <button
            onClick={close}
            aria-label="Fermer"
            className="text-subtle hover:text-fg rounded-token p-0.5 shrink-0 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[var(--ring)]"
          >
            <X size={15} strokeWidth={2} />
          </button>
        </div>

        <div className="px-4 py-3 space-y-2.5 overflow-y-auto overscroll-contain min-h-0" tabIndex={0}>
          {status === 'loading' && (
            <div className="space-y-2">
              <Skeleton height={14} />
              <Skeleton height={14} width="92%" />
              <Skeleton height={14} width="75%" />
            </div>
          )}

          {status === 'error' && <Alert tone="neutral">{error}</Alert>}

          {status === 'done' && (
            text ? (
              <>
                {String(text).split('\n').filter(Boolean).map((p, i) => (
                  <p key={i} className="text-[12.5px] text-fg leading-relaxed">{p}</p>
                ))}
                <p className="text-[11px] text-subtle pt-2 mt-1 border-t border-border">
                  Généré automatiquement, à considérer avec esprit critique. Le résultat affiché
                  ci-contre reste la source ; ce texte ne fait que l’expliquer.
                </p>
              </>
            ) : (
              <Alert tone="neutral">L’assistant n’a rien renvoyé.</Alert>
            )
          )}
        </div>
      </div>
    </div>
  )

  return (
    <>
      <button
        ref={btnRef}
        type="button"
        onClick={toggle}
        aria-haspopup="dialog"
        aria-expanded={open}
        aria-label={label}
        title={label}
        className={cn(
          'inline-grid place-items-center w-5 h-5 rounded-full text-subtle shrink-0',
          'hover:text-accent hover:bg-accent-weak transition-colors duration-token',
          'focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[var(--ring)]',
          open && 'text-accent bg-accent-weak',
          className
        )}
      >
        <Sparkles size={13} strokeWidth={2} />
      </button>
      {open && typeof document !== 'undefined' && createPortal(panel, document.body)}
    </>
  )
}
