/* =============================================================================
   ISSEA Time Series Studio — Libellés traduits des verdicts de stationnarité
   -----------------------------------------------------------------------------
   Le backend range un ENUM dans `context.stationarity[série].verdict`
   (`stationnaire`, `stationnaire_tendance`, `a_revoir`, `non_stationnaire`,
   `assumé stationnaire`). Trois cartes l'affichaient jusqu'ici telle quelle :
   l'utilisateur lisait « a_revoir », avec le tiret bas, dans un tableau par
   ailleurs entièrement rédigé en français.

   Une seule fonction ici, et pas une par carte : trois traductions parallèles du
   même enum finissent par diverger, et c'est toujours la moins visible qui reste
   en retard d'un verdict.

   I18N : verdictFr() est appelée à chaque rendu (jamais mise en cache), donc
   elle lit toujours i18n.t() dans la langue active — aucun composant appelant
   n'a besoin d'être modifié pour la bascule FR/EN. L'ENUM lui-même
   ('stationnaire', 'a_revoir'…) reste français : c'est une valeur de PROTOCOLE
   miroitée avec le backend R (stationarity_helpers.R), jamais un texte affiché
   directement — seule sa TRADUCTION (VERDICT_KEY → src/i18n/{fr,en}/verdicts.json)
   change avec la langue.

   La liste doit rester alignée sur `STAT_VERDICTS_OK` et sur le `verdict` produit
   par `final_tests()` (backend/R/stationarity_helpers.R).
   ========================================================================== */

import i18n from '../i18n/index.js'

/* Enum backend → clé du dictionnaire i18n verdicts.json (le nom de clé change
   pour 'assumé stationnaire', dont l'espace et l'accent ne sont pas des noms
   de clé pratiques). */
const VERDICT_KEY = {
  stationnaire: 'stationnaire',
  stationnaire_tendance: 'stationnaire_tendance',
  'assumé stationnaire': 'assume_stationnaire',
  a_revoir: 'a_revoir',
  non_stationnaire: 'non_stationnaire',
}

const VERDICT_TONE = {
  stationnaire: 'success',
  stationnaire_tendance: 'success',
  'assumé stationnaire': 'warning',
  a_revoir: 'warning',
  non_stationnaire: 'danger',
}

/* Verdicts qui autorisent la suite du parcours. Miroir exact de
   `STAT_VERDICTS_OK` côté R : les deux listes décrivent la même règle. */
export const VERDICTS_OK = ['stationnaire', 'stationnaire_tendance', 'assumé stationnaire']

/* Libellé + ton d'un verdict, quelle que soit la forme reçue. Un verdict absent
   n'est pas une erreur : c'est une série dont la validation n'a pas été lancée. */
export function verdictFr(v, { assumed = false } = {}) {
  if (assumed && !VERDICTS_OK.includes(v)) {
    return { label: i18n.t('verdicts:assume_stationnaire'), tone: 'warning' }
  }
  if (typeof v !== 'string' || !v || v === 'NA') {
    return { label: i18n.t('verdicts:notSet'), tone: 'neutral' }
  }
  const key = VERDICT_KEY[v]
  if (!key) return { label: v, tone: 'neutral' }
  return { label: i18n.t(`verdicts:${key}`), tone: VERDICT_TONE[v] }
}

/* La série peut-elle passer à la suite ? Même règle que `stat_is_stationary()`. */
export function isStationaryVerdict(v, assumed = false) {
  return assumed === true || VERDICTS_OK.includes(v)
}
