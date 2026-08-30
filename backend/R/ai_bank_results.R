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
    label = function(ctx) trv("RMSE, MAE ou MAPE : quelle métrique regarder ?",
                              "RMSE, MAE or MAPE: which metric should I look at?"),
    applies = function(ctx) length(ctx$evaluation %||% list()) > 0,
    facts = function(sid, ctx) {
      ev <- ctx$evaluation %||% list()
      out <- list(.aq_fact(trv("Métrique de classement retenue", "Ranking metric used"), toupper(.aq_chr(ev$metric_used))))
      for (r in ev$ranking %||% list()) out[[length(out) + 1L]] <- .aq_fact(
        sprintf("%s%s", .aq_chr(r$label_fr), if (isTRUE(r$is_baseline)) trv(" (référence naïve)", " (naive benchmark)") else ""),
        sprintf(trv("RMSE = %s · MAE = %s · MAPE = %s %% · U de Theil = %s",
                    "RMSE = %s · MAE = %s · MAPE = %s%% · Theil's U = %s"),
                .aq_num(r$rmse), .aq_num(r$mae), .aq_num(r$mape), .aq_num(r$theil_u)))
      out
    },
    note_fr = "Elles ne mesurent pas la même chose, et le choix devrait dépendre de ce qui vous coûte cher.

Le RMSE élève les erreurs au carré : une erreur de 10 pèse cent fois une erreur de 1. Il pénalise donc lourdement les grosses erreurs. Choisissez-le si une grosse erreur est disproportionnellement coûteuse : une rupture de stock, un dépassement de capacité. C'est aussi la métrique cohérente avec l'estimation par moindres carrés, donc celle que les modèles ARIMA minimisent de fait.

Le MAE traite toutes les erreurs proportionnellement. Il est plus robuste aux valeurs extrêmes et plus facile à expliquer : « en moyenne, on se trompe de tant d'unités ». Choisissez-le si le coût de l'erreur est linéaire. Notez qu'il est minimisé par la MÉDIANE conditionnelle, là où le RMSE l'est par la moyenne ; sur une distribution asymétrique, les deux ne désignent pas la même prévision.

Le MAPE exprime l'erreur en pourcentage, ce qui le rend comparable entre séries d'unités différentes. Mais il a de vrais défauts : il explose quand la série approche zéro, il n'est pas défini si elle vaut zéro, et il est ASYMÉTRIQUE : il pénalise plus les surestimations que les sous-estimations, ce qui biaise le classement vers les modèles qui sous-prévoient. Ne l'utilisez que sur des séries strictement positives et bien au-dessus de zéro.

Un mot sur le U de Theil, plus utile qu'on ne croit : il vaut 1 pour une marche aléatoire. En dessous de 1, votre modèle bat la persistance naïve ; au-dessus, il fait moins bien que « demain sera comme aujourd'hui ». C'est une lecture immédiate qu'aucune des trois autres ne donne.

Et le principe qui prime sur tout : choisissez la métrique AVANT de voir les résultats. La choisir après revient à sélectionner celle qui fait gagner votre modèle préféré.",
    sources_fr = "Hyndman & Koehler (2006) ; Theil (1966) ; Hyndman & Athanasopoulos, FPP3, ch. 5.8.",
    note_en = "They do not measure the same thing, and the choice should depend on what actually costs you money.

RMSE squares the errors: an error of 10 weighs a hundred times an error of 1. It therefore penalizes large errors heavily. Choose it if a large error is disproportionately costly: a stock-out, a capacity overrun. It is also the metric consistent with least-squares estimation, so effectively the one ARIMA models minimize.

MAE treats all errors proportionally. It is more robust to extreme values and easier to explain: \"on average, we are off by this many units\". Choose it if the cost of an error is linear. Note that it is minimized by the conditional MEDIAN, whereas RMSE is minimized by the mean; on a skewed distribution, the two do not point to the same forecast.

MAPE expresses the error as a percentage, making it comparable across series with different units. But it has real flaws: it explodes as the series approaches zero, it is undefined if the series equals zero, and it is ASYMMETRIC: it penalizes overestimation more than underestimation, which biases the ranking toward models that under-forecast. Use it only on strictly positive series, well above zero.

A word on Theil's U, more useful than it seems: it equals 1 for a random walk. Below 1, your model beats naive persistence; above 1, it does worse than \"tomorrow will be like today\". That is an immediate reading none of the other three gives.

