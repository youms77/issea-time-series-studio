/* =============================================================================
   ISSEA Time Series Studio — Textes ⓘ de la Préparation (TS-040 · VERSION 2)
   -----------------------------------------------------------------------------
   Les 9 textes d'information de l'étape Préparation, COPIÉS TELS QUELS depuis le
   prompt TS-040 (§ Textes ⓘ). Justifications sourcées (Box-Jenkins/Hyndman,
   Chen & Liu 1993, Chow 1960, Quandt 1960/Andrews 1993, Bai-Perron 1998/2003,
   Nunes-Kuan-Newbold 1995, Perron 1989). Ne pas reformuler : chaque texte est
   affiché tel quel par InfoPopover à côté du titre de la méthode correspondante.
   ========================================================================== */

export const prepareInfo = {
  calendar_hygiene: {
    title: 'Pourquoi nettoyer le calendrier avant tout le reste ?',
    body:
      `Un doublon de date ou un trou dans le calendrier n'est pas une anomalie de la série elle-même : c'est une anomalie de sa mise en forme. Tant qu'elle n'est pas corrigée, aucune analyse statistique en aval n'est fiable : un doublon fausse la fréquence apparente, un trou empêche de savoir si l'observation suivante est immédiatement consécutive. C'est pourquoi cette correction vient en premier : les trous comblés deviennent des valeurs manquantes ordinaires, traitées à l'étape suivante par des méthodes conçues pour cela.`,
  },

  missing_imputation: {
    title: `Comment choisir une méthode d'imputation ?`,
    body:
      `L'imputation remplace les valeurs manquantes par une estimation plausible, pour obtenir une série complète nécessaire aux étapes suivantes (transformation, détection d'atypiques, décomposition). L'interpolation linéaire ou par spline convient à de courtes plages manquantes sur une série sans structure marquée. Les méthodes fondées sur un modèle d'état (filtre de Kalman) exploitent la dynamique complète de la série et conviennent aux plages plus longues. Quand la série est fortement saisonnière, il est préférable de désaisonnaliser, d'imputer la partie restante, puis de réintégrer la saisonnalité (méthode dite de décomposition), pour ne pas lisser artificiellement le motif saisonnier au niveau des trous.`,
  },

  transform_reapply: {
    title: 'Pourquoi cette recommandation est-elle déjà pré-remplie ?',
    body:
      `Le diagnostic de variance a été établi à l'étape Exploration (graphique moyenne-écart-type par cycle et λ de Box-Cox estimé par la méthode de Guerrero). Il est recalculé ici sur la série désormais complète, car l'imputation des valeurs manquantes peut légèrement modifier l'estimation. C'est à cet endroit précis du parcours que la transformation est réellement appliquée, avant les atypiques et les ruptures, pour quatre raisons validées par la méthodologie de Box-Jenkins : la Box-Cox exige des valeurs positives (impossible après différenciation), un schéma multiplicatif doit être linéarisé avant toute décomposition, une tendance non linéaire non corrigée peut simuler des ruptures fictives, et les tests de racine unitaire supposent une variance d'erreur stable. Si la série contient des zéros ou des valeurs négatives, le logarithme ordinaire n'est pas défini : on utilise alors une version décalée (log(x + c)) ou la forme à deux paramètres de la Box-Cox.`,
  },

  outliers_chenliu: {
    title: 'La méthode de Chen et Liu (1993) : pourquoi elle résout la circularité',
    body:
      `Juger qu'un point est aberrant sur la série en niveau n'a pas de sens : un point peut être extrême simplement parce que la tendance l'y a porté. La solution, proposée par Chen et Liu (1993) et reprise par les logiciels de référence TRAMO-SEATS et X-13ARIMA-SEATS, consiste à estimer conjointement un modèle ARIMA (qui gère lui-même la non-stationnarité par son filtre de différenciation) et les effets atypiques, de façon itérative : on ajuste le modèle, on examine les résidus, on détecte les effets significatifs, puis on réestime en tenant compte de ces effets, jusqu'à stabilisation. Quatre types sont distingués : additif (AO, un choc isolé sur une seule observation), changement de niveau (LS, un décalage permanent : c'est une véritable rupture structurelle), changement transitoire (TC, un choc qui s'atténue progressivement) et innovationnel (IO, un choc qui se propage selon la dynamique du modèle). Le seuil de significativité usuel de cette procédure est fixé à 3,5.`,
  },

  breaks_chow: {
    title: 'Le test de Chow : une date connue à l\'avance',
    body:
      `Le test de Chow (1960) compare l'ajustement d'une seule régression sur toute la période à l'ajustement de deux régressions séparées, avant et après une date choisie. Son hypothèse nulle est l'absence de rupture à cette date précise. Il exige de connaître la date candidate avant de lancer le test, ce qui convient bien lorsqu'un événement daté (une réforme, un choc identifié) ou un changement de niveau déjà repéré par la détection d'atypiques suggère cette date. Utiliser une date choisie après avoir regardé les données, sans autre justification, fragilise l'interprétation du test : c'est pour ce cas que servent les tests suivants.`,
  },

  breaks_supF: {
    title: 'Le test sup-F (Quandt-Andrews) : une date inconnue',
    body:
      `Quand la date d'une rupture éventuelle n'est pas connue à l'avance, on calcule la statistique de Chow à chaque date candidate de l'échantillon (en écartant les extrémités, généralement 10 à 15 %, où l'estimation devient peu fiable) et l'on retient le maximum : c'est le test sup-F, proposé par Quandt (1960). Comme ce maximum est le plus grand résultat parmi de nombreux tests, les valeurs critiques usuelles du test F ne s'appliquent plus ; Andrews (1993) a établi la distribution correcte de ce maximum et fourni les valeurs critiques appropriées. Le test signale l'existence d'une rupture et sa date la plus probable, sans présumer son nombre.`,
  },

  breaks_bairperron: {
    title: 'La procédure de Bai-Perron : plusieurs ruptures, un nombre à choisir',
    body:
      `Lorsque plusieurs ruptures sont envisageables, la procédure de Bai et Perron (1998, 2003) recherche, par un algorithme de programmation dynamique, le découpage en régimes qui minimise la somme des carrés des résidus, pour chaque nombre de ruptures possible. Reste à choisir ce nombre, et c'est le point délicat. Le critère retenu ici est le LWZ, le critère de Schwarz modifié de Liu, Wu et Zidek (1997), et non le BIC ordinaire. Deux raisons. D'abord, le BIC calculé par la bibliothèque strucchange ne compte pas les dates de rupture parmi les paramètres estimés : chaque rupture ajoutée lui coûte donc moins qu'elle ne devrait. Ensuite, Bai et Perron ont montré que le BIC surestime le nombre de ruptures dès que les erreurs sont autocorrélées, ce qui est la règle sur des séries macroéconomiques. Sur trois séries annuelles simulées de 65 points, le BIC retient 4 ruptures là où il n'y en a aucune, quand le LWZ en retient 2. Les deux critères et le gain relatif de somme des carrés vous sont montrés côte à côte : vous pouvez imposer votre propre nombre de ruptures. Une longueur minimale est imposée à chaque segment, ce qui plafonne mécaniquement le nombre explorable ; quand le nombre retenu atteint ce plafond, l'application le signale, car il n'est alors pas identifié mais seulement contraint. (Réf. : Bai & Perron, 1998, 2003 ; Liu, Wu & Zidek, 1997.)`,
  },

  breaks_verdict_deferred: {
    title: 'Pourquoi ces ruptures restent des candidates',
    body:
      `Les tests de rupture et les tests de racine unitaire se piègent mutuellement, ce qui interdit de trancher l'un sans l'autre à ce stade. D'un côté, une série intégrée sans aucune rupture réelle imite le comportement d'une série pleine de ruptures : appliqués à une telle série, les critères d'information comme le BIC ont tendance à en détecter de fictives : c'est le phénomène du "spurious break" documenté par Nunes, Kuan et Newbold (1995). De l'autre, une vraie rupture ignorée conduit le test de Dickey-Fuller à conclure à tort à la racine unitaire (Perron, 1989). C'est pourquoi les dates identifiées ici sont conservées comme candidates : leur verdict sera rendu à l'étape Stationnarisation, au moyen de tests qui traitent conjointement les deux hypothèses (Zivot-Andrews, Perron).`,
  },

  calendar_effects: {
    title: 'Les effets de calendrier : jours ouvrables, année bissextile, Pâques',
    body:
      `Une série mensuelle ou trimestrielle peut varier simplement parce que les mois n'ont pas le même nombre de jours ouvrables, parce qu'une année est bissextile, ou parce qu'une fête mobile comme Pâques tombe certaines années en mars et d'autres en avril. Ces effets, purement calendaires, n'ont rien à voir avec la dynamique économique de la série et peuvent brouiller l'analyse de sa saisonnalité ou de sa tendance s'ils ne sont pas isolés. La correction consiste à estimer leur contribution par régression sur des variables représentant ces éléments de calendrier, puis à la retirer de la série si elle est significative.`,
  },
}

export default prepareInfo
