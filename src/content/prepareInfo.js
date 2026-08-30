/* =============================================================================
   ISSEA Time Series Studio — Sélecteur FR/EN pour prepareInfo
   -----------------------------------------------------------------------------
   Voir src/content/localize.js pour le mécanisme (accesseurs relisant la
   langue courante à chaque accès, comme les tableaux mémoïsés de T1).
   ========================================================================== */

import { prepareInfo as frInfo } from './fr/prepareInfo.js'
import { prepareInfo as enInfo } from './en/prepareInfo.js'
import { localizeContent } from './localize.js'

export const prepareInfo = localizeContent(frInfo, enInfo)

export default prepareInfo
