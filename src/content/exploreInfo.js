/* =============================================================================
   ISSEA Time Series Studio — Sélecteur FR/EN pour exploreInfo
   -----------------------------------------------------------------------------
   Voir src/content/localize.js pour le mécanisme (accesseurs relisant la
   langue courante à chaque accès, comme les tableaux mémoïsés de T1).
   ========================================================================== */

import { exploreInfo as frInfo } from './fr/exploreInfo.js'
import { exploreInfo as enInfo } from './en/exploreInfo.js'
import { localizeContent } from './localize.js'

export const exploreInfo = localizeContent(frInfo, enInfo)

export default exploreInfo
