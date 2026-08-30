/* =============================================================================
   ISSEA Time Series Studio — Sommaire vertical local (P8 / TS-090)
   -----------------------------------------------------------------------------
   L'analyse dynamique a un ORDRE PÉDAGOGIQUE (IRF → FEVD → Granger → Scénarios
   → Interprétation) mais AUCUNE dépendance bloquante entre volets : c'est le cas
   d'usage exact d'un sommaire (flèches = ordre conseillé, navigation libre),
   plutôt que du SubJourney des étapes 2-4, qui n'affiche qu'un volet à la fois
   et conviendrait mal ici — on compare les volets entre eux du regard.

   L'item actif est déduit du défilement (IntersectionObserver) : le sommaire
   suit la lecture au lieu de la contraindre.
   ========================================================================== */

import { useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { ChevronDown, Check } from 'lucide-react'
import { cn } from '../shared/ui.jsx'

export default function LocalToc({ items = [], className = '' }) {
  const { t } = useTranslation('dynamics')
  const [active, setActive] = useState(items[0]?.id)

  useEffect(() => {
    const els = items.map((i) => document.getElementById(i.id)).filter(Boolean)
    if (els.length === 0) return
    const obs = new IntersectionObserver(
      (entries) => {
        const visible = entries
          .filter((e) => e.isIntersecting)
          .sort((a, b) => a.boundingClientRect.top - b.boundingClientRect.top)
        if (visible[0]) setActive(visible[0].target.id)
      },
      { rootMargin: '-80px 0px -55% 0px', threshold: 0 },
    )
    els.forEach((el) => obs.observe(el))
    return () => obs.disconnect()
  }, [items])

  function go(id) {
    const el = document.getElementById(id)
    if (!el) return
    const reduce = window.matchMedia?.('(prefers-reduced-motion: reduce)')?.matches
    el.scrollIntoView({ behavior: reduce ? 'auto' : 'smooth', block: 'start' })
    setActive(id)
  }

  return (
    <nav className={cn('rounded-token-md border border-border bg-surface shadow-token-sm', className)}
         aria-label={t('toc.ariaLabel')}>
      <div className="px-4 py-3 border-b border-border">
        <div className="eyebrow">{t('toc.title')}</div>
        <p className="text-[11.5px] text-subtle mt-1 leading-snug">{t('toc.subtitle')}</p>
      </div>
      <ol className="p-2">
        {items.map((it, i) => {
          const isActive = active === it.id
          return (
            <li key={it.id}>
              <button
                type="button"
                onClick={() => go(it.id)}
                aria-current={isActive ? 'true' : undefined}
                className={cn(
                  'w-full text-left flex items-start gap-2.5 px-2.5 py-2 rounded-token',
                  'transition-colors duration-token',
                  'focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[var(--ring)]',
                  isActive ? 'bg-accent-weak text-fg' : 'text-muted hover:bg-surface-2 hover:text-fg',
                )}
              >
                <span className={cn('font-mono text-[11px] mt-0.5 shrink-0',
                                    isActive ? 'text-accent' : 'text-subtle')}>
                  {it.mark}
                </span>
                <span className="min-w-0 flex-1">
                  <span className="block text-[13px] font-medium leading-snug">{it.label}</span>
                  {it.hint && <span className="block text-[11.5px] text-subtle leading-snug mt-0.5">{it.hint}</span>}
                </span>
                {it.done && <Check size={13} strokeWidth={2.2} className="text-[var(--success)] mt-0.5 shrink-0" />}
              </button>
              {i < items.length - 1 && (
                <div className="flex justify-center py-0.5" aria-hidden="true">
                  <ChevronDown size={13} strokeWidth={1.8} className="text-subtle" />
                </div>
              )}
            </li>
          )
        })}
      </ol>
    </nav>
  )
}
