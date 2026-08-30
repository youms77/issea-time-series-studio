import { createContext, useContext, useEffect, useState, useCallback } from 'react'
import i18n from '../i18n/index.js'
import { setApiLang } from '../lib/api.js'

/*
  Gestion de la langue de l'interface (français / anglais).
  - Français par défaut : c'est la langue native du projet.
  - Choix mémorisé dans le navigateur (localStorage) : il persiste d'une visite à l'autre.
  - Calqué sur ThemeContext.jsx (même forme exactement) : STORAGE_KEY dédiée,
    getInitialLang() en repli sûr, useEffect d'application + persistance,
    setLang/toggle en useCallback, hook qui lève hors provider.
  - À chaque changement, TROIS choses sont synchronisées : <html lang>,
    i18next (textes du frontend), et le client API (en-tête Accept-Language,
    pour que le backend R réponde dans la même langue). Les oublier séparément
    laisserait l'interface et les réponses serveur en désaccord.
  - Fonctionne avec le petit script anti-flash de index.html (même clé "issea-lang").

  Utilisation dans un composant :
    const { lang, toggle } = useLanguage()   // lang = 'fr' | 'en'
*/

const STORAGE_KEY = 'issea-lang'
const LanguageContext = createContext(null)

function getInitialLang() {
  if (typeof window === 'undefined') return 'fr'
  try {
    const saved = localStorage.getItem(STORAGE_KEY)
    if (saved === 'fr' || saved === 'en') return saved
  } catch (e) {
    /* localStorage indisponible : on retombe sur le français */
  }
  return 'fr' // français par défaut
}

export function LanguageProvider({ children }) {
  const [lang, setLangState] = useState(getInitialLang)

  // Applique la langue au document + à i18next + au client API, et mémorise le choix.
  useEffect(() => {
    document.documentElement.lang = lang
    i18n.changeLanguage(lang)
    setApiLang(lang)
    try {
      localStorage.setItem(STORAGE_KEY, lang)
    } catch (e) {
      /* écriture impossible : sans gravité */
    }
  }, [lang])

  const setLang = useCallback((next) => {
    setLangState(next === 'en' ? 'en' : 'fr')
  }, [])

  const toggle = useCallback(() => {
    setLangState((l) => (l === 'fr' ? 'en' : 'fr'))
  }, [])

  const value = { lang, isEnglish: lang === 'en', toggle, setLang }

  return <LanguageContext.Provider value={value}>{children}</LanguageContext.Provider>
}

export function useLanguage() {
  const ctx = useContext(LanguageContext)
  if (!ctx) {
    throw new Error('useLanguage doit être utilisé à l’intérieur de <LanguageProvider>.')
  }
  return ctx
}
