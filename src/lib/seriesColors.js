// Palette catégorielle — pour distinguer des GROUPES sur un graphique
// (ex. color_by en ACP, futurs clusters de modalités en AFC/ACM).
//
// Jamais réutilisée pour un état sémantique (succès/erreur/avertissement/info) :
// ceux-ci gardent un sens fixe ailleurs dans l'app (principe UX n°9). Les 8
// teintes sont définies comme tokens CSS dans index.css (--series-1 … --series-8),
// choisies à ≥ 20° de teinte de l'accent et des 4 couleurs sémantiques.

const SERIES_COLORS = [
  'var(--series-1)',
  'var(--series-2)',
  'var(--series-3)',
  'var(--series-4)',
  'var(--series-5)',
  'var(--series-6)',
  'var(--series-7)',
  'var(--series-8)',
]

/** Couleur de la i-ème série. Boucle au-delà de 8 (la distinction devient alors moins nette). */
export function seriesColor(index) {
  return SERIES_COLORS[((index % SERIES_COLORS.length) + SERIES_COLORS.length) % SERIES_COLORS.length]
}

export const SERIES_PALETTE_SIZE = SERIES_COLORS.length

export default SERIES_COLORS
