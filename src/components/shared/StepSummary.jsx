/* =============================================================================
   ISSEA Time Series Studio — StepSummary (résumé de fin d'étape)
   -----------------------------------------------------------------------------
   Réceptacle du résumé automatique de fin d'étape :
     - findings  : liste de constats [{ text, tone? }]
     - rationale : justification méthodologique (texte français)

   Tant que l'étape n'a rien produit (findings vide), affiche un état d'attente
   sobre. Aucun constat n'est inventé : le contenu vient toujours d'un calcul.
   ========================================================================== */

import { useTranslation } from 'react-i18next'
import { ClipboardList, Check, Info, AlertTriangle } from 'lucide-react'
import { cn } from './ui.jsx'

const TONE_ICON = {
  neutral: { Icon: Check, color: 'var(--success)' },
  info: { Icon: Info, color: 'var(--info)' },
  warning: { Icon: AlertTriangle, color: 'var(--warning)' },
}

export default function StepSummary({ title = null, findings = [], rationale = null }) {
  const { t } = useTranslation('common')
  const hasContent = (findings && findings.length > 0) || rationale

  return (
    <section className="rounded-token-md border border-border bg-surface shadow-token-sm">
      <header className="flex items-center gap-2.5 px-5 py-3.5 border-b border-border">
        <span className="grid place-items-center w-7 h-7 rounded-token bg-surface-2 text-muted">
          <ClipboardList size={15} strokeWidth={1.9} />
        </span>
        <h3 className="text-[14px] font-semibold text-fg">{title ?? t('stepSummary.title')}</h3>
      </header>

      <div className="p-5">
        {!hasContent ? (
          <p className="text-[13px] text-muted leading-relaxed">
            {t('stepSummary.waiting')}
          </p>
        ) : (
          <>
            {findings.length > 0 && (
              <ul className="space-y-2.5">
                {findings.map((f, i) => {
                  const { Icon, color } = TONE_ICON[f.tone] || TONE_ICON.neutral
                  return (
                    <li key={i} className="flex items-start gap-2.5 text-[13px] text-fg leading-relaxed">
                      <Icon size={15} strokeWidth={2} style={{ color, marginTop: 1, flexShrink: 0 }} />
                      <span>{f.text}</span>
                    </li>
                  )
                })}
              </ul>
            )}
            {rationale && (
              <div className={cn('text-[13px] text-muted leading-relaxed', findings.length > 0 && 'mt-4 pt-4 border-t border-border')}>
                <div className="eyebrow mb-1.5">{t('stepSummary.rationaleEyebrow')}</div>
                {rationale}
              </div>
            )}
          </>
        )}
      </div>
    </section>
  )
}