And the principle that overrides all: choose the metric BEFORE seeing the results. Choosing it afterward amounts to picking the one that makes your favorite model win.",
    sources_en = "Hyndman & Koehler (2006); Theil (1966); Hyndman & Athanasopoulos, FPP3, ch. 5.8."
  ),

  list(
    id = "fc_diebold_mariano",
    step = "forecast",
    label = function(ctx) trv("Que dit exactement le test de Diebold-Mariano ?",
                              "What exactly does the Diebold-Mariano test say?"),
    applies = function(ctx) length((ctx$evaluation %||% list())$dm_tests %||% list()) > 0,
    facts = function(sid, ctx) {
      out <- list(.aq_fact(trv("Taille du jeu de test", "Test set size"),
                           sprintf("%s observations", .aq_num((ctx$evaluation %||% list())$test_h, 6))))
      for (t in (ctx$evaluation %||% list())$dm_tests %||% list()) out[[length(out) + 1L]] <- .aq_fact(
        .aq_chr(t$label_fr),
        sprintf(trv("statistique = %s · p = %s · %s", "statistic = %s · p = %s · %s"), .aq_num(t$statistic),
                .aq_num(t$p_value), .aq_chr(t$message_fr, trv("—", "—"))))
      out
    },
    note_fr = "Il répond à une question précise, et à une seule : l'écart de précision entre DEUX prévisions est-il distinguable du hasard d'échantillonnage ?

Le raisonnement est élégant. On calcule la différence des pertes (les erreurs au carré, par exemple) période par période, et l'on teste si cette différence a une moyenne nulle. H0 : « les deux prévisions ont la même précision espérée ». Rejeter, c'est conclure que l'une est réellement meilleure.

Pourquoi en a-t-on besoin ? Parce qu'un écart de RMSE, à lui seul, ne prouve rien. Sur un test de 12 points, un modèle peut afficher un RMSE de 3,04 contre 3,61 pour un autre et n'être pas meilleur du tout : l'écart tient à quelques mois favorables. Comparer deux nombres n'est pas un test statistique, et c'est là que beaucoup d'analyses s'arrêtent, à tort.

Ce qu'il ne dit PAS, et c'est aussi important. Il ne dit pas quel modèle est « vrai ». Il ne dit pas que le gagnant restera meilleur demain. Et un non-rejet ne signifie pas que les modèles sont équivalents : il signifie que le test n'a pas assez de puissance pour trancher, nuance décisive sur un test court, où il est fréquent de ne rien pouvoir conclure.

Trois précautions d'usage. Le test suppose des erreurs stationnaires ; il est prévu pour des prévisions NON emboîtées (comparer un ARMA(1,1) à un ARMA(2,2) qui le contient est un usage discutable). Il faut l'ajuster pour l'horizon h, les erreurs multi-pas étant autocorrélées par construction. Et enchaîner de nombreuses comparaisons par paires multiplie le risque de faux positif.

En pratique : si Diebold-Mariano ne rejette pas, dites-le et choisissez sur un autre critère : la parcimonie, l'interprétabilité, le coût. C'est un résultat honnête, pas un échec.",
    sources_fr = "Diebold & Mariano (1995), Journal of Business & Economic Statistics ; Harvey, Leybourne & Newbold (1997).",
    note_en = "It answers one precise question, and only one: is the accuracy gap between TWO forecasts distinguishable from sampling chance?

The reasoning is elegant. The difference in losses (squared errors, for instance) is computed period by period, and whether that difference has a zero mean is tested. H0: \"the two forecasts have the same expected accuracy\". Rejecting it means concluding one is genuinely better.

Why is it needed? Because an RMSE gap, on its own, proves nothing. On a 12-point test, one model may show an RMSE of 3.04 against 3.61 for another and not be better at all: the gap may be due to a few favorable months. Comparing two numbers is not a statistical test, and that is where many analyses wrongly stop.

What it does NOT say is just as important. It does not say which model is \"true\". It does not say the winner will stay better tomorrow. And a non-rejection does not mean the models are equivalent: it means the test lacks the power to decide, a decisive nuance on a short test, where it is common to be unable to conclude anything.

Three usage precautions. The test assumes stationary errors; it is designed for NON-nested forecasts (comparing an ARMA(1,1) to an ARMA(2,2) that contains it is a questionable use). It must be adjusted for the horizon h, since multi-step errors are autocorrelated by construction. And chaining many pairwise comparisons multiplies the risk of a false positive.

In practice: if Diebold-Mariano does not reject, say so and choose on another criterion: parsimony, interpretability, cost. That is an honest result, not a failure.",
    sources_en = "Diebold & Mariano (1995), Journal of Business & Economic Statistics; Harvey, Leybourne & Newbold (1997)."
  ),

  list(
    id = "fc_intervalle_large",
    step = "forecast",
    label = function(ctx) trv("Pourquoi mon intervalle de prévision s'élargit-il autant ?",
                              "Why does my forecast interval widen so much?"),
    applies = function(ctx) length(ctx$forecast %||% list()) > 0,
    facts = function(sid, ctx) {
      fc <- ctx$forecast %||% list()
      out <- list(
        .aq_fact(trv("Modèle utilisé", "Model used"), .aq_chr(fc$model_fr)),
        .aq_fact(trv("Horizon", "Horizon"), sprintf(trv("%s périodes", "%s periods"), .aq_num(fc$horizon, 4))))
      rows <- fc$rows %||% list()
      if (length(rows) >= 2) {
        f <- rows[[1]]; l <- rows[[length(rows)]]
        w1 <- suppressWarnings(as.numeric(f$hi95) - as.numeric(f$lo95))
        wn <- suppressWarnings(as.numeric(l$hi95) - as.numeric(l$lo95))
        out[[length(out) + 1L]] <- .aq_fact(sprintf(trv("Largeur de l'intervalle à 95 %% au 1er pas (%s)", "95%% interval width at step 1 (%s)"), .aq_chr(f$date)),
                                            .aq_num(w1))
        out[[length(out) + 1L]] <- .aq_fact(sprintf(trv("Largeur au dernier pas (%s)", "Width at the last step (%s)"), .aq_chr(l$date)),
                                            .aq_num(wn))
        if (is.finite(w1) && is.finite(wn) && w1 > 0) out[[length(out) + 1L]] <- .aq_fact(
          trv("Facteur d'élargissement", "Widening factor"), sprintf("× %s", .aq_num(wn / w1, 3)))
      }
      for (s in setdiff(names(ctx$stationarity %||% list()), c("done", "verdict", "summary"))) {
        io <- .aq_stat_row(ctx, s)$integration_order %||% list()
        out[[length(out) + 1L]] <- .aq_fact(sprintf(trv("Différenciation (%s)", "Differencing (%s)"), .aq_series_label(ctx, s)),
          sprintf("d = %s, D = %s", .aq_num(io$d %||% 0, 2), .aq_num(io$D %||% 0, 2)))
      }
      out
    },
    note_fr = "Parce que l'incertitude s'ACCUMULE, et que c'est le comportement correct : un intervalle qui resterait constant serait le signe d'un problème.

À un pas, vous n'ignorez qu'un seul choc futur. À douze pas, vous en ignorez douze, et chacun s'ajoute aux précédents. Pour un modèle stationnaire, cette accumulation converge : l'intervalle se stabilise à la variance inconditionnelle du processus, et la prévision centrale revient vers la moyenne. Pour un modèle DIFFÉRENCIÉ (d = 1), il n'y a pas de convergence : les chocs s'incorporent définitivement au niveau, la variance croît sans borne, et l'intervalle s'ouvre en racine de l'horizon. Si votre série a été différenciée, un intervalle qui s'élargit franchement n'est pas un défaut : c'est la traduction fidèle du fait qu'une série DS n'a pas de niveau de référence.

Ce que l'intervalle NE couvre PAS est plus important encore que ce qu'il couvre. Il ne couvre QUE l'aléa du modèle retenu, en supposant que la structure estimée sur le passé reste valable. Il ignore donc l'incertitude sur les paramètres eux-mêmes (souvent négligée), l'erreur de SPÉCIFICATION (et si ce n'était pas le bon modèle ?), et surtout les ruptures futures et les chocs inédits. C'est pour cela que les intervalles réels sont presque toujours trop ÉTROITS en pratique : les études de couverture montrent qu'un intervalle à 95 % en couvre souvent bien moins.

