/* =============================================================================
   ISSEA Time Series Studio — Textes ⓘ de l'Analyse dynamique (TS-090)
   -----------------------------------------------------------------------------
   Justifications méthodologiques sourcées, affichées telles quelles par
   InfoPopover à côté du titre correspondant. Même registre pédagogique que
   econometricsInfo.js / forecastInfo.js (un paragraphe, sources entre
   parenthèses).
   ========================================================================== */

export const dynamicsInfo = {
  irf: {
    title: 'Fonction de réponse aux impulsions : lire la dynamique du système',
    body:
      `Une fois un VAR estimé, ses coefficients sont trop nombreux et trop enchevêtrés pour être lus un par un : c'est le SYSTÈME qui a un sens, pas chaque équation. La fonction de réponse aux impulsions (Sims, 1980) répond à la question qui intéresse vraiment : si un choc inattendu frappe la variable X aujourd'hui, que devient Y dans 1, 2, … h périodes, toutes choses égales par ailleurs ? La courbe se lit en trois temps : le SIGNE (la réponse va-t-elle dans le sens attendu par la théorie ?), l'AMPLEUR et le DÉLAI du pic (le système réagit-il vite ou lentement ?), et la PERSISTANCE (la réponse revient-elle vers zéro (signe d'un système stable) ou s'installe-t-elle ?). L'intervalle de confiance est obtenu par bootstrap (rééchantillonnage des résidus estimés) : là où le ruban contient la ligne zéro, la réponse n'est PAS distinguable de zéro et ne doit pas être commentée.`,
  },

  cholesky_order: {
    title: "L'ordre des variables est une hypothèse, pas un réglage",
    body:
      `Les chocs d'un VAR estimé sont corrélés entre eux : « un choc sur X seul » n'existe pas dans les données brutes. Pour parler d'un choc isolé, il faut IDENTIFIER le modèle, c'est-à-dire ajouter une hypothèse que les données ne contiennent pas. L'orthogonalisation de Cholesky (Sims, 1980) impose une hiérarchie CAUSALE CONTEMPORAINE : la première variable de l'ordre n'est affectée dans la période par aucune autre, la deuxième ne l'est que par la première, et ainsi de suite. Cette hypothèse est un choix de l'analyste, à justifier par la théorie économique (ex. une variable lente à réagir, comme la production, est placée avant une variable de marché, qui réagit instantanément), jamais par les données. Conséquence pratique : changer l'ordre change les réponses. C'est pourquoi l'ordre est affiché en permanence et modifiable ici : si vos conclusions s'inversent quand vous le changez, elles reposent sur l'hypothèse d'identification, pas sur les données, et cela doit être dit dans le rapport. La variante « sans orthogonalisation » ne fait aucune hypothèse d'ordre, mais le choc qu'elle simule ignore la corrélation avec les autres chocs : il est moins interprétable comme événement isolé.`,
  },

  cumulative_irf: {
    title: 'Réponse cumulée : quand la lire',
    body:
      `La réponse cumulée additionne les réponses de tous les horizons jusqu'à h. Elle est surtout utile quand le modèle porte sur des séries DIFFÉRENCIÉES (taux de croissance, variations) : la réponse cumulée redonne alors l'effet sur le NIVEAU de la variable, qui est généralement la grandeur qui intéresse l'économiste. Sur des séries de niveau, elle représente l'effet total accumulé, dont la convergence renseigne sur la stabilité de long terme.`,
  },

  fevd: {
    title: "Décomposition de la variance : d'où vient l'imprévisibilité ?",
    body:
      `L'IRF dit COMMENT une variable réagit ; la décomposition de la variance de l'erreur de prévision (FEVD) dit COMBIEN cela compte. Elle répartit, pour chaque horizon, l'incertitude de la prévision d'une variable entre les chocs de chaque variable du système : « à 12 mois, 34 % de ce que je ne sais pas prévoir sur X vient de chocs sur Y ». La lecture typique : à horizon court, une variable est dominée par ses propres chocs (elle est « exogène ») ; si la part des autres croît avec l'horizon, c'est que le système met du temps à transmettre. Comme une part de variance n'a de sens qu'entre chocs NON corrélés, la FEVD est toujours orthogonalisée : elle dépend donc du même ordre de Cholesky que les IRF, avec les mêmes précautions.`,
  },

  granger: {
    title: 'Causalité de Granger : une précédence, pas une causalité',
    body:
      `Le test de Granger (1969) pose : connaître le PASSÉ de X améliore-t-il la prévision de Y, au-delà de ce que le passé de Y donne déjà ? H0 : les coefficients des retards de X sont tous nuls dans l'équation de Y : « X ne cause pas Y au sens de Granger ». Rejeter H0 établit une PRÉCÉDENCE PRÉDICTIVE, et rien de plus. Le nom est trompeur : Granger lui-même l'a souligné. Trois pièges classiques. (1) Variable omise : si une troisième variable Z pousse X puis Y avec un décalage, X « cause » Y au sens de Granger sans aucun lien direct. (2) Anticipation : si les agents anticipent Y, X peut bouger AVANT Y tout en en étant la conséquence : la précédence temporelle s'inverse. (3) Le test dépend du nombre de retards et des variables incluses : ce n'est pas une propriété du monde, mais du modèle estimé. À l'inverse, ne pas rejeter H0 ne prouve pas l'absence de lien : cela peut simplement refléter un manque de puissance.`,
  },

  toda_yamamoto: {
    title: 'Variables non stationnaires : pourquoi la procédure change',
    body:
      `Quand les variables sont non stationnaires et cointégrées (cas du VECM), la statistique de Wald du test de Granger appliquée aux retards de niveau ne suit PAS la loi du χ² usuelle : les seuils habituels sont faux et le test rejette trop souvent (Toda & Phillips, 1993). La procédure de Toda & Yamamoto (1995) contourne le problème sans avoir à trancher au préalable le nombre de relations de cointégration : on estime un VAR de niveau avec d_max retards SUPPLÉMENTAIRES (d_max = ordre d'intégration maximal, ici 1), puis on teste la nullité des SEULS retards d'origine, en ignorant les retards excédentaires. La statistique retrouve alors sa loi du χ² asymptotique. C'est ce qui est appliqué automatiquement ici dès que le modèle est un VECM, et le tableau le signale.`,
  },

  scenario: {
    title: 'Simulation de choc : référence contre scénario',
    body:
      `Un scénario compare deux trajectoires issues du MÊME modèle estimé : la prévision de RÉFÉRENCE, où aucun choc ne survient (les chocs futurs sont fixés à leur espérance, zéro), et la prévision SOUS CHOC, où l'on impose un choc d'ampleur choisie à une date future. L'écart entre les deux isole l'effet propre du choc, débarrassé de la tendance et de la dynamique déjà prévues. Le modèle étant linéaire, cet écart est exactement la réponse aux impulsions décalée à la date du choc, et plusieurs chocs s'additionnent. Deux unités sont proposées : en ÉCARTS-TYPES (choc structurel « typique » au vu de la volatilité historique de la variable ; dépend de l'ordre de Cholesky), ou en UNITÉS de la variable (choc d'une taille voulue, sans hypothèse d'ordre, mais qui ignore la corrélation entre chocs). Limite à garder en tête : le modèle est estimé sur le passé et suppose que les relations restent stables ; un choc d'une ampleur jamais observée sort du domaine où le modèle a été validé (critique de Lucas).`,
  },

  var_representation: {
    title: 'Pourquoi un VECM devient un VAR ici',
    body:
      `Un VECM décrit la dynamique de court terme de variables non stationnaires liées par une relation d'équilibre de long terme (cointégration) : il s'écrit en différences, avec un terme de correction d'erreur qui ramène le système vers l'équilibre. Mais les impulsions se propagent dans les NIVEAUX : pour lire les réponses, on repasse à la représentation VAR de niveau équivalente, mathématiquement contenue dans le VECM. Rien n'est perdu : la relation de cointégration continue d'agir, et c'est même elle qui rend les réponses convergentes : après un choc, le système est rappelé vers son équilibre de long terme au lieu de dériver indéfiniment.`,
  },
}

export default dynamicsInfo
