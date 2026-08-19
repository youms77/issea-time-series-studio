/* =============================================================================
   ISSEA Time Series Studio — SvgFrame (affiche un SVG ggplot DÉJÀ reçu)
   -----------------------------------------------------------------------------
   Utilisé quand le SVG arrive imbriqué dans une réponse plus large (résultat
   d'un test, d'une transformation appliquée…) et ne peut donc pas passer par
   GgPlot, qui fait lui-même l'appel.

   Enveloppe mince autour de ChartFrame : ces graphiques héritent ainsi du
   plafonnement d'échelle (plus d'étiquettes géantes en plein écran) et du
   bouton de téléchargement, sans qu'aucun des volets appelants ne change.
   Ils ne sont pas re-demandés au redimensionnement — ils sont le produit d'une
   action de l'utilisateur, pas d'un rendu continu.
   ========================================================================== */

import { ImageOff } from 'lucide-react'
import ChartFrame from '../shared/ChartFrame.jsx'

export default function SvgFrame({
  svg,
  height = 280,
  loading = false,
  error = null,
  message = null,
  name = 'graphique',
  title = null,
  info = null,
  downloadable = true,
  emptyIcon: EmptyIcon = ImageOff,
  className = '',
  // Remonte la taille du conteneur au volet appelant, qui peut alors redemander
  // son graphique à la bonne largeur (cf. ChartFrame, prop `onDims`).
  onDims = null,
  aspect = 0.42,
  minHeightIn = 2.4,
  maxHeightIn = 7,
}) {
  return (
    <ChartFrame
      svg={svg}
      height={height}
      loading={loading}
      error={error}
      message={message}
      name={name}
      title={title}
      info={info}
      downloadable={downloadable}
      emptyIcon={EmptyIcon}
      className={className}
      onDims={onDims}
      aspect={aspect}
      minHeightIn={minHeightIn}
      maxHeightIn={maxHeightIn}
    />
  )
}
