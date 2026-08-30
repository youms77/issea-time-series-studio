/* =============================================================================
   ISSEA Time Series Studio — Sélecteur FR/EN pour mlInfo
   -----------------------------------------------------------------------------
   Voir src/content/localize.js pour le mécanisme (accesseurs relisant la
   langue courante à chaque accès, comme les tableaux mémoïsés de T1).
   ========================================================================== */

import { mlInfo as frInfo } from './fr/mlInfo.js'
import { mlInfo as enInfo } from './en/mlInfo.js'
import { localizeContent } from './localize.js'

export const mlInfo = localizeContent(frInfo, enInfo)

export default mlInfo
