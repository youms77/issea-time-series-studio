/* =============================================================================
   ISSEA Time Series Studio — InfoPopover (bouton ⓘ « pourquoi cette méthode »)
   -----------------------------------------------------------------------------
   Bouton discret (icône Lucide « info ») posé à côté du titre d'une méthode. Au
   clic : un popover affiche le texte d'information correspondant — titre,
   paragraphes, référence en petit. Sur petit écran, il devient un panneau
   ancré en bas (bottom sheet). Fermeture par clic extérieur / Échap. Accessible
   (aria, focus rendu au bouton à la fermeture). Rendu via portail pour ne pas
   être rogné par un conteneur en overflow-hidden.

   DEUX TONS. Par défaut le bouton est un ⓘ neutre. Avec `tone="warning"`, il
   devient un triangle d'alerte ambré : c'est le même mécanisme, mais il signale
   une MISE EN GARDE de lecture plutôt qu'un complément d'explication.

   Pourquoi ces mises en garde vivent ici et non en bandeau : un avertissement
   affiché en permanence, qui ne dépend d'aucun résultat, cesse d'être lu au
   bout de deux visites, et il pousse plus bas les résultats qu'il commente.
   Replié derrière un bouton coloré, il reste à portée d'un clic et garde sa
   force le jour où on le lit.

   Usage :
     <InfoPopover entry={exploreInfo.buys_ballot} />
     <InfoPopover title="…" body="…" />
     <InfoPopover tone="warning" title="…" body="…" label="Mise en garde" />
   ========================================================================== */

import { useEffect, useLayoutEffect, useRef, useState } from 'react'
import { createPortal } from 'react-dom'
import { Info, TriangleAlert, X } from 'lucide-react'
import { useTranslation } from 'react-i18next'
import { cn } from './ui.jsx'

