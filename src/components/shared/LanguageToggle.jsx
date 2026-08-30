/* =============================================================================
   ISSEA Time Series Studio — LanguageToggle
   -----------------------------------------------------------------------------
   Petit sélecteur FR / EN à deux états, dans l'esprit du bouton de thème
   existant (mêmes gabarits de taille, mêmes tokens de transition). Deux
   variantes de couleur car le bouton vit dans deux habillages différents :
     - "navbar" : fond sombre (--navbar-bg), utilisé par AppTopbar ;
     - "outline": fond clair avec bordure, utilisé par la Navbar vitrine.
   ========================================================================== */

import { useTranslation } from 'react-i18next'
import { useLanguage } from '../../context/LanguageContext.jsx'
import { cn } from './ui.jsx'

const LANGS = ['fr', 'en']

export default function LanguageToggle({ variant = 'navbar', className }) {
  const { lang, setLang } = useLanguage()
  const { t } = useTranslation()

  const wrapperClass =
    variant === 'outline'
      ? 'border border-border text-muted'
      : 'bg-white/10'

  return (
    <div
      role="group"
      aria-label={t('language.group')}
      className={cn(
        'flex items-center h-9 rounded-token p-0.5 text-[11px] font-semibold',
        wrapperClass,
        className,
      )}
      style={variant === 'navbar' ? { color: 'var(--navbar-fg)' } : undefined}
    >
      {LANGS.map((code) => (
        <button
          key={code}
          type="button"
          onClick={() => setLang(code)}
          aria-pressed={lang === code}
          className={cn(
            'px-2 h-full rounded-token uppercase tracking-wide transition-colors duration-token',
            lang === code
              ? variant === 'navbar'
                ? 'bg-white/25'
                : 'bg-surface-2 text-fg'
              : 'opacity-70 hover:opacity-100',
          )}
        >
          {t(`language.${code}`)}
        </button>
      ))}
    </div>
  )
}