Autrement dit, un intervalle large n'est pas une faiblesse à corriger : c'est de l'honnêteté. La vraie question à se poser n'est pas « comment le resserrer ? » mais « à quel horizon reste-t-il assez informatif pour décider ? ». Si l'intervalle à 12 mois couvre la moitié de la plage historique, la prévision à 12 mois ne sert à rien, et le savoir vaut mieux que l'ignorer.",
    sources_fr = "Hyndman & Athanasopoulos, FPP3, ch. 5.5 et 9.8 ; Chatfield (1993), calculating interval forecasts.",
    note_en = "Because uncertainty ACCUMULATES, and that is the correct behavior: an interval that stayed constant would be a sign of a problem.

At one step, only one future shock is unknown. At twelve steps, twelve are unknown, each adding to the previous ones. For a stationary model, this accumulation converges: the interval stabilizes at the process' unconditional variance, and the central forecast reverts to the mean. For a DIFFERENCED model (d = 1), there is no convergence: shocks are permanently absorbed into the level, the variance grows without bound, and the interval opens as the square root of the horizon. If your series was differenced, an interval that widens sharply is not a flaw: it is the faithful translation of the fact that a DS series has no reference level.

What the interval does NOT cover matters even more than what it covers. It covers ONLY the randomness of the chosen model, assuming the structure estimated on the past remains valid. It therefore ignores uncertainty about the parameters themselves (often overlooked), specification error (what if this wasn't the right model?), and above all future breaks and unprecedented shocks. That is why real intervals are almost always too NARROW in practice: coverage studies show a nominal 95% interval often covers much less.

In other words, a wide interval is not a weakness to fix: it is honesty. The real question to ask is not \"how do I narrow it?\" but \"at what horizon is it still informative enough to decide?\". If the 12-month interval spans half the historical range, the 12-month forecast is useless, and knowing that is better than ignoring it.",
    sources_en = "Hyndman & Athanasopoulos, FPP3, ch. 5.5 and 9.8; Chatfield (1993), calculating interval forecasts."
  ),

  list(
    id = "fc_meilleur_ou_pas",
    step = "forecast",
    label = function(ctx) {
      ev <- ctx$evaluation %||% list()
      m <- .aq_chr(ev$best_model, "")
      if (nzchar(m)) sprintf(trv("« %s » est en tête : puis-je conclure que c'est le meilleur ?",
                                 "\"%s\" is in the lead: can I conclude it is the best?"), m)
      else trv("Le modèle en tête du classement est-il vraiment le meilleur ?",
               "Is the model at the top of the ranking really the best one?")
    },
    applies = function(ctx) length((ctx$evaluation %||% list())$ranking %||% list()) > 0,
    facts = function(sid, ctx) {
      ev <- ctx$evaluation %||% list()
      out <- list(
        .aq_fact(trv("Modèle en tête", "Model in the lead"), .aq_chr(ev$best_model)),
        .aq_fact(trv("Métrique", "Metric"), sprintf("%s = %s", toupper(.aq_chr(ev$metric_used)),
                                     .aq_num(ev$best_metric_value))),
        .aq_fact(trv("Taille du test", "Test set size"), sprintf("%s observations", .aq_num(ev$test_h, 6))))
      for (t in ev$dm_tests %||% list()) out[[length(out) + 1L]] <- .aq_fact(
        trv("Test de significativité de l'écart", "Significance test on the gap"), .aq_chr(t$message_fr, trv("—", "—")))
      out
    },
    note_fr = "Avec trois réserves, dont au moins une s'applique presque toujours.

D'ABORD, un écart de métrique n'est pas une preuve. Regardez le test de Diebold-Mariano : s'il ne rejette pas, l'écart observé peut être du bruit d'échantillonnage, et « en tête » ne veut alors pas dire « meilleur ». Sur un test court, c'est le cas le plus fréquent, et il faut le dire plutôt que de laisser le classement parler tout seul.

ENSUITE, « meilleur sur CE test » n'est pas « meilleur en général ». Le classement est établi sur une seule fenêtre, à une seule période. Un autre découpage pourrait inverser l'ordre. C'est précisément ce que la validation à origine glissante (étape 6) apporte en plus : plusieurs origines, donc une vue moins dépendante d'une fenêtre particulière.

ENFIN, méfiez-vous du biais de sélection que vous vous infligez. Si vous avez évalué dix modèles, le premier est en partie le plus chanceux : sur dix candidats équivalents, l'un sortira devant par hasard. Plus vous en comparez, plus le gagnant est optimiste. Et si vous avez estimé de nouveaux modèles APRÈS avoir ouvert le test, celui-ci n'est plus vierge, et cette application le signale d'ailleurs dans les limites du rapport.

Que faire, alors ? Si Diebold-Mariano ne départage pas, choisissez sur d'autres critères : la parcimonie, l'interprétabilité, la robustesse des hypothèses, le coût de mise en œuvre. Un modèle légèrement moins bon mais dont les résidus sont propres et qui s'explique en une phrase vaut mieux qu'un gagnant fragile et opaque. Et vérifiez toujours que le gagnant bat les naïves : s'il ne les bat pas, sa complexité n'est pas justifiée, quel que soit son rang.",
    sources_fr = "Diebold & Mariano (1995) ; Hyndman & Athanasopoulos, FPP3, ch. 5 ; White (2000), reality check.",
    note_en = "With three caveats, at least one of which almost always applies.

FIRST, a metric gap is not proof. Look at the Diebold-Mariano test: if it does not reject, the observed gap may be sampling noise, and \"in the lead\" then does not mean \"better\". On a short test, this is the most frequent case, and it should be said rather than letting the ranking speak for itself.

NEXT, \"best on THIS test\" is not \"best in general\". The ranking is established on a single window, over a single period. A different split could reverse the order. This is precisely what rolling-origin validation (step 6) adds: several origins, hence a view less dependent on one particular window.

FINALLY, beware the selection bias you inflict on yourself. If you evaluated ten models, the first is partly the luckiest one: among ten equivalent candidates, one will come out ahead by chance. The more you compare, the more optimistic the winner. And if you estimated new models AFTER opening the test, it is no longer pristine, and this application in fact flags this in the report's limitations.

What to do, then? If Diebold-Mariano does not settle it, choose on other criteria: parsimony, interpretability, robustness of assumptions, implementation cost. A slightly worse model with clean residuals that can be explained in one sentence beats a fragile, opaque winner. And always check that the winner beats the naive benchmarks: if it does not, its complexity is not justified, whatever its rank.",
    sources_en = "Diebold & Mariano (1995); Hyndman & Athanasopoulos, FPP3, ch. 5; White (2000), reality check."
  ),

  list(
    id = "fc_evaluation_irreversible",
    step = "forecast",
    label = function(ctx) trv("Pourquoi l'évaluation sur le test est-elle irréversible ?",
                              "Why is evaluation on the test set irreversible?"),
    applies = function(ctx) (ctx$meta$test_h %||% 0) > 0,
    facts = function(sid, ctx) {
      ev <- ctx$evaluation %||% list()
      list(
        .aq_fact(trv("Jeu de test réservé", "Test set reserved"), sprintf("%s observations", .aq_num(ctx$meta$test_h, 6))),
        .aq_fact(trv("Test déjà ouvert", "Test already opened"),
                 if (length(ev) > 0) sprintf(trv("oui, le %s", "yes, on %s"), .aq_chr(ev$at)) else trv("non", "no")),
        .aq_fact(trv("Modèles figés par l'évaluation", "Models frozen by the evaluation"), sprintf("%d", length(ev$run_ids %||% list()))))
    },
    note_fr = "Parce que le jeu de test ne vaut que tant qu'il est VIERGE, et qu'on ne peut pas le redevenir.

Le raisonnement est celui-ci. Le test mesure la performance sur des données que le modèle n'a jamais vues. Cette propriété disparaît à la seconde où VOUS les voyez : si vous constatez que votre SARIMA rate le test, puis retournez ajuster ses ordres, puis réévaluez, vous avez utilisé le test pour CHOISIR le modèle. Il est devenu un second jeu d'entraînement, et le chiffre qu'il produit n'est plus une mesure honnête : c'est le meilleur score sur plusieurs essais.

Le piège est qu'aucune ligne de code n'est fausse dans ce scénario. Le calcul est correct ; c'est la SIGNIFICATION du chiffre qui a changé. C'est ce qui rend la fuite si difficile à détecter après coup, et si facile à commettre de bonne foi.

D'où le figeage : une fois évalués, les modèles sont marqués, et l'application journalise l'horodatage de l'ouverture. Elle peut ainsi signaler dans le rapport les modèles estimés APRÈS cette date : pour eux, le test n'est plus vierge, et leur performance annoncée est optimiste.

Ce que vous pouvez faire malgré tout, sans tricher : régler vos modèles autant que vous voulez AVANT d'évaluer, en vous servant de la validation à origine glissante (étape 6) et des critères d'information. C'est précisément à cela qu'ils servent : ils sont votre terrain d'essai. Le test, lui, est l'examen final : on ne le passe qu'une fois.

Si vous devez vraiment recommencer, la seule voie honnête est de le dire dans le rapport.",
    sources_fr = "Hyndman & Athanasopoulos, FPP3, ch. 5 ; Arlot & Celisse (2010), survey on cross-validation.",
    note_en = "Because the test set is only worth something as long as it is PRISTINE, and there is no going back to that state.

The reasoning is this. The test measures performance on data the model has never seen. That property vanishes the instant YOU see it: if you notice your SARIMA misses the test, then go back and adjust its orders, then re-evaluate, you have used the test to CHOOSE the model. It has become a second training set, and the number it produces is no longer an honest measurement: it is the best score across several attempts.

The trap is that no line of code is wrong in this scenario. The computation is correct; it is the MEANING of the number that changed. This is what makes the leak so hard to detect after the fact, and so easy to commit in good faith.

Hence the freezing: once evaluated, models are marked, and the application logs the timestamp of the opening. It can then flag in the report models estimated AFTER that date: for them, the test is no longer pristine, and their reported performance is optimistic.

What you can still do, without cheating: tune your models as much as you like BEFORE evaluating, using rolling-origin validation (step 6) and information criteria. That is precisely what they are for: they are your practice ground. The test, itself, is the final exam: it is taken only once.

If you truly must start over, the only honest path is to say so in the report.",
    sources_en = "Hyndman & Athanasopoulos, FPP3, ch. 5; Arlot & Celisse (2010), survey on cross-validation."
  )
)

