/* =============================================================================
   ISSEA Time Series Studio — Textes ⓘ du Machine Learning (TS-070)
   -----------------------------------------------------------------------------
   Justifications méthodologiques sourcées, affichées telles quelles par
   InfoPopover à côté du titre correspondant. Registre pédagogique cohérent avec
   econometricsInfo.js (un paragraphe, sources entre parenthèses). Rédigées pour
   cette phase (le prompt TS-070 ne fournit pas de textes verbatim).
   ========================================================================== */

export const mlInfo = {
  overview: {
    title: 'Ce que le Machine Learning apporte, et ce qu\'il coûte',
    body:
      `Un modèle d'ensemble d'arbres (XGBoost, LightGBM, forêt aléatoire) capture des NON-LINÉARITÉS et des INTERACTIONS entre variables sans avoir à les spécifier a priori, contrairement à un modèle économétrique qui impose une forme fonctionnelle. Le prix à payer : l'INTERPRÉTABILITÉ (un coefficient économétrique a un sens direct ; une importance de variable n'en a pas) et surtout l'EXTRAPOLATION : un arbre prédit la moyenne d'une feuille, toujours bornée par les valeurs vues à l'entraînement, ce qui le rend structurellement mauvais pour prolonger une tendance hors du domaine observé. Cette étape est optionnelle et sert à répondre à une question précise : un modèle algorithmique fait-il mieux qu'un modèle économétrique sur CETTE série, une fois comparés honnêtement sur les mêmes origines de validation ?`,
  },

  rolling_origin_cv: {
    title: 'Validation à origine glissante : pourquoi jamais de K-fold aléatoire',
    body:
      `Sur une série temporelle, mélanger les observations (K-fold aléatoire classique) casserait l'ordre chronologique : le modèle s'entraînerait parfois sur des dates POSTÉRIEURES à celles qu'il doit prédire, une fuite d'information qui gonfle artificiellement la performance. La validation à origine glissante (Hyndman & Athanasopoulos ; « rolling origin » / « time series cross-validation ») répète le protocole réel : à chaque origine, le modèle n'utilise QUE le passé, prévoit h pas en avant, puis l'origine avance. La performance rapportée est la moyenne (± écart-type) sur toutes ces origines, une estimation bien plus honnête qu'un simple découpage train/test unique.`,
  },

  feature_leakage: {
    title: 'Anti-fuite : des features rigoureusement causales',
    body:
      `Une feature qui utiliserait, même indirectement, une information non disponible au moment de la prévision (un retard mal décalé, une moyenne mobile centrée plutôt que passée) fait paraître un modèle bien meilleur qu'il ne l'est réellement, et s'effondre en production. Ici, chaque retard « lag_k » à l'instant t vaut strictement y(t−k), et chaque moyenne/écart-type glissant ne regarde que la fenêtre PASSÉE [t−w, t−1], jamais t lui-même. Lors de la prévision à plusieurs pas, seules les vraies valeurs connues à l'origine et les prédictions déjà émises par le modèle alimentent les retards suivants, jamais la vraie valeur future, même si elle existe dans le train.`,
  },

  baselines: {
    title: 'Pourquoi toujours comparer à une baseline naïve',
    body:
      `Un modèle sophistiqué qui ne bat pas une prévision naïve (répéter la dernière valeur) ou naïve saisonnière (répéter la valeur du même mois l'an dernier) n'apporte rien, et ces baselines sont étonnamment difficiles à battre sur des séries fortement saisonnières ou proches d'une marche aléatoire. Les afficher systématiquement, évaluées sur les MÊMES origines que le modèle, évite l'illusion de sophistication : la barre de comparaison est explicite, jamais implicite.`,
  },

  variable_importance: {
    title: 'Importance des variables : utilité prédictive, pas causalité',
    body:
      `L'importance (gain pour le boosting, permutation pour la forêt aléatoire) mesure à quel point une variable AIDE le modèle à réduire son erreur de prévision, rien de plus. Une variable peut être très importante sans avoir de sens économique, et inversement une variable économiquement centrale peut sembler peu importante si une autre variable corrélée « absorbe » son effet. Ne pas confondre avec un coefficient économétrique, qui quantifie un effet (sous hypothèses) : ici, il n'y a ni signe interprétable, ni magnitude causale, seulement un classement d'utilité.`,
  },

  extrapolation_trap: {
    title: 'Le piège de l\'extrapolation',
    body:
      `Un arbre de décision découpe l'espace des features en régions et prédit la moyenne (ou une constante) de chaque région : il ne peut donc jamais prédire une valeur supérieure au maximum, ni inférieure au minimum, observés à l'entraînement. Sur une série en tendance forte, un modèle économétrique (régression, ETS, ARIMA avec dérive) prolonge la tendance, tandis qu'un modèle d'arbres la « plafonne » silencieusement, souvent sans avertissement visible, sinon un graphique des prévisions par origine qui s'aplatit alors que la série continue de croître. C'est la limite la plus importante à garder en tête avant de choisir le Machine Learning pour prévoir une série tendancielle.`,
  },

  xgboost: {
    title: 'XGBoost : boosting de gradient',
    body:
      `Construit une séquence d'arbres, chacun corrigeant les erreurs du précédent (Chen & Guestrin, 2016). Le taux d'apprentissage (η) contrôle la contribution de chaque arbre : plus il est faible, plus il faut d'arbres, mais la généralisation est souvent meilleure. Le sous-échantillonnage des lignes et des variables à chaque arbre limite le surapprentissage. Comme tout modèle d'arbres, il n'extrapole pas une tendance hors du domaine observé.`,
  },

  lightgbm: {
    title: 'LightGBM : boosting par histogrammes',
    body:
      `Même principe que XGBoost (boosting de gradient), mais les arbres croissent FEUILLE PAR FEUILLE plutôt que niveau par niveau, et les variables continues sont discrétisées en histogrammes pour accélérer la recherche des coupures (Ke et al., 2017). Plus rapide sur de grandes bases ; plus sujet au surapprentissage sur de petits échantillons, d'où l'intérêt d'un nombre de feuilles modéré et d'un taux d'apprentissage faible sur des séries courtes.`,
  },

  random_forest: {
    title: 'Forêt aléatoire : moyenne d\'arbres décorrélés',
    body:
      `Chaque arbre est entraîné sur un tirage aléatoire des observations (bagging) et, à chaque division, sur un sous-ensemble aléatoire des variables (Breiman, 2001). La moyenne de nombreux arbres peu corrélés réduit la variance par rapport à un arbre unique. L'importance par PERMUTATION mesure la perte de qualité prédictive quand une variable est mélangée aléatoirement : plus la dégradation est grande, plus la variable comptait. Le lissage par moyenne rend l'extrapolation de tendance encore plus limitée qu'en boosting.`,
  },

  lstm: {
    title: 'LSTM : réseau récurrent à mémoire longue courte',
    body:
      `Conçu pour apprendre des dépendances temporelles directement à partir d'une séquence, sans qu'on les code en dur en variables retardées (Hochreiter & Schmidhuber, 1997). Ici, il est appliqué au MÊME tableau de features retardées que les trois autres modèles (une séquence dégénérée à un seul pas) pour garder la comparaison homogène, ce qui renonce à sa vraie mémoire séquentielle. Optionnel : nécessite le paquet R « torch », volontairement non installé par défaut (poids lourd).`,
  },

  cv_diagnostics: {
    title: 'Diagnostics de la validation glissante',
    body:
      `Trois lectures complémentaires des erreurs de prévision à un pas, cumulées sur toutes les origines : l'ACF cherche une structure temporelle non captée (un signal qu'il faudrait plus de retards) ; l'erreur par origine, dans le temps, révèle une éventuelle DÉGRADATION (le modèle décroche-t-il à mesure que la série s'éloigne du domaine d'entraînement ?) ; le nuage prédit-vs-observé visualise le biais global. Comme pour la validation des hypothèses économétriques, un avertissement n'empêche jamais de continuer : il éclaire une limite à garder en tête.`,
  },
}

export default mlInfo
