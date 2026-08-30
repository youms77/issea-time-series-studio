/* =============================================================================
   ISSEA Time Series Studio — Sélecteur FR/EN pour reportInfo
   -----------------------------------------------------------------------------
   Voir src/content/localize.js pour le mécanisme (accesseurs relisant la
   langue courante à chaque accès, comme les tableaux mémoïsés de T1).
   ========================================================================== */

import { reportInfo as frInfo } from './fr/reportInfo.js'
import { reportInfo as enInfo } from './en/reportInfo.js'
import { localizeContent } from './localize.js'

export const reportInfo = localizeContent(frInfo, enInfo)

export default reportInfo
