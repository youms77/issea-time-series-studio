// Ellipse de confiance sur la MOYENNE d'un groupe de points en 2D.
// Convention : celle par défaut de FactoMineR / Johnson & Wichern (Hotelling's T²)
// — répond à « ce groupe se distingue-t-il vraiment des autres sur ce plan ? »,
// pas « à quoi ressemble le nuage de ce groupe ? ».
//
// Région de confiance à (1-alpha) pour la moyenne μ (Johnson & Wichern, §5.4) :
//   n (x̄-μ)ᵀ S⁻¹ (x̄-μ)  ≤  [2(n-1)/(n-2)] · F(2, n-2, 1-alpha)
// avec S = covariance (n-1 au dénominateur) des points du groupe sur les 2 axes.
//
// Comme on travaille toujours dans un plan (2 axes factoriels), p=2 est fixe :
// le quantile de Fisher F(2, d2) admet alors une forme FERMÉE (exacte, pas une
// approximation) — inutile de réimplémenter la fonction bêta incomplète.

const MIN_GROUP_SIZE = 5 // en dessous, l'ellipse serait trop instable pour être utile
export const CONFIDENCE_ELLIPSE_MIN_GROUP_SIZE = MIN_GROUP_SIZE

/** Quantile de Fisher F(2, d2) à la probabilité cumulée `conf` — forme fermée exacte (d1 = 2). */
function fQuantileD1Eq2(d2, conf) {
  const alpha = 1 - conf
  const y = 1 - Math.pow(alpha, 2 / d2)
  return (d2 * y) / (2 * (1 - y))
}

/**
 * Ellipse de confiance (95% par défaut) pour la moyenne d'un groupe.
 * @param {Array<[number, number]>} points - coordonnées [x, y] des individus du groupe, sur les 2 axes affichés
 * @param {number} confidence - niveau de confiance (0.95 par défaut)
 * @returns {null | { n: number, meanX: number, meanY: number, semiMajor: number, semiMinor: number, angle: number }}
 *   `angle` en radians, convention mathématique standard (axe X, sens trigonométrique).
 *   `null` si le groupe est trop petit (< 5) ou dégénéré (tous les points confondus).
 */
export function computeConfidenceEllipse(points, confidence = 0.95) {
  const n = points.length
  if (n < MIN_GROUP_SIZE) return null

  let meanX = 0, meanY = 0
  for (const [x, y] of points) { meanX += x; meanY += y }
  meanX /= n
  meanY /= n

  let sxx = 0, syy = 0, sxy = 0
  for (const [x, y] of points) {
    const dx = x - meanX, dy = y - meanY
    sxx += dx * dx
    syy += dy * dy
    sxy += dx * dy
  }
  sxx /= n - 1
  syy /= n - 1
  sxy /= n - 1

  // Valeurs propres de la covariance 2x2 [[sxx, sxy], [sxy, syy]]
  const trace = sxx + syy
  const det = sxx * syy - sxy * sxy
  const disc = Math.sqrt(Math.max(0, (trace / 2) ** 2 - det))
  const lambda1 = trace / 2 + disc
  const lambda2 = trace / 2 - disc
  if (lambda1 <= 0) return null // groupe dégénéré (points confondus)

  const angle = sxy !== 0 ? Math.atan2(lambda1 - sxx, sxy) : (sxx >= syy ? 0 : Math.PI / 2)

  const d2 = n - 2
  const fCrit = fQuantileD1Eq2(d2, confidence)
  const t2Crit = ((2 * (n - 1)) / (n - 2)) * fCrit
  const scale = t2Crit / n

  return {
    n,
    meanX,
    meanY,
    semiMajor: Math.sqrt(Math.max(0, lambda1) * scale),
    semiMinor: Math.sqrt(Math.max(0, lambda2) * scale),
    angle,
  }
}

/** Échantillonne le contour de l'ellipse, dans l'espace des DONNÉES (pas encore projeté en pixels). */
export function ellipseBoundaryPoints(ellipse, nPoints = 56) {
  const { meanX, meanY, semiMajor, semiMinor, angle } = ellipse
  const cosA = Math.cos(angle), sinA = Math.sin(angle)
  const pts = []
  for (let i = 0; i <= nPoints; i++) {
    const t = (i / nPoints) * 2 * Math.PI
    const ex = semiMajor * Math.cos(t)
    const ey = semiMinor * Math.sin(t)
    pts.push([
      meanX + ex * cosA - ey * sinA,
      meanY + ex * sinA + ey * cosA,
    ])
  }
  return pts
}
