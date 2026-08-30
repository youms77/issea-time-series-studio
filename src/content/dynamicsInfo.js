/* =============================================================================
   ISSEA Time Series Studio — Sélecteur FR/EN pour dynamicsInfo
   -----------------------------------------------------------------------------
   Voir src/content/localize.js pour le mécanisme (accesseurs relisant la
   langue courante à chaque accès, comme les tableaux mémoïsés de T1).
   ========================================================================== */

import { dynamicsInfo as frInfo } from './fr/dynamicsInfo.js'
import { dynamicsInfo as enInfo } from './en/dynamicsInfo.js'
import { localizeContent } from './localize.js'

export const dynamicsInfo = localizeContent(frInfo, enInfo)

export default dynamicsInfo