# ==============================================================================
# ÉTAPE 8 — ANALYSE DYNAMIQUE
# ==============================================================================
AQ_DYNAMICS <- list(

  list(
    id = "dyn_ordre_cholesky",
    step = "dynamics",
    label = function(ctx) trv("Pourquoi l'ordre des variables change-t-il mes réponses aux impulsions ?",
                              "Why does the order of variables change my impulse responses?"),
    applies = function(ctx) !is.null((ctx$dynamics %||% list())$irf),
    facts = function(sid, ctx) {
      d <- ctx$dynamics %||% list()
      list(
        .aq_fact(trv("Modèle", "Model"), .aq_chr(d$model_fr)),
        .aq_fact(trv("Ordre d'identification retenu", "Identification order used"), .aq_chr(d$order_fr)),
        .aq_fact(trv("Type de choc", "Shock type"), .aq_chr((d$irf %||% list())$shock_fr)),
        .aq_fact(trv("Nombre de variables", "Number of variables"), sprintf("%d", length(ctx$series %||% list()))))
    },
    note_fr = "Parce que l'ordre n'est pas un réglage d'affichage : c'est une HYPOTHÈSE ÉCONOMIQUE, et l'une des plus fortes que vous poserez.

Le problème est structurel. Un VAR estimé donne des résidus CORRÉLÉS entre équations. Or « un choc sur X » n'a de sens que si l'on peut isoler un choc qui n'affecte que X. Il faut donc décomposer la matrice de covariance des résidus pour obtenir des chocs orthogonaux, et cette décomposition n'est pas unique. Les données ne suffisent pas à l'identifier : il faut apporter une information de l'extérieur.

La décomposition de Cholesky apporte cette information sous forme d'un ordre. Elle impose une structure RÉCURSIVE : la première variable ne réagit à AUCUNE autre dans la période courante ; la deuxième réagit à la première seulement ; et ainsi de suite. Autrement dit, vous déclarez qui réagit à qui instantanément. Ce n'est pas neutre, et changer l'ordre change les IRF, parfois du tout au tout.

Le critère pour ordonner est la VITESSE de réaction, pas l'importance. Placez en premier la variable la plus « exogène » à court terme, celle qui met du temps à réagir aux autres : une variable de production ou un prix rigide plutôt qu'une variable financière, qui réagit en quelques minutes à tout.

Deux vérifications s'imposent. Si les résidus sont peu corrélés entre équations, l'ordre importe peu : vous pouvez le dire et passer. S'ils le sont fortement, l'ordre est décisif : testez plusieurs ordres et REPORTEZ les écarts. Un résultat qui survit à plusieurs ordres est solide ; un résultat qui s'inverse ne doit pas être présenté comme un fait.

Cette application ré-estime d'ailleurs le modèle quand vous changez l'ordre, et efface les résultats des autres volets, précisément pour qu'aucun chiffre ne survive sous un ordre qui n'est plus le sien. Notez enfin que les IRF NON orthogonalisées ne dépendent pas de l'ordre : si vous n'avez pas d'hypothèse défendable, c'est une position de repli honnête.",
    sources_fr = "Sims (1980), Macroeconomics and Reality ; Lütkepohl (2005), ch. 2.3 et 9.",
    note_en = "Because the order is not a display setting: it is an ECONOMIC ASSUMPTION, and one of the strongest you will make.

The problem is structural. An estimated VAR gives residuals CORRELATED across equations. Yet \"a shock on X\" only makes sense if a shock affecting X alone can be isolated. The residual covariance matrix must therefore be decomposed to obtain orthogonal shocks, and that decomposition is not unique. The data alone cannot identify it: outside information must be supplied.

Cholesky decomposition supplies that information as an ordering. It imposes a RECURSIVE structure: the first variable reacts to NONE of the others within the current period; the second reacts only to the first; and so on. In other words, you are declaring who reacts to whom instantaneously. This is not neutral, and changing the order changes the IRFs, sometimes completely.

The criterion for ordering is REACTION SPEED, not importance. Place first the variable most \"exogenous\" in the short run, the one slow to react to the others: a production variable or a sticky price rather than a financial variable, which reacts to everything within minutes.

Two checks are needed. If the residuals are weakly correlated across equations, the order barely matters: you can say so and move on. If they are strongly correlated, the order is decisive: test several orderings and REPORT the differences. A result that survives several orderings is solid; a result that flips should not be presented as a fact.

This application in fact re-estimates the model when you change the order, and clears the results of the other panels, precisely so that no number survives under an order that is no longer its own. Note, finally, that NON-orthogonalized IRFs do not depend on the order: if you have no defensible assumption, that is an honest fallback position.",
    sources_en = "Sims (1980), Macroeconomics and Reality; Lütkepohl (2005), ch. 2.3 and 9."
  ),

  list(
    id = "dyn_granger_causalite",
    step = "dynamics",
    label = function(ctx) trv("« X cause Y au sens de Granger » : est-ce une vraie causalité ?",
                              "\"X Granger-causes Y\": is that real causality?"),
    applies = function(ctx) !is.null((ctx$dynamics %||% list())$granger),
    facts = function(sid, ctx) {
      g <- (ctx$dynamics %||% list())$granger %||% list()
      out <- list()
      kept <- Filter(function(c) isTRUE(c$reject), g$cells %||% list())
      out[[length(out) + 1L]] <- .aq_fact(trv("Relations significatives retenues", "Significant relations found"),
        if (length(kept) == 0) trv("aucune au seuil de 5 %", "none at the 5% level")
        else paste(vapply(kept, function(c) sprintf("%s → %s (p = %s)",
          .aq_chr(c$cause_label), .aq_chr(c$effect_label), .aq_num(c$p_value)), character(1)),
          collapse = " · "))
      if (nzchar(.aq_chr(g$warning_fr, ""))) out[[length(out) + 1L]] <- .aq_fact(
        trv("Avertissement méthodologique", "Methodological warning"), .aq_chr(g$warning_fr))
      out
    },
    note_fr = "Non, et le nom est franchement trompeur, et Granger lui-même le regrettait.

Ce que le test dit RÉELLEMENT : le passé de X aide-t-il à prévoir Y, au-delà de ce que le passé de Y prévoit déjà tout seul ? C'est une question de PRÉCÉDENCE PRÉDICTIVE, pas de mécanisme. Le nom exact serait « X précède Y dans l'information disponible ».

Trois raisons pour lesquelles ce n'est pas de la causalité. D'abord, la VARIABLE OMISE : si Z cause à la fois X et Y, mais avec un délai plus court sur X, alors X « cause au sens de Granger » Y alors que le vrai moteur est Z, absent du modèle. C'est le cas le plus fréquent, et le test n'a aucun moyen de le voir. Ensuite, l'ANTICIPATION : si les agents anticipent Y et ajustent X en conséquence, X précède Y alors que la causalité va dans l'autre sens ; l'exemple canonique est un prix d'actif qui « prédit » les bénéfices futurs. Enfin, une causalité instantanée ou plus rapide que la fréquence des données est invisible : sur des données mensuelles, un effet qui se produit en trois jours n'apparaît pas.

Deux précautions techniques que cette application applique. Le test se fait PAR PAIRE, dans l'équation de Y seulement : la fonction standard teste l'exclusion d'une variable dans TOUTES les équations à la fois, ce qui n'est pas le test « X cause Y » que le tableau croisé promet dès qu'il y a trois variables. Et sur des séries I(1) cointégrées, la statistique de Wald sur les retards de niveau ne suit pas une loi du χ² usuelle, d'où la procédure de Toda-Yamamoto, signalée dans l'interface quand elle s'applique.

Comment le formuler honnêtement ? « Le passé de X contient de l'information sur Y » plutôt que « X cause Y ». Et un non-rejet ne prouve rien : il peut venir d'un manque de puissance ou d'un nombre de retards mal choisi.",
    sources_fr = "Granger (1969) ; Toda & Yamamoto (1995) ; Toda & Phillips (1993) ; Lütkepohl (2005), ch. 2.3.",
    note_en = "No, and the name is frankly misleading, as Granger himself regretted.

What the test REALLY says: does the past of X help forecast Y, beyond what the past of Y already predicts on its own? This is a question of PREDICTIVE PRECEDENCE, not of mechanism. The accurate name would be \"X precedes Y in the available information\".

Three reasons this is not causality. First, the OMITTED VARIABLE: if Z causes both X and Y, but with a shorter lag on X, then X \"Granger-causes\" Y while the real driver is Z, absent from the model. This is the most frequent case, and the test has no way to see it. Then, ANTICIPATION: if agents anticipate Y and adjust X accordingly, X precedes Y while causality runs the other way; the canonical example is an asset price \"predicting\" future earnings. Finally, causality that is instantaneous or faster than the data frequency is invisible: on monthly data, an effect that unfolds in three days does not show up.

Two technical precautions this application applies. The test is run PAIRWISE, in Y's equation only: the standard function tests the exclusion of a variable in ALL equations at once, which is not the \"X causes Y\" test the cross-tabulation promises as soon as there are three variables. And on cointegrated I(1) series, the Wald statistic on level lags does not follow the usual χ² distribution, hence the Toda-Yamamoto procedure, flagged in the interface when it applies.

How to phrase it honestly? \"The past of X contains information about Y\" rather than \"X causes Y\". And a non-rejection proves nothing: it may come from a lack of power or a poorly chosen number of lags.",
    sources_en = "Granger (1969); Toda & Yamamoto (1995); Toda & Phillips (1993); Lütkepohl (2005), ch. 2.3."
  ),

  list(
    id = "dyn_fevd_lecture",
    step = "dynamics",
    label = function(ctx) trv("Comment lire la décomposition de la variance (FEVD) ?",
                              "How do I read the variance decomposition (FEVD)?"),
    applies = function(ctx) !is.null((ctx$dynamics %||% list())$fevd),
    facts = function(sid, ctx) {
      f <- (ctx$dynamics %||% list())$fevd %||% list()
      out <- list(.aq_fact(trv("Horizon de décomposition", "Decomposition horizon"), sprintf(trv("%s périodes", "%s periods"), .aq_chr(f$n_ahead))))
      for (r in f$readings %||% list()) out[[length(out) + 1L]] <- .aq_fact(
        trv("Lecture", "Reading"), .aq_chr(r$reading_fr))
      out[[length(out) + 1L]] <- .aq_fact(trv("Ordre d'identification", "Identification order"),
                                          .aq_chr((ctx$dynamics %||% list())$order_fr))
      out
    },
    note_fr = "La FEVD répond à une question complémentaire de celle des IRF, et c'est ce qui la rend utile.

Les IRF disent : quand un choc sur X survient, que fait Y, et pendant combien de temps ? La FEVD dit : parmi tout ce qui rend Y imprévisible à l'horizon h, quelle PART vient des chocs sur X ? La première mesure l'effet d'un choc, la seconde son importance relative dans l'incertitude totale.

Les deux ne coïncident pas, et c'est le point à comprendre. Un choc sur X peut avoir un effet fort et significatif sur Y (belle IRF) tout en n'expliquant que 3 % de sa variance de prévision, simplement parce que les chocs sur X sont rares ou petits. Un effet réel mais marginal.

Comment la lire ? Les parts somment à 100 % pour chaque variable et chaque horizon. À l'horizon 1, une variable s'explique presque entièrement par ses propres chocs : c'est mécanique, les autres n'ont pas encore eu le temps d'agir. Ce qui est instructif, c'est l'ÉVOLUTION : si la part de X dans la variance de Y monte à 40 % à l'horizon 12, X est un moteur durable de Y. Si elle reste à 2 %, le lien est anecdotique, même s'il est statistiquement significatif.

Une variable dont la variance reste expliquée à 90 % par ses propres chocs, à tous les horizons, est essentiellement exogène au système, et c'est un résultat en soi, souvent plus intéressant qu'une causalité.

Deux prudences. La FEVD orthogonalisée dépend de l'ORDRE de Cholesky, exactement comme les IRF : changer l'ordre change les parts, parfois beaucoup. Et ces parts sont estimées, donc entachées d'incertitude : sur un VAR à trois variables et 100 observations, une part de 12 % contre 8 % ne se distingue pas.",
    sources_fr = "Sims (1980) ; Lütkepohl (2005), ch. 2.3.3 ; Enders, ch. 5.",
    note_en = "The FEVD answers a question complementary to the IRFs, which is what makes it useful.

The IRFs say: when a shock hits X, what does Y do, and for how long? The FEVD says: of everything that makes Y unpredictable at horizon h, what SHARE comes from shocks to X? The first measures the effect of a shock, the second its relative weight in the total uncertainty.

The two do not coincide, and that is the point to understand. A shock to X can have a strong, significant effect on Y (a nice IRF) while explaining only 3% of its forecast variance, simply because shocks to X are rare or small. A real but marginal effect.

How to read it? The shares sum to 100% for each variable and horizon. At horizon 1, a variable is almost entirely explained by its own shocks: this is mechanical, the others have not yet had time to act. What is instructive is the EVOLUTION: if X's share in Y's variance rises to 40% at horizon 12, X is a durable driver of Y. If it stays at 2%, the link is anecdotal, even if statistically significant.

A variable whose variance stays 90% explained by its own shocks, at all horizons, is essentially exogenous to the system, and that is a result in itself, often more interesting than a causality.

Two caveats. The orthogonalized FEVD depends on the Cholesky ORDER, exactly like the IRFs: changing the order changes the shares, sometimes a lot. And these shares are estimated, hence carry uncertainty: on a three-variable VAR with 100 observations, a 12% share versus 8% is not distinguishable.",
    sources_en = "Sims (1980); Lütkepohl (2005), ch. 2.3.3; Enders, ch. 5."
  ),

  list(
    id = "dyn_scenario_lucas",
    step = "dynamics",
    label = function(ctx) trv("Que vaut vraiment un scénario simulé ?",
                              "What is a simulated scenario really worth?"),
    applies = function(ctx) length((ctx$dynamics %||% list())$scenarios %||% list()) > 0,
    facts = function(sid, ctx) {
      out <- list()
      for (s in (ctx$dynamics %||% list())$scenarios %||% list()) out[[length(out) + 1L]] <- .aq_fact(
        trv("Scénario simulé", "Simulated scenario"), .aq_chr(s$summary_fr, trv("—", "—")))
      out[[length(out) + 1L]] <- .aq_fact(trv("Référence de comparaison", "Comparison baseline"),
        trv("prévision du MÊME modèle sans choc : les écarts sont des différences, pas des niveaux",
            "forecast from the SAME model with no shock: the gaps are differences, not levels"))
      out
    },
    note_fr = "Il vaut ce que vaut son hypothèse de stabilité, et cette hypothèse est forte.

Ce que le scénario fait techniquement : le VAR étant linéaire, l'écart entre la trajectoire sous choc et la trajectoire de référence est exactement la réponse impulsionnelle décalée à la date du choc. Plusieurs chocs se superposent additivement. Le calcul est donc exact : il n'y a pas d'approximation à ce niveau, et cette application l'a vérifié contre une récursion manuelle indépendante.

Ce qu'il SUPPOSE, en revanche, est beaucoup plus discutable, et c'est la critique de Lucas. Le scénario suppose que les COEFFICIENTS du modèle restent valables sous le choc. Or ces coefficients ont été estimés sur un passé où les agents réagissaient à la politique et à l'environnement de CETTE période. Si le choc que vous simulez est un vrai changement de régime (une réforme, une politique nouvelle), les agents changeront de comportement, et les coefficients estimés ne décriront plus rien. Le modèle vous répondra quand même, avec assurance, et c'est le danger.

En pratique, cela délimite l'usage. Un choc de TAILLE ORDINAIRE (de l'ordre d'un écart-type des résidus), du même genre que ceux observés dans l'échantillon, est raisonnable : c'est ce que le modèle a appris. Un choc de dix écarts-types, ou d'une nature jamais observée, sort du domaine de validité : la réponse est une extrapolation linéaire, pas une prévision.

Trois précautions donc. Restez dans des ordres de grandeur historiques. Rappelez que les écarts sont des DIFFÉRENCES par rapport à une prévision de référence qui a elle-même son incertitude, laquelle n'est pas représentée dans l'écart. Et présentez un scénario comme une exploration cohérente du modèle, jamais comme une prédiction de ce qui arrivera.",
    sources_fr = "Lucas (1976), Econometric Policy Evaluation ; Sims (1980) ; Lütkepohl (2005), ch. 2.",
    note_en = "It is worth as much as its stability assumption, and that assumption is strong.

What the scenario technically does: since the VAR is linear, the gap between the shocked path and the baseline path is exactly the impulse response shifted to the shock date. Several shocks add up additively. The computation is therefore exact: there is no approximation at this level, and this application has verified it against an independent manual recursion.

What it ASSUMES, however, is much more debatable, and this is the Lucas critique. The scenario assumes the model's COEFFICIENTS remain valid under the shock. Yet these coefficients were estimated on a past where agents reacted to the policy and environment of THAT period. If the shock you simulate is a genuine regime change (a reform, a new policy), agents will change their behavior, and the estimated coefficients will no longer describe anything. The model will still answer, confidently, and that is the danger.

In practice, this bounds the use case. A shock of ORDINARY SIZE (on the order of a residual standard deviation), similar to those observed in the sample, is reasonable: it is what the model has learned. A shock of ten standard deviations, or of a kind never observed, falls outside the domain of validity: the response is a linear extrapolation, not a forecast.

Three precautions, then. Stay within historical orders of magnitude. Remember the gaps are DIFFERENCES relative to a baseline forecast that itself carries uncertainty, which is not represented in the gap. And present a scenario as a coherent exploration of the model, never as a prediction of what will happen.",
    sources_en = "Lucas (1976), Econometric Policy Evaluation; Sims (1980); Lütkepohl (2005), ch. 2."
  )
)

