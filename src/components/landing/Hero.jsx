/* =============================================================================
   ISSEA Time Series Studio — Hero (site vitrine)
   -----------------------------------------------------------------------------
   Promesse (TS-000) : mener l'étude complète d'une série temporelle, sans code,
   en comprenant chaque décision méthodologique.
   ========================================================================== */

import { motion } from 'framer-motion'
import { Link } from 'react-router-dom'
import { ArrowRight, Sparkles } from 'lucide-react'
import { useSession } from '../../context/SessionContext.jsx'

const STEPS = ['Import', 'Exploration', 'Préparation', 'Stationnarité', 'Modélisation', 'Prévision', 'Rapport']

export default function Hero() {
  const { isAuthenticated } = useSession()
  const startTo = isAuthenticated ? '/import' : '/login'

  return (
    <section className="relative overflow-hidden border-b border-border bg-canvas">
      <div className="absolute inset-0 bg-grid opacity-60 pointer-events-none" />
      {/* Photographie de l'institut. Elle n'apparaît qu'à partir de `md` : sous
          cette largeur, le texte occupe toute la colonne et l'image ne ferait
          que nuire à la lisibilité. C'est le masque horizontal de `.bg-issea`
          qui l'efface à gauche, sous le titre. */}
      <div aria-hidden className="bg-issea pointer-events-none absolute inset-0 hidden md:block" />
      <div
        aria-hidden
        className="absolute -top-32 left-1/2 -translate-x-1/2 w-[720px] h-[420px] pointer-events-none blur-3xl"
        style={{ background: 'radial-gradient(ellipse at center, var(--accent-weak), transparent 70%)' }}
      />

      <div className="relative max-w-[1200px] mx-auto px-5 lg:px-8 pt-20 pb-24 lg:pt-28 lg:pb-28">
        <motion.div
          initial={{ opacity: 0, y: 8 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.4 }}
          className="inline-flex items-center gap-2 rounded-full border border-border bg-surface px-3 py-1 shadow-token-sm mb-8"
        >
          <span className="w-1.5 h-1.5 rounded-full bg-accent" />
          <span className="eyebrow">Analyse & prévision de séries temporelles · ISSEA</span>
        </motion.div>

        <motion.h1
          initial={{ opacity: 0, y: 14 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.5, delay: 0.05 }}
          className="max-w-3xl text-[38px] sm:text-[52px] lg:text-[60px] font-semibold leading-[1.06] tracking-[-0.02em] text-fg"
        >
          L'étude complète d'une série temporelle, sans écrire de code,{' '}
          <span className="relative inline-block text-accent">
            en comprenant
            <svg className="absolute -bottom-1 left-0 w-full" viewBox="0 0 300 8" preserveAspectRatio="none" fill="none">
              <path d="M2 5 Q 75 1, 150 4 T 298 3" stroke="var(--accent)" strokeWidth="2" strokeLinecap="round" fill="none" opacity="0.5" />
            </svg>
          </span>{' '}
          chaque décision.
        </motion.h1>

        <motion.p
          initial={{ opacity: 0, y: 14 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.5, delay: 0.12 }}
          className="mt-6 max-w-xl text-[16px] lg:text-[17px] leading-relaxed text-muted"
        >
          Un parcours guidé en 9 étapes, de l'import au rapport. La plateforme ne se contente pas
          de produire des modèles :{' '}
          <span className="text-fg">elle accompagne le raisonnement scientifique qui y conduit.</span>
        </motion.p>

        <motion.div
          initial={{ opacity: 0, y: 14 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.5, delay: 0.18 }}
          className="mt-8 flex flex-wrap items-center gap-3"
        >
          <Link
            to={startTo}
            className="group inline-flex items-center gap-2 h-11 px-5 rounded-token text-[14px] font-medium bg-accent text-accent-fg shadow-token-sm hover:bg-accent-hover transition-colors duration-token active:scale-[0.98]"
          >
            Commencer une analyse
            <ArrowRight size={16} strokeWidth={2} className="transition-transform group-hover:translate-x-0.5" />
          </Link>
          <a
            href="#parcours"
            className="inline-flex items-center gap-2 h-11 px-5 rounded-token text-[14px] font-medium border border-border bg-surface text-fg hover:bg-surface-2 hover:border-border-strong shadow-token-sm transition-colors duration-token"
          >
            <Sparkles size={15} strokeWidth={1.75} className="text-accent" />
            Découvrir le parcours
          </a>
        </motion.div>

        <motion.div
          initial={{ opacity: 0 }}
          animate={{ opacity: 1 }}
          transition={{ duration: 0.5, delay: 0.28 }}
          className="mt-14 flex flex-wrap items-center gap-x-2 gap-y-2 font-mono text-[12px] text-subtle"
        >
          {STEPS.map((s, i) => (
            <span key={s} className="inline-flex items-center gap-2">
              <span className="text-muted">{String(i + 1).padStart(2, '0')}</span>
              <span className="text-fg">{s}</span>
              {i < STEPS.length - 1 && <span className="mx-1 text-subtle">→</span>}
            </span>
          ))}
        </motion.div>
      </div>
    </section>
  )
}
