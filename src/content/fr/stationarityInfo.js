/* =============================================================================
   ISSEA Time Series Studio — Textes ⓘ de la Stationnarisation (TS-050 · V2)
   -----------------------------------------------------------------------------
   Les 8 textes d'information de l'étape Stationnarisation, COPIÉS TELS QUELS
   depuis le prompt TS-050 v2 (§ Textes ⓘ). Justifications sourcées (Dolado-
   Jenkinson-Sosvilla-Rivero 1990/Enders, Hylleberg-Engle-Granger-Yoo 1990,
   Zivot-Andrews 1992, Perron 1989, Nunes-Kuan-Newbold 1995, Dickey-Fuller,
   Box-Jenkins). Ne pas reformuler : chaque texte est affiché tel quel par
   InfoPopover à côté du titre de la méthode correspondante.
   ========================================================================== */

export const stationarityInfo = {
  system_decision: {
    title: 'Ce que les ordres d’intégration autorisent comme modèle de système',
    body:
      "Le choix d'un modèle multivarié ne relève pas du goût : il découle de l'ordre d'intégration des séries, et de lui seul. Trois cas se présentent. Si toutes les séries sont intégrées d'ordre 1, elles peuvent partager une ou plusieurs tendances stochastiques communes : le test de Johansen tranche, et s'il trouve de la cointégration, le VECM sépare l'ajustement de court terme de l'équilibre de long terme ; s'il n'en trouve pas, un VAR sur séries différenciées reste valable. Si les ordres sont mixtes, certaines séries I(0) et d'autres I(1), le VECM est exclu car il exige un ordre commun, et c'est le modèle ARDL qui convient, avec le test aux bornes de Pesaran, Shin et Smith pour trancher l'existence d'une relation de long terme. Si toutes les séries sont stationnaires de niveau, il n'y a aucune tendance stochastique à éliminer ni cointégration à chercher : le VAR s'estime directement sur les niveaux. Un dernier cas commande la prudence : une série intégrée d'ordre 2 sort du cadre standard, et il faut la différencier une fois de plus ou la retirer du système. (Réf. : Johansen, 1995 ; Pesaran, Shin & Smith, 2001 ; Sims, 1980.)",
  },

  correlations_stationary: {
    title: 'Pourquoi les corrélations n’apparaissent qu’ici',
    body:
      "Les corrélations entre séries ne sont calculées nulle part avant cette étape, et ce n'est pas un oubli. Deux séries qui montent toutes les deux au fil du temps sont fortement corrélées même si rien ne les relie : la corrélation mesure alors leurs tendances, pas leur relation. Granger et Newbold (1974) ont montré à quel point ce piège est fréquent, et il porte un nom, la régression fallacieuse. Une fois les séries stationnarisées, la difficulté disparaît : ce qui reste est de la variation autour d'un niveau stable, et les corrélations retrouvent leur sens habituel. Le calcul se fait sur les dates communes aux séries stationnarisées, qui ne sont pas les mêmes que celles des séries d'origine puisque la différenciation en consomme. Les corrélations croisées ajoutent une information que la matrice ne donne pas : le décalage auquel la liaison est la plus forte. Un décalage non nul suggère qu'une série précède l'autre, ce qui est une piste, non une preuve de causalité ; l'analyse dynamique de l'étape 8 permettra de l'examiner avec les outils appropriés. (Réf. : Granger & Newbold, 1974.)",
  },

  trend_form_selection: {
    title: 'Pourquoi seulement linéaire, quadratique, cubique ?',
    body:
      `La stabilisation de la variance (logarithme ou Box-Cox) a déjà été décidée à l'étape Exploration et appliquée en tête de la Préparation : la série que vous manipulez ici est déjà sur la bonne échelle. Il ne reste donc qu'une question à trancher, celle de la forme de son évolution moyenne, et non plus deux questions mélangées comme cela arrive souvent dans une analyse improvisée. On compare par les moindres carrés les formes polynomiales candidates (linéaire, quadratique, cubique) et l'on retient celle qui minimise l'AIC. Une forme "exponentielle" séparée n'a plus de raison d'exister comme candidate distincte : une croissance auparavant exponentielle, une fois en logarithme, devient précisément une tendance linéaire ou légèrement courbe : c'est exactement ce que ce tableau compare.`,
  },

  seasonal_deterministic_stochastic: {
    title: 'Une saisonnalité stable, ou qui évolue ? Le test HEGY',
    body:
      `L'existence d'une saisonnalité a déjà été établie à l'exploration par le test de Kruskal-Wallis. La question posée ici est différente : cette saisonnalité est-elle stable dans le temps, c'est-à-dire un motif fixe qui se répète identiquement chaque année, qu'on traite alors par de simples indicatrices de période (saisonnalité déterministe), ou évolue-t-elle progressivement, au point qu'il faille la différencier pour l'éliminer (saisonnalité stochastique, une racine unitaire à la fréquence saisonnière) ? Le test de Hylleberg, Engle, Granger et Yoo (1990), dit test HEGY, répond précisément à cette question : il recherche des racines unitaires non seulement à la fréquence zéro (la tendance ordinaire) mais aussi aux fréquences saisonnières. Une décroissance lente de l'autocorrélation aux retards saisonniers (12, 24, 36 en mensuel, par exemple) est le signe visuel qui accompagne typiquement ce diagnostic.`,
  },

  sequential_adf_strategy: {
    title: 'La stratégie séquentielle : pourquoi tester dans cet ordre précis',
    body:
      `Pour savoir s'il faut inclure une constante et/ou une tendance dans le test de racine unitaire, on se retrouve face à un problème circulaire : le bon test à utiliser dépend de la présence ou non d'une tendance déterministe, mais on ne peut confirmer cette tendance qu'après avoir déjà pris parti sur la racine unitaire. La solution, proposée par Dolado, Jenkinson et Sosvilla-Rivero (1990) et reprise par Enders, consiste à tester dans un ordre précis, du modèle le plus général (constante et tendance) vers le plus restreint (aucun des deux), en ne descendant d'un modèle à l'autre que lorsque le précédent le justifie. Point technique important : lorsqu'on teste la significativité de la tendance à l'intérieur du modèle qui suppose encore une racine unitaire, les valeurs critiques usuelles de Student ne s'appliquent pas : il faut utiliser les valeurs critiques particulières établies par Dickey et Fuller pour ce cas précis. C'est pourquoi chaque étape de cet arbre affiche son propre verdict, avec ses propres seuils.`,
  },

  lag_criterion: {
    title: 'AIC ou BIC pour choisir le nombre de retards ?',
    body:
      `Le réflexe habituel en économétrie est de préférer le BIC, plus parcimonieux : il pénalise plus fortement les paramètres supplémentaires et conduit donc à des modèles plus sobres. Dans le cas particulier des tests de racine unitaire, ce réflexe se retourne pourtant contre vous. Ng et Perron (1995) ont montré que le BIC sélectionne trop peu de retards, ce qui laisse de l'autocorrélation dans les résidus du test ; or c'est précisément l'absence d'autocorrélation résiduelle que la partie augmentée du test de Dickey-Fuller est censée garantir. Le test perd alors le contrôle de sa taille et rejette l'hypothèse de racine unitaire plus souvent qu'il ne le devrait, c'est-à-dire qu'il conclut à tort à la stationnarité. L'AIC, moins parcimonieux, retient davantage de retards et protège mieux cette propriété : c'est pourquoi il est proposé par défaut ici. Le BIC reste disponible, et il est légitime de comparer les deux : si le verdict de stationnarité change selon le critère, ce n'est pas un détail technique mais un signal que la conclusion est fragile et mérite d'être discutée.`,
  },

  trend_form_extra: {
    title: 'Pourquoi les tendances exponentielle et logarithmique ne sont pas toujours proposées',
    body:
      `Une tendance exponentielle décrit une croissance à taux constant, très fréquente sur les séries économiques. Elle n'apparaît pourtant dans la liste des formes candidates que si aucune transformation stabilisatrice n'a été appliquée à l'étape Préparation. La raison est simple : passer une série au logarithme transforme précisément une croissance exponentielle en une droite. Sur une série déjà transformée, proposer d'ajuster une exponentielle reviendrait à annuler le travail du volet précédent et à superposer deux corrections de même nature. Un second point mérite d'être connu : la forme exponentielle s'ajuste sur le logarithme de la série, pas sur la série elle-même. Son critère AIC porte donc sur une autre variable de réponse et n'est pas directement comparable à celui des formes polynomiales, qui l'emporterait mécaniquement. Le calcul appliqué ici ramène sa vraisemblance dans l'échelle d'origine avant toute comparaison, faute de quoi l'exponentielle serait déclarée meilleure quelle que soit la série.`,
  },

  break_verdict_resolution: {
    title: 'Trancher enfin : la rupture est-elle réelle ?',
    body:
      `Les dates candidates identifiées à l'étape Préparation restaient en attente, car les tests de rupture et les tests de racine unitaire se piègent mutuellement. On les tranche maintenant en comparant deux lectures de la même série : le test de Dickey-Fuller standard, qui ignore la rupture, et un test qui en tient compte : celui de Zivot et Andrews (1992) lorsque la date n'est pas connue avec certitude, ou celui de Perron (1989) lorsqu'elle correspond à un événement identifié. Si tenir compte de la rupture change la conclusion (le test rejette la racine unitaire alors que le test standard ne le faisait pas), c'est la preuve que la rupture est réelle et qu'elle expliquait l'apparente non-stationnarité : le verdict devient "confirmée". Si les deux tests aboutissent à la même conclusion, la rupture n'apporte rien de plus : le verdict devient "écartée", et l'on se rappelle qu'une série intégrée peut, par le seul hasard de sa trajectoire, faire croire à des ruptures qui n'existent pas (Nunes, Kuan & Newbold, 1995).`,
  },

  multi_break_unit_root: {
    title: 'Plusieurs ruptures à la fois : le test de racine unitaire à ruptures fixées',
    body:
      `Zivot et Andrews ne cherchent qu'UNE seule rupture. Dès que la Préparation en a localisé plusieurs (procédure de Bai-Perron), on a besoin d'un test qui les intègre TOUTES en même temps. On estime alors une régression de Dickey-Fuller augmentée où figurent, aux dates déjà trouvées, une indicatrice par rupture, de niveau (un saut de moyenne) ou de tendance (un changement de pente) : c'est la logique de Perron (1989), généralisée à plusieurs ruptures connues. La statistique portant sur le retard de niveau tranche la racine unitaire ; ses valeurs critiques ne sont pas celles de Dickey-Fuller ordinaire (elles dépendent de la position des ruptures), on les obtient donc par simulation de Monte-Carlo : des milliers de marches aléatoires SANS rupture, de même longueur et de mêmes dates de rupture, dont on lit la distribution. Point capital : cette même simulation sert aussi à confirmer chaque rupture individuellement. Une rupture est « confirmée » si le coefficient de son indicatrice est plus significatif que ce qu'une simple série intégrée sans rupture produirait à cette date, ce qui neutralise directement le piège de Nunes, Kuan et Newbold (1995), où une série à racine unitaire simule des ruptures qui n'existent pas. C'est pourquoi on ne « confirme » pas une rupture par un test de Chow appliqué à part : un Chow suppose une série déjà stationnaire et, sur une série potentiellement I(1), il rejette à tort. Ici la confirmation est faite au bon endroit, à l'intérieur même du test de racine unitaire.`,
  },

  detrend_vs_diff: {
    title: 'Retirer la tendance, ou différencier : deux traitements, pas un',
    body:
      `La méthode de mise en stationnarité dépend directement du verdict qui précède. Si la série est TS (tendance déterministe), on retire cette tendance en estimant sa forme par les moindres carrés, en y incluant, le cas échéant, les indicatrices des ruptures confirmées, puisqu'une rupture confirmée fait partie de la description déterministe de la série. Si la série est DS (racine unitaire), on la différencie : d'abord au niveau saisonnier si la saisonnalité s'est révélée stochastique, puis en différence ordinaire ; cet ordre n'est pas arbitraire, il évite d'introduire une différenciation ordinaire excessive avant d'avoir traité la composante saisonnière. Les deux traitements ne se combinent pas sur la même composante : une tendance qu'on a déjà retirée par régression ne se différencie pas en plus.`,
  },

  adf_kpss_pp_concordance: {
    title: 'Lire ensemble ADF, KPSS et Phillips-Perron',
    body:
      [
        "Ces tests n'ont pas la même hypothèse nulle, ce qui les rend complémentaires plutôt que redondants. L'ADF et le Phillips-Perron ont pour hypothèse nulle la présence d'une racine unitaire (on souhaite la rejeter pour conclure à la stationnarité) ; le KPSS a l'hypothèse inverse, la stationnarité (on souhaite ne pas la rejeter). Le Phillips-Perron corrige l'ADF pour l'hétéroscédasticité et l'autocorrélation par une méthode non paramétrique plutôt que par l'ajout de retards.",
        "**Pourquoi deux blocs de tests, et non un seul.** Un test de racine unitaire n'a de puissance que contre l'alternative que sa partie déterministe sait représenter. Un ADF avec constante seule, appliqué à une série stationnaire autour d'une tendance, ne rejette pratiquement jamais : la tendance qu'il n'a pas modélisée est absorbée par le terme de retard. Chaque test est donc lu contre le KPSS qui teste la MÊME forme déterministe, comme le prescrivent Kwiatkowski, Phillips, Schmidt et Shin (1992) : constante seule contre KPSS de niveau, constante et tendance contre KPSS de tendance. Croiser les deux appariements ne teste rien de défini.",
        "**La règle.** La série est stationnaire DE NIVEAU si, dans le premier bloc, l'ADF et le Phillips-Perron rejettent la racine unitaire et que le KPSS de niveau ne rejette pas. Elle est stationnaire AUTOUR D'UNE TENDANCE si, dans le second bloc, ils rejettent tous deux, que le KPSS de niveau rejette (il subsiste bien une tendance) et que le KPSS de tendance, lui, ne rejette pas. Ce second cas n'est pas une contradiction : les tests y disent tous la même chose, à savoir qu'il ne reste aucune racine unitaire mais une tendance déterministe que la modélisation devra porter.",
        "Des verdicts réellement contradictoires n'invalident pas la démarche ; ils indiquent qu'il reste probablement une rupture non traitée, un choix de retards à revoir, ou un échantillon trop court pour trancher nettement.",
      ].join('\n\n'),
  },

  moments_revealed: {
    title: 'Pourquoi peut-on enfin calculer la moyenne et la variance',
    body:
      `À l'étape Exploration, cette même carte était volontairement absente : pour une série non stationnaire, l'espérance et la variance dépendent du temps, et leur calcul global n'estimait aucun paramètre stable. Ce n'est plus le cas ici. Après la transformation appliquée à cette étape, la série est stationnaire : par définition, ses moments ne dépendent plus de la date à laquelle on les évalue. La moyenne affichée est donc désormais une véritable estimation d'un paramètre du processus, et non plus la moyenne accidentelle d'une trajectoire qui évoluait dans le temps.`,
  },

  acf_pacf_identification: {
    title: 'Une nouvelle lecture de l’ACF et de la PACF : identifier le modèle',
    body: [
      "À l'exploration, l'ACF et la PACF étaient lues comme des symptômes, sur une série qui n'était pas encore stationnaire. Ici, sur la série désormais stationnaire, elles servent à un usage différent et plus précis : identifier l'ordre d'un modèle ARMA, selon la méthodologie de Box et Jenkins.",
      "- Une fonction d'autocorrélation qui s'annule nettement après un certain retard q est la signature d'un processus **MA(q)**.",
      "- Une fonction d'autocorrélation partielle qui s'annule nettement après un retard p est la signature d'un processus **AR(p)**.",
      "- Si les deux décroissent progressivement sans coupure nette, un modèle ARMA mixte est probable.",
      "Ces ordres suggérés seront proposés comme point de départ à l'étape Modélisation. Un point de départ à ajuster, pas une conclusion automatique.",
    ].join('\n'),
  },
}

export default stationarityInfo
