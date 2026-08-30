/* =============================================================================
   ISSEA Time Series Studio — Sélecteur FR/EN pour econometricsInfo
   -----------------------------------------------------------------------------
   Voir src/content/localize.js pour le mécanisme (accesseurs relisant la
   langue courante à chaque accès, comme les tableaux mémoïsés de T1).
   ========================================================================== */

import { econometricsInfo as frInfo } from './fr/econometricsInfo.js'
import { econometricsInfo as enInfo } from './en/econometricsInfo.js'
import { localizeContent } from './localize.js'

export const econometricsInfo = localizeContent(frInfo, enInfo)

export default econometricsInfo
