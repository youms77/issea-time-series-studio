/* =============================================================================
   ISSEA Time Series Studio — Textes ⓘ de l'étape 9 (Rapport · TS-100)
   -----------------------------------------------------------------------------
   Même discipline que exploreInfo/prepareInfo/stationarityInfo/econometricsInfo :
   texte sourcé, ton neutre, aucun nom de package.
   ========================================================================== */

export const reportInfo = {
  derive: {
    title: "Pourquoi le rapport ne recalcule rien",
    body: `Le rapport est produit à partir de la mémoire d'analyse de votre session : chaque chiffre
    qu'il contient a été calculé au moment où vous avez parcouru l'étape correspondante, et il est
    restitué tel quel. Rien n'est ré-estimé pour le document.

    Cette contrainte n'est pas technique, elle est méthodologique. Un rapport qui relancerait les
    calculs pourrait afficher des résultats différents de ceux que vous avez vus à l'écran, par
    exemple si une estimation comporte une part d'aléa, ou si une option a changé entre-temps. Le
    document doit être le témoin fidèle du parcours, pas une seconde analyse.

    Conséquence directe : une étape que vous n'avez pas parcourue apparaît comme « non couverte ».
    Le rapport le dit plutôt que de combler le vide.`,
  },

  completude: {
    title: "Les trois états d'une section",
    body: `« Couverte » : l'étape a été parcourue et finalisée, la section restitue tout ce qu'elle a
    établi.

    « Partielle » : l'étape a été entamée mais pas menée à son terme, ou certains éléments manquent :
    par exemple des modèles estimés dont les diagnostics de résidus n'ont jamais été consultés. La
    section restitue ce qui existe et signale ce qui manque.

    « Non couverte » : l'étape n'a pas été faite. La section se contente de le constater. Vous pouvez
    la décocher pour l'ôter du document, mais la garder est plus honnête : un lecteur saura ainsi que
    l'analyse dynamique n'a pas été omise par oubli de rédaction, mais parce qu'elle n'a pas eu lieu.`,
  },

  limites: {
    title: "Comment la section « Limites » est produite",
    body: `Elle ne contient aucun texte générique : chaque réserve est déclenchée par une règle qui
    lit un fait précis de votre parcours. Un modèle dont les diagnostics rejettent une hypothèse, un
    jeu de test jamais ouvert, un échantillon trop court au regard de la périodicité, une
    stationnarité assumée plutôt qu'établie, un modèle estimé après l'ouverture du test, des valeurs
    imputées, une rupture confirmée : chacun de ces cas produit un paragraphe qui explique la portée
    de la réserve.

    Une limite qui ne s'applique pas à votre analyse n'est pas mentionnée. Si aucune règle ne se
    déclenche, la section le dit, et rappelle que ces règles ne détectent que ce qui est mesurable
    dans le parcours : elles ne jugent ni la pertinence des variables, ni la qualité de la source.

    C'est cette section qui rend un rapport crédible. Un travail qui n'énonce pas ses limites invite
    le lecteur à les chercher lui-même, et à douter du reste.`,
  },

  formats: {
    title: "Quel format choisir",
    body: `HTML : recommandé. Le document est autoporteur (les graphiques y sont intégrés en
    vectoriel, aucun fichier joint), s'ouvre dans n'importe quel navigateur sans installation, et
    reste net à tous les niveaux de zoom.

    Word : à choisir si vous devez reprendre et modifier le texte, ou l'intégrer à un mémoire. Les
    graphiques y sont convertis en images haute résolution.

    PDF : mise en page figée, identique au HTML : c'est d'ailleurs le HTML imprimé. À privilégier
    pour un dépôt ou une transmission officielle. Ce format dépend d'un navigateur installé sur le
    poste ; s'il n'est pas disponible, il est signalé comme tel et les deux autres restent ouverts.`,
  },

  decisions: {
    title: "Le journal des décisions",
    body: `Le rapport se termine par la liste horodatée des choix que vous avez faits : la
    transformation retenue, le traitement d'un point atypique, le verdict d'une rupture, le modèle
    estimé, la métrique de classement.

    C'est ce qui distingue un rapport reproductible d'une simple restitution de résultats. Deux
    analystes partant des mêmes données peuvent aboutir à des conclusions différentes en toute
    rigueur : ce sont leurs décisions qui expliquent l'écart. Les rendre visibles permet à un lecteur
    de les discuter, et à vous de les défendre.`,
  },
}

export default reportInfo
