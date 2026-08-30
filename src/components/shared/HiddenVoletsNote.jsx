/* =============================================================================
   ISSEA Time Series Studio — Mention des volets retirés d'un sous-parcours
   -----------------------------------------------------------------------------
   Quand un volet est sans objet pour le jeu de données (la saisonnalité d'une
   série annuelle, les effets de calendrier hors mensuel/trimestriel), il est
   RETIRÉ du sous-parcours : l'utilisateur n'a pas à cliquer « Continuer » sur une
   page qui n'a rien à lui montrer.

   Mais l'application enseigne : ne rien dire laisserait croire que la question a
   été oubliée, ou qu'elle n'existe pas. D'où cette ligne, discrète et repliée par
   défaut. Une carte d'alerte reviendrait à chaque visite et userait le signal là
   où il compte (les vrais avertissements).
   ========================================================================== */

import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { CircleSlash, ChevronDown } from 'lucide-react'
import { cn } from './ui.jsx'

export default function HiddenVoletsNote({ hidden }) {
  const { t } = useTranslation()
  const [open, setOpen] = useState(false)
  if (!hidden || hidden.length === 0) return null

  const names = hidden.map((h) => h.label).join(', ')
  return (
    <div className="-mt-2 mb-5">
      <button
        type="button"
        onClick={() => setOpen((o) => !o)}
        aria-expanded={open}
        className="inline-flex items-center gap-1.5 text-[12px] text-subtle hover:text-muted transition-colors duration-token focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[var(--ring)] rounded-token px-1 -mx-1"
      >
        <CircleSlash size={13} strokeWidth={1.8} className="shrink-0" />
        <span>
          {hidden.length > 1 ? t('hiddenVolets.manyLabel') : t('hiddenVolets.oneLabel')}
          {' : '}
          {names}
        </span>
        <ChevronDown
          size={13}
          strokeWidth={2}
          className={cn('shrink-0 transition-transform duration-token', open && 'rotate-180')}
        />
      </button>
      {open && (
        <div className="mt-2 pl-5 space-y-1.5 max-w-[68ch]">
          {hidden.map((h) => (
            <p key={h.id} className="text-[12.5px] text-muted leading-relaxed">
              <span className="text-fg font-medium">{h.label} : </span>
              {h.reason_fr}
            </p>
          ))}
          <p className="text-[12px] text-subtle">
            {t('hiddenVolets.reportNote')}
          </p>
        </div>
      )}
    </div>
  )
}
