/* =============================================================================
   ISSEA Time Series Studio — Utilitaires Machine Learning (frontend)
   -----------------------------------------------------------------------------
   Miroir de components/econometrics/util.js : normalisation défensive des
   champs backend (piège jsonlite auto_unbox) + formatage numérique français.
   ========================================================================== */

import i18n from '../../i18n/index.js'

export function asArray(x) {
  if (Array.isArray(x)) return x
  if (x == null) return []
  if (typeof x === 'object' && Object.keys(x).length === 0) return []
  return [x]
}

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

/* Badge de statut d'hypothèses. Ces chaînes sont des ENUMS du backend : jamais
   traduites, seul leur libellé affiché change de langue (hypothesisStatusLabel,
   components/econometrics/util.js). */
export function statusTone(status) {
  if (status === 'satisfaites') return 'success'
  if (status === 'violées') return 'danger'
  if (status === 'réserves') return 'warning'
  return 'neutral'
}
