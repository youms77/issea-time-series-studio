/* =============================================================================
   ISSEA Time Series Studio — GgPlot (graphique qui va chercher son propre SVG)
   -----------------------------------------------------------------------------
   Enveloppe mince autour de ChartFrame, conservée pour les appelants existants.
   Toute la mécanique (mesure du conteneur, taille de rendu honnête, états,
   téléchargement) vit dans ChartFrame — voir l'en-tête de ce fichier pour
   l'explication du problème d'échelle.

   Props :
     - fetcher   : (theme, dims) => Promise<{svg, ...}>
                   `dims` contient { widthIn, heightIn, width_in, height_in },
                   mesurés sur le conteneur réel. Un fetcher qui les transmet au
                   backend obtient un graphique à la BONNE taille de texte ;
                   un fetcher qui garde une largeur en dur reste correct, mais
                   son dessin est simplement plafonné à sa taille naturelle.
     - height    : hauteur du squelette de chargement (px, défaut 320)
     - aspect    : hauteur/largeur demandée au backend (défaut 0,42)
     - deps      : dépendances supplémentaires qui déclenchent un re-rendu
     - svgKey    : clé du SVG dans la réponse (défaut "svg" ; ex. "svg_box")
     - onResult  : (res) => void — reçoit la réponse complète (métadonnées)
     - name      : nom de fichier proposé au téléchargement
     - emptyIcon : icône Lucide pour l'état vide/indisponible

   Un graphique « indisponible » (réponse 200 avec available:false + message_fr,
   ex. STL refusée sur série annuelle) affiche le message français, pas une
   erreur. Aucune donnée n'est inventée.
   ========================================================================== */

import { ImageOff } from 'lucide-react'
import ChartFrame from './ChartFrame.jsx'

export default function GgPlot({
  fetcher,
  height = 320,
  aspect = 0.42,
  deps = [],
  svgKey = 'svg',
  onResult = null,
  name = 'graphique',
  title = null,
  info = null,
  downloadable = true,
  emptyIcon: EmptyIcon = ImageOff,
  className = '',
}) {
  return (
    <ChartFrame
      fetcher={fetcher}
      height={height}
      aspect={aspect}
      deps={deps}
      svgKey={svgKey}
      onResult={onResult}
      name={name}
      title={title}
      info={info}
      downloadable={downloadable}
      emptyIcon={EmptyIcon}
      className={className}
    />
  )
}
