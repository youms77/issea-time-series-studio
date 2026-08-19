/* =============================================================================
   ISSEA Time Series Studio — Appel à l'action (site vitrine)
   ========================================================================== */

import { Link } from 'react-router-dom'
import { ArrowRight } from 'lucide-react'
import { useSession } from '../../context/SessionContext.jsx'

export default function CTA() {
  const { isAuthenticated } = useSession()
  const startTo = isAuthenticated ? '/import' : '/login'

  return (
    <section className="relative py-20 lg:py-24 border-b border-border bg-canvas">
      <div className="max-w-[1200px] mx-auto px-5 lg:px-8">
        <div className="relative overflow-hidden rounded-token-lg border border-border bg-surface p-8 lg:p-14 shadow-token-sm">
          <div
            aria-hidden
            className="absolute -top-24 -right-16 w-[360px] h-[360px] blur-3xl pointer-events-none"
            style={{ background: 'radial-gradient(circle, var(--accent-weak), transparent 70%)' }}
          />

          <div className="relative max-w-2xl">
            <div className="eyebrow mb-3">Prêt à commencer ?</div>
            <h2 className="text-[28px] lg:text-[40px] font-semibold leading-[1.08] tracking-[-0.02em] text-fg">
              Importez votre première série. Le parcours vous guide.
            </h2>
            <p className="mt-4 text-[15px] text-muted leading-relaxed">
              Aucune installation, aucun code. Chargez un fichier et laissez la plateforme vous
              accompagner, étape par étape, jusqu'au rapport final.
            </p>

            <div className="mt-8 flex flex-wrap items-center gap-3">
              <Link
                to={startTo}
                className="group inline-flex items-center gap-2 h-11 px-5 rounded-token text-[14px] font-medium bg-accent text-accent-fg shadow-token-sm hover:bg-accent-hover transition-colors duration-token active:scale-[0.98]"
              >
                Commencer une analyse
                <ArrowRight size={16} strokeWidth={2} className="transition-transform group-hover:translate-x-0.5" />
              </Link>
              <Link
                to="/about"
                className="inline-flex items-center gap-1.5 h-11 px-4 text-[14px] font-medium text-muted hover:text-fg transition-colors duration-token"
              >
                En savoir plus
                <ArrowRight size={15} strokeWidth={2} />
              </Link>
            </div>
          </div>
        </div>
      </div>
    </section>
  )
}
