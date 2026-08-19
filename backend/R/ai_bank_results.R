# ==============================================================================
# ISSEA Time Series Studio — Banque de questions : étapes 7-9 (P10 / TS-110)
# ------------------------------------------------------------------------------
# Prévision & Comparaison · Analyse dynamique · Rapport.
# Schéma et principes : voir R/ai_question_bank.R (3 couches, prédicats, doctrine).
# ==============================================================================

# ==============================================================================
# ÉTAPE 7 — PRÉVISION & COMPARAISON
# ==============================================================================
AQ_FORECAST <- list(

  list(
    id = "fc_rmse_ou_mae",
    step = "forecast",
    label = function(ctx) "RMSE, MAE ou MAPE : quelle métrique regarder ?",
    applies = function(ctx) length(ctx$evaluation %||% list()) > 0,
    facts = function(sid, ctx) {
      ev <- ctx$evaluation %||% list()
      out <- list(.aq_fact("Métrique de classement retenue", toupper(.aq_chr(ev$metric_used))))
      for (r in ev$ranking %||% list()) out[[length(out) + 1L]] <- .aq_fact(
        sprintf("%s%s", .aq_chr(r$label_fr), if (isTRUE(r$is_baseline)) " (référence naïve)" else ""),
        sprintf("RMSE = %s · MAE = %s · MAPE = %s %% · U de Theil = %s",
                .aq_num(r$rmse), .aq_num(r$mae), .aq_num(r$mape), .aq_num(r$theil_u)))
      out
    },
    note_fr = "Elles ne mesurent pas la même chose, et le choix devrait dépendre de ce qui vous coûte cher.

Le RMSE élève les erreurs au carré : une erreur de 10 pèse cent fois une erreur de 1. Il pénalise donc lourdement les grosses erreurs. Choisissez-le si une grosse erreur est disproportionnellement coûteuse : une rupture de stock, un dépassement de capacité. C'est aussi la métrique cohérente avec l'estimation par moindres carrés, donc celle que les modèles ARIMA minimisent de fait.

Le MAE traite toutes les erreurs proportionnellement. Il est plus robuste aux valeurs extrêmes et plus facile à expliquer : « en moyenne, on se trompe de tant d'unités ». Choisissez-le si le coût de l'erreur est linéaire. Notez qu'il est minimisé par la MÉDIANE conditionnelle, là où le RMSE l'est par la moyenne ; sur une distribution asymétrique, les deux ne désignent pas la même prévision.

Le MAPE exprime l'erreur en pourcentage, ce qui le rend comparable entre séries d'unités différentes. Mais il a de vrais défauts : il explose quand la série approche zéro, il n'est pas défini si elle vaut zéro, et il est ASYMÉTRIQUE : il pénalise plus les surestimations que les sous-estimations, ce qui biaise le classement vers les modèles qui sous-prévoient. Ne l'utilisez que sur des séries strictement positives et bien au-dessus de zéro.

Un mot sur le U de Theil, plus utile qu'on ne croit : il vaut 1 pour une marche aléatoire. En dessous de 1, votre modèle bat la persistance naïve ; au-dessus, il fait moins bien que « demain sera comme aujourd'hui ». C'est une lecture immédiate qu'aucune des trois autres ne donne.

Et le principe qui prime sur tout : choisissez la métrique AVANT de voir les résultats. La choisir après revient à sélectionner celle qui fait gagner votre modèle préféré.",
    sources_fr = "Hyndman & Koehler (2006) ; Theil (1966) ; Hyndman & Athanasopoulos, FPP3, ch. 5.8."
  ),

  list(
    id = "fc_diebold_mariano",
    step = "forecast",
    label = function(ctx) "Que dit exactement le test de Diebold-Mariano ?",
    applies = function(ctx) length((ctx$evaluation %||% list())$dm_tests %||% list()) > 0,
    facts = function(sid, ctx) {
      out <- list(.aq_fact("Taille du jeu de test",
                           sprintf("%s observations", .aq_num((ctx$evaluation %||% list())$test_h, 6))))
      for (t in (ctx$evaluation %||% list())$dm_tests %||% list()) out[[length(out) + 1L]] <- .aq_fact(
        .aq_chr(t$label_fr),
        sprintf("statistique = %s · p = %s · %s", .aq_num(t$statistic),
                .aq_num(t$p_value), .aq_chr(t$message_fr, "—")))
      out
    },
    note_fr = "Il répond à une question précise, et à une seule : l'écart de précision entre DEUX prévisions est-il distinguable du hasard d'échantillonnage ?

Le raisonnement est élégant. On calcule la différence des pertes (les erreurs au carré, par exemple) période par période, et l'on teste si cette différence a une moyenne nulle. H0 : « les deux prévisions ont la même précision espérée ». Rejeter, c'est conclure que l'une est réellement meilleure.

Pourquoi en a-t-on besoin ? Parce qu'un écart de RMSE, à lui seul, ne prouve rien. Sur un test de 12 points, un modèle peut afficher un RMSE de 3,04 contre 3,61 pour un autre et n'être pas meilleur du tout : l'écart tient à quelques mois favorables. Comparer deux nombres n'est pas un test statistique, et c'est là que beaucoup d'analyses s'arrêtent, à tort.

Ce qu'il ne dit PAS, et c'est aussi important. Il ne dit pas quel modèle est « vrai ». Il ne dit pas que le gagnant restera meilleur demain. Et un non-rejet ne signifie pas que les modèles sont équivalents : il signifie que le test n'a pas assez de puissance pour trancher, nuance décisive sur un test court, où il est fréquent de ne rien pouvoir conclure.

Trois précautions d'usage. Le test suppose des erreurs stationnaires ; il est prévu pour des prévisions NON emboîtées (comparer un ARMA(1,1) à un ARMA(2,2) qui le contient est un usage discutable). Il faut l'ajuster pour l'horizon h, les erreurs multi-pas étant autocorrélées par construction. Et enchaîner de nombreuses comparaisons par paires multiplie le risque de faux positif.

En pratique : si Diebold-Mariano ne rejette pas, dites-le et choisissez sur un autre critère : la parcimonie, l'interprétabilité, le coût. C'est un résultat honnête, pas un échec.",
    sources_fr = "Diebold & Mariano (1995), Journal of Business & Economic Statistics ; Harvey, Leybourne & Newbold (1997)."
  ),

  list(
    id = "fc_intervalle_large",
    step = "forecast",
    label = function(ctx) "Pourquoi mon intervalle de prévision s'élargit-il autant ?",
    applies = function(ctx) length(ctx$forecast %||% list()) > 0,
    facts = function(sid, ctx) {
      fc <- ctx$forecast %||% list()
      out <- list(
        .aq_fact("Modèle utilisé", .aq_chr(fc$model_fr)),
        .aq_fact("Horizon", sprintf("%s périodes", .aq_num(fc$horizon, 4))))
      rows <- fc$rows %||% list()
      if (length(rows) >= 2) {
        f <- rows[[1]]; l <- rows[[length(rows)]]
        w1 <- suppressWarnings(as.numeric(f$hi95) - as.numeric(f$lo95))
        wn <- suppressWarnings(as.numeric(l$hi95) - as.numeric(l$lo95))
        out[[length(out) + 1L]] <- .aq_fact(sprintf("Largeur de l'intervalle à 95 %% au 1er pas (%s)", .aq_chr(f$date)),
                                            .aq_num(w1))
        out[[length(out) + 1L]] <- .aq_fact(sprintf("Largeur au dernier pas (%s)", .aq_chr(l$date)),
                                            .aq_num(wn))
        if (is.finite(w1) && is.finite(wn) && w1 > 0) out[[length(out) + 1L]] <- .aq_fact(
          "Facteur d'élargissement", sprintf("× %s", .aq_num(wn / w1, 3)))
      }
      for (s in setdiff(names(ctx$stationarity %||% list()), c("done", "verdict", "summary"))) {
        io <- .aq_stat_row(ctx, s)$integration_order %||% list()
        out[[length(out) + 1L]] <- .aq_fact(sprintf("Différenciation (%s)", .aq_series_label(ctx, s)),
          sprintf("d = %s, D = %s", .aq_num(io$d %||% 0, 2), .aq_num(io$D %||% 0, 2)))
      }
      out
    },
    note_fr = "Parce que l'incertitude s'ACCUMULE, et que c'est le comportement correct : un intervalle qui resterait constant serait le signe d'un problème.

À un pas, vous n'ignorez qu'un seul choc futur. À douze pas, vous en ignorez douze, et chacun s'ajoute aux précédents. Pour un modèle stationnaire, cette accumulation converge : l'intervalle se stabilise à la variance inconditionnelle du processus, et la prévision centrale revient vers la moyenne. Pour un modèle DIFFÉRENCIÉ (d = 1), il n'y a pas de convergence : les chocs s'incorporent définitivement au niveau, la variance croît sans borne, et l'intervalle s'ouvre en racine de l'horizon. Si votre série a été différenciée, un intervalle qui s'élargit franchement n'est pas un défaut : c'est la traduction fidèle du fait qu'une série DS n'a pas de niveau de référence.

Ce que l'intervalle NE couvre PAS est plus important encore que ce qu'il couvre. Il ne couvre QUE l'aléa du modèle retenu, en supposant que la structure estimée sur le passé reste valable. Il ignore donc l'incertitude sur les paramètres eux-mêmes (souvent négligée), l'erreur de SPÉCIFICATION (et si ce n'était pas le bon modèle ?), et surtout les ruptures futures et les chocs inédits. C'est pour cela que les intervalles réels sont presque toujours trop ÉTROITS en pratique : les études de couverture montrent qu'un intervalle à 95 % en couvre souvent bien moins.

Autrement dit, un intervalle large n'est pas une faiblesse à corriger : c'est de l'honnêteté. La vraie question à se poser n'est pas « comment le resserrer ? » mais « à quel horizon reste-t-il assez informatif pour décider ? ». Si l'intervalle à 12 mois couvre la moitié de la plage historique, la prévision à 12 mois ne sert à rien, et le savoir vaut mieux que l'ignorer.",
    sources_fr = "Hyndman & Athanasopoulos, FPP3, ch. 5.5 et 9.8 ; Chatfield (1993), calculating interval forecasts."
  ),

  list(
    id = "fc_meilleur_ou_pas",
    step = "forecast",
    label = function(ctx) {
      ev <- ctx$evaluation %||% list()
      m <- .aq_chr(ev$best_model, "")
      if (nzchar(m)) sprintf("« %s » est en tête : puis-je conclure que c'est le meilleur ?", m)
      else "Le modèle en tête du classement est-il vraiment le meilleur ?"
    },
    applies = function(ctx) length((ctx$evaluation %||% list())$ranking %||% list()) > 0,
    facts = function(sid, ctx) {
      ev <- ctx$evaluation %||% list()
      out <- list(
        .aq_fact("Modèle en tête", .aq_chr(ev$best_model)),
        .aq_fact("Métrique", sprintf("%s = %s", toupper(.aq_chr(ev$metric_used)),
                                     .aq_num(ev$best_metric_value))),
        .aq_fact("Taille du test", sprintf("%s observations", .aq_num(ev$test_h, 6))))
      for (t in ev$dm_tests %||% list()) out[[length(out) + 1L]] <- .aq_fact(
        "Test de significativité de l'écart", .aq_chr(t$message_fr, "—"))
      out
    },
    note_fr = "Avec trois réserves, dont au moins une s'applique presque toujours.

D'ABORD, un écart de métrique n'est pas une preuve. Regardez le test de Diebold-Mariano : s'il ne rejette pas, l'écart observé peut être du bruit d'échantillonnage, et « en tête » ne veut alors pas dire « meilleur ». Sur un test court, c'est le cas le plus fréquent, et il faut le dire plutôt que de laisser le classement parler tout seul.

ENSUITE, « meilleur sur CE test » n'est pas « meilleur en général ». Le classement est établi sur une seule fenêtre, à une seule période. Un autre découpage pourrait inverser l'ordre. C'est précisément ce que la validation à origine glissante (étape 6) apporte en plus : plusieurs origines, donc une vue moins dépendante d'une fenêtre particulière.

ENFIN, méfiez-vous du biais de sélection que vous vous infligez. Si vous avez évalué dix modèles, le premier est en partie le plus chanceux : sur dix candidats équivalents, l'un sortira devant par hasard. Plus vous en comparez, plus le gagnant est optimiste. Et si vous avez estimé de nouveaux modèles APRÈS avoir ouvert le test, celui-ci n'est plus vierge, et cette application le signale d'ailleurs dans les limites du rapport.

Que faire, alors ? Si Diebold-Mariano ne départage pas, choisissez sur d'autres critères : la parcimonie, l'interprétabilité, la robustesse des hypothèses, le coût de mise en œuvre. Un modèle légèrement moins bon mais dont les résidus sont propres et qui s'explique en une phrase vaut mieux qu'un gagnant fragile et opaque. Et vérifiez toujours que le gagnant bat les naïves : s'il ne les bat pas, sa complexité n'est pas justifiée, quel que soit son rang.",
    sources_fr = "Diebold & Mariano (1995) ; Hyndman & Athanasopoulos, FPP3, ch. 5 ; White (2000), reality check."
  ),

  list(
    id = "fc_evaluation_irreversible",
    step = "forecast",
    label = function(ctx) "Pourquoi l'évaluation sur le test est-elle irréversible ?",
    applies = function(ctx) (ctx$meta$test_h %||% 0) > 0,
    facts = function(sid, ctx) {
      ev <- ctx$evaluation %||% list()
      list(
        .aq_fact("Jeu de test réservé", sprintf("%s observations", .aq_num(ctx$meta$test_h, 6))),
        .aq_fact("Test déjà ouvert",
                 if (length(ev) > 0) sprintf("oui, le %s", .aq_chr(ev$at)) else "non"),
        .aq_fact("Modèles figés par l'évaluation", sprintf("%d", length(ev$run_ids %||% list()))))
    },
    note_fr = "Parce que le jeu de test ne vaut que tant qu'il est VIERGE, et qu'on ne peut pas le redevenir.

Le raisonnement est celui-ci. Le test mesure la performance sur des données que le modèle n'a jamais vues. Cette propriété disparaît à la seconde où VOUS les voyez : si vous constatez que votre SARIMA rate le test, puis retournez ajuster ses ordres, puis réévaluez, vous avez utilisé le test pour CHOISIR le modèle. Il est devenu un second jeu d'entraînement, et le chiffre qu'il produit n'est plus une mesure honnête : c'est le meilleur score sur plusieurs essais.

Le piège est qu'aucune ligne de code n'est fausse dans ce scénario. Le calcul est correct ; c'est la SIGNIFICATION du chiffre qui a changé. C'est ce qui rend la fuite si difficile à détecter après coup, et si facile à commettre de bonne foi.

D'où le figeage : une fois évalués, les modèles sont marqués, et l'application journalise l'horodatage de l'ouverture. Elle peut ainsi signaler dans le rapport les modèles estimés APRÈS cette date : pour eux, le test n'est plus vierge, et leur performance annoncée est optimiste.

Ce que vous pouvez faire malgré tout, sans tricher : régler vos modèles autant que vous voulez AVANT d'évaluer, en vous servant de la validation à origine glissante (étape 6) et des critères d'information. C'est précisément à cela qu'ils servent : ils sont votre terrain d'essai. Le test, lui, est l'examen final : on ne le passe qu'une fois.

Si vous devez vraiment recommencer, la seule voie honnête est de le dire dans le rapport.",
    sources_fr = "Hyndman & Athanasopoulos, FPP3, ch. 5 ; Arlot & Celisse (2010), survey on cross-validation."
  )
)

