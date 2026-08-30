/* =============================================================================
   ISSEA Time Series Studio — Initialisation i18next
   -----------------------------------------------------------------------------
   Dictionnaires chargés en modules statiques (pas de backend HTTP i18next) :
   un fichier JSON par ESPACE DE NOMS et par langue, dans src/i18n/<lang>/*.json.
   Espaces de noms actuels (T0 + T1 : socle, navigation, vitrine, authentification) :
     - common   : chrome partagé (barres de navigation, sidebar, bascules)
     - auth     : connexion / inscription
     - home     : site vitrine (Hero, Journey, Features, Stats, CTA, Footer)
     - journey  : les 9 étapes du parcours (label/question/prérequis)
     - verdicts : libellés des verdicts de stationnarité
   Chaque lot suivant (T2…) ajoute son propre espace de noms.

   La langue initiale est lue ici, AVANT le montage de React, pour que la
   première image déjà rendue soit dans la bonne langue (pas de flash FR→EN).
   La même clé "issea-lang" est utilisée par LanguageContext (source de vérité
   après montage) et par le script anti-flash de index.html.
   ========================================================================== */

import i18n from 'i18next'
import { initReactI18next } from 'react-i18next'

import commonFr from './fr/common.json'
import commonEn from './en/common.json'
import authFr from './fr/auth.json'
import authEn from './en/auth.json'
import homeFr from './fr/home.json'
import homeEn from './en/home.json'
import journeyFr from './fr/journey.json'
import journeyEn from './en/journey.json'
import verdictsFr from './fr/verdicts.json'
import verdictsEn from './en/verdicts.json'
import aboutFr from './fr/about.json'
import aboutEn from './en/about.json'
import importFr from './fr/import.json'
import importEn from './en/import.json'
import exploreFr from './fr/explore.json'
import exploreEn from './en/explore.json'
import prepareFr from './fr/prepare.json'
import prepareEn from './en/prepare.json'
import stationarityFr from './fr/stationarity.json'
import stationarityEn from './en/stationarity.json'
import econometricsFr from './fr/econometrics.json'
import econometricsEn from './en/econometrics.json'
import mlFr from './fr/ml.json'
import mlEn from './en/ml.json'
import forecastFr from './fr/forecast.json'
import forecastEn from './en/forecast.json'
import dynamicsFr from './fr/dynamics.json'
import dynamicsEn from './en/dynamics.json'
import reportFr from './fr/report.json'
import reportEn from './en/report.json'
import aiFr from './fr/ai.json'
import aiEn from './en/ai.json'

const STORAGE_KEY = 'issea-lang'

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

i18n.use(initReactI18next).init({
  resources: {
    fr: { common: commonFr, auth: authFr, home: homeFr, journey: journeyFr, verdicts: verdictsFr, about: aboutFr, import: importFr, explore: exploreFr, prepare: prepareFr, stationarity: stationarityFr, econometrics: econometricsFr, ml: mlFr, forecast: forecastFr, dynamics: dynamicsFr, report: reportFr, ai: aiFr },
    en: { common: commonEn, auth: authEn, home: homeEn, journey: journeyEn, verdicts: verdictsEn, about: aboutEn, import: importEn, explore: exploreEn, prepare: prepareEn, stationarity: stationarityEn, econometrics: econometricsEn, ml: mlEn, forecast: forecastEn, dynamics: dynamicsEn, report: reportEn, ai: aiEn },
  },
  lng: getInitialLang(),
  fallbackLng: 'fr', // une clé absente en anglais retombe sur le français, jamais sur la clé brute
  ns: ['common', 'auth', 'home', 'journey', 'verdicts', 'about', 'import', 'explore', 'prepare', 'stationarity', 'econometrics', 'ml', 'forecast', 'dynamics', 'report', 'ai'],
  defaultNS: 'common',
  interpolation: { escapeValue: false }, // React échappe déjà le JSX
  returnEmptyString: false,
})

export default i18n
