/* =============================================================================
   ISSEA Time Series Studio — Sélecteur FR/EN pour stationarityInfo
   -----------------------------------------------------------------------------
   Voir src/content/localize.js pour le mécanisme (accesseurs relisant la
   langue courante à chaque accès, comme les tableaux mémoïsés de T1).
   ========================================================================== */

import { stationarityInfo as frInfo } from './fr/stationarityInfo.js'
import { stationarityInfo as enInfo } from './en/stationarityInfo.js'
import { localizeContent } from './localize.js'

export const stationarityInfo = localizeContent(frInfo, enInfo)

export default stationarityInfo