# ==============================================================================
# ÉTAPE 8 — ANALYSE DYNAMIQUE
# ==============================================================================
AQ_DYNAMICS <- list(

  list(
    id = "dyn_ordre_cholesky",
    step = "dynamics",
    label = function(ctx) "Pourquoi l'ordre des variables change-t-il mes réponses aux impulsions ?",
    applies = function(ctx) !is.null((ctx$dynamics %||% list())$irf),
    facts = function(sid, ctx) {
      d <- ctx$dynamics %||% list()
      list(
        .aq_fact("Modèle", .aq_chr(d$model_fr)),
        .aq_fact("Ordre d'identification retenu", .aq_chr(d$order_fr)),
        .aq_fact("Type de choc", .aq_chr((d$irf %||% list())$shock_fr)),
        .aq_fact("Nombre de variables", sprintf("%d", length(ctx$series %||% list()))))
    },
    note_fr = "Parce que l'ordre n'est pas un réglage d'affichage : c'est une HYPOTHÈSE ÉCONOMIQUE, et l'une des plus fortes que vous poserez.

Le problème est structurel. Un VAR estimé donne des résidus CORRÉLÉS entre équations. Or « un choc sur X » n'a de sens que si l'on peut isoler un choc qui n'affecte que X. Il faut donc décomposer la matrice de covariance des résidus pour obtenir des chocs orthogonaux, et cette décomposition n'est pas unique. Les données ne suffisent pas à l'identifier : il faut apporter une information de l'extérieur.

La décomposition de Cholesky apporte cette information sous forme d'un ordre. Elle impose une structure RÉCURSIVE : la première variable ne réagit à AUCUNE autre dans la période courante ; la deuxième réagit à la première seulement ; et ainsi de suite. Autrement dit, vous déclarez qui réagit à qui instantanément. Ce n'est pas neutre, et changer l'ordre change les IRF, parfois du tout au tout.

Le critère pour ordonner est la VITESSE de réaction, pas l'importance. Placez en premier la variable la plus « exogène » à court terme, celle qui met du temps à réagir aux autres : une variable de production ou un prix rigide plutôt qu'une variable financière, qui réagit en quelques minutes à tout.

Deux vérifications s'imposent. Si les résidus sont peu corrélés entre équations, l'ordre importe peu : vous pouvez le dire et passer. S'ils le sont fortement, l'ordre est décisif : testez plusieurs ordres et REPORTEZ les écarts. Un résultat qui survit à plusieurs ordres est solide ; un résultat qui s'inverse ne doit pas être présenté comme un fait.

Cette application ré-estime d'ailleurs le modèle quand vous changez l'ordre, et efface les résultats des autres volets, précisément pour qu'aucun chiffre ne survive sous un ordre qui n'est plus le sien. Notez enfin que les IRF NON orthogonalisées ne dépendent pas de l'ordre : si vous n'avez pas d'hypothèse défendable, c'est une position de repli honnête.",
    sources_fr = "Sims (1980), Macroeconomics and Reality ; Lütkepohl (2005), ch. 2.3 et 9."
  ),

  list(
    id = "dyn_granger_causalite",
    step = "dynamics",
    label = function(ctx) "« X cause Y au sens de Granger » : est-ce une vraie causalité ?",
    applies = function(ctx) !is.null((ctx$dynamics %||% list())$granger),
    facts = function(sid, ctx) {
      g <- (ctx$dynamics %||% list())$granger %||% list()
      out <- list()
      kept <- Filter(function(c) isTRUE(c$reject), g$cells %||% list())
      out[[length(out) + 1L]] <- .aq_fact("Relations significatives retenues",
        if (length(kept) == 0) "aucune au seuil de 5 %"
        else paste(vapply(kept, function(c) sprintf("%s → %s (p = %s)",
          .aq_chr(c$cause_label), .aq_chr(c$effect_label), .aq_num(c$p_value)), character(1)),
          collapse = " · "))
      if (nzchar(.aq_chr(g$warning_fr, ""))) out[[length(out) + 1L]] <- .aq_fact(
        "Avertissement méthodologique", .aq_chr(g$warning_fr))
      out
    },
    note_fr = "Non, et le nom est franchement trompeur, et Granger lui-même le regrettait.

Ce que le test dit RÉELLEMENT : le passé de X aide-t-il à prévoir Y, au-delà de ce que le passé de Y prévoit déjà tout seul ? C'est une question de PRÉCÉDENCE PRÉDICTIVE, pas de mécanisme. Le nom exact serait « X précède Y dans l'information disponible ».

Trois raisons pour lesquelles ce n'est pas de la causalité. D'abord, la VARIABLE OMISE : si Z cause à la fois X et Y, mais avec un délai plus court sur X, alors X « cause au sens de Granger » Y alors que le vrai moteur est Z, absent du modèle. C'est le cas le plus fréquent, et le test n'a aucun moyen de le voir. Ensuite, l'ANTICIPATION : si les agents anticipent Y et ajustent X en conséquence, X précède Y alors que la causalité va dans l'autre sens ; l'exemple canonique est un prix d'actif qui « prédit » les bénéfices futurs. Enfin, une causalité instantanée ou plus rapide que la fréquence des données est invisible : sur des données mensuelles, un effet qui se produit en trois jours n'apparaît pas.

Deux précautions techniques que cette application applique. Le test se fait PAR PAIRE, dans l'équation de Y seulement : la fonction standard teste l'exclusion d'une variable dans TOUTES les équations à la fois, ce qui n'est pas le test « X cause Y » que le tableau croisé promet dès qu'il y a trois variables. Et sur des séries I(1) cointégrées, la statistique de Wald sur les retards de niveau ne suit pas une loi du χ² usuelle, d'où la procédure de Toda-Yamamoto, signalée dans l'interface quand elle s'applique.

Comment le formuler honnêtement ? « Le passé de X contient de l'information sur Y » plutôt que « X cause Y ». Et un non-rejet ne prouve rien : il peut venir d'un manque de puissance ou d'un nombre de retards mal choisi.",
    sources_fr = "Granger (1969) ; Toda & Yamamoto (1995) ; Toda & Phillips (1993) ; Lütkepohl (2005), ch. 2.3."
  ),

  list(
    id = "dyn_fevd_lecture",
    step = "dynamics",
    label = function(ctx) "Comment lire la décomposition de la variance (FEVD) ?",
    applies = function(ctx) !is.null((ctx$dynamics %||% list())$fevd),
    facts = function(sid, ctx) {
      f <- (ctx$dynamics %||% list())$fevd %||% list()
      out <- list(.aq_fact("Horizon de décomposition", sprintf("%s périodes", .aq_chr(f$n_ahead))))
      for (r in f$readings %||% list()) out[[length(out) + 1L]] <- .aq_fact(
        "Lecture", .aq_chr(r$reading_fr))
      out[[length(out) + 1L]] <- .aq_fact("Ordre d'identification",
                                          .aq_chr((ctx$dynamics %||% list())$order_fr))
      out
    },
    note_fr = "La FEVD répond à une question complémentaire de celle des IRF, et c'est ce qui la rend utile.

Les IRF disent : quand un choc sur X survient, que fait Y, et pendant combien de temps ? La FEVD dit : parmi tout ce qui rend Y imprévisible à l'horizon h, quelle PART vient des chocs sur X ? La première mesure l'effet d'un choc, la seconde son importance relative dans l'incertitude totale.

Les deux ne coïncident pas, et c'est le point à comprendre. Un choc sur X peut avoir un effet fort et significatif sur Y (belle IRF) tout en n'expliquant que 3 % de sa variance de prévision, simplement parce que les chocs sur X sont rares ou petits. Un effet réel mais marginal.

Comment la lire ? Les parts somment à 100 % pour chaque variable et chaque horizon. À l'horizon 1, une variable s'explique presque entièrement par ses propres chocs : c'est mécanique, les autres n'ont pas encore eu le temps d'agir. Ce qui est instructif, c'est l'ÉVOLUTION : si la part de X dans la variance de Y monte à 40 % à l'horizon 12, X est un moteur durable de Y. Si elle reste à 2 %, le lien est anecdotique, même s'il est statistiquement significatif.

Une variable dont la variance reste expliquée à 90 % par ses propres chocs, à tous les horizons, est essentiellement exogène au système, et c'est un résultat en soi, souvent plus intéressant qu'une causalité.

Deux prudences. La FEVD orthogonalisée dépend de l'ORDRE de Cholesky, exactement comme les IRF : changer l'ordre change les parts, parfois beaucoup. Et ces parts sont estimées, donc entachées d'incertitude : sur un VAR à trois variables et 100 observations, une part de 12 % contre 8 % ne se distingue pas.",
    sources_fr = "Sims (1980) ; Lütkepohl (2005), ch. 2.3.3 ; Enders, ch. 5."
  ),

  list(
    id = "dyn_scenario_lucas",
    step = "dynamics",
    label = function(ctx) "Que vaut vraiment un scénario simulé ?",
    applies = function(ctx) length((ctx$dynamics %||% list())$scenarios %||% list()) > 0,
    facts = function(sid, ctx) {
      out <- list()
      for (s in (ctx$dynamics %||% list())$scenarios %||% list()) out[[length(out) + 1L]] <- .aq_fact(
        "Scénario simulé", .aq_chr(s$summary_fr, "—"))
      out[[length(out) + 1L]] <- .aq_fact("Référence de comparaison",
        "prévision du MÊME modèle sans choc : les écarts sont des différences, pas des niveaux")
      out
    },
    note_fr = "Il vaut ce que vaut son hypothèse de stabilité, et cette hypothèse est forte.

Ce que le scénario fait techniquement : le VAR étant linéaire, l'écart entre la trajectoire sous choc et la trajectoire de référence est exactement la réponse impulsionnelle décalée à la date du choc. Plusieurs chocs se superposent additivement. Le calcul est donc exact : il n'y a pas d'approximation à ce niveau, et cette application l'a vérifié contre une récursion manuelle indépendante.

Ce qu'il SUPPOSE, en revanche, est beaucoup plus discutable, et c'est la critique de Lucas. Le scénario suppose que les COEFFICIENTS du modèle restent valables sous le choc. Or ces coefficients ont été estimés sur un passé où les agents réagissaient à la politique et à l'environnement de CETTE période. Si le choc que vous simulez est un vrai changement de régime (une réforme, une politique nouvelle), les agents changeront de comportement, et les coefficients estimés ne décriront plus rien. Le modèle vous répondra quand même, avec assurance, et c'est le danger.

En pratique, cela délimite l'usage. Un choc de TAILLE ORDINAIRE (de l'ordre d'un écart-type des résidus), du même genre que ceux observés dans l'échantillon, est raisonnable : c'est ce que le modèle a appris. Un choc de dix écarts-types, ou d'une nature jamais observée, sort du domaine de validité : la réponse est une extrapolation linéaire, pas une prévision.

Trois précautions donc. Restez dans des ordres de grandeur historiques. Rappelez que les écarts sont des DIFFÉRENCES par rapport à une prévision de référence qui a elle-même son incertitude, laquelle n'est pas représentée dans l'écart. Et présentez un scénario comme une exploration cohérente du modèle, jamais comme une prédiction de ce qui arrivera.",
    sources_fr = "Lucas (1976), Econometric Policy Evaluation ; Sims (1980) ; Lütkepohl (2005), ch. 2."
  )
)