export default function InfoPopover({
  entry, title, body, tone = 'info', label, className = '',
}) {
  // ALIAS `tt` : la variable locale `t` porte déjà le TITRE de l'encart. Nommer
  // la fonction de traduction `t` la masquerait pour tout le corps du composant —
  // même piège que `tr` (les données d'entraînement) côté backend R.
  const { t: tt } = useTranslation('common')
  const t = entry?.title ?? title
  const b = entry?.body ?? body
  const warn = tone === 'warning'
  const lbl = label ?? tt(warn ? 'info.readingWarning' : 'info.learnMore')
  const [open, setOpen] = useState(false)
  const btnRef = useRef(null)
  const panelRef = useRef(null)
  const [pos, setPos] = useState(null)

  // Mise en forme du corps. Les textes méthodologiques sont longs : livrés en
  // un seul pavé, ils ne sont tout simplement pas lus. On respecte donc trois
  // conventions d'écriture, volontairement minimales :
  //   - un saut de ligne simple ouvre un nouveau bloc ;
  //   - une ligne commençant par « - » ou « • » devient une puce ;
  //   - **texte** met en gras, à réserver aux quelques mots qui portent le sens.
  const blocks = String(b || '')
    .split(/\n+/)
    .map((l) => l.trim())
    .filter(Boolean)
    .map((line) => {
      const bullet = /^[-•]\s+/.test(line)
      return { bullet, text: bullet ? line.replace(/^[-•]\s+/, '') : line }
    })

  // Rend **gras** sans passer par du HTML brut (aucune injection possible).
  const renderRich = (text) =>
    text.split(/(\*\*[^*]+\*\*)/g).map((part, i) =>
      part.startsWith('**') && part.endsWith('**')
        ? <strong key={i} className="font-semibold text-fg">{part.slice(2, -2)}</strong>
        : <span key={i}>{part}</span>,
    )

  const isMobile = () => typeof window !== 'undefined' && window.innerWidth < 640

  useLayoutEffect(() => {
    if (!open) return
    if (isMobile()) { setPos({ mobile: true }); return }
    const r = btnRef.current?.getBoundingClientRect()
    if (!r) return
    const width = Math.min(360, window.innerWidth - 24)
    let left = Math.min(r.right - width, window.innerWidth - width - 12)
    left = Math.max(12, left)
    const below = window.innerHeight - r.bottom
    const placeAbove = below < 260 && r.top > below
    // Hauteur disponible du côté choisi : le panneau ne doit jamais dépasser
    // du cadre, sinon la fin d'un texte long devient tout simplement
    // inaccessible (le corps du panneau défile, en-tête figé).
    const room = placeAbove ? r.top - 16 : below - 16
    setPos({
      left,
      top: placeAbove ? undefined : r.bottom + 8,
      bottom: placeAbove ? window.innerHeight - r.top + 8 : undefined,
      width,
      maxHeight: Math.max(180, Math.min(room, Math.round(window.innerHeight * 0.7))),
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
    // Focus le panneau à l'ouverture (a11y).
    const id = requestAnimationFrame(() => panelRef.current?.focus())
    return () => {
      window.removeEventListener('keydown', onKey)
      window.removeEventListener('mousedown', onClick)
      cancelAnimationFrame(id)
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [open])

  function close() {
    setOpen(false)
    btnRef.current?.focus()
  }

  const panel = pos && (
    <div className="fixed inset-0 z-[70]" aria-hidden={false}>
      {/* Voile discret : capte le clic extérieur (opaque léger sur mobile). */}
      <div className={cn('absolute inset-0', pos.mobile ? 'bg-[color-mix(in_srgb,var(--fg)_28%,transparent)]' : '')} />
      <div
        ref={panelRef}
        role="dialog"
        aria-modal="true"
        aria-label={t}
        tabIndex={-1}
        className={cn(
          'absolute glass border border-border rounded-token-lg shadow-token-lg',
          'focus:outline-none reveal flex flex-col',
          pos.mobile ? 'left-0 right-0 bottom-0 rounded-b-none max-h-[75vh]' : ''
        )}
        style={pos.mobile ? undefined : {
          left: pos.left, top: pos.top, bottom: pos.bottom,
          width: pos.width, maxHeight: pos.maxHeight,
        }}
      >
        <div className="flex items-start justify-between gap-3 px-4 py-3 border-b border-border shrink-0">
          <h4 className="text-[13.5px] font-semibold text-fg leading-snug inline-flex items-start gap-2">
            {warn && (
              <TriangleAlert size={14} strokeWidth={2} className="mt-[2px] shrink-0"
                             style={{ color: 'var(--warning)' }} />
            )}
            <span>{t}</span>
          </h4>
          <button
            onClick={close}
            aria-label={tt('info.close')}
            className="text-subtle hover:text-fg rounded-token p-0.5 shrink-0 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[var(--ring)]"
          >
            <X size={15} strokeWidth={2} />
          </button>
        </div>
        {/* Corps défilant : les textes méthodologiques dépassent souvent la
            hauteur disponible. `tabIndex` le rend accessible au clavier. */}
        <div className="px-4 py-3 space-y-2 overflow-y-auto overscroll-contain min-h-0" tabIndex={0}>
          {blocks.map((blk, i) =>
            blk.bullet ? (
              <div key={i} className="flex items-start gap-2 pl-0.5">
                <span className="mt-[7px] w-1 h-1 rounded-full shrink-0"
                      style={{ backgroundColor: warn ? 'var(--warning)' : 'var(--accent)' }} />
                <p className="text-[12.5px] text-muted leading-relaxed flex-1">{renderRich(blk.text)}</p>
              </div>
            ) : (
              <p key={i} className="text-[12.5px] text-muted leading-relaxed">{renderRich(blk.text)}</p>
            ),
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
        onClick={() => setOpen((v) => !v)}
        aria-haspopup="dialog"
        aria-expanded={open}
        aria-label={lbl}
        title={lbl}
        className={cn(
          'inline-grid place-items-center w-5 h-5 shrink-0 rounded-full transition-colors duration-token',
          'focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[var(--ring)]',
          warn ? 'text-[var(--warning)]' : 'text-subtle hover:text-accent hover:bg-accent-weak',
          !warn && open && 'text-accent bg-accent-weak',
          className
        )}
        style={warn ? {
          backgroundColor: open
            ? 'color-mix(in srgb, var(--warning) 20%, transparent)'
            : 'color-mix(in srgb, var(--warning) 11%, transparent)',
        } : undefined}
      >
        {warn ? <TriangleAlert size={13} strokeWidth={2.1} /> : <Info size={14} strokeWidth={2} />}
      </button>
      {open && typeof document !== 'undefined' && createPortal(panel, document.body)}
    </>
  )
}
