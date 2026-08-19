/* =============================================================================
   ISSEA Time Series Studio — Libellés français des verdicts de stationnarité
   -----------------------------------------------------------------------------
   Le backend range un ENUM dans `context.stationarity[série].verdict`
   (`stationnaire`, `stationnaire_tendance`, `a_revoir`, `non_stationnaire`,
   `assumé stationnaire`). Trois cartes l'affichaient jusqu'ici telle quelle :
   l'utilisateur lisait « a_revoir », avec le tiret bas, dans un tableau par
   ailleurs entièrement rédigé en français.

   Une seule table ici, et pas une par carte : trois traductions parallèles du
   même enum finissent par diverger, et c'est toujours la moins visible qui reste
   en retard d'un verdict.

   La liste doit rester alignée sur `STAT_VERDICTS_OK` et sur le `verdict` produit
   par `final_tests()` (backend/R/stationarity_helpers.R).
   ========================================================================== */

export const VERDICT_FR = {
  stationnaire: { label: 'Stationnaire', tone: 'success' },
  stationnaire_tendance: { label: 'Stationnaire autour d’une tendance', tone: 'success' },
  'assumé stationnaire': { label: 'Assumée stationnaire', tone: 'warning' },
  a_revoir: { label: 'À revoir', tone: 'warning' },
  non_stationnaire: { label: 'Encore non stationnaire', tone: 'danger' },
}

/* Verdicts qui autorisent la suite du parcours. Miroir exact de
   `STAT_VERDICTS_OK` côté R : les deux listes décrivent la même règle. */
export const VERDICTS_OK = ['stationnaire', 'stationnaire_tendance', 'assumé stationnaire']

/* Libellé + ton d'un verdict, quelle que soit la forme reçue. Un verdict absent
   n'est pas une erreur : c'est une série dont la validation n'a pas été lancée. */
export function verdictFr(v, { assumed = false } = {}) {
  if (assumed && !VERDICTS_OK.includes(v)) return { label: 'Assumée stationnaire', tone: 'warning' }
  if (typeof v !== 'string' || !v || v === 'NA') return { label: 'Non posé', tone: 'neutral' }
  return VERDICT_FR[v] || { label: v, tone: 'neutral' }
}

/* La série peut-elle passer à la suite ? Même règle que `stat_is_stationary()`. */
export function isStationaryVerdict(v, assumed = false) {
  return assumed === true || VERDICTS_OK.includes(v)
}