# ==============================================================================
# ÉTAPE 9 — RAPPORT
# ==============================================================================
AQ_REPORT <- list(

  list(
    id = "rep_quelles_donnees_ameliorer",
    step = "report",
    label = function(ctx) "Quelles données supplémentaires amélioreraient cette prévision ?",
    applies = function(ctx) TRUE,
    facts = function(sid, ctx) {
      out <- list(
        .aq_fact("Séries dans l'analyse", .aq_num(ctx$meta$n_series, 4)),
        .aq_fact("Observations", .aq_num(ctx$meta$n_obs, 6)),
        .aq_fact("Fréquence", .aq_chr(ctx$meta$frequency_fr)),
        .aq_fact("Période couverte", sprintf("%s → %s", .aq_chr(ctx$meta$start), .aq_chr(ctx$meta$end))))
      brk <- Filter(function(b) identical(.aq_chr(b$verdict, ""), "confirmée"),
                    (ctx$anomalies %||% list())$breaks %||% list())
      out[[length(out) + 1L]] <- .aq_fact("Ruptures confirmées", sprintf("%d", length(brk)))
      out[[length(out) + 1L]] <- .aq_fact("Valeurs imputées",
        .aq_num((ctx$prepare$summary %||% list())$n_imputations %||% 0, 6))
      ev <- ctx$evaluation %||% list()
      if (length(ev) > 0) out[[length(out) + 1L]] <- .aq_fact("Meilleur modèle sur le test",
        sprintf("%s (%s = %s)", .aq_chr(ev$best_model), toupper(.aq_chr(ev$metric_used)),
                .aq_num(ev$best_metric_value)))
      out
    },
    note_fr = "La question est bien posée : sur une série courte et univariée, on atteint vite la limite de ce que la modélisation peut extraire, et le gain suivant vient des DONNÉES, pas d'un modèle plus sophistiqué.

Quatre pistes, par ordre de rendement habituel.

D'abord, PLUS D'HISTORIQUE. C'est le levier le plus sûr et le plus sous-estimé. La puissance des tests de racine unitaire dépend de la période couverte, l'estimation d'un profil saisonnier demande plusieurs cycles, et le machine learning ne devient intéressant qu'avec des centaines d'observations. Rallonger la série vers le passé coûte souvent moins cher qu'on ne croit.

Ensuite, des VARIABLES EXPLICATIVES. Une série univariée ne peut extrapoler que sa propre dynamique. Un indicateur avancé, une variable de contexte (météo, prix, activité), ou simplement une série corrélée transforment le problème : on passe d'un ARIMA à une régression dynamique ou à un VAR, et l'on gagne la possibilité d'expliquer plutôt que seulement de prolonger.

Ensuite, des DONNÉES SUR LES ÉVÉNEMENTS. Si votre analyse a confirmé des ruptures ou traité des atypiques, savoir CE QUI s'est passé à ces dates permet de construire des indicatrices justifiées plutôt que mécaniques, et de juger si l'événement peut se reproduire.

Enfin, une FRÉQUENCE plus fine, si elle existe. Des données hebdomadaires là où vous n'avez que du mensuel multiplient les observations et révèlent des dynamiques que l'agrégation masque. Attention toutefois : plus de bruit aussi, et une saisonnalité plus complexe.

Un dernier réflexe, souvent le plus rentable : si vos ruptures confirmées ou vos imputations sont nombreuses, la priorité n'est pas d'ajouter des données mais de vérifier la QUALITÉ de celles que vous avez. Une série mieux mesurée bat une série plus longue.",
    sources_fr = "Hyndman & Athanasopoulos, FPP3, ch. 7 et 10 ; Makridakis et al. (2018), M4."
  ),

  list(
    id = "rep_pourquoi_limites",
    step = "report",
    label = function(ctx) "Pourquoi énoncer les limites de mon analyse ?",
    applies = function(ctx) TRUE,
    facts = function(sid, ctx) {
      out <- list()
      mods <- ctx$models %||% list()
      bad <- Filter(function(m) .aq_chr(m$hypotheses_status, "") %in%
                    c("violees", "violées", "reserves", "réserves"), mods)
      und <- Filter(function(m) is.na(m$hypotheses_status %||% NA), mods)
      out[[length(out) + 1L]] <- .aq_fact("Modèles avec réserves ou hypothèses violées", sprintf("%d", length(bad)))
      out[[length(out) + 1L]] <- .aq_fact("Modèles jamais diagnostiqués", sprintf("%d", length(und)))
      out[[length(out) + 1L]] <- .aq_fact("Jeu de test",
        if ((ctx$meta$test_h %||% 0) > 0) {
          if (length(ctx$evaluation %||% list()) > 0) "réservé et ouvert" else "réservé mais jamais ouvert"
        } else "aucun")
      out
    },
    note_fr = "Parce que c'est ce qui distingue un travail scientifique d'une plaidoirie, et parce que, très concrètement, cela vous protège.

Un rapport qui n'énonce aucune limite invite son lecteur à les chercher lui-même. Et il en trouvera : un échantillon court, une hypothèse non vérifiée, un test jamais fait. Les découvrir SANS que vous les ayez signalées le conduit à une question dévastatrice : que m'a-t-on caché d'autre ? La crédibilité de l'ensemble s'effondre, y compris des parties solides.

Inversement, un rapport qui dit « ce modèle a des résidus non normaux, ses intervalles sont donc à prendre avec prudence » gagne en autorité sur tout le reste. Le lecteur sait que vous avez regardé. Il peut discuter cette limite précise plutôt que douter de tout.

Il y a aussi une raison proprement scientifique : une conclusion n'a de sens qu'avec son domaine de validité. « La série est DS » n'est pas une vérité absolue, c'est un verdict conditionnel à un échantillon, à des tests de puissance limitée, à un traitement des ruptures. Énoncer ces conditions, c'est énoncer ce que la conclusion signifie réellement.

C'est pourquoi cette application génère la section « Limites » automatiquement, à partir de règles qui lisent votre parcours : test non ouvert, hypothèses violées, stationnarité assumée, échantillon court, modèles estimés après l'ouverture du test. Elle ne peut pas tout voir (elle ne juge ni la pertinence de vos variables ni la qualité de votre source, et le dit), mais elle garantit qu'aucune réserve mesurable ne sera passée sous silence par simple oubli de rédaction.

Une limite énoncée n'affaiblit pas une conclusion. Elle la délimite, ce qui est très différent.",
    sources_fr = "Hyndman & Athanasopoulos, FPP3, ch. 5 ; Leamer (1983), Let's Take the Con Out of Econometrics."
  )
)
