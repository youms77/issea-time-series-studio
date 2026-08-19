/* =============================================================================
   ISSEA Time Series Studio — Définition du PARCOURS (source de vérité)
   -----------------------------------------------------------------------------
   L'ADN de cette application est un PARCOURS GUIDÉ de 9 étapes (pas des modules
   indépendants). Chaque étape porte :
     - id          : identifiant stable (clé du contexte / de l'API)
     - route       : chemin React Router
     - num         : numéro affiché dans le stepper
     - label       : intitulé court (français)
     - question    : la QUESTION SCIENTIFIQUE de l'étape (affichée en exergue)
     - icon        : icône Lucide (bibliothèque unique)
     - prereq      : message français expliquant le prérequis manquant quand
                     l'étape est verrouillée (affiché en info-bulle du stepper)
     - hasContext  : le bandeau « Mémoire d'analyse » est affiché sur cette étape
                     (étapes 3 → 9, cf. TS-010)

   Les états d'étape (locked / available / in_progress / done) NE vivent pas ici :
   ils sont calculés côté backend (GET /api/journey/{sid}) et gérés par
   JourneyContext, qui retombe sur un état par défaut sûr quand le backend
   n'est pas encore joignable.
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

/* `questionPlural` : la question scientifique change quand plusieurs séries sont
   retenues. Analyser trois variables ensemble n'est pas répéter trois fois la
   même analyse, et l'intitulé de l'étape doit le refléter. Les pages passent le
   nombre de séries à `stepQuestion()`. */
export const JOURNEY_STEPS = [
  {
    id: 'import',
    route: '/import',
    num: 1,
    label: 'Importation',
    question: 'Quelles données vais-je analyser ?',
    icon: Upload,
    prereq: 'Connectez-vous pour démarrer une analyse.',
    hasContext: false,
  },
  {
    id: 'explore',
    route: '/explore',
    num: 2,
    label: 'Exploration',
    question: 'Que raconte cette série ?',
    questionPlural: 'Que racontent ces séries, et bougent-elles ensemble ?',
    icon: LineChart,
    prereq: 'Importez d’abord des données.',
    hasContext: false,
  },
  {
    id: 'prepare',
    route: '/prepare',
    num: 3,
    label: 'Préparation',
    question: 'Quels problèmes dois-je corriger ?',
    questionPlural: 'Quels problèmes dois-je corriger, sur chaque série et sur le système ?',
    icon: Wrench,
    prereq: 'Passez d’abord par l’étape Exploration.',
    hasContext: true,
  },
  {
    id: 'stationarity',
    route: '/stationarity',
    num: 4,
    label: 'Stationnarisation',
    question:
      'Quelle est la nature de cette série, et comment la rendre compatible avec les modèles ?',
    questionPlural:
      'Quelle est la nature de ces séries, et que leur système autorise-t-il comme modèle ?',
    icon: Waves,
    prereq: 'Passez d’abord par l’étape Préparation.',
    hasContext: true,
  },
  {
    id: 'econometrics',
    route: '/econometrics',
    num: 5,
    label: 'Modélisation économétrique',
    question: 'Quel modèle est le plus adapté ?',
    icon: FunctionSquare,
    prereq: 'Posez d’abord un verdict de stationnarité (ou assumez-le).',
    hasContext: true,
  },
  {
    id: 'ml',
    route: '/ml',
    num: 6,
    label: 'Machine Learning',
    question: 'Un modèle algorithmique fait-il mieux ?',
    icon: Brain,
    prereq: 'Posez d’abord un verdict de stationnarité (ou assumez-le).',
    hasContext: true,
  },
  {
    id: 'forecast',
    route: '/forecast',
    num: 7,
    label: 'Prévision & Comparaison',
    question: 'Puis-je faire confiance à ces modèles, et que va-t-il probablement se passer ?',
    icon: TrendingUp,
    prereq: 'Estimez au moins un modèle (étape 5 ou 6).',
    hasContext: true,
  },
  {
    id: 'dynamics',
    route: '/dynamics',
    num: 8,
    label: 'Analyse dynamique',
    question: 'Comment les variables interagissent-elles dans le temps ?',
    icon: Network,
    prereq: 'Estimez un modèle multivarié (VAR ou VECM).',
    hasContext: true,
  },
  {
    id: 'report',
    route: '/report',
    num: 9,
    label: 'Rapport',
    question: 'Comment restituer honnêtement ce que j’ai trouvé ?',
    icon: FileText,
    prereq: 'Terminez au moins l’étape Exploration.',
    hasContext: true,
  },
]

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