# ==============================================================================
# ÉTAPE 9 — RAPPORT
# ==============================================================================
AQ_REPORT <- list(

  list(
    id = "rep_quelles_donnees_ameliorer",
    step = "report",
    label = function(ctx) trv("Quelles données supplémentaires amélioreraient cette prévision ?",
                              "What additional data would improve this forecast?"),
    applies = function(ctx) TRUE,
    facts = function(sid, ctx) {
      out <- list(
        .aq_fact(trv("Séries dans l'analyse", "Series in the analysis"), .aq_num(ctx$meta$n_series, 4)),
        .aq_fact(trv("Observations", "Observations"), .aq_num(ctx$meta$n_obs, 6)),
        .aq_fact(trv("Fréquence", "Frequency"), .aq_chr(ctx$meta$frequency_fr)),
        .aq_fact(trv("Période couverte", "Period covered"), sprintf("%s → %s", .aq_chr(ctx$meta$start), .aq_chr(ctx$meta$end))))
      brk <- Filter(function(b) identical(.aq_chr(b$verdict, ""), "confirmée"),
                    (ctx$anomalies %||% list())$breaks %||% list())
      out[[length(out) + 1L]] <- .aq_fact(trv("Ruptures confirmées", "Confirmed breaks"), sprintf("%d", length(brk)))
      out[[length(out) + 1L]] <- .aq_fact(trv("Valeurs imputées", "Imputed values"),
        .aq_num((ctx$prepare$summary %||% list())$n_imputations %||% 0, 6))
      ev <- ctx$evaluation %||% list()
      if (length(ev) > 0) out[[length(out) + 1L]] <- .aq_fact(trv("Meilleur modèle sur le test", "Best model on the test set"),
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
    sources_fr = "Hyndman & Athanasopoulos, FPP3, ch. 7 et 10 ; Makridakis et al. (2018), M4.",
    note_en = "The question is well put: on a short, univariate series, you quickly reach the limit of what modelling can extract, and the next gain comes from DATA, not a more sophisticated model.

Four avenues, in usual order of return.

First, MORE HISTORY. This is the safest and most underrated lever. Unit-root test power depends on the period covered, estimating a seasonal profile needs several cycles, and machine learning only becomes interesting with hundreds of observations. Extending the series further into the past often costs less than one thinks.

Next, EXPLANATORY VARIABLES. A univariate series can only extrapolate its own dynamics. A leading indicator, a context variable (weather, prices, activity), or simply a correlated series changes the problem: one moves from an ARIMA to a dynamic regression or a VAR, gaining the ability to explain rather than merely extend.

Next, DATA ON EVENTS. If your analysis confirmed breaks or treated outliers, knowing WHAT happened on those dates allows building justified rather than mechanical indicators, and judging whether the event could recur.

Finally, a finer FREQUENCY, if it exists. Weekly data where you only have monthly multiplies the observations and reveals dynamics that aggregation hides. Beware, though: also more noise, and more complex seasonality.

One last, often the most profitable, reflex: if your confirmed breaks or imputations are numerous, the priority is not adding data but checking the QUALITY of what you already have. A better-measured series beats a longer one.",
    sources_en = "Hyndman & Athanasopoulos, FPP3, ch. 7 and 10; Makridakis et al. (2018), M4."
  ),

  list(
    id = "rep_pourquoi_limites",
    step = "report",
    label = function(ctx) trv("Pourquoi énoncer les limites de mon analyse ?",
                              "Why should I state the limitations of my analysis?"),
    applies = function(ctx) TRUE,
    facts = function(sid, ctx) {
      out <- list()
      mods <- ctx$models %||% list()
      bad <- Filter(function(m) .aq_chr(m$hypotheses_status, "") %in%
                    c("violees", "violées", "reserves", "réserves"), mods)
      und <- Filter(function(m) is.na(m$hypotheses_status %||% NA), mods)
      out[[length(out) + 1L]] <- .aq_fact(trv("Modèles avec réserves ou hypothèses violées", "Models with caveats or violated assumptions"), sprintf("%d", length(bad)))
      out[[length(out) + 1L]] <- .aq_fact(trv("Modèles jamais diagnostiqués", "Models never diagnosed"), sprintf("%d", length(und)))
      out[[length(out) + 1L]] <- .aq_fact(trv("Jeu de test", "Test set"),
        if ((ctx$meta$test_h %||% 0) > 0) {
          if (length(ctx$evaluation %||% list()) > 0) trv("réservé et ouvert", "reserved and opened") else trv("réservé mais jamais ouvert", "reserved but never opened")
        } else trv("aucun", "none"))
      out
    },
    note_fr = "Parce que c'est ce qui distingue un travail scientifique d'une plaidoirie, et parce que, très concrètement, cela vous protège.

Un rapport qui n'énonce aucune limite invite son lecteur à les chercher lui-même. Et il en trouvera : un échantillon court, une hypothèse non vérifiée, un test jamais fait. Les découvrir SANS que vous les ayez signalées le conduit à une question dévastatrice : que m'a-t-on caché d'autre ? La crédibilité de l'ensemble s'effondre, y compris des parties solides.

Inversement, un rapport qui dit « ce modèle a des résidus non normaux, ses intervalles sont donc à prendre avec prudence » gagne en autorité sur tout le reste. Le lecteur sait que vous avez regardé. Il peut discuter cette limite précise plutôt que douter de tout.

Il y a aussi une raison proprement scientifique : une conclusion n'a de sens qu'avec son domaine de validité. « La série est DS » n'est pas une vérité absolue, c'est un verdict conditionnel à un échantillon, à des tests de puissance limitée, à un traitement des ruptures. Énoncer ces conditions, c'est énoncer ce que la conclusion signifie réellement.

C'est pourquoi cette application génère la section « Limites » automatiquement, à partir de règles qui lisent votre parcours : test non ouvert, hypothèses violées, stationnarité assumée, échantillon court, modèles estimés après l'ouverture du test. Elle ne peut pas tout voir (elle ne juge ni la pertinence de vos variables ni la qualité de votre source, et le dit), mais elle garantit qu'aucune réserve mesurable ne sera passée sous silence par simple oubli de rédaction.

Une limite énoncée n'affaiblit pas une conclusion. Elle la délimite, ce qui est très différent.",
    sources_fr = "Hyndman & Athanasopoulos, FPP3, ch. 5 ; Leamer (1983), Let's Take the Con Out of Econometrics.",
    note_en = "Because it is what sets scientific work apart from advocacy, and because, very concretely, it protects you.

A report that states no limitation invites its reader to look for them. And they will find some: a short sample, an unchecked assumption, a test never run. Discovering them WITHOUT you having flagged them leads to a devastating question: what else was hidden from me? The credibility of the whole thing collapses, including the solid parts.

Conversely, a report that says \"this model has non-normal residuals, so its intervals should be read with caution\" gains authority on everything else. The reader knows you looked. They can discuss that specific limitation rather than doubt everything.

There is also a properly scientific reason: a conclusion only makes sense with its domain of validity. \"The series is DS\" is not an absolute truth, it is a verdict conditional on a sample, on tests of limited power, on how breaks were treated. Stating these conditions is stating what the conclusion actually means.

That is why this application generates the \"Limitations\" section automatically, from rules that read your journey: test not opened, assumptions violated, stationarity assumed, short sample, models estimated after the test was opened. It cannot see everything (it judges neither the relevance of your variables nor the quality of your source, and says so), but it guarantees that no measurable caveat will be silently missed by an oversight in writing.

A stated limitation does not weaken a conclusion. It bounds it, which is very different.",
    sources_en = "Hyndman & Athanasopoulos, FPP3, ch. 5; Leamer (1983), Let's Take the Con Out of Econometrics."
  )
)
