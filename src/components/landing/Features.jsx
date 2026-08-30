/* =============================================================================
   ISSEA Time Series Studio — Section « Principes » (site vitrine)
   -----------------------------------------------------------------------------
   Ce qui distingue la plateforme (TS-000) : mémoire d'analyse, test verrouillé,
   pédagogie active, garde-fous méthodologiques.
   ========================================================================== */

import { useTranslation } from 'react-i18next'
import { Brain, Lock, GraduationCap, ShieldCheck } from 'lucide-react'

const PRINCIPLE_KEYS = [
  { icon: Brain, key: 'memory' },
  { icon: Lock, key: 'lockedTest' },
  { icon: GraduationCap, key: 'pedagogy' },
  { icon: ShieldCheck, key: 'guardrails' },
]

export default function Features() {
  const { t } = useTranslation('home')
  return (
    <section id="principes" className="relative py-20 lg:py-28 border-b border-border bg-canvas">
      <div className="max-w-[1200px] mx-auto px-5 lg:px-8">
        <div className="max-w-2xl mb-12">
          <div className="eyebrow mb-3">{t('features.eyebrow')}</div>
          <h2 className="text-[28px] lg:text-[36px] font-semibold leading-tight tracking-[-0.02em] text-fg">
            {t('features.title')}
          </h2>
        </div>

        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
          {PRINCIPLE_KEYS.map((f) => {
            const Icon = f.icon
            return (
              <div key={f.key} className="rounded-token-md border border-border bg-surface p-5 shadow-token-sm">
                <span className="grid place-items-center w-10 h-10 rounded-token mb-4 bg-accent-weak text-accent">
                  <Icon size={19} strokeWidth={1.75} />
                </span>
                <h3 className="text-[16px] font-semibold tracking-tight text-fg mb-1.5">
                  {t(`features.principles.${f.key}.title`)}
                </h3>
                <p className="text-[13px] text-muted leading-relaxed">
                  {t(`features.principles.${f.key}.copy`)}
                </p>
              </div>
            )
          })}
        </div>

        {/* Credo méthodologique */}
        <figure className="mt-16 lg:mt-20 rounded-token-md border border-border bg-surface-2 p-8 lg:p-10">
          <blockquote className="text-[20px] lg:text-[26px] font-medium leading-snug tracking-tight text-fg max-w-3xl">
            {t('features.quote')}
          </blockquote>
          <figcaption className="mt-4 text-[13px] text-muted">{t('features.quoteAuthor')}</figcaption>
        </figure>
      </div>
    </section>
  )
}
