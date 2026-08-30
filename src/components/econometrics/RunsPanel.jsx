/* =============================================================================
   ISSEA Time Series Studio — Panneau « Modèles estimés » (P5 / TS-060)
   -----------------------------------------------------------------------------
   Panneau repliable listant les runs de la session (modèle, série, AIC, badge
   d'hypothèses). La COMPARAISON détaillée (test, Diebold-Mariano, classement) a
   lieu à l'étape 7 — on le dit explicitement ici.

   Props :
     - models    : runs de la session (context.models, partagé économétrie/ML)
     - layout    : 'vertical' (colonne étroite, défaut historique) ou
       'horizontal' (pleine largeur, rangée défilante). Le mode horizontal est
       celui des pages de modélisation depuis qu'elles ont perdu leur colonne
       latérale : à 300 px, chaque run était tronqué ; sur toute la largeur, on
       compare enfin les spécifications d'un coup d'œil.
     - footerNote: note de pied de panneau. Par défaut, elle renvoie vers
       l'étape 7 (pertinent en P5/P6) ; la page 7 elle-même passe sa propre note
       (ou null), puisqu'on y EST déjà.
   ========================================================================== */

import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { Layers, ChevronDown } from 'lucide-react'
import { Badge, cn } from '../shared/ui.jsx'
import { asArray, fmtNum, statusTone, hypothesisStatusLabel } from './util.js'

export default function RunsPanel({ models, layout = 'vertical', footerNote = undefined }) {
  const { t } = useTranslation('common')
  const [open, setOpen] = useState(true)
  const runs = asArray(models)
  const horizontal = layout === 'horizontal'
  // `undefined` = note par défaut ; `null` = note volontairement supprimée par
  // l'appelant (la page 7, qui EST déjà l'étape vers laquelle la note renvoie).
  const note = footerNote === undefined ? t('runs.footerNote') : footerNote

  return (
    <div className="rounded-token-md border border-border bg-surface-2 shadow-token-sm overflow-hidden">
      <button onClick={() => setOpen((o) => !o)} className="w-full flex items-center gap-2.5 px-4 py-3 text-left hover:bg-surface transition-colors duration-token">
        <span className="grid place-items-center w-7 h-7 rounded-token bg-surface text-muted shrink-0">
          <Layers size={15} strokeWidth={1.9} />
        </span>
        <div className="min-w-0 flex-1">
          <div className="text-[13px] font-semibold text-fg">{t('runs.title')}</div>
          <div className="text-[11.5px] text-subtle">{t('runs.count', { count: runs.length })}</div>
        </div>
        <ChevronDown size={15} className={cn('text-subtle transition-transform', open && 'rotate-180')} />
      </button>
      {open && (
        <div className="px-3 pb-3 pt-1 border-t border-border">
          {runs.length === 0 ? (
            <p className="text-[12px] text-muted leading-relaxed py-2 px-1">
              {t('runs.empty')}
            </p>
          ) : (
            // La barre de défilement est stylée globalement (index.css) : elle
            // reste visible, ce qui signale qu'il y a d'autres runs à droite.
            <ul className={cn(horizontal ? 'flex gap-3 overflow-x-auto pb-2' : 'space-y-2')}>
              {runs.map((m, i) => (
                <li
                  key={m.run_id || i}
                  className={cn(
                    'rounded-token border border-border bg-surface p-2.5',
                    horizontal && 'shrink-0 min-w-[240px] max-w-[300px]',
                  )}
                >
                  <div className="flex items-center justify-between gap-2">
                    <span className="text-[12.5px] font-medium text-fg truncate">{m.label_fr || m.model_id}</span>
                    {m.multivariate && <Badge tone="info">{t('runs.multivariate')}</Badge>}
                  </div>
                  <div className="text-[11px] text-subtle font-mono mt-0.5 truncate">{m.spec_fr}</div>
                  <div className="flex items-center gap-2 mt-1.5 flex-wrap">
                    <span className={cn('text-[11px] text-muted truncate', horizontal ? 'max-w-[180px]' : 'max-w-[140px]')}>
                      {asArray(m.series).join(', ')}
                    </span>
                    {m.aic != null && isFinite(m.aic) && <span className="text-[11px] font-mono text-subtle">AIC {fmtNum(m.aic, 1)}</span>}
                    {typeof m.hypotheses_status === 'string' && (
                      <Badge tone={statusTone(m.hypotheses_status)}>{hypothesisStatusLabel(m.hypotheses_status)}</Badge>
                    )}
                  </div>
                </li>
              ))}
            </ul>
          )}
          {note && (
            <p className="text-[11px] text-subtle leading-relaxed mt-3 px-1">{note}</p>
          )}
        </div>
      )}
    </div>
  )
}
