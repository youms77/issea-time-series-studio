/* =============================================================================
   ISSEA Time Series Studio — useExplore (fetch d'un résultat d'exploration)
   -----------------------------------------------------------------------------
   Petit hook pour les volets qui renvoient à la fois du SVG imbriqué ET des
   métadonnées riches (ex. variance-diagnosis : SVG Buys-Ballot + recommandation).
   Relance automatiquement au changement de thème (clair/sombre) et de `deps`.
   ========================================================================== */

import { useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useTheme } from '../../context/ThemeContext.jsx'

export function useExplore(fetchFn, deps = []) {
  const { theme } = useTheme()
  const { t } = useTranslation('explore')
  const [state, setState] = useState({ loading: true, data: null, error: null })

  useEffect(() => {
    let cancelled = false
    setState((s) => ({ ...s, loading: true, error: null }))
    Promise.resolve(fetchFn(theme))
      .then((d) => { if (!cancelled) setState({ loading: false, data: d, error: null }) })
      .catch((e) => { if (!cancelled) setState({ loading: false, data: null, error: e?.message || t('computationFailed') }) })
    return () => { cancelled = true }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [theme, ...deps])

  return state
}

export default useExplore
