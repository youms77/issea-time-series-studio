/* =============================================================================
   ISSEA Time Series Studio — Utilitaires Modélisation (frontend)
   -----------------------------------------------------------------------------
   Normalisation défensive des champs backend (piège jsonlite auto_unbox : un
   tableau de longueur 1 est réduit en objet/scalaire ; un NULL R devient {}) et
   formatage numérique en français. Ne JAMAIS présumer array/objet sur un champ
   backend — normaliser systématiquement (leçon P3).
   ========================================================================== */

// asArray vit désormais dans src/lib/normalize.js : le piège qu'il corrige
// touche TOUTE l'application, pas seulement la modélisation. Ré-exporté ici
// pour ne pas casser les nombreux imports existants.
export { asArray, hasItems } from '../../lib/normalize.js'

// I18N : ce fichier n'est pas un composant, il ne peut donc pas appeler le hook
// `useTranslation`. On importe l'instance i18next directement et on résout à
// CHAQUE appel — même patron que journey.js et verdicts.js. Un objet de libellés
// figé au chargement du module resterait dans la langue du premier rendu.
import i18n from '../../i18n/index.js'

export function fmtNum(x, d = 4) {
  if (x == null || typeof x !== 'number' || !isFinite(x)) return '—'
  const locale = i18n.language === 'en' ? 'en-US' : 'fr-FR'
  return x.toLocaleString(locale, { maximumFractionDigits: d })
}

export function fmtP(p) {
  if (p == null || typeof p !== 'number' || !isFinite(p)) return '—'
  if (p < 0.001) return p.toExponential(2)
  return p.toFixed(3)
}

/* Badge de statut d'hypothèses (satisfaites / réserves / violées).
   Ces chaînes sont des ENUMS du backend : jamais traduites, seul leur libellé
   affiché change de langue (voir hypothesisStatusLabel). */
export function statusTone(status) {
  if (status === 'satisfaites') return 'success'
  if (status === 'violées') return 'danger'
  if (status === 'réserves') return 'warning'
  return 'neutral'
}

const STATUS_KEYS = {
  satisfaites: 'hypotheses.statusSatisfied',
  'violées': 'hypotheses.statusViolated',
  'réserves': 'hypotheses.statusReservations',
}

/** Libellé affiché du statut GLOBAL d'hypothèses. */
export function hypothesisStatusLabel(status) {
  const k = STATUS_KEYS[status]
  return k ? i18n.t(`econometrics:${k}`) : status
}

/* Badge d'une hypothèse PRISE UNE À UNE (ok / à confirmer / réserve / violée /
   non testée). Le singulier n'est pas un détail de vocabulaire : le statut global
   agrège quatre questions distinctes, les badges par hypothèse les séparent.
   « à confirmer » signale un rejet dont la contre-épreuve n'a pas été demandée :
   il porte le ton d'alerte, pas celui d'un verdict rendu. */
export function hypothesisTone(status) {
  if (status === 'ok') return 'success'
  if (status === 'violée') return 'danger'
  if (status === 'réserve' || status === 'à confirmer') return 'warning'
  return 'neutral'
}

const SINGLE_STATUS_KEYS = {
  ok: 'hypotheses.singleOk',
  'violée': 'hypotheses.singleViolated',
  'réserve': 'hypotheses.singleReservation',
  'à confirmer': 'hypotheses.singleToConfirm',
  'non testée': 'hypotheses.singleNotTested',
}

/** Libellé affiché du statut d'UNE hypothèse. */
export function hypothesisStatusOneLabel(status) {
  const k = SINGLE_STATUS_KEYS[status]
  return k ? i18n.t(`econometrics:${k}`) : status
}

const HYPOTHESIS_KEYS = {
  autocorrelation: 'hypotheses.autocorrelation',
  normalite: 'hypotheses.normality',
  homoscedasticite: 'hypotheses.homoscedasticity',
  stabilite: 'hypotheses.stability',
}

/** Libellé affiché d'une hypothèse, résolu à chaque appel (jamais figé). */
export function hypothesisLabel(id) {
  const k = HYPOTHESIS_KEYS[id]
  return k ? i18n.t(`econometrics:${k}`) : id
}
