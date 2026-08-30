/* =============================================================================
   ISSEA Time Series Studio — Sélecteur FR/EN pour forecastInfo
   -----------------------------------------------------------------------------
   Voir src/content/localize.js pour le mécanisme (accesseurs relisant la
   langue courante à chaque accès, comme les tableaux mémoïsés de T1).
   ========================================================================== */

import { forecastInfo as frInfo } from './fr/forecastInfo.js'
import { forecastInfo as enInfo } from './en/forecastInfo.js'
import { localizeContent } from './localize.js'

export const forecastInfo = localizeContent(frInfo, enInfo)

export default forecastInfo
