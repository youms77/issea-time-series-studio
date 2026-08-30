/* =============================================================================
   ISSEA Time Series Studio — Définition du PARCOURS (source de vérité)
   -----------------------------------------------------------------------------
   L'ADN de cette application est un PARCOURS GUIDÉ de 9 étapes (pas des modules
   indépendants). Chaque étape porte :
     - id          : identifiant stable (clé du contexte / de l'API / du
                     dictionnaire i18n src/i18n/{fr,en}/journey.json)
     - route       : chemin React Router
     - num         : numéro affiché dans le stepper
     - label       : intitulé court, TRADUIT (accesseur, voir plus bas)
     - question    : la QUESTION SCIENTIFIQUE de l'étape (affichée en exergue), TRADUITE
     - icon        : icône Lucide (bibliothèque unique)
     - prereq      : message expliquant le prérequis manquant quand l'étape est
                     verrouillée (affiché en info-bulle du stepper), TRADUIT
     - hasContext  : le bandeau « Mémoire d'analyse » est affiché sur cette étape
                     (étapes 3 → 9, cf. TS-010)

   Les états d'étape (locked / available / in_progress / done) NE vivent pas ici :
   ils sont calculés côté backend (GET /api/journey/{sid}) et gérés par
   JourneyContext, qui retombe sur un état par défaut sûr quand le backend
   n'est pas encore joignable.

   I18N — POURQUOI DES ACCESSEURS (get) ET NON DES CHAMPS LITTÉRAUX :
   JOURNEY_STEPS est un tableau construit UNE SEULE FOIS au chargement du
   module. Si `label`/`question`/`prereq` étaient de simples chaînes, elles
   figeraient la langue active au moment de cet import (généralement avant
   même le montage de <LanguageProvider>). En les déclarant comme des
   accesseurs qui appellent i18n.t() à CHAQUE lecture, `step.label` renvoie
   toujours le texte de la langue courante — sans qu'aucun des ~10 composants
   qui lisent ces champs (JourneyStepper, AppTopbar, StepScaffold, les 9 pages
   d'étape…) n'ait besoin d'être modifié : une bascule de langue change l'état
   de LanguageProvider, qui re-rend tout l'arbre sous lui, et chaque accès à
   step.label lit alors i18n.t() à nouveau.
   ========================================================================== */

import {
  Upload,
  LineChart,
  Wrench,
  Waves,
  FunctionSquare,
  Brain,
  TrendingUp,
  Network,
  FileText,
} from 'lucide-react'
import i18n from '../i18n/index.js'

const ICONS = {
  import: Upload,
  explore: LineChart,
  prepare: Wrench,
  stationarity: Waves,
  econometrics: FunctionSquare,
  ml: Brain,
  forecast: TrendingUp,
  dynamics: Network,
  report: FileText,
}

const STEP_DEFS = [
  { id: 'import', route: '/import', num: 1, hasContext: false },
  { id: 'explore', route: '/explore', num: 2, hasContext: false },
  { id: 'prepare', route: '/prepare', num: 3, hasContext: true },
  { id: 'stationarity', route: '/stationarity', num: 4, hasContext: true },
  { id: 'econometrics', route: '/econometrics', num: 5, hasContext: true },
  { id: 'ml', route: '/ml', num: 6, hasContext: true },
  { id: 'forecast', route: '/forecast', num: 7, hasContext: true },
  { id: 'dynamics', route: '/dynamics', num: 8, hasContext: true },
  { id: 'report', route: '/report', num: 9, hasContext: true },
]

/* `questionPlural` : la question scientifique change quand plusieurs séries sont
   retenues. Analyser trois variables ensemble n'est pas répéter trois fois la
   même analyse, et l'intitulé de l'étape doit le refléter. Les pages passent le
   nombre de séries à `stepQuestion()`. */
export const JOURNEY_STEPS = STEP_DEFS.map((def) => ({
  id: def.id,
  route: def.route,
  num: def.num,
  icon: ICONS[def.id],
  hasContext: def.hasContext,
  get label() {
    return i18n.t(`journey:steps.${def.id}.label`)
  },
  get question() {
    return i18n.t(`journey:steps.${def.id}.question`)
  },
  get questionPlural() {
    // exists() évite de faire retomber i18next sur le singulier (comportement
    // par défaut d'une clé manquante) quand on a explicitement besoin de savoir
    // si UNE VARIANTE plurielle existe pour cette étape (stepQuestion() ci-dessous).
    const key = `journey:steps.${def.id}.questionPlural`
    return i18n.exists(key) ? i18n.t(key) : undefined
  },
  get prereq() {
    return i18n.t(`journey:steps.${def.id}.prereq`)
  },
}))

/** Les 4 états possibles d'une étape (miroir du backend). */
export const STEP_STATES = ['locked', 'available', 'in_progress', 'done']

/** Question de l'étape, au singulier ou au pluriel selon le nombre de séries. */
export function stepQuestion(step, nSeries) {
  if (!step) return ''
  return nSeries >= 2 && step.questionPlural ? step.questionPlural : step.question
}

/** Retrouve la définition d'étape correspondant à un chemin. */
export function findStepByPath(pathname) {
  return JOURNEY_STEPS.find(
    (s) => pathname === s.route || pathname.startsWith(s.route + '/'),
  )
}

/** Retrouve une étape par son id. */
export function findStepById(id) {
  return JOURNEY_STEPS.find((s) => s.id === id)
}
