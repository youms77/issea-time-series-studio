/* =============================================================================
   ISSEA Time Series Studio — Éditeur d'ordre de Cholesky (P8 / TS-090)
   -----------------------------------------------------------------------------
   L'ordre des variables est l'HYPOTHÈSE D'IDENTIFICATION du système : le
   modifier ré-estime le modèle et change les réponses orthogonalisées. Il ne
   s'agit donc pas d'un réglage cosmétique, d'où le libellé explicite des deux
   extrémités (« ne réagit dans la période à aucune autre » / « réagit à toutes »).

   Glisser-déposer natif (HTML5, aucune dépendance ajoutée) DOUBLÉ de boutons
   monter/descendre : le glisser-déposer seul serait inutilisable au clavier et
   sur écran tactile (DoD : focus clavier).
   ========================================================================== */

import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { GripVertical, ChevronUp, ChevronDown, RotateCcw } from 'lucide-react'
import { Button, cn } from '../shared/ui.jsx'

export default function OrderEditor({ order = [], labels = {}, defaultOrder = [], onChange, disabled = false }) {
  const { t } = useTranslation('dynamics')
  const [dragIdx, setDragIdx] = useState(null)
  const [overIdx, setOverIdx] = useState(null)

  const move = (from, to) => {
    if (to < 0 || to >= order.length || from === to) return
    const next = [...order]
    const [item] = next.splice(from, 1)
    next.splice(to, 0, item)
    onChange(next)
  }

  const isDefault = order.length === defaultOrder.length &&
    order.every((s, i) => s === defaultOrder[i])

  return (
    <div className="space-y-2">
      <div className="flex items-center justify-between gap-2">
        <p className="text-[12px] text-muted leading-snug">{t('order.explain')}</p>
        {!isDefault && (
          <Button variant="ghost" size="sm" icon={RotateCcw} disabled={disabled}
                  onClick={() => onChange([...defaultOrder])}>
            {t('order.reset')}
          </Button>
        )}
      </div>

      <ul className="space-y-1.5">
        {order.map((s, i) => (
          <li
            key={s}
            draggable={!disabled}
            onDragStart={() => setDragIdx(i)}
            onDragEnter={() => setOverIdx(i)}
            onDragOver={(e) => e.preventDefault()}
            onDragEnd={() => { setDragIdx(null); setOverIdx(null) }}
            onDrop={(e) => {
              e.preventDefault()
              if (dragIdx != null) move(dragIdx, i)
              setDragIdx(null); setOverIdx(null)
            }}
            className={cn(
              'flex items-center gap-2 rounded-token border bg-surface px-2.5 py-2',
              'transition-colors duration-token',
              disabled ? 'opacity-50' : 'cursor-grab active:cursor-grabbing',
              overIdx === i && dragIdx !== null && dragIdx !== i
                ? 'border-accent bg-accent-weak'
                : 'border-border',
            )}
          >
            <GripVertical size={14} strokeWidth={1.8} className="text-subtle shrink-0" aria-hidden="true" />
            <span className="font-mono text-[11px] text-subtle shrink-0">{i + 1}</span>
            <span className="text-[13px] text-fg flex-1 min-w-0 truncate">{labels[s] || s}</span>
            <span className="flex gap-0.5 shrink-0">
              <button
                type="button" disabled={disabled || i === 0} onClick={() => move(i, i - 1)}
                aria-label={t('order.moveUp', { name: labels[s] || s })}
                className={cn('p-1 rounded-token text-subtle hover:text-fg hover:bg-surface-2',
                              'disabled:opacity-30 disabled:hover:bg-transparent',
                              'focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[var(--ring)]')}
              >
                <ChevronUp size={13} strokeWidth={2} />
              </button>
              <button
                type="button" disabled={disabled || i === order.length - 1} onClick={() => move(i, i + 1)}
                aria-label={t('order.moveDown', { name: labels[s] || s })}
                className={cn('p-1 rounded-token text-subtle hover:text-fg hover:bg-surface-2',
                              'disabled:opacity-30 disabled:hover:bg-transparent',
                              'focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[var(--ring)]')}
              >
                <ChevronDown size={13} strokeWidth={2} />
              </button>
            </span>
          </li>
        ))}
      </ul>

      <dl className="text-[11.5px] text-subtle leading-snug space-y-0.5 pt-1">
        <div className="flex gap-1.5">
          <dt className="font-mono shrink-0">1.</dt>
          <dd>{t('order.firstNote', { name: labels[order[0]] || order[0] })}</dd>
        </div>
        <div className="flex gap-1.5">
          <dt className="font-mono shrink-0">{order.length}.</dt>
          <dd>{t('order.lastNote', { name: labels[order[order.length - 1]] || order[order.length - 1] })}</dd>
        </div>
      </dl>
    </div>
  )
}
