/* =============================================================================
   ISSEA Time Series Studio — Textes ⓘ de la Prévision & Comparaison (TS-080)
   -----------------------------------------------------------------------------
   Justifications méthodologiques sourcées, affichées telles quelles par
   InfoPopover à côté du titre correspondant. Même registre pédagogique que
   econometricsInfo.js / mlInfo.js (un paragraphe, sources entre parenthèses).
   ========================================================================== */

export const forecastInfo = {
  test_evaluation: {
    title: 'Pourquoi évaluer sur un jeu de test réservé',
    body:
      `Comparer des modèles sur les données qui ont servi à les estimer favorise mécaniquement les plus flexibles (sur-ajustement) : l'erreur d'apprentissage n'est pas une mesure de la capacité à PRÉVOIR. La seule comparaison honnête se fait sur des observations que AUCUN modèle n'a vues : le jeu de test, mis de côté dès l'importation (découpage temporel, jamais aléatoire, pour respecter la chronologie). C'est pourquoi l'évaluation est ici une action explicite et IRRÉVERSIBLE : une fois le test regardé, on ne peut plus régler les modèles sans se mentir (« on ne règle jamais un modèle après avoir vu le test »). Les prévisions sont ramenées à l'ÉCHELLE D'ORIGINE (log, Box-Cox et différenciations inversés) pour que les métriques soient interprétables dans l'unité réelle de la série.`,
  },

  metrics: {
    title: 'RMSE, MAE, MAPE, SMAPE : quatre regards sur l\'erreur',
    body:
      `Aucune métrique n'est « la bonne » : elles éclairent des aspects différents. Le RMSE (racine de l'erreur quadratique moyenne) pénalise fortement les grosses erreurs (utile quand un gros écart coûte cher) ; le MAE (erreur absolue moyenne) traite toutes les erreurs proportionnellement (plus robuste aux valeurs extrêmes). Le MAPE (erreur absolue en POURCENTAGE) est sans unité et comparable entre séries, mais explose quand la série passe près de zéro et pénalise asymétriquement les surestimations ; le SMAPE (symétrique) corrige en partie cette asymétrie. On les affiche ensemble : un modèle en tête sur les quatre est robustement meilleur ; des classements divergents signalent une sensibilité aux valeurs extrêmes qui mérite réflexion.`,
  },

  theil_u: {
    title: 'U de Theil : bat-on vraiment la marche aléatoire ?',
    body:
      `Le U de Theil (U2) rapporte l'erreur du modèle à celle de la prévision naïve « rien ne change » (la valeur de demain = celle d'aujourd'hui). U < 1 : le modèle fait MIEUX que ne rien prévoir ; U = 1 : équivalent ; U > 1 : le modèle fait PIRE que la naïve, un signal d'alarme, car il ne justifie alors aucune complexité. C'est un garde-fou essentiel : sur des séries proches d'une marche aléatoire (beaucoup de séries financières, macroéconomiques), même un bon modèle peine à passer sous 1, et l'honnêteté commande de le dire plutôt que d'exhiber un RMSE en apparence flatteur.`,
  },

  diebold_mariano: {
    title: 'Diebold-Mariano : l\'écart de précision est-il significatif ?',
    body:
      `Un modèle a un RMSE de 3,0 et un autre de 3,2 : le premier est-il réellement meilleur, ou est-ce le hasard de ces quelques dates de test ? Le test de Diebold-Mariano (1995) compare les deux séries d'erreurs de prévision et teste l'hypothèse nulle d'une précision ÉGALE (perte espérée identique). Ne pas rejeter H0 signifie que l'écart de RMSE observé est compatible avec du bruit d'échantillonnage : on ne peut pas départager honnêtement les deux modèles sur ce test. C'est le rempart contre la sur-interprétation d'un petit écart de métrique, particulièrement quand le jeu de test est court.`,
  },

  future_forecast: {
    title: 'Prévision du futur & éventail d\'incertitude',
    body:
      `Au-delà de la fin des données, on projette la trajectoire la plus probable (la moyenne) ENTOURÉE de son incertitude : les rubans à 80 % et 95 % indiquent l'intervalle dans lequel la vraie valeur devrait tomber avec cette probabilité, SI les hypothèses du modèle tiennent. L'éventail s'élargit avec l'horizon, et c'est normal et honnête : prévoir loin est intrinsèquement plus incertain. Les transformations appliquées en amont (log, Box-Cox, différenciations) sont inversées pour restituer l'échelle d'origine, ce qui rend souvent l'intervalle ASYMÉTRIQUE (l'inversion d'un log dilate le haut plus que le bas), une propriété correcte, pas un bug.`,
  },

  volatility_forecast: {
    title: 'Prévision de la volatilité (GARCH)',
    body:
      `Pour un modèle de volatilité (ARCH/GARCH/EGARCH/TGARCH), l'objet d'intérêt n'est pas tant le niveau futur que la VARIANCE conditionnelle : σₜ, l'ampleur attendue des fluctuations. Le second panneau prévoit cette volatilité (écart-type conditionnel) sur l'horizon, utile en finance pour dimensionner un risque (VaR), une couverture ou des marges. Elle converge typiquement vers la volatilité de long terme du modèle (sauf IGARCH, à persistance unitaire, où un choc ne s'estompe jamais). Le niveau de la série, lui, est reconstruit par cumul des rendements avec des intervalles approximatifs (la loi exacte d'une somme de rendements GARCH n'a pas de forme close).`,
  },

  improve_hints: {
    title: 'Recommandations : lire honnêtement le classement',
    body:
      `Ces recommandations sont générées par RÈGLES à partir du classement, sans complaisance. Si le Machine Learning devance l'économétrie, l'indice invite à vérifier la spécification (saisonnalité, retards, non-linéarités, variables explicatives) avant de conclure à sa supériorité : un modèle économétrique bien spécifié rattrape souvent l'écart. Si l'économétrie devance le ML, c'est cohérent avec un échantillon court (le ML a besoin de données). Et si PERSONNE ne bat la naïve, le message est le plus important de tous : la série est proche d'une marche aléatoire, sa prévisibilité est intrinsèquement faible, et ce n'est pas un échec de modélisation, mais une information honnête sur la série elle-même.`,
  },
}

export default forecastInfo
