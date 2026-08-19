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

export function fmtNum(x, d = 4) {
  if (x == null || typeof x !== 'number' || !isFinite(x)) return '—'
  return x.toLocaleString('fr-FR', { maximumFractionDigits: d })
}

export function fmtP(p) {
  if (p == null || typeof p !== 'number' || !isFinite(p)) return '—'
  if (p < 0.001) return p.toExponential(2)
  return p.toFixed(3)
}

/* Badge de statut d'hypothèses (satisfaites / réserves / violées). */
export function statusTone(status) {
  if (status === 'satisfaites') return 'success'
  if (status === 'violées') return 'danger'
  if (status === 'réserves') return 'warning'
  return 'neutral'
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

export const HYPOTHESIS_LABELS = {
  autocorrelation: 'Autocorrélation',
  normalite: 'Normalité',
  homoscedasticite: 'Homoscédasticité',
  stabilite: 'Stabilité',
}
