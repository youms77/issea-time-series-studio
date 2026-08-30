# ==============================================================================
# ISSEA Time Series Studio — Banque de questions : étapes 4-6 (P10 / TS-110)
# ------------------------------------------------------------------------------
# Stationnarisation · Économétrie · Machine Learning.
# Schéma et principes : voir R/ai_question_bank.R (3 couches, prédicats, doctrine).
# ==============================================================================

# ==============================================================================
# ÉTAPE 4 — STATIONNARISATION
# ==============================================================================
AQ_STATIONARITY <- list(

  # --- LA question de l'utilisateur : stochastique vs déterministe -------------
  list(
    id = "stat_stochastique_vs_deterministe",
    step = "stationarity",
    label = function(ctx) {
      s <- .aq_first_series(ctx)
      ur <- .aq_chr((.aq_stat_row(ctx, s)$unitroot %||% list())$conclusion_fr, "")
      if (grepl("\\bDS\\b|stochastique|racine unitaire", ur, ignore.case = TRUE))
        trv("Pourquoi un modèle stochastique (DS) plutôt que déterministe (TS) ici ?",
            "Why a stochastic (DS) model rather than a deterministic (TS) one here?")
      else if (grepl("\\bTS\\b|déterministe", ur, ignore.case = TRUE))
        trv("Pourquoi un modèle déterministe (TS) plutôt que stochastique (DS) ici ?",
            "Why a deterministic (TS) model rather than a stochastic (DS) one here?")
      else trv("Tendance déterministe ou stochastique : comment trancher ?",
               "Deterministic or stochastic trend: how to decide?")
    },
    applies = function(ctx) length(ctx$stationarity %||% list()) > 0,
    facts = function(sid, ctx) {
      out <- list()
      for (s in setdiff(names(ctx$stationarity %||% list()), c("done", "verdict", "summary"))) {
        row <- .aq_stat_row(ctx, s); lbl <- .aq_series_label(ctx, s)
        tf <- .aq_chr((row$trend_form %||% list())$form_fr, "")
        if (nzchar(tf)) out[[length(out) + 1L]] <- .aq_fact(sprintf(trv("Forme de tendance retenue (%s)", "Trend form retained (%s)"), lbl), tf)
        ur <- .aq_chr((row$unitroot %||% list())$conclusion_fr, "")
        if (nzchar(ur)) out[[length(out) + 1L]] <- .aq_fact(sprintf(trv("Conclusion du test séquentiel (%s)", "Sequential test conclusion (%s)"), lbl), ur)
        io <- row$integration_order %||% list()
        out[[length(out) + 1L]] <- .aq_fact(sprintf(trv("Différenciation appliquée (%s)", "Differencing applied (%s)"), lbl),
          sprintf("d = %s, D = %s", .aq_num(io$d %||% 0, 2), .aq_num(io$D %||% 0, 2)))
        if (isTRUE(row$assumed)) out[[length(out) + 1L]] <- .aq_fact(
          sprintf(trv("Attention (%s)", "Caution (%s)"), lbl),
          trv("stationnarité ASSUMÉE par choix explicite, non établie par les tests",
              "stationarity ASSUMED by explicit choice, not established by the tests"))
      }
      brk <- Filter(function(b) nzchar(.aq_chr(b$verdict, "")), (ctx$anomalies %||% list())$breaks %||% list())
      for (b in brk) out[[length(out) + 1L]] <- .aq_fact(
        sprintf(trv("Rupture du %s", "Break of %s"), .aq_chr(b$date)),
        sprintf("%s : %s", .aq_chr(b$verdict), .aq_chr(b$justification_fr, trv("—", "—"))))
      out
    },
    note_fr = "C'est la question la plus lourde de conséquences de toute l'analyse, parce qu'elle ne porte pas sur un réglage mais sur la NATURE du processus.

Une tendance déterministe (TS, trend-stationary) dit : la série oscille autour d'une trajectoire fixée, et un choc s'estompe : elle revient toujours à sa droite. Une tendance stochastique (DS, difference-stationary) dit l'inverse : il n'y a pas de trajectoire de référence, et un choc s'incorpore DÉFINITIVEMENT au niveau. La série ne « revient » nulle part.

Les deux courbes peuvent être visuellement indiscernables, et pourtant tout les sépare. Sur un TS, on retire la tendance estimée (détrendage) et l'on peut prévoir un retour à la droite ; sur un DS, on différencie, et la prévision de long terme est un palier avec des intervalles qui s'élargissent sans borne. Appliquer le mauvais traitement est coûteux dans les deux sens : différencier un TS (surdifférenciation) injecte une racine unitaire dans la partie MA et gonfle la variance ; détrendre un DS laisse une racine unitaire dans les résidus et conduit à des régressions fallacieuses.

C'est le test de racine unitaire qui tranche, et cette application suit la stratégie SÉQUENTIELLE de Dolado-Jenkinson-Sosvilla-Rivero (modèle avec constante et tendance, puis avec constante, puis nu) plutôt qu'un ADF isolé. La raison est technique mais décisive : les valeurs critiques de l'ADF dépendent des termes déterministes inclus, et tester au mauvais niveau donne un verdict faux, d'où l'arbre 3→2→1 avec les statistiques jointes φ₃ et φ₁.

Deux prudences pour finir. La puissance de ces tests est FAIBLE : ne pas rejeter la racine unitaire n'est pas la prouver, surtout sur un échantillon court. Et une RUPTURE non prise en compte fait conclure à tort à une racine unitaire (Perron, 1989) : c'est exactement pourquoi cette application compare l'ADF standard à un test à rupture (Zivot-Andrews) avant de trancher.",
    sources_fr = "Nelson & Plosser (1982) ; Dickey & Fuller (1979) ; Dolado, Jenkinson & Sosvilla-Rivero (1990) ; Perron (1989) ; Zivot & Andrews (1992) ; Enders, ch. 4.",
    note_en = "This is the question with the heaviest consequences in the whole analysis, because it does not concern a setting but the NATURE of the process.

A deterministic trend (TS, trend-stationary) says: the series oscillates around a fixed path, and a shock fades: it always returns to its line. A stochastic trend (DS, difference-stationary) says the opposite: there is no reference path, and a shock is incorporated PERMANENTLY into the level. The series does not \"return\" anywhere.

The two curves can be visually indistinguishable, and yet everything separates them. On a TS, the estimated trend is removed (detrending) and a return to the line can be forecast; on a DS, differencing is applied, and the long-term forecast is a plateau with intervals that widen without bound. Applying the wrong treatment is costly both ways: differencing a TS (overdifferencing) injects a unit root into the MA part and inflates the variance; detrending a DS leaves a unit root in the residuals and leads to spurious regressions.

It is the unit-root test that decides, and this application follows the SEQUENTIAL strategy of Dolado-Jenkinson-Sosvilla-Rivero (model with constant and trend, then with constant, then bare) rather than an isolated ADF. The reason is technical but decisive: ADF critical values depend on the deterministic terms included, and testing at the wrong level gives a wrong verdict, hence the 3→2→1 tree with the joint statistics φ₃ and φ₁.

Two final cautions. The power of these tests is LOW: failing to reject the unit root does not prove it, especially on a short sample. And an unaccounted BREAK wrongly leads to concluding there is a unit root (Perron, 1989): that is exactly why this application compares the standard ADF against a break test (Zivot-Andrews) before deciding.",
    sources_en = "Nelson & Plosser (1982); Dickey & Fuller (1979); Dolado, Jenkinson & Sosvilla-Rivero (1990); Perron (1989); Zivot & Andrews (1992); Enders, ch. 4."
  ),

  list(
    id = "stat_adf_kpss_contradictoires",
    step = "stationarity",
    label = function(ctx) trv("Que faire si l'ADF et le KPSS se contredisent ?",
                              "What should I do if the ADF and KPSS tests contradict each other?"),
    applies = function(ctx) any(vapply(setdiff(names(ctx$stationarity %||% list()),
                                               c("done", "verdict", "summary")),
      function(s) nzchar(.aq_chr(.aq_stat_row(ctx, s)$verdict, "")), logical(1))),
    facts = function(sid, ctx) {
      out <- list()
      for (s in setdiff(names(ctx$stationarity %||% list()), c("done", "verdict", "summary"))) {
        v <- .aq_chr(.aq_stat_row(ctx, s)$verdict, "")
        # L'ENUM ne doit pas atteindre l'utilisateur, ni le modèle : « a_revoir »
        # s'affichait tel quel dans les faits, et le LLM le recopiait.
        if (nzchar(v)) out[[length(out) + 1L]] <- .aq_fact(
          sprintf(trv("Verdict de validation (%s)", "Validation verdict (%s)"), .aq_series_label(ctx, s)), stat_verdict_fr(v))
      }
      out
    },
    note_fr = "D'abord comprendre que les deux tests ne posent PAS la même question, et que leurs hypothèses nulles sont inversées.

L'ADF a pour H0 « il y a une racine unitaire » : rejeter, c'est conclure à la stationnarité. Le KPSS a pour H0 « la série est stationnaire » : rejeter, c'est conclure à la non-stationnarité. Ils ne sont donc pas redondants : ils s'éclairent, et c'est pour cela que cette application les affiche ensemble à la validation.

Quatre configurations, dont deux confortables et deux instructives. ADF rejette + KPSS ne rejette pas : stationnaire, les deux tests concordent. ADF ne rejette pas + KPSS rejette : non stationnaire, ils concordent aussi.

Les cas gênants sont les autres. Si AUCUN ne rejette, les données ne sont pas assez informatives pour trancher : c'est presque toujours un problème d'échantillon court, la puissance de l'ADF étant notoirement faible. Ce n'est pas un bug, c'est un aveu, et il faut le reporter comme tel plutôt que de choisir le test qui arrange.

Si les DEUX rejettent, c'est le cas le plus intéressant : il signale généralement que la série n'est ni I(0) ni I(1) au sens simple. Les suspects habituels sont une rupture structurelle (qui fait échouer les deux), une saisonnalité non traitée, ou une mémoire longue (intégration fractionnaire). La bonne réaction n'est pas de différencier au hasard mais de revenir en arrière : la rupture a-t-elle été traitée ? la saisonnalité l'a-t-elle été ?

Enfin, ne différenciez jamais uniquement parce qu'un test le suggère. Vérifiez qu'après différenciation l'ACF ne présente pas un pic négatif marqué au retard 1 (≈ -0,5) : c'est la signature d'une surdifférenciation.",
    sources_fr = "Kwiatkowski, Phillips, Schmidt & Shin (1992) ; Dickey & Fuller (1979) ; Hyndman & Athanasopoulos, FPP3, ch. 9.",
    note_en = "First understand that the two tests do NOT ask the same question, and that their null hypotheses are reversed.

ADF has as H0 \"there is a unit root\": rejecting means concluding stationarity. KPSS has as H0 \"the series is stationary\": rejecting means concluding non-stationarity. They are therefore not redundant: they shed light on each other, which is why this application shows them together at validation.

Four configurations, two comfortable and two instructive. ADF rejects + KPSS does not reject: stationary, both tests agree. ADF does not reject + KPSS rejects: non-stationary, they also agree.

The awkward cases are the other two. If NEITHER rejects, the data is not informative enough to decide: this is almost always a short-sample problem, ADF's power being notoriously low. This is not a bug, it is an admission, and it should be reported as such rather than picking whichever test is convenient.

If BOTH reject, this is the most interesting case: it usually signals that the series is neither I(0) nor I(1) in the simple sense. The usual suspects are a structural break (which makes both tests fail), untreated seasonality, or long memory (fractional integration). The right reaction is not to difference at random but to step back: has the break been treated? has the seasonality?

Finally, never difference just because a test suggests it. Check that after differencing the ACF does not show a marked negative spike at lag 1 (≈ -0.5): that is the signature of overdifferencing.",
    sources_en = "Kwiatkowski, Phillips, Schmidt & Shin (1992); Dickey & Fuller (1979); Hyndman & Athanasopoulos, FPP3, ch. 9."
  ),

  list(
    id = "stat_pourquoi_d1_pas_d2",
    step = "stationarity",
    label = function(ctx) {
      s <- .aq_first_series(ctx)
      d <- (.aq_stat_row(ctx, s)$integration_order %||% list())$d %||% 0
      sprintf(trv("Pourquoi d = %s et pas davantage ?", "Why d = %s and not more?"), .aq_num(d, 2))
    },
    applies = function(ctx) any(vapply(setdiff(names(ctx$stationarity %||% list()),
                                               c("done", "verdict", "summary")),
      function(s) !is.null((.aq_stat_row(ctx, s)$integration_order %||% list())$d), logical(1))),
    facts = function(sid, ctx) {
      out <- list()
      for (s in setdiff(names(ctx$stationarity %||% list()), c("done", "verdict", "summary"))) {
        io <- .aq_stat_row(ctx, s)$integration_order %||% list()
        out[[length(out) + 1L]] <- .aq_fact(sprintf(trv("Ordres (%s)", "Orders (%s)"), .aq_series_label(ctx, s)),
          sprintf("d = %s, D = %s", .aq_num(io$d %||% 0, 2), .aq_num(io$D %||% 0, 2)))
        v <- .aq_chr(.aq_stat_row(ctx, s)$verdict, "")
        if (nzchar(v)) out[[length(out) + 1L]] <- .aq_fact(
          sprintf(trv("Validation après différenciation (%s)", "Validation after differencing (%s)"), .aq_series_label(ctx, s)), v)
      }
      out
    },
    note_fr = "Parce qu'on différencie le MINIMUM nécessaire, et qu'une différenciation de trop coûte cher.

La règle est simple à énoncer : on différencie jusqu'à ce que les tests ne rejettent plus la stationnarité, et on s'arrête là. En pratique, d = 1 suffit pour l'immense majorité des séries économiques ; d = 2 se rencontre sur des séries à tendance elle-même croissante (une accélération), et se justifie rarement au-delà.

Le danger porte un nom : la SURDIFFÉRENCIATION. Différencier une série déjà stationnaire ne la « stationnarise » pas davantage : cela introduit une racine unitaire dans la partie MOYENNE MOBILE du processus. Concrètement, le modèle devient non inversible, l'estimation devient instable, et la variance de la série différenciée AUGMENTE au lieu de diminuer.

Deux signatures permettent de le détecter, et il faut les vérifier. D'abord l'ACF de la série différenciée : un pic négatif marqué au retard 1, proche de -0,5, est la trace typique d'une différenciation de trop. Ensuite la variance : si différencier une fois de plus l'augmente, vous êtes allé trop loin : revenez en arrière.

Notez enfin que d et D traitent des problèmes distincts et ne se substituent pas. D (différence saisonnière) retire une saisonnalité stochastique ; d retire la tendance. Le modèle « airline » classique de Box-Jenkins, d = 1 et D = 1, est un excellent point de départ pour une série mensuelle à tendance et saisonnalité, et c'est d'ailleurs la spécification que cette application propose sur AirPassengers.",
    sources_fr = "Box & Jenkins, Time Series Analysis ; Hyndman & Athanasopoulos, FPP3, ch. 9.1.",
    note_en = "Because the MINIMUM necessary is differenced, and one differencing too many is costly.

The rule is simple to state: difference until the tests no longer reject stationarity, and stop there. In practice, d = 1 suffices for the vast majority of economic series; d = 2 is found on series whose trend is itself growing (an acceleration), and is rarely justified beyond that.

The danger has a name: OVERDIFFERENCING. Differencing an already-stationary series does not \"stationarize\" it further: it introduces a unit root into the MOVING-AVERAGE part of the process. Concretely, the model becomes non-invertible, estimation becomes unstable, and the variance of the differenced series INCREASES instead of decreasing.

Two signatures let you detect it, and they should be checked. First, the ACF of the differenced series: a marked negative spike at lag 1, close to -0.5, is the typical trace of one differencing too many. Then the variance: if differencing once more increases it, you have gone too far: step back.

Note finally that d and D address distinct problems and are not substitutes. D (seasonal difference) removes stochastic seasonality; d removes the trend. Box-Jenkins' classic \"airline\" model, d = 1 and D = 1, is an excellent starting point for a monthly series with trend and seasonality, and it is in fact the specification this application proposes on AirPassengers.",
    sources_en = "Box & Jenkins, Time Series Analysis; Hyndman & Athanasopoulos, FPP3, ch. 9.1."
  ),

  list(
    id = "stat_hegy_pourquoi",
    step = "stationarity",
    label = function(ctx) trv("Saisonnalité déterministe ou stochastique : pourquoi ce test ?",
                              "Deterministic or stochastic seasonality: why this test?"),
    applies = function(ctx) any(vapply(names(ctx$series %||% list()),
                                       function(s) .aq_has_seasonality(ctx, s), logical(1))),
    facts = function(sid, ctx) {
      out <- list()
      for (s in names(ctx$series %||% list())) {
        lbl <- .aq_series_label(ctx, s)
        out[[length(out) + 1L]] <- .aq_fact(
          sprintf(trv("Existence d'une saisonnalité (%s)", "Seasonality existence (%s)"), lbl), .aq_seasonality_fr(ctx, s))
        nt <- (.aq_stat_row(ctx, s)$seasonality_nature_temporal %||% list())
        if (nzchar(.aq_chr(nt$value, ""))) {
          out[[length(out) + 1L]] <- .aq_fact(sprintf(trv("Nature temporelle (%s)", "Temporal nature (%s)"), lbl), .aq_chr(nt$value))
          if (nzchar(.aq_chr(nt$justification_fr, ""))) out[[length(out) + 1L]] <- .aq_fact(
            sprintf(trv("Motif (%s)", "Rationale (%s)"), lbl), .aq_chr(nt$justification_fr))
        }
        D <- (.aq_stat_row(ctx, s)$integration_order %||% list())$D %||% 0
        out[[length(out) + 1L]] <- .aq_fact(sprintf(trv("Différence saisonnière appliquée (%s)", "Seasonal difference applied (%s)"), lbl),
                                            sprintf("D = %s", .aq_num(D, 2)))
      }
      out
    },
    note_fr = "Attention à ne pas confondre deux questions distinctes, que l'application traite d'ailleurs à deux étapes différentes.

« Y a-t-il une saisonnalité ? » a été tranchée à l'exploration, par un test de Kruskal-Wallis sur la série détrendée : il compare les distributions par mois (ou par trimestre) et dit si elles diffèrent. C'est une question d'EXISTENCE.

« Cette saisonnalité est-elle déterministe ou stochastique ? » est une tout autre question, et c'est celle que HEGY tranche. Une saisonnalité DÉTERMINISTE est un motif fixe : chaque décembre ressemble au précédent, à un bruit près. On la traite avec des indicatrices saisonnières, et on ne différencie pas. Une saisonnalité STOCHASTIQUE dérive : le profil de décembre évolue lentement au fil des années. Il y a alors une racine unitaire aux fréquences saisonnières, et il faut différencier (D = 1).

Se tromper coûte dans les deux sens, exactement comme pour la tendance. Différencier une saisonnalité déterministe surdifférencie et injecte une racine unitaire dans le MA saisonnier. Mettre des indicatrices sur une saisonnalité stochastique laisse la racine unitaire en place et produit des résidus non stationnaires.

Le test HEGY (Hylleberg, Engle, Granger & Yoo, 1990) teste la présence de racines unitaires à CHAQUE fréquence saisonnière séparément : c'est ce qui le distingue d'un test global. Dans cette application, c'est HEGY qui FAIT AUTORITÉ ; une ACF à décroissance lente aux retards saisonniers ou une suggestion automatique de D ne viennent qu'en appui. En cas de désaccord, suivez HEGY.",
    sources_fr = "Hylleberg, Engle, Granger & Yoo (1990), Journal of Econometrics ; Enders, ch. 2.",
    note_en = "Be careful not to confuse two distinct questions, which the application in fact handles at two different steps.

\"Is there seasonality?\" was settled at exploration, by a Kruskal-Wallis test on the detrended series: it compares distributions by month (or quarter) and says whether they differ. This is a question of EXISTENCE.

\"Is this seasonality deterministic or stochastic?\" is an entirely different question, and it is the one HEGY settles. DETERMINISTIC seasonality is a fixed pattern: every December resembles the previous one, up to noise. It is handled with seasonal indicators, and no differencing is applied. STOCHASTIC seasonality drifts: the December profile evolves slowly over the years. There is then a unit root at the seasonal frequencies, and differencing is needed (D = 1).

Getting it wrong is costly both ways, exactly as with the trend. Differencing a deterministic seasonality overdifferences and injects a unit root into the seasonal MA. Putting indicators on a stochastic seasonality leaves the unit root in place and produces non-stationary residuals.

The HEGY test (Hylleberg, Engle, Granger & Yoo, 1990) tests for unit roots at EACH seasonal frequency separately: that is what sets it apart from a global test. In this application, HEGY is AUTHORITATIVE; a slowly decaying ACF at seasonal lags or an automatic suggestion for D are only supporting evidence. In case of disagreement, follow HEGY.",
    sources_en = "Hylleberg, Engle, Granger & Yoo (1990), Journal of Econometrics; Enders, ch. 2."
  ),

  list(
    id = "stat_rupture_verdict",
    step = "stationarity",
    label = function(ctx) {
      brk <- (ctx$anomalies %||% list())$breaks %||% list()
      conf <- Filter(function(b) identical(.aq_chr(b$verdict, ""), "confirmée"), brk)
      if (length(conf) > 0) trv("Pourquoi cette rupture est-elle confirmée, et qu'est-ce que ça change ?",
                                "Why is this break confirmed, and what does it change?")
      else trv("Comment une rupture candidate est-elle confirmée ou écartée ?",
               "How is a candidate break confirmed or discarded?")
    },
    applies = function(ctx) length((ctx$anomalies %||% list())$breaks %||% list()) > 0,
    facts = function(sid, ctx) {
      out <- list()
      for (b in (ctx$anomalies %||% list())$breaks %||% list()) {
        out[[length(out) + 1L]] <- .aq_fact(
          sprintf(trv("Rupture candidate du %s (%s)", "Candidate break of %s (%s)"), .aq_chr(b$date),
                  .aq_series_label(ctx, .aq_chr(b$series))),
          sprintf(trv("verdict : %s (%s)", "verdict: %s (%s)"), .aq_chr(b$verdict, trv("en attente", "pending")),
                  .aq_chr(b$justification_fr, trv("—", "—"))))
      }
      out
    },
    note_fr = "Le verdict repose sur une comparaison, et non sur un test isolé : c'est tout l'intérêt de la démarche.

Le problème de départ est celui identifié par Perron en 1989 : un test ADF standard appliqué à une série STATIONNAIRE AUTOUR D'UNE TENDANCE AVEC RUPTURE ne rejette presque jamais la racine unitaire. La rupture crée une persistance apparente que le test interprète comme une racine unitaire. On conclut « DS » alors que la série est « TS + rupture ». Le résultat symétrique existe (Nunes, Kuan & Newbold, 1995) : une vraie marche aléatoire engendre des ruptures apparentes que les tests de rupture détectent volontiers.

Les deux questions sont donc inséparables, et c'est pourquoi cette application DIFFÈRE le verdict des ruptures repérées à l'étape 3 jusqu'à l'étape 4, où elle les tranche conjointement avec la racine unitaire. La logique est celle-ci : si un test à rupture (Zivot-Andrews) REJETTE la racine unitaire là où l'ADF standard échoue, c'est la rupture qui explique la persistance apparente : elle est CONFIRMÉE, et la série est TS avec rupture. Si les deux tests échouent à rejeter, la rupture n'apporte rien : elle est ÉCARTÉE, et la série est DS.

Ce que ça change en aval est considérable. Une rupture confirmée devient une indicatrice dans les modèles de l'étape 5 ; sans elle, les paramètres estimés sont une moyenne entre deux régimes qui ne décrit correctement ni l'un ni l'autre. Une rupture écartée est retirée de la suite, explicitement, et ne pollue plus rien. Et il reste une limite honnête : une rupture confirmée signifie que la structure a changé une fois, donc qu'elle peut changer encore : toute prévision suppose que non.",
    sources_fr = "Perron (1989) ; Zivot & Andrews (1992) ; Nunes, Kuan & Newbold (1995) ; Bai & Perron (1998).",
    note_en = "The verdict rests on a comparison, not on an isolated test: that is the whole point of the approach.

The starting problem is the one identified by Perron in 1989: a standard ADF test applied to a series that is STATIONARY AROUND A TREND WITH A BREAK almost never rejects the unit root. The break creates apparent persistence that the test interprets as a unit root. One concludes \"DS\" when the series is actually \"TS + break\". The symmetric result also exists (Nunes, Kuan & Newbold, 1995): a genuine random walk generates apparent breaks that break tests happily detect.

The two questions are therefore inseparable, which is why this application DEFERS the verdict on breaks flagged at step 3 until step 4, where it settles them jointly with the unit root. The logic is this: if a break test (Zivot-Andrews) REJECTS the unit root where the standard ADF fails to, the break explains the apparent persistence: it is CONFIRMED, and the series is TS with a break. If both tests fail to reject, the break adds nothing: it is DISCARDED, and the series is DS.

What this changes downstream is considerable. A confirmed break becomes an indicator in the step-5 models; without it, the estimated parameters are an average between two regimes that correctly describes neither. A discarded break is explicitly removed from what follows and no longer pollutes anything. And an honest limitation remains: a confirmed break means the structure changed once, so it can change again: every forecast assumes it will not.",
    sources_en = "Perron (1989); Zivot & Andrews (1992); Nunes, Kuan & Newbold (1995); Bai & Perron (1998)."
  ),

  list(
    id = "stat_identification_pq",
    step = "stationarity",
    label = function(ctx) {
      s <- .aq_first_series(ctx); id <- .aq_ident(ctx, s)
      if (!is.null(id$p) || !is.null(id$q))
        sprintf(trv("D'où viennent les ordres suggérés p = %s et q = %s ?",
                    "Where do the suggested orders p = %s and q = %s come from?"),
                .aq_num(id$p %||% 0, 2), .aq_num(id$q %||% 0, 2))
      else trv("Comment lire l'ACF et la PACF pour identifier p et q ?",
               "How do I read the ACF and PACF to identify p and q?")
    },
    applies = function(ctx) any(vapply(setdiff(names(ctx$stationarity %||% list()),
                                               c("done", "verdict", "summary")),
      function(s) length(.aq_ident(ctx, s)) > 0, logical(1))),
    facts = function(sid, ctx) {
      out <- list()
      for (s in setdiff(names(ctx$stationarity %||% list()), c("done", "verdict", "summary"))) {
        id <- .aq_ident(ctx, s)
        if (length(id) == 0) next
        out[[length(out) + 1L]] <- .aq_fact(
          sprintf(trv("Ordres identifiés (%s)", "Identified orders (%s)"), .aq_series_label(ctx, s)),
          sprintf(trv("p = %s (part autorégressive), q = %s (part moyenne mobile)",
                      "p = %s (autoregressive part), q = %s (moving-average part)"),
                  .aq_num(id$p %||% 0, 2), .aq_num(id$q %||% 0, 2)))
      }
      out
    },
    note_fr = "Ces ordres viennent de la lecture croisée de deux corrélogrammes, calculés sur la série DÉJÀ STATIONNARISÉE, et c'est essentiel : sur la série brute, ils ne voudraient rien dire.

La règle de Box-Jenkins repose sur une asymétrie. Pour un processus AR(p) pur, la PACF (autocorrélation partielle) se coupe NET après le retard p, tandis que l'ACF décroît progressivement. Pour un MA(q) pur, c'est l'inverse : l'ACF se coupe net après q, la PACF décroît. Pour un ARMA mixte, les deux décroissent sans coupure franche, et c'est le cas le plus fréquent en pratique.

D'où l'honnêteté nécessaire : une coupure nette est rare sur des données réelles. Ces ordres sont un POINT DE DÉPART, pas une réponse. Ils vous évitent de partir de rien, ils ne vous dispensent pas de comparer.

La démarche recommandée est donc celle-ci. Partez des ordres suggérés, estimez, puis regardez les RÉSIDUS : s'ils ne sont pas du bruit blanc (test de Ljung-Box significatif), le modèle rate une structure : augmentez p ou q. S'ils sont propres, essayez plus SIMPLE et comparez : le principe de parcimonie de Box-Jenkins veut qu'entre deux modèles aux résidus également propres, on garde le plus petit. Un paramètre de trop, c'est de la variance d'estimation, donc des prévisions plus instables.

Un dernier point, souvent oublié : le test de résidus prime sur le critère d'information. Un modèle au meilleur AIC mais aux résidus autocorrélés n'est pas un bon modèle : il est simplement moins mauvais qu'un autre modèle également invalide.",
    sources_fr = "Box & Jenkins, Time Series Analysis ; Hyndman & Athanasopoulos, FPP3, ch. 9.5.",
    note_en = "These orders come from the cross-reading of two correlograms, computed on the ALREADY STATIONARIZED series, and this is essential: on the raw series, they would mean nothing.

The Box-Jenkins rule rests on an asymmetry. For a pure AR(p) process, the PACF (partial autocorrelation) cuts off SHARPLY after lag p, while the ACF decays gradually. For a pure MA(q), it is the reverse: the ACF cuts off sharply after q, the PACF decays. For a mixed ARMA, both decay with no sharp cutoff, and this is the most frequent case in practice.

Hence the necessary honesty: a sharp cutoff is rare on real data. These orders are a STARTING POINT, not an answer. They save you from starting from nothing; they do not excuse you from comparing.

The recommended approach is therefore this. Start from the suggested orders, estimate, then look at the RESIDUALS: if they are not white noise (a significant Ljung-Box test), the model is missing structure: increase p or q. If they are clean, try SIMPLER and compare: the Box-Jenkins parsimony principle says that between two models with equally clean residuals, the smaller one is kept. One parameter too many is estimation variance, hence less stable forecasts.

One last, often forgotten point: the residual test outranks the information criterion. A model with the best AIC but autocorrelated residuals is not a good model: it is simply less bad than another equally invalid model.",
    sources_en = "Box & Jenkins, Time Series Analysis; Hyndman & Athanasopoulos, FPP3, ch. 9.5."
  )
)

# ==============================================================================
# ÉTAPE 5 — ÉCONOMÉTRIE
# ==============================================================================
AQ_ECONOMETRICS <- list(

  # ============================================================================
  # QUESTIONS D'ARRIVÉE — applicables AVANT toute estimation.
  # ----------------------------------------------------------------------------
  # Toutes les questions de cette étape exigeaient jusqu'ici un modèle déjà
  # estimé : en arrivant sur la page, la banque était donc vide, précisément au
  # moment où quelqu'un de peu familier de l'économétrie des séries temporelles a
  # le plus besoin d'aide. Ce sont ces questions-là qu'il faut couvrir : celles
  # qu'on se pose devant la liste des modèles, avant d'en choisir un.
  # ============================================================================

  list(
    id = "econ_comment_choisir_famille",
    step = "econometrics",
    label = function(ctx) trv("Comment choisir entre toutes les familles de modèles proposées ?",
                              "How do I choose among all the proposed model families?"),
    applies = function(ctx) TRUE,
    facts = function(sid, ctx) {
      out <- list(.aq_fact(trv("Séries disponibles", "Series available"), sprintf("%d", length(ctx$series %||% list()))))
      for (s in setdiff(names(ctx$stationarity %||% list()), c("done", "verdict", "summary"))) {
        lbl <- .aq_series_label(ctx, s)
        io <- .aq_stat_row(ctx, s)$integration_order %||% list()
        out[[length(out) + 1L]] <- .aq_fact(sprintf(trv("Verdict de stationnarité (%s)", "Stationarity verdict (%s)"), lbl),
          .aq_chr(.aq_stat_row(ctx, s)$verdict, trv("non établi", "not established")))
        out[[length(out) + 1L]] <- .aq_fact(sprintf(trv("Ordres d'intégration (%s)", "Integration orders (%s)"), lbl),
          sprintf("d = %s, D = %s", .aq_num(io$d %||% 0, 2), .aq_num(io$D %||% 0, 2)))
        nat <- .aq_seasonality_nature(ctx, s)
        out[[length(out) + 1L]] <- .aq_fact(sprintf(trv("Saisonnalité (%s)", "Seasonality (%s)"), lbl),
          sprintf("%s%s", .aq_seasonality_fr(ctx, s),
                  if (nzchar(nat)) sprintf(trv(" · nature temporelle : %s", " · temporal nature: %s"), nat) else ""))
      }
      out
    },
    note_fr = "Le choix n'est pas une affaire de goût : il découle de ce que les étapes 2 à 4 ont établi, et il tient en quatre questions posées dans cet ordre.

PREMIÈRE QUESTION : combien de séries ? Une seule, et tout le côté multivarié est hors sujet. Plusieurs, et la vraie question devient : voulez-vous expliquer une variable PAR les autres (un système), ou simplement prévoir chacune de son côté ? Un VAR n'est justifié que si vous croyez à des allers-retours entre les variables ; sinon, un modèle univarié par série est plus simple et souvent meilleur.

DEUXIÈME QUESTION : quelle est la nature de la non-stationnarité ? C'est le verdict de l'étape 4, et c'est le pivot. Une série TS, stationnaire AUTOUR d'une tendance déterministe, appelle une régression sur le temps avec indicatrices saisonnières : la tendance est une donnée du problème, pas un aléa. Une série DS, à racine unitaire, appelle au contraire une différenciation, donc un ARIMA : la tendance y est stochastique, elle change de direction sans prévenir, et la modéliser comme une droite reviendrait à promettre un futur qu'on ne peut pas tenir.

TROISIÈME QUESTION : la saisonnalité, si elle existe, est-elle déterministe ou stochastique ? Déterministe, on la capte par des indicatrices (chaque décembre ressemble au précédent). Stochastique, il faut une différenciation saisonnière et une partie SARMA (le profil saisonnier lui-même dérive au fil des années). HEGY tranche cette question à l'étape 4.

QUATRIÈME QUESTION : la variance est-elle stable ? Si la série connaît des périodes agitées suivies de périodes calmes (le cas courant des rendements financiers), la moyenne n'est plus l'essentiel : c'est la variance qu'il faut modéliser, et le module Volatilité est là pour cela. Le pré-test ARCH-LM le vérifie avant que vous n'estimiez quoi que ce soit.

Deux remarques pour finir. Les familles de lissage (SES, Holt, Holt-Winters, ETS) ne demandent presque rien et prévoient souvent très bien : ce sont d'excellents concurrents, pas des jouets. Et vous n'avez pas à choisir UN modèle : estimez-en plusieurs, l'étape 7 les départagera sur des données qu'aucun d'eux n'aura vues. C'est la seule comparaison qui vaille.",
    sources_fr = "Hyndman & Athanasopoulos, FPP3, ch. 7-9 ; Enders, Applied Econometric Time Series, ch. 2-4 ; Hylleberg et al. (1990).",
    note_en = "The choice is not a matter of taste: it follows from what steps 2 to 4 have established, and it comes down to four questions asked in this order.

FIRST QUESTION: how many series? A single one, and the whole multivariate side is off the table. Several, and the real question becomes: do you want to explain one variable BY the others (a system), or simply forecast each on its own? A VAR is only justified if you believe in back-and-forth between the variables; otherwise, a univariate model per series is simpler and often better.

SECOND QUESTION: what is the nature of the non-stationarity? This is the step-4 verdict, and it is the pivot. A TS series, stationary AROUND a deterministic trend, calls for a regression on time with seasonal indicators: the trend is a given of the problem, not randomness. A DS series, with a unit root, calls instead for differencing, hence an ARIMA: the trend there is stochastic, it changes direction without warning, and modelling it as a straight line would amount to promising a future that cannot be kept.

THIRD QUESTION: if seasonality exists, is it deterministic or stochastic? Deterministic, it is captured with indicators (every December resembles the previous one). Stochastic, a seasonal difference and a SARMA part are needed (the seasonal profile itself drifts over the years). HEGY settles this question at step 4.

FOURTH QUESTION: is the variance stable? If the series alternates turbulent and calm periods (the common case of financial returns), the mean is no longer the main issue: it is the variance that needs modelling, and the Volatility module is there for that. The ARCH-LM pre-test checks this before anything is estimated.

Two closing remarks. The smoothing families (SES, Holt, Holt-Winters, ETS) require almost no input and often forecast very well: they are excellent competitors, not toys. And you do not have to choose ONE model: estimate several, step 7 will settle it on data none of them has seen. That is the only comparison worth trusting.",
    sources_en = "Hyndman & Athanasopoulos, FPP3, ch. 7-9; Enders, Applied Econometric Time Series, ch. 2-4; Hylleberg et al. (1990)."
  ),

  list(
    id = "econ_pourquoi_recommande",
    step = "econometrics",
    label = function(ctx) trv("Pourquoi ces modèles me sont-ils recommandés, et puis-je en choisir un autre ?",
                              "Why are these models recommended to me, and can I choose another one?"),
    applies = function(ctx) length(ctx$stationarity %||% list()) > 0,
    facts = function(sid, ctx) {
      out <- list()
      recs <- tryCatch((recommend_models(sid) %||% list())$recommendations %||% list(),
                       error = function(e) list())
      if (length(recs) == 0) out[[1L]] <- .aq_fact(trv("Recommandations", "Recommendations"), trv("aucune pour l'instant", "none for now"))
      for (r in recs) {
        out[[length(out) + 1L]] <- .aq_fact(sprintf(trv("Recommandé : %s", "Recommended: %s"), .aq_chr(r$label)),
          paste(as.character(r$reasons_fr %||% character(0)), collapse = " · "))
      }
      out
    },
    note_fr = "Le bandeau des recommandations n'est PAS un modèle de langue, et il n'a rien deviné. C'est un moteur de règles : il lit ce que vos étapes précédentes ont inscrit dans la mémoire d'analyse : le verdict de stationnarité, les ordres d et D, la nature de la saisonnalité, les ruptures que vous avez confirmées, les ordres p et q suggérés par l'ACF et la PACF, puis applique à ces faits des règles de décision écrites à l'avance. Les raisons affichées sont donc littéralement les prémisses de chaque règle, pas des justifications reconstruites après coup.

Conséquence directe : vous pouvez toujours choisir autre chose, et cela n'a rien d'une désobéissance. Le moteur ne connaît que ce qui a été mesuré. Il ignore ce que vous savez du domaine, et cette connaissance-là vaut souvent plus que le diagnostic statistique. Si vous savez qu'une réforme a changé le régime de la série en 2015, ou qu'une saisonnalité tient à un calendrier administratif appelé à disparaître, aucune règle automatique ne peut le deviner.

Une seule chose ne se négocie pas : la cohérence entre le modèle et le diagnostic. Estimer un ARIMA avec d = 0 sur une série que l'étape 4 a déclarée à racine unitaire produira des résidus autocorrélés et une régression fallacieuse : pas une opinion différente, une erreur. Les diagnostics de résidus sont là pour rattraper ce genre d'écart : si vous vous écartez de la recommandation, regardez-les d'autant plus attentivement.

Et si aucune recommandation n'apparaît, ce n'est pas une panne : c'est que le diagnostic n'est pas encore assez avancé pour trancher. Tous les modèles restent accessibles.",
    sources_fr = "Principe TS-000 « l'analyse guide le modèle » ; Box & Jenkins (1970) ; Granger & Newbold (1974) sur la régression fallacieuse.",
    note_en = "The recommendation banner is NOT a language model, and it has not guessed anything. It is a rules engine: it reads what your previous steps have already recorded in the analysis memory — the stationarity verdict (TS or DS), the orders d and D, the nature of the seasonality, the breaks you confirmed, the orders p and q suggested by the ACF and PACF — and applies pre-written decision rules to these facts. The reasons shown are therefore literally the premises of each rule, not justifications reconstructed after the fact.

Direct consequence: you can always choose something else, and that is not disobedience. The engine only knows what was measured. It ignores what you know about the domain, and that knowledge is often worth more than the statistical diagnostic. If you know a reform changed the series' regime in 2015, or that a seasonality is tied to an administrative calendar about to disappear, no automatic rule can guess that.

One thing alone is not negotiable: consistency between the model and the diagnostic. Estimating an ARIMA with d = 0 on a series that step 4 declared to have a unit root will produce autocorrelated residuals and a spurious regression: not a different opinion, an error. Residual diagnostics exist to catch this kind of gap: if you depart from the recommendation, watch them all the more closely.

And if no recommendation appears, that is not a failure: it means the diagnostic is not advanced enough yet to decide. All models remain accessible.",
    sources_en = "TS-000 principle \"the analysis guides the model\"; Box & Jenkins (1970); Granger & Newbold (1974) on spurious regression."
  ),

  list(
    id = "econ_arima_sarima_auto",
    step = "econometrics",
    label = function(ctx) trv("Quelle différence entre ARIMA, SARIMA et Auto-ARIMA ?",
                              "What is the difference between ARIMA, SARIMA and Auto-ARIMA?"),
    applies = function(ctx) TRUE,
    facts = function(sid, ctx) {
      out <- list(.aq_fact(trv("Périodicité de la série", "Series periodicity"), .aq_chr(ctx$meta$frequency_fr)))
      for (s in setdiff(names(ctx$stationarity %||% list()), c("done", "verdict", "summary"))) {
        id <- .aq_ident(ctx, s)
        io <- .aq_stat_row(ctx, s)$integration_order %||% list()
        lbl <- .aq_series_label(ctx, s)
        out[[length(out) + 1L]] <- .aq_fact(sprintf(trv("Ordres suggérés à l'étape 4 (%s)", "Orders suggested at step 4 (%s)"), lbl),
          sprintf("d = %s, D = %s, p = %s, q = %s",
                  .aq_num(io$d %||% 0, 2), .aq_num(io$D %||% 0, 2),
                  .aq_num(id$p %||% 0, 2), .aq_num(id$q %||% 0, 2)))
      }
      out
    },
    note_fr = "Ce sont trois façons de remplir le même formulaire, pas trois modèles différents.

ARIMA(p, d, q) décrit une série par trois nombres : d différenciations pour la rendre stationnaire, p retards de la série elle-même, q retards des chocs passés. C'est le socle.

SARIMA(p, d, q)(P, D, Q)ₛ est le même modèle auquel on a ajouté la même mécanique AUX FRÉQUENCES SAISONNIÈRES : une différenciation saisonnière D, des retards saisonniers P et Q espacés de s périodes (12 en mensuel, 4 en trimestriel). Ce n'est donc pas un modèle concurrent : tout ARIMA est un SARIMA dont la partie saisonnière est nulle. On y recourt quand la série garde une structure aux retards multiples de la période après différenciation ordinaire.

Auto-ARIMA n'est pas un modèle du tout : c'est une PROCÉDURE DE RECHERCHE. Elle teste les ordres d'intégration (KPSS pour d, OCSB pour D), puis explore les combinaisons de p, q, P, Q en minimisant l'AICc, et renvoie le meilleur ARIMA ou SARIMA trouvé. Sa sortie est donc toujours un ARIMA ou un SARIMA ordinaire, que vous pouvez lire et discuter.

Comment s'en servir ? Le mieux est de faire les deux et de comparer. Identifiez d'abord vos ordres à la main, sur l'ACF et la PACF de l'étape 4 : c'est ce qui vous fait comprendre votre série. Lancez ensuite Auto-ARIMA comme contre-épreuve. S'ils tombent d'accord, vous êtes en terrain sûr. S'ils divergent, la question intéressante commence : regardez les résidus des deux, et l'écart d'AIC : moins de deux points ne distingue rien.

Deux limites d'Auto-ARIMA à connaître. En mode pas-à-pas (le défaut, rapide), il n'explore pas toutes les combinaisons et peut manquer un meilleur modèle : désactiver la recherche pas-à-pas donne un balayage exhaustif, plus lent. Et il optimise un critère calculé sur les données d'ESTIMATION : rien ne garantit qu'il gagnera sur le jeu de test. C'est l'étape 7 qui tranche.",
    sources_fr = "Box & Jenkins (1970) ; Hyndman & Khandakar (2008), Journal of Statistical Software ; FPP3, ch. 9.",
    note_en = "These are three ways to fill in the same form, not three different models.

ARIMA(p, d, q) describes a series with three numbers: d differencings to make it stationary, p lags of the series itself, q lags of past shocks. This is the foundation.

SARIMA(p, d, q)(P, D, Q)ₛ is the same model with the same mechanics added AT THE SEASONAL FREQUENCIES: a seasonal difference D, seasonal lags P and Q spaced s periods apart (12 monthly, 4 quarterly). It is therefore not a competing model: every ARIMA is a SARIMA whose seasonal part is zero. It is used when the series keeps structure at lags that are multiples of the period after ordinary differencing.

Auto-ARIMA is not a model at all: it is a SEARCH PROCEDURE. It tests the integration orders (KPSS for d, OCSB for D), then explores combinations of p, q, P, Q minimizing the AICc, and returns the best ARIMA or SARIMA found. Its output is therefore always an ordinary ARIMA or SARIMA, which you can read and discuss.

How should you use it? Best is to do both and compare. First identify your orders by hand, on the step-4 ACF and PACF: that is what makes you understand your series. Then run Auto-ARIMA as a counter-check. If they agree, you are on safe ground. If they diverge, the interesting question starts: look at both residuals, and the AIC gap: less than two points distinguishes nothing.

Two limitations of Auto-ARIMA worth knowing. In stepwise mode (the default, fast), it does not explore every combination and may miss a better model: disabling stepwise search gives an exhaustive, slower sweep. And it optimizes a criterion computed on the ESTIMATION data: nothing guarantees it will win on the test set. Step 7 is what settles that.",
    sources_en = "Box & Jenkins (1970); Hyndman & Khandakar (2008), Journal of Statistical Software; FPP3, ch. 9."
  ),

  list(
    id = "econ_hypotheses_violees_et_alors",
    step = "econometrics",
    label = function(ctx) trv("Que se passe-t-il si les hypothèses de mon modèle sont violées ?",
                              "What happens if my model's assumptions are violated?"),
    applies = function(ctx) TRUE,
    facts = function(sid, ctx) {
      out <- list()
      for (m in .aq_models(ctx)) {
        hs <- .aq_chr(m$hypotheses_status, "")
        out[[length(out) + 1L]] <- .aq_fact(.aq_chr(m$label_fr),
          if (nzchar(hs) && !identical(hs, "NA")) sprintf(trv("hypothèses %s", "assumptions %s"), hs)
          else trv("diagnostics non encore consultés", "diagnostics not yet consulted"))
      }
      if (length(out) == 0) out[[1L]] <- .aq_fact(trv("Modèles estimés", "Estimated models"), trv("aucun pour l'instant", "none for now"))
      out
    },
    note_fr = "Toutes les hypothèses ne pèsent pas le même poids, et confondre leurs conséquences fait perdre beaucoup de temps.

UNE SEULE hypothèse invalide vraiment un modèle de prévision : l'absence d'autocorrélation des résidus. La rejeter signifie qu'il reste du PRÉVISIBLE dans les erreurs : le modèle n'a pas fini son travail. C'est le seul cas où il faut changer quelque chose avant d'aller plus loin : ajouter un ordre là où l'ACF des résidus sort de sa bande, ou revenir aux étapes 3 et 4 si le coupable est une rupture non traitée.

Les autres hypothèses portent sur les INTERVALLES, pas sur la moyenne prévue. Des résidus non normaux ou hétéroscédastiques laissent les prévisions ponctuelles inchangées ; ils rendent seulement les intervalles à 95 % trompeurs : trop étroits en période agitée, trop larges en période calme. C'est important quand vous communiquez un risque, secondaire quand vous communiquez une tendance centrale. D'où le vocabulaire de cette application : « violées » est réservé à l'autocorrélation, tout le reste donne des « réserves ».

Un point de méthode, enfin, parce qu'il explique ce que vous verrez à l'écran. Un test rejette pour deux raisons possibles : le défaut existe, ou le test s'est trompé (au seuil de 5 %, il se trompe une fois sur vingt même quand tout va bien). C'est pourquoi un SECOND test, d'une autre famille, est calculé dès qu'un premier rejette : Breusch-Godfrey derrière Ljung-Box, Shapiro-Wilk ou Anderson-Darling derrière Jarque-Bera, McLeod-Li derrière ARCH-LM. Quand les deux rejettent, le problème est réel. Quand ils divergent, le rejet est limite et n'appelle qu'une vigilance. Le second test n'est jamais lancé si le premier ne rejette pas : chercher jusqu'à trouver un test qui rejette serait exactement la faute symétrique.

Et rien ne vous bloque : l'application signale, elle n'interdit pas. Un modèle imparfait dont vous connaissez les limites vaut mieux qu'un modèle parfait sur le papier dont vous ne savez rien.",
    sources_fr = "Ljung & Box (1978) ; Breusch (1978) et Godfrey (1978) ; Jarque & Bera (1980) ; Engle (1982) ; FPP3, ch. 5.4-5.5.",
    note_en = "Not all assumptions carry the same weight, and confusing their consequences wastes a lot of time.

ONLY ONE assumption truly invalidates a forecasting model: the absence of residual autocorrelation. Rejecting it means there is still PREDICTABLE content in the errors: the model has not finished its job. This is the only case where something must change before moving on: add an order where the residual ACF exits its band, or go back to steps 3 and 4 if the culprit is an untreated break.

The other assumptions concern the INTERVALS, not the forecast mean. Non-normal or heteroskedastic residuals leave point forecasts unchanged; they only make the 95% intervals misleading: too narrow in turbulent periods, too wide in calm ones. This matters when you communicate a risk, and is secondary when you communicate a central trend. Hence this application's vocabulary: \"violated\" is reserved for autocorrelation, everything else yields \"caveats\".

One methodological point, finally, because it explains what you will see on screen. A test rejects for two possible reasons: the defect exists, or the test was wrong (at the 5% level, it errs once in twenty even when everything is fine). That is why a SECOND test, from another family, is computed as soon as a first one rejects: Breusch-Godfrey behind Ljung-Box, Shapiro-Wilk or Anderson-Darling behind Jarque-Bera, McLeod-Li behind ARCH-LM. When both reject, the problem is real. When they diverge, the rejection is borderline and only calls for vigilance. The second test is never run if the first does not reject: hunting until a test rejects would be exactly the symmetric mistake.

And nothing blocks you: the application flags, it does not forbid. An imperfect model whose limits you know is worth more than a model that looks perfect on paper but that you know nothing about.",
    sources_en = "Ljung & Box (1978); Breusch (1978) and Godfrey (1978); Jarque & Bera (1980); Engle (1982); FPP3, ch. 5.4-5.5."
  ),

  # --- LA question de l'utilisateur : pourquoi p=1 et q=1 ? --------------------
  list(
    id = "econ_pourquoi_ces_pq",
    step = "econometrics",
    label = function(ctx) {
      runs <- .aq_arima_runs(ctx)
      if (length(runs) == 0) return(trv("Pourquoi ces ordres p et q ?", "Why these p and q orders?"))
      m <- runs[[1]]
      sprintf(trv("Pourquoi p = %d et q = %d pour ce modèle ?", "Why p = %d and q = %d for this model?"),
              .aq_ord(m, "p"), .aq_ord(m, "q"))
    },
    applies = function(ctx) length(.aq_arima_runs(ctx)) > 0,
    facts = function(sid, ctx) {
      out <- list()
      runs <- .aq_arima_runs(ctx)
      for (m in runs) {
        out[[length(out) + 1L]] <- .aq_fact(sprintf(trv("Modèle estimé (%s)", "Estimated model (%s)"), .aq_chr(m$label_fr)),
          sprintf("%s · p = %d, d = %d, q = %d · AIC = %s · BIC = %s",
                  .aq_chr(m$spec_fr, trv("—", "—")), .aq_ord(m, "p"), .aq_ord(m, "d"), .aq_ord(m, "q"),
                  .aq_num(m$aic), .aq_num(m$bic)))
        hs <- .aq_chr(m$hypotheses_status, "")
        out[[length(out) + 1L]] <- .aq_fact(sprintf(trv("Diagnostics des résidus (%s)", "Residual diagnostics (%s)"), .aq_chr(m$label_fr)),
          if (nzchar(hs)) hs else trv("non consultés", "not consulted"))
      }
      # Ce que l'identification de l'étape 4 avait suggéré : la comparaison est
      # le cœur de la réponse.
      for (s in setdiff(names(ctx$stationarity %||% list()), c("done", "verdict", "summary"))) {
        id <- .aq_ident(ctx, s)
        if (length(id) == 0) next
        out[[length(out) + 1L]] <- .aq_fact(
          sprintf(trv("Ordres SUGGÉRÉS par l'ACF/PACF à l'étape 4 (%s)", "Orders SUGGESTED by the ACF/PACF at step 4 (%s)"), .aq_series_label(ctx, s)),
          sprintf("p = %s, q = %s", .aq_num(id$p %||% 0, 2), .aq_num(id$q %||% 0, 2)))
      }
      if (length(runs) > 1) out[[length(out) + 1L]] <- .aq_fact(
        trv("Modèles concurrents estimés", "Competing models estimated"),
        paste(vapply(runs, function(m) sprintf("%s (AIC %s)", .aq_chr(m$label_fr), .aq_num(m$aic)),
                     character(1)), collapse = " · "))
      out
    },
    note_fr = "Il n'existe pas de « bon » p et q dans l'absolu : il y a une démarche, et des ordres qui la traversent sans être rejetés.

Le point de départ vient de l'ACF/PACF calculées à l'étape 4 sur la série stationnarisée. La PACF suggère p, l'ACF suggère q. Sur des données réelles, la coupure est rarement nette : c'est une suggestion, pas une lecture.

Le juge, ensuite, est le RÉSIDU. Un ARMA bien spécifié laisse un bruit blanc : si le test de Ljung-Box rejette l'absence d'autocorrélation, le modèle laisse de la structure dans ses résidus, et il manque un ordre. Si les résidus sont propres, le modèle a capté ce qu'il y avait à capter, et c'est le critère décisif, avant tout critère d'information.

Le troisième juge est la PARCIMONIE. Entre deux modèles aux résidus également propres, on garde le plus petit : chaque paramètre supplémentaire est estimé avec de l'incertitude, et cette incertitude se propage aux prévisions. Un ARMA(1,1) qui passe les tests vaut mieux qu'un ARMA(3,3) qui les passe aussi.

Pourquoi p = 1 et q = 1 est-il si fréquent ? Parce que cette combinaison est remarquablement souple : un ARMA(1,1) reproduit une décroissance géométrique de l'ACF avec un premier retard ajustable librement. Beaucoup de séries économiques n'ont pas besoin de plus. Ce n'est pas une routine ni un défaut d'imagination : c'est souvent le modèle le plus parcimonieux qui passe les tests.

Deux pièges pour finir. Ne comparez JAMAIS des AIC entre modèles estimés sur des d différents : la variable dépendante n'est pas la même, les valeurs ne sont pas comparables. Et méfiez-vous des ordres élevés qui améliorent l'AIC de peu : ils ajustent le bruit du passé, pas la structure, et cela se paie sur le jeu de test, à l'étape 7, qui est le seul juge honnête.",
    sources_fr = "Box & Jenkins (1970) ; Ljung & Box (1978) ; Hyndman & Athanasopoulos, FPP3, ch. 9.5-9.7.",
    note_en = "There is no \"correct\" p and q in the absolute: there is an approach, and orders that survive it without being rejected.

The starting point comes from the ACF/PACF computed at step 4 on the stationarized series. The PACF suggests p, the ACF suggests q. On real data, the cutoff is rarely sharp: it is a suggestion, not a reading.

The judge, then, is the RESIDUAL. A well-specified ARMA leaves white noise: if the Ljung-Box test rejects the absence of autocorrelation, the model leaves structure in its residuals, and an order is missing. If the residuals are clean, the model has captured what there was to capture, and that is the decisive criterion, ahead of any information criterion.

The third judge is PARSIMONY. Between two models with equally clean residuals, the smaller one is kept: every extra parameter is estimated with uncertainty, and that uncertainty propagates to the forecasts. An ARMA(1,1) that passes the tests is worth more than an ARMA(3,3) that also passes them.

Why is p = 1 and q = 1 so common? Because this combination is remarkably flexible: an ARMA(1,1) reproduces a geometric ACF decay with a freely adjustable first lag. Many economic series need nothing more. This is not a routine or a lack of imagination: it is often the most parsimonious model that passes the tests.

Two traps to close on. NEVER compare AIC between models estimated on different d: the dependent variable is not the same, the values are not comparable. And be wary of higher orders that improve the AIC only slightly: they fit past noise, not structure, and that shows up on the test set, at step 7, the only honest judge.",
    sources_en = "Box & Jenkins (1970); Ljung & Box (1978); Hyndman & Athanasopoulos, FPP3, ch. 9.5-9.7."
  ),

  # --- LA question du chemin non pris : pourquoi pas de P et Q ? ---------------
  list(
    id = "econ_pourquoi_pas_PQ",
    step = "econometrics",
    label = function(ctx) trv("Pourquoi pas de partie saisonnière (P et Q) dans ce modèle ?",
                              "Why no seasonal part (P and Q) in this model?"),
    applies = function(ctx) {
      runs <- .aq_arima_runs(ctx)
      if (length(runs) == 0) return(FALSE)
      # La question n'a de sens que si un modèle SANS partie saisonnière a été
      # estimé ALORS QUE la série est saisonnière : c'est une interrogation sur
      # le chemin NON pris.
      sans_PQ <- Filter(function(m) .aq_ord(m, "P") == 0L && .aq_ord(m, "Q") == 0L, runs)
      if (length(sans_PQ) == 0) return(FALSE)
      any(vapply(names(ctx$series %||% list()), function(s) .aq_has_seasonality(ctx, s), logical(1)))
    },
    facts = function(sid, ctx) {
      out <- list()
      for (m in Filter(function(m) .aq_ord(m, "P") == 0L && .aq_ord(m, "Q") == 0L, .aq_arima_runs(ctx))) {
        out[[length(out) + 1L]] <- .aq_fact(sprintf(trv("Modèle sans partie saisonnière (%s)", "Model without a seasonal part (%s)"), .aq_chr(m$label_fr)),
          sprintf("%s · P = 0, D = %d, Q = 0", .aq_chr(m$spec_fr, trv("—", "—")), .aq_ord(m, "D")))
      }
      for (s in names(ctx$series %||% list())) {
        lbl <- .aq_series_label(ctx, s)
        out[[length(out) + 1L]] <- .aq_fact(
          sprintf(trv("Saisonnalité à l'exploration (%s)", "Seasonality at exploration (%s)"), lbl), .aq_seasonality_fr(ctx, s))
        nat <- .aq_seasonality_nature(ctx, s)
        out[[length(out) + 1L]] <- .aq_fact(
          sprintf(trv("Nature temporelle selon HEGY (%s)", "Temporal nature per HEGY (%s)"), lbl),
          if (nzchar(nat)) nat else trv("non tranchée (volet ② de l'étape 4 non parcouru)", "not settled (step-4 panel 2 not visited)"))
        D <- (.aq_stat_row(ctx, s)$integration_order %||% list())$D %||% 0
        out[[length(out) + 1L]] <- .aq_fact(sprintf(trv("Différence saisonnière appliquée (%s)", "Seasonal difference applied (%s)"), lbl),
                                            sprintf("D = %s", .aq_num(D, 2)))
      }
      dm <- unique(unlist(lapply(.aq_models(ctx), function(m) as.character(m$dummies %||% character(0)))))
      out[[length(out) + 1L]] <- .aq_fact(trv("Indicatrices incluses dans les modèles", "Indicators included in the models"),
        if (length(dm) == 0) trv("aucune", "none") else paste(dm, collapse = " · "))
      out
    },
    note_fr = "Absence de P et Q ne veut pas dire saisonnalité ignorée. Il y a exactement trois raisons LÉGITIMES de ne pas mettre de partie saisonnière stochastique, et les faits ci-dessus disent laquelle s'applique à votre analyse.

PREMIÈRE RAISON : la saisonnalité est DÉTERMINISTE. Si HEGY conclut à une saisonnalité déterministe, le motif est fixe : chaque décembre ressemble au précédent. On le capte alors avec des INDICATRICES saisonnières (ou les effets de calendrier de l'étape 3), pas avec un SARMA. Mettre des P et Q ici serait une erreur : on modéliserait comme aléatoire un motif qui ne l'est pas, et l'on risquerait de surdifférencier.

DEUXIÈME RAISON : la différence saisonnière D a DÉJÀ fait le travail. Si D = 1, la saisonnalité stochastique a été retirée par différenciation. La série sur laquelle porte l'ARMA n'est plus saisonnière. Il reste souvent un Q = 1 saisonnier (le fameux modèle « airline » de Box-Jenkins), mais pas toujours : si la PACF et l'ACF ne montrent plus rien aux retards saisonniers après différenciation, il n'y a plus rien à modéliser. Ajouter un P ou un Q pour la forme reviendrait à ajuster du bruit.

TROISIÈME RAISON : il n'y a pas de saisonnalité du tout, ou l'échantillon ne permet pas de l'estimer. Un profil saisonnier a besoin d'au moins trois cycles complets pour être estimé sérieusement ; en dessous, un SARMA ajuste du bruit avec beaucoup de paramètres.

Ce qui serait vraiment problématique, en revanche, c'est de n'être dans AUCUN de ces trois cas : une saisonnalité stochastique établie, D = 0, aucune indicatrice, et pas de P ni Q. Les résidus le diraient immédiatement : le test de Ljung-Box rejetterait, avec des pics d'ACF aux retards saisonniers. Si vos diagnostics sont propres, la saisonnalité est traitée, d'une façon ou d'une autre.",
    sources_fr = "Box & Jenkins (1970), modèle « airline » ; Hylleberg et al. (1990) ; Hyndman & Athanasopoulos, FPP3, ch. 9.9.",
    note_en = "The absence of P and Q does not mean seasonality was ignored. There are exactly three LEGITIMATE reasons for not having a stochastic seasonal part, and the facts above say which one applies to your analysis.

FIRST REASON: seasonality is DETERMINISTIC. If HEGY concludes seasonality is deterministic, the pattern is fixed: every December resembles the previous one. It is then captured with seasonal INDICATORS (or the step-3 calendar effects), not a SARMA. Adding P and Q here would be a mistake: a pattern that is not random would be modelled as if it were, risking overdifferencing.

SECOND REASON: the seasonal difference D has ALREADY done the work. If D = 1, stochastic seasonality was removed by differencing. The series the ARMA works on is no longer seasonal. A seasonal Q = 1 often remains (Box-Jenkins' famous \"airline\" model), but not always: if the PACF and ACF show nothing left at seasonal lags after differencing, there is nothing left to model. Adding a P or Q for form's sake would amount to fitting noise.

THIRD REASON: there is no seasonality at all, or the sample does not allow estimating it. A seasonal profile needs at least three complete cycles to be seriously estimated; below that, a SARMA fits noise with many parameters.

What would truly be problematic, on the other hand, is being in NONE of these three cases: an established stochastic seasonality, D = 0, no indicator, and no P or Q. The residuals would say so immediately: the Ljung-Box test would reject, with ACF spikes at seasonal lags. If your diagnostics are clean, seasonality is handled, one way or another.",
    sources_en = "Box & Jenkins (1970), \"airline\" model; Hylleberg et al. (1990); Hyndman & Athanasopoulos, FPP3, ch. 9.9."
  ),

  list(
    id = "econ_aic_ou_bic",
    step = "econometrics",
    label = function(ctx) trv("AIC ou BIC : lequel suivre pour choisir mon modèle ?",
                              "AIC or BIC: which should I follow to choose my model?"),
    applies = function(ctx) length(.aq_models(ctx)) > 0,
    facts = function(sid, ctx) {
      out <- list(.aq_fact(trv("Observations d'estimation", "Estimation observations"), .aq_num(ctx$meta$n_obs, 6)))
      for (m in .aq_models(ctx)) out[[length(out) + 1L]] <- .aq_fact(
        .aq_chr(m$label_fr), sprintf("AIC = %s · BIC = %s · %s",
          .aq_num(m$aic), .aq_num(m$bic), .aq_chr(m$spec_fr, trv("—", "—"))))
      out
    },
    note_fr = "Les deux pénalisent la complexité, mais ils ne poursuivent pas le même but, et c'est pour cela qu'ils désignent parfois des modèles différents.

L'AIC vise la PRÉVISION : il cherche le modèle qui minimisera l'erreur de prédiction, en acceptant un peu de complexité si elle aide. Sa pénalité est 2k. Le BIC vise la VÉRITÉ : il cherche le « vrai » modèle en supposant qu'il est dans la liste des candidats, avec une pénalité log(n)·k qui devient beaucoup plus sévère quand l'échantillon grandit.

Conséquence directe : dès que n dépasse 8, log(n) > 2, et le BIC choisit systématiquement des modèles plus petits que l'AIC. Sur 144 observations, la pénalité du BIC est près de 2,5 fois celle de l'AIC. Chacun a d'ailleurs son défaut connu : l'AIC tend à surparamétrer (il n'est pas consistant : il garde une probabilité non nulle de choisir trop gros même avec une infinité de données), le BIC tend à sous-paramétrer sur les petits échantillons.

En prévision, l'AIC (ou mieux, l'AICc corrigé pour les petits échantillons) est généralement recommandé. Mais aucun des deux ne devrait avoir le dernier mot dans cette application, et c'est le point essentiel : ils se calculent sur les données d'ESTIMATION. Le seul juge honnête de la capacité à prévoir est le jeu de test réservé, à l'étape 7.

Enfin, deux règles à ne pas enfreindre. Ne comparez jamais des AIC entre modèles estimés sur des d ou D différents : la variable dépendante change, les valeurs ne sont pas comparables. Et un écart de moins de 2 points d'AIC n'est pas une différence : les deux modèles sont équivalents, préférez le plus simple.",
    sources_fr = "Akaike (1974) ; Schwarz (1978) ; Hyndman & Athanasopoulos, FPP3, ch. 5.5 et 9.7.",
    note_en = "Both penalize complexity, but they do not pursue the same goal, which is why they sometimes point to different models.

The AIC targets FORECASTING: it looks for the model that will minimize prediction error, accepting some complexity if it helps. Its penalty is 2k. The BIC targets TRUTH: it looks for the \"true\" model assuming it is among the candidates, with a penalty log(n)·k that becomes much harsher as the sample grows.

Direct consequence: as soon as n exceeds 8, log(n) > 2, and the BIC systematically chooses smaller models than the AIC. On 144 observations, the BIC's penalty is nearly 2.5 times the AIC's. Each has its own known flaw, too: the AIC tends to overparameterize (it is not consistent: it keeps a non-zero probability of choosing too large a model even with infinite data), the BIC tends to underparameterize on small samples.

For forecasting, the AIC (or better, the AICc, corrected for small samples) is generally recommended. But neither should have the final say in this application, and that is the essential point: they are computed on the ESTIMATION data. The only honest judge of forecasting ability is the held-out test set, at step 7.

Finally, two rules not to break. Never compare AIC between models estimated on different d or D: the dependent variable changes, the values are not comparable. And a gap of less than 2 AIC points is not a difference: the two models are equivalent, prefer the simpler one.",
    sources_en = "Akaike (1974); Schwarz (1978); Hyndman & Athanasopoulos, FPP3, ch. 5.5 and 9.7."
  ),

  list(
    id = "econ_ljung_box_significatif",
    step = "econometrics",
    label = function(ctx) trv("Mon test de Ljung-Box est significatif : que faire ?",
                              "My Ljung-Box test is significant: what should I do?"),
    applies = function(ctx) any(vapply(.aq_models(ctx),
      function(m) .aq_chr(m$hypotheses_status, "") %in% c("reserves", "réserves", "violees", "violées"),
      logical(1))),
    facts = function(sid, ctx) {
      out <- list()
      for (m in .aq_models(ctx)) {
        hs <- .aq_chr(m$hypotheses_status, "")
        if (!nzchar(hs)) next
        out[[length(out) + 1L]] <- .aq_fact(.aq_chr(m$label_fr),
          sprintf("%s · %s", .aq_chr(m$spec_fr, trv("—", "—")), hs))
      }
      out
    },
    note_fr = "Un Ljung-Box significatif dit une chose précise : les résidus sont encore autocorrélés, donc le modèle laisse de la structure qu'il n'a pas captée. H0 est « les résidus sont un bruit blanc jusqu'au retard h » ; la rejeter, c'est constater qu'il reste de l'information exploitable dans les erreurs.

La conséquence pratique est double. Les prévisions ne sont pas optimales, puisqu'une part prévisible est ignorée. Et surtout, les intervalles de prévision sont FAUX, trop étroits, parce qu'ils supposent des erreurs indépendantes.

Que faire ? Regardez d'abord OÙ l'ACF des résidus sort des bandes, car le retard vous dit quoi ajouter. Un pic au retard 1 ou 2 appelle un p ou un q ordinaire supplémentaire. Un pic au retard 12 (en mensuel) appelle une partie SAISONNIÈRE (P ou Q) que vous n'avez peut-être pas mise. Des pics dispersés et faibles peuvent n'être que du hasard : sur 20 retards testés au seuil de 5 %, on en attend un qui sort par pure chance.

Trois pièges à connaître. D'abord, ne bourrez pas le modèle de paramètres jusqu'à faire taire le test : vous ajusteriez le bruit, et le jeu de test vous le ferait payer. Ensuite, un Ljung-Box significatif peut ne pas venir des ordres du tout, mais d'une rupture non traitée ou d'un atypique laissé brut : revenez alors aux étapes 3 et 4 plutôt que d'ajouter un retard. Enfin, sur un grand échantillon, le test devient très puissant et rejette pour des autocorrélations minuscules et sans portée pratique : regardez l'AMPLITUDE des pics de l'ACF, pas seulement la p-valeur.

Un mot sur les degrés de liberté, car c'est une erreur classique : ils doivent être ajustés du nombre de paramètres ARMA estimés. Cette application le fait ; un test brut appliqué à des résidus de modèle est trop conservateur.",
    sources_fr = "Ljung & Box (1978), Biometrika ; Hyndman & Athanasopoulos, FPP3, ch. 5.4.",
    note_en = "A significant Ljung-Box says one precise thing: the residuals are still autocorrelated, so the model leaves structure it has not captured. H0 is \"the residuals are white noise up to lag h\"; rejecting it means noting that exploitable information remains in the errors.

The practical consequence is twofold. Forecasts are not optimal, since a predictable part is being ignored. And, more importantly, the forecast intervals are WRONG, too narrow, because they assume independent errors.

What to do? First look at WHERE the residual ACF exits its bands, because the lag tells you what to add. A spike at lag 1 or 2 calls for an extra ordinary p or q. A spike at lag 12 (monthly) calls for a SEASONAL part (P or Q) you may not have included. Scattered, weak spikes may just be chance: over 20 lags tested at the 5% level, one is expected to stick out by pure luck.

Three traps to know. First, do not stuff the model with parameters just to silence the test: you would be fitting noise, and the test set would make you pay for it. Second, a significant Ljung-Box may not come from the orders at all, but from an untreated break or a raw outlier: go back to steps 3 and 4 rather than adding a lag. Finally, on a large sample the test becomes very powerful and rejects for tiny, practically meaningless autocorrelations: look at the SIZE of the ACF spikes, not just the p-value.

A word on degrees of freedom, since it is a classic mistake: they must be adjusted for the number of estimated ARMA parameters. This application does so; a raw test applied to a model's residuals is too conservative.",
    sources_en = "Ljung & Box (1978), Biometrika; Hyndman & Athanasopoulos, FPP3, ch. 5.4."
  ),

  list(
    id = "econ_normalite_residus",
    step = "econometrics",
    label = function(ctx) trv("Mes résidus ne sont pas normaux : est-ce grave ?",
                              "My residuals are not normal: is that serious?"),
    applies = function(ctx) any(vapply(.aq_models(ctx),
      function(m) .aq_chr(m$hypotheses_status, "") %in% c("reserves", "réserves"), logical(1))),
    facts = function(sid, ctx) {
      out <- list()
      for (m in .aq_models(ctx)) {
        hs <- .aq_chr(m$hypotheses_status, "")
        if (nzchar(hs)) out[[length(out) + 1L]] <- .aq_fact(.aq_chr(m$label_fr), hs)
      }
      out
    },
    note_fr = "Moins qu'on ne le croit, mais pas rien, et la réponse dépend entièrement de ce que vous voulez faire du modèle.

Ce que la non-normalité n'affecte PAS : les prévisions PONCTUELLES. Les estimateurs des coefficients restent convergents, et la moyenne prévue reste la meilleure estimation. Si vous ne voulez qu'un chiffre central, vous pouvez avancer.

Ce qu'elle affecte : tout ce qui repose sur une loi. Les INTERVALLES de prévision, d'abord, qui sont construits en supposant des erreurs gaussiennes : si la distribution a des queues épaisses, les intervalles à 95 % couvrent en réalité moins de 95 %, et vous sous-estimez le risque d'événement extrême. Les tests de significativité des coefficients, ensuite, même si le théorème central limite les sauve largement dès que l'échantillon est raisonnable.

D'où la question à se poser : d'où vient la non-normalité ? Quelques valeurs extrêmes non traitées ? C'est le cas le plus fréquent, et il se règle à l'étape 3, avec une indicatrice. Une asymétrie franche ? Une transformation logarithmique la corrige souvent. Des queues épaisses avec regroupement de volatilité (des périodes agitées suivies de périodes calmes) ? Ce n'est pas un défaut à corriger, c'est une STRUCTURE à modéliser, et c'est exactement ce que font les modèles GARCH du module Volatilité.

C'est pourquoi cette application classe la non-normalité seule en « réserves » et non en « hypothèses violées » : elle appelle une prudence sur les intervalles, pas un rejet du modèle. Le rapport de l'étape 9 le formule d'ailleurs ainsi.",
    sources_fr = "Jarque & Bera (1980) ; Hyndman & Athanasopoulos, FPP3, ch. 5.5 ; Engle (1982).",
    note_en = "Less than you might think, but not nothing, and the answer depends entirely on what you want to do with the model.

What non-normality does NOT affect: POINT forecasts. Coefficient estimators remain consistent, and the forecast mean remains the best estimate. If you only need a central figure, you can proceed.

What it does affect: everything that relies on a distribution. Forecast INTERVALS first, which are built assuming Gaussian errors: if the distribution has thick tails, the 95% intervals actually cover less than 95%, and you underestimate the risk of an extreme event. Significance tests on coefficients too, though the central limit theorem largely rescues them once the sample is reasonably sized.

Hence the question to ask: where does the non-normality come from? A few untreated extreme values? This is the most frequent case, and it is fixed at step 3, with an indicator. A clear skew? A logarithmic transform often corrects it. Thick tails with volatility clustering (turbulent periods followed by calm ones)? That is not a flaw to correct, it is a STRUCTURE to model, and that is exactly what the GARCH models in the Volatility module do.

This is why this application classifies non-normality alone as a \"caveat\" and not as a \"violated assumption\": it calls for caution on the intervals, not for rejecting the model. The step-9 report phrases it that way, too.",
    sources_en = "Jarque & Bera (1980); Hyndman & Athanasopoulos, FPP3, ch. 5.5; Engle (1982)."
  ),

  list(
    id = "econ_arch_ou_garch",
    step = "econometrics",
    label = function(ctx) trv("ARCH ou GARCH : lequel choisir ?", "ARCH or GARCH: which should I choose?"),
    applies = function(ctx) any(vapply(.aq_models(ctx),
      function(m) identical(.aq_chr(m$module, ""), "volatilite"), logical(1))) ||
      any(vapply(.aq_models(ctx), function(m)
        .aq_chr(m$model_id, "") %in% c("arch", "garch", "egarch", "tgarch", "igarch"), logical(1))),
    facts = function(sid, ctx) {
      out <- list()
      for (m in Filter(function(m) .aq_chr(m$model_id, "") %in%
                       c("arch", "garch", "egarch", "tgarch", "igarch"), .aq_models(ctx))) {
        out[[length(out) + 1L]] <- .aq_fact(.aq_chr(m$label_fr),
          sprintf("%s · AIC = %s · %s : %s", .aq_chr(m$spec_fr, trv("—", "—")), .aq_num(m$aic),
                  trv("diagnostics", "diagnostics"), .aq_chr(m$hypotheses_status, trv("non consultés", "not consulted"))))
      }
      out
    },
    note_fr = "GARCH, presque toujours, et pour une raison de parcimonie, pas de mode.

Un ARCH(q) fait dépendre la variance d'aujourd'hui des q derniers chocs au carré. Le problème est empirique : sur des données financières réelles, la volatilité a une mémoire longue, et il faut un q élevé (souvent 5 à 10) pour la capter. Beaucoup de paramètres, tous à estimer, et une contrainte de positivité difficile à tenir.

Le GARCH(1,1) de Bollerslev ajoute la variance de la veille comme régresseur. C'est une astuce d'une efficacité remarquable : par substitution récursive, un GARCH(1,1) équivaut à un ARCH d'ordre infini avec des poids décroissant géométriquement. Deux paramètres au lieu de dix, pour une mémoire plus longue. C'est pourquoi le GARCH(1,1) est devenu la référence empirique : il est très difficile à battre.

Comment les lire ? α mesure la réaction aux chocs récents, β la persistance de la volatilité. La somme α + β mesure la persistance totale : proche de 1 (0,95 et plus est courant en finance), les chocs de volatilité s'estompent très lentement. Si α + β ≥ 1, la variance n'est plus stationnaire : c'est le cas IGARCH, et il faut le signaler plutôt que l'ignorer.

Quand aller au-delà ? Quand le test de biais de signe (Engle & Ng) détecte un EFFET DE LEVIER : une mauvaise nouvelle augmente plus la volatilité qu'une bonne nouvelle d'ampleur égale. Le GARCH standard, qui ne travaille que sur des carrés, en est aveugle par construction. EGARCH et TGARCH traitent ce cas.

Un préalable enfin : ne posez un modèle de volatilité que si le test ARCH-LM détecte réellement de l'hétéroscédasticité conditionnelle. Sinon vous modélisez un effet qui n'existe pas.",
    sources_fr = "Engle (1982) ; Bollerslev (1986) ; Engle & Ng (1993) ; Nelson (1991).",
    note_en = "GARCH, almost always, and for a reason of parsimony, not fashion.

An ARCH(q) makes today's variance depend on the last q squared shocks. The empirical problem is that on real financial data, volatility has long memory, and a high q (often 5 to 10) is needed to capture it. Many parameters, all to estimate, and a positivity constraint that is hard to maintain.

Bollerslev's GARCH(1,1) adds yesterday's variance as a regressor. This is a remarkably efficient trick: by recursive substitution, a GARCH(1,1) is equivalent to an infinite-order ARCH with geometrically decaying weights. Two parameters instead of ten, for a longer memory. That is why GARCH(1,1) became the empirical benchmark: it is very hard to beat.

How to read them? α measures the reaction to recent shocks, β the persistence of volatility. The sum α + β measures total persistence: close to 1 (0.95 and above is common in finance), volatility shocks fade very slowly. If α + β ≥ 1, the variance is no longer stationary: this is the IGARCH case, and it should be flagged rather than ignored.

When to go further? When the sign-bias test (Engle & Ng) detects a LEVERAGE EFFECT: bad news raises volatility more than good news of equal size. Standard GARCH, which only works on squares, is blind to this by construction. EGARCH and TGARCH handle this case.

One prerequisite, finally: only fit a volatility model if the ARCH-LM test actually detects conditional heteroskedasticity. Otherwise you are modelling an effect that does not exist.",
    sources_en = "Engle (1982); Bollerslev (1986); Engle & Ng (1993); Nelson (1991)."
  ),

  list(
    id = "econ_var_nb_retards",
    step = "econometrics",
    label = function(ctx) trv("Combien de retards pour mon VAR ?", "How many lags for my VAR?"),
    applies = function(ctx) any(vapply(.aq_models(ctx),
      function(m) .aq_chr(m$model_id, "") %in% c("var", "vecm"), logical(1))),
    facts = function(sid, ctx) {
      out <- list()
      for (m in Filter(function(m) .aq_chr(m$model_id, "") %in% c("var", "vecm"), .aq_models(ctx))) {
        k <- length(m$series %||% list())
        p <- .aq_ord(m, "p"); if (p == 0L) p <- .aq_ord(m, "lag")
        out[[length(out) + 1L]] <- .aq_fact(.aq_chr(m$label_fr),
          sprintf(trv("%s · %d variables · AIC = %s", "%s · %d variables · AIC = %s"), .aq_chr(m$spec_fr, trv("—", "—")), k, .aq_num(m$aic)))
        if (p > 0 && k > 0) out[[length(out) + 1L]] <- .aq_fact(
          sprintf(trv("Coût en paramètres (%s)", "Parameter cost (%s)"), .aq_chr(m$label_fr)),
          sprintf(trv("%d équations × %d coefficients = %d paramètres estimés (hors constantes)",
                      "%d equations × %d coefficients = %d estimated parameters (excluding constants)"),
                  k, k * p, k * k * p))
      }
      out[[length(out) + 1L]] <- .aq_fact(trv("Observations disponibles", "Observations available"), .aq_num(ctx$meta$n_obs, 6))
      out
    },
    note_fr = "Le VAR est vorace, et c'est le fait central à garder en tête : un VAR à k variables et p retards estime k²p coefficients. Trois variables et quatre retards, c'est déjà 36 paramètres ; sur 100 observations, chaque coefficient est estimé avec très peu d'information, et les réponses aux impulsions deviennent erratiques.

La sélection se fait par critères d'information, calculés sur tous les retards jusqu'à un maximum. AIC et FPE tendent à choisir plus de retards, BIC (Schwarz) et Hannan-Quinn moins. Sur un échantillon modeste, suivez plutôt le BIC ou HQ : la parcimonie paie davantage dans un VAR qu'ailleurs, précisément parce que le coût en paramètres est quadratique en k.

Mais le critère ne fait pas tout, et deux vérifications s'imposent après coup. La première est la STABILITÉ : toutes les racines inverses doivent être dans le cercle unité. Un VAR instable produit des IRF qui explosent au lieu de converger, et rien de ce qu'il raconte n'est interprétable. La seconde est l'ABSENCE D'AUTOCORRÉLATION RÉSIDUELLE, par un test Portmanteau multivarié : si les résidus sont encore corrélés, ajoutez un retard : c'est la seule bonne raison de s'écarter du critère vers le haut.

Un compromis pratique, enfin : partez du retard suggéré par le BIC, vérifiez stabilité et résidus, et n'augmentez que si les résidus l'exigent. Et si k²p approche le tiers du nombre d'observations, la vraie question n'est plus le nombre de retards mais le nombre de variables.",
    sources_fr = "Sims (1980) ; Lütkepohl (2005), New Introduction to Multiple Time Series Analysis, ch. 4.",
    note_en = "The VAR is voracious, and that is the central fact to remember: a VAR with k variables and p lags estimates k²p coefficients. Three variables and four lags is already 36 parameters; on 100 observations, each coefficient is estimated with very little information, and the impulse responses become erratic.

Selection is done with information criteria, computed over all lags up to a maximum. AIC and FPE tend to choose more lags, BIC (Schwarz) and Hannan-Quinn fewer. On a modest sample, prefer the BIC or HQ: parsimony pays off even more in a VAR than elsewhere, precisely because the parameter cost is quadratic in k.

But the criterion is not everything, and two checks are needed afterward. The first is STABILITY: all inverse roots must lie inside the unit circle. An unstable VAR produces IRFs that explode instead of converging, and nothing it says is interpretable. The second is the ABSENCE OF RESIDUAL AUTOCORRELATION, via a multivariate Portmanteau test: if the residuals are still correlated, add a lag: that is the only good reason to move away from the criterion upward.

A practical compromise, finally: start from the lag suggested by the BIC, check stability and residuals, and increase only if the residuals demand it. And if k²p approaches a third of the number of observations, the real question is no longer the number of lags but the number of variables.",
    sources_en = "Sims (1980); Lütkepohl (2005), New Introduction to Multiple Time Series Analysis, ch. 4."
  ),

  list(
    id = "econ_var_ou_vecm",
    step = "econometrics",
    label = function(ctx) trv("VAR ou VECM : comment savoir ?", "VAR or VECM: how do I know?"),
    applies = function(ctx) {
      n <- length(ctx$series %||% list())
      n >= 2 && (length(ctx$stationarity %||% list()) > 0 ||
                 any(vapply(.aq_models(ctx), function(m)
                   .aq_chr(m$model_id, "") %in% c("var", "vecm"), logical(1))))
    },
    facts = function(sid, ctx) {
      out <- list()
      for (s in setdiff(names(ctx$stationarity %||% list()), c("done", "verdict", "summary"))) {
        io <- .aq_stat_row(ctx, s)$integration_order %||% list()
        out[[length(out) + 1L]] <- .aq_fact(sprintf(trv("Ordre d'intégration (%s)", "Integration order (%s)"), .aq_series_label(ctx, s)),
          sprintf(trv("d = %s · verdict : %s", "d = %s · verdict: %s"), .aq_num(io$d %||% 0, 2),
                  .aq_chr(.aq_stat_row(ctx, s)$verdict, trv("n.d.", "n/a"))))
      }
      for (m in Filter(function(m) .aq_chr(m$model_id, "") %in% c("var", "vecm"), .aq_models(ctx))) {
        out[[length(out) + 1L]] <- .aq_fact(sprintf(trv("Modèle multivarié estimé (%s)", "Estimated multivariate model (%s)"), .aq_chr(m$label_fr)),
                                            .aq_chr(m$spec_fr, trv("—", "—")))
      }
      out
    },
    note_fr = "Tout dépend de l'ordre d'intégration des séries et de l'existence d'une COINTÉGRATION.

Si toutes les séries sont I(0), un VAR en niveau va bien, et la question s'arrête là.

Si les séries sont I(1), deux cas s'ouvrent. Sans cointégration, on estime un VAR sur les séries DIFFÉRENCIÉES : un VAR en niveau sur des I(1) non cointégrées produit une régression fallacieuse, avec des t de Student énormes et sans signification. Avec cointégration, il faut un VECM, et c'est là que ça devient intéressant.

La cointégration signifie qu'il existe une combinaison linéaire STATIONNAIRE de séries pourtant non stationnaires. Économiquement : les séries dérivent chacune de leur côté, mais elles ne s'éloignent jamais durablement l'une de l'autre : il existe une relation d'équilibre de long terme. C'est le cas typique de la consommation et du revenu, ou de deux prix sur des marchés reliés.

Le VECM ajoute alors un terme de correction d'erreur, dont le coefficient mesure la VITESSE de retour à l'équilibre. C'est de l'information précieuse, et différencier la ferait perdre : un VAR en différences ne dit rien du long terme, il ne voit que les variations. C'est l'argument central de Engle & Granger.

Le test de Johansen (que cette application utilise en pré-test) détermine le RANG de cointégration, c'est-à-dire le nombre de relations d'équilibre indépendantes. Rang 0 : pas de cointégration, VAR en différences. Rang r entre 1 et k-1 : VECM avec r relations. Rang k : toutes les séries étaient déjà stationnaires, et le diagnostic d'intégration était faux.

Une prudence : Johansen est sensible au nombre de retards et aux termes déterministes retenus. Un rang qui change quand on ajoute un retard est un signal d'alarme, pas un détail.",
    sources_fr = "Engle & Granger (1987) ; Johansen (1991) ; Lütkepohl (2005), ch. 6-7.",
    note_en = "It all depends on the series' integration order and on whether COINTEGRATION exists.

If all series are I(0), a level VAR works fine, and the question stops there.

If the series are I(1), two cases open up. Without cointegration, a VAR is estimated on the DIFFERENCED series: a level VAR on non-cointegrated I(1) series produces a spurious regression, with huge, meaningless t-statistics. With cointegration, a VECM is needed, and that is where it gets interesting.

Cointegration means there exists a STATIONARY linear combination of series that are nonetheless non-stationary. Economically: the series each drift on their own, but they never durably move apart: a long-term equilibrium relationship exists. This is the typical case of consumption and income, or of two prices on linked markets.

The VECM then adds an error-correction term, whose coefficient measures the SPEED of return to equilibrium. That is valuable information, and differencing would lose it: a VAR in differences says nothing about the long term, it only sees the changes. This is Engle & Granger's central argument.

The Johansen test (which this application uses as a pre-test) determines the cointegration RANK, that is, the number of independent equilibrium relations. Rank 0: no cointegration, VAR in differences. Rank r between 1 and k-1: VECM with r relations. Rank k: all series were already stationary, and the integration diagnostic was wrong.

One caveat: Johansen is sensitive to the number of lags and to the deterministic terms retained. A rank that changes when a lag is added is a warning sign, not a detail.",
    sources_en = "Engle & Granger (1987); Johansen (1991); Lütkepohl (2005), ch. 6-7."
  )
)

# ==============================================================================
# ÉTAPE 6 — MACHINE LEARNING
# ==============================================================================
AQ_ML <- list(

  list(
    id = "ml_ne_bat_pas_naive",
    step = "ml",
    label = function(ctx) trv("Pourquoi mon modèle de machine learning ne bat-il pas la naïve saisonnière ?",
                              "Why doesn't my machine-learning model beat the seasonal naive?"),
    applies = function(ctx) any(vapply(.aq_models(ctx),
      function(m) identical(.aq_chr(m$module, ""), "ml"), logical(1))),
    facts = function(sid, ctx) {
      out <- list(.aq_fact(trv("Observations disponibles", "Observations available"), .aq_num(ctx$meta$n_obs, 6)))
      for (m in Filter(function(m) identical(.aq_chr(m$module, ""), "ml"), .aq_models(ctx))) {
        out[[length(out) + 1L]] <- .aq_fact(.aq_chr(m$label_fr), .aq_chr(m$spec_fr, trv("—", "—")))
      }
      ev <- ctx$evaluation %||% list()
      for (r in ev$ranking %||% list()) out[[length(out) + 1L]] <- .aq_fact(
        sprintf(trv("Test : %s%s", "Test: %s%s"), .aq_chr(r$label_fr), if (isTRUE(r$is_baseline)) trv(" (référence naïve)", " (naive benchmark)") else ""),
        sprintf(trv("RMSE = %s · U de Theil = %s", "RMSE = %s · Theil's U = %s"), .aq_num(r$rmse), .aq_num(r$theil_u)))
      out
    },
    note_fr = "Ce n'est ni un bug ni un échec : c'est le résultat le plus fréquent en prévision de séries temporelles, et il est instructif.

La raison principale est la taille de l'échantillon. XGBoost ou LightGBM ont des milliers de paramètres à ajuster ; une série mensuelle de 144 points en offre… 144. Ces modèles sont conçus pour des dizaines de milliers d'observations et de nombreuses variables explicatives. Sur une série courte et univariée, ils n'ont pas de quoi apprendre, et ils ajustent le bruit.

La deuxième raison est structurelle, et c'est la plus importante : les modèles à base d'ARBRES NE PEUVENT PAS EXTRAPOLER. Un arbre prédit en moyennant les feuilles apprises ; il ne produira jamais une valeur au-delà de la plage observée. Sur une série à tendance croissante, il plafonnera systématiquement, alors qu'un ARIMA prolonge la tendance sans difficulté. C'est une limite de nature, pas de réglage : aucun hyperparamètre ne la corrige. C'est pourquoi cette application affiche un avertissement d'extrapolation en permanence sur ces modèles.

La troisième raison est que la naïve saisonnière est une référence REDOUTABLE, et non un homme de paille. Sur une série fortement saisonnière et régulière, « la même chose que l'an dernier au même mois » capte l'essentiel du signal. La battre demande une vraie structure supplémentaire.

Que faire de ce constat ? L'accepter et le reporter. Un modèle simple qui bat un modèle complexe est un RÉSULTAT, pas une déception, et le rapport de l'étape 9 le restituera tel quel. Le machine learning devient intéressant quand vous avez beaucoup d'observations, plusieurs séries explicatives, ou des non-linéarités franches. Sinon, l'économétrie classique est mieux armée.",
    sources_fr = "Makridakis, Spiliotis & Assimakopoulos (2018), compétition M4 ; Hyndman & Athanasopoulos, FPP3, ch. 5.2.",
    note_en = "This is neither a bug nor a failure: it is the most frequent outcome in time-series forecasting, and it is instructive.

The main reason is sample size. XGBoost or LightGBM have thousands of parameters to fit; a 144-point monthly series offers... 144. These models are designed for tens of thousands of observations and many explanatory variables. On a short, univariate series, they have nothing to learn from, and they fit noise.

The second reason is structural, and it is the most important one: TREE-BASED MODELS CANNOT EXTRAPOLATE. A tree predicts by averaging learned leaves; it will never produce a value beyond the observed range. On a series with an upward trend, it will systematically plateau, while an ARIMA extends the trend without difficulty. This is a limitation of nature, not of tuning: no hyperparameter fixes it. That is why this application permanently displays an extrapolation warning on these models.

The third reason is that the seasonal naive is a FORMIDABLE benchmark, not a straw man. On a strongly and regularly seasonal series, \"the same as last year, same month\" captures most of the signal. Beating it requires real additional structure.

What should you do with this finding? Accept it and report it. A simple model that beats a complex one is a RESULT, not a disappointment, and the step-9 report will restate it as such. Machine learning becomes interesting when you have many observations, several explanatory series, or clear non-linearities. Otherwise, classical econometrics is better equipped.",
    sources_en = "Makridakis, Spiliotis & Assimakopoulos (2018), M4 competition; Hyndman & Athanasopoulos, FPP3, ch. 5.2."
  ),

  list(
    id = "ml_pourquoi_pas_kfold",
    step = "ml",
    label = function(ctx) trv("Pourquoi une validation à origine glissante et pas une validation croisée k-fold ?",
                              "Why rolling-origin validation and not k-fold cross-validation?"),
    applies = function(ctx) any(vapply(.aq_models(ctx),
      function(m) identical(.aq_chr(m$module, ""), "ml"), logical(1))) ||
      length(ctx$ml %||% list()) > 0,
    facts = function(sid, ctx) list(
      .aq_fact(trv("Méthode de validation utilisée", "Validation method used"),
               trv("origine glissante (rolling origin), la seule proposée", "rolling origin, the only one offered")),
      .aq_fact(trv("Observations", "Observations"), .aq_num(ctx$meta$n_obs, 6)),
      .aq_fact(trv("Jeu de test réservé (distinct de la validation)", "Test set reserved (distinct from validation)"),
               if ((ctx$meta$test_h %||% 0) > 0) sprintf("%s observations", .aq_num(ctx$meta$test_h, 6))
               else trv("aucun", "none"))),
    note_fr = "Parce qu'un k-fold aléatoire sur une série temporelle est tout simplement FAUX, et que le chiffre qu'il produit est un mensonge confortable.

Le k-fold découpe les observations au hasard. Sur des données temporelles, cela met du FUTUR dans l'entraînement et du PASSÉ dans la validation. Le modèle apprend alors la valeur de mars 2020 et de mai 2020, puis on lui demande de « prédire » avril 2020, encadré des deux côtés. Ce n'est plus de la prévision, c'est de l'interpolation. Le score obtenu est excellent et ne veut rien dire : aucun de vos modèles ne connaîtra jamais le futur en production.

La validation à ORIGINE GLISSANTE respecte la flèche du temps : on entraîne sur [1..t], on prévoit [t+1..t+h], on avance l'origine, on recommence. Chaque prévision n'utilise que le passé, exactement comme en usage réel. On obtient plusieurs erreurs indépendantes que l'on peut moyenner, et surtout ventiler PAR HORIZON, ce qui est précieux, car un modèle bon à un pas peut être mauvais à douze.

Un point subtil que cette application documente explicitement : une variable purement rétrospective (un retard, une moyenne mobile passée) peut être calculée UNE FOIS sur toute la série sans créer de fuite, puisqu'elle ne regarde que le passé. En revanche, la prévision récursive multi-pas doit reconstruire chaque pas à partir des seules valeurs connues et des prédictions déjà émises, jamais de la vérité future, même si elle existe dans le fichier. C'est là que les fuites se glissent, et elles sont invisibles dans les métriques.

Enfin, ne confondez pas validation et test. La validation glissante sert à régler le modèle ; le jeu de test réservé à l'import sert à le juger, une seule fois, à l'étape 7.",
    sources_fr = "Hyndman & Athanasopoulos, FPP3, ch. 5.10 ; Bergmeir & Benítez (2012).",
    note_en = "Because a random k-fold on a time series is simply WRONG, and the number it produces is a comfortable lie.

K-fold splits observations at random. On temporal data, this puts FUTURE data into training and PAST data into validation. The model then learns the value for March 2020 and May 2020, and is then asked to \"predict\" April 2020, bracketed on both sides. This is no longer forecasting, it is interpolation. The resulting score is excellent and means nothing: none of your models will ever know the future in production.

ROLLING-ORIGIN validation respects the arrow of time: train on [1..t], forecast [t+1..t+h], move the origin forward, repeat. Each forecast uses only the past, exactly as in real use. Several independent errors are obtained, which can be averaged, and, crucially, broken down BY HORIZON, which is valuable, since a model good at one step can be bad at twelve.

A subtle point this application documents explicitly: a purely retrospective variable (a lag, a past rolling mean) can be computed ONCE over the whole series without creating a leak, since it only looks at the past. Multi-step recursive forecasting, however, must rebuild each step from only the known values and the predictions already emitted, never the future truth, even if it exists in the file. This is where leaks creep in, and they are invisible in the metrics.

Finally, do not confuse validation and test. Rolling validation is used to tune the model; the test set reserved at import is used to judge it, once, at step 7.",
    sources_en = "Hyndman & Athanasopoulos, FPP3, ch. 5.10; Bergmeir & Benítez (2012)."
  ),

  list(
    id = "ml_combien_retards",
    step = "ml",
    label = function(ctx) trv("Combien de retards mettre dans les variables explicatives ?",
                              "How many lags should I put in the explanatory variables?"),
    applies = function(ctx) length(ctx$ml %||% list()) > 0 ||
      any(vapply(.aq_models(ctx), function(m) identical(.aq_chr(m$module, ""), "ml"), logical(1))),
    facts = function(sid, ctx) {
      out <- list(.aq_fact(trv("Observations", "Observations"), .aq_num(ctx$meta$n_obs, 6)))
      ppy <- suppressWarnings(as.integer(unname(FREQ_PERIODS_PER_YEAR[.aq_chr(ctx$meta$frequency, "")])))
      out[[length(out) + 1L]] <- .aq_fact(trv("Périodicité", "Periodicity"), if (is.na(ppy)) trv("n.d.", "n/a") else sprintf("%d", ppy))
      for (s in names(ctx$ml$features %||% list())) {
        cfgn <- ctx$ml$features[[s]]
        out[[length(out) + 1L]] <- .aq_fact(sprintf(trv("Configuration (%s)", "Configuration (%s)"), .aq_series_label(ctx, s)),
          sprintf(trv("retards : %s", "lags: %s"), .aq_chr(cfgn$n_lags %||% cfgn$lags, trv("n.d.", "n/a"))))
      }
      for (s in setdiff(names(ctx$stationarity %||% list()), c("done", "verdict", "summary"))) {
        id <- .aq_ident(ctx, s)
        if (length(id) > 0) out[[length(out) + 1L]] <- .aq_fact(
          sprintf(trv("Ordres identifiés à l'étape 4 (%s)", "Orders identified at step 4 (%s)"), .aq_series_label(ctx, s)),
          sprintf("p = %s, q = %s", .aq_num(id$p %||% 0, 2), .aq_num(id$q %||% 0, 2)))
      }
      out
    },
    note_fr = "Trois repères, et un arbitrage à comprendre.

Le premier repère vient de l'étape 4 : l'ordre p identifié sur la PACF vous dit combien de retards portent de l'information. Si p = 1, les retards 2, 3, 4 n'apporteront presque rien, et le machine learning n'a pas de raison de voir ce que la PACF ne voit pas.

Le deuxième est la saisonnalité : sur une série mensuelle, le retard 12 est souvent le prédicteur le plus fort de tous. C'est même généralement lui qui domine l'importance des variables, et c'est bon signe : cela veut dire que le modèle a trouvé la saisonnalité tout seul.

Le troisième est le coût, et il est brutal sur une série courte : chaque retard ajouté fait perdre une observation en début de série (les premières lignes n'ont pas de passé) ET ajoute une colonne. Sur 144 points, passer de 3 à 24 retards fait tomber l'échantillon utile à 120 lignes pour 24 variables. Le rapport information/paramètres se dégrade vite.

L'arbitrage est donc celui-ci : peu de retards courts (1 à 3, ce que la PACF suggère) plus le ou les retards saisonniers (12, éventuellement 24 si l'échantillon le permet). Cette application dédoublonne d'ailleurs automatiquement le retard saisonnier s'il figure déjà parmi les retards courts.

Et surtout : laissez l'importance des variables vous répondre. Si les retards 5 à 11 pèsent quasiment zéro, retirez-les : vous gagnerez des observations sans rien perdre. Un modèle plus petit sur plus de lignes bat presque toujours un modèle plus gros sur moins de lignes.",
    sources_fr = "Hyndman & Athanasopoulos, FPP3, ch. 7 et 12 ; Box & Jenkins (identification par la PACF).",
    note_en = "Three benchmarks, and one trade-off to understand.

The first benchmark comes from step 4: the order p identified on the PACF tells you how many lags carry information. If p = 1, lags 2, 3, 4 will add almost nothing, and machine learning has no reason to see what the PACF does not.

The second is seasonality: on a monthly series, lag 12 is often the strongest predictor of all. It is usually even the one dominating variable importance, and that is a good sign: it means the model found the seasonality on its own.

The third is cost, and it is brutal on a short series: every added lag loses one observation at the start of the series (the first rows have no past) AND adds a column. On 144 points, going from 3 to 24 lags drops the usable sample to 120 rows for 24 variables. The information-to-parameters ratio degrades fast.

The trade-off is therefore this: a few short lags (1 to 3, what the PACF suggests) plus the seasonal lag(s) (12, possibly 24 if the sample allows). This application even automatically deduplicates the seasonal lag if it already appears among the short lags.

And above all: let variable importance answer for you. If lags 5 to 11 carry almost zero weight, remove them: you gain observations at no cost. A smaller model on more rows almost always beats a larger model on fewer rows.",
    sources_en = "Hyndman & Athanasopoulos, FPP3, ch. 7 and 12; Box & Jenkins (identification via the PACF)."
  ),

  list(
    id = "ml_importance_variables",
    step = "ml",
    label = function(ctx) trv("Comment interpréter l'importance des variables ?",
                              "How do I interpret variable importance?"),
    applies = function(ctx) any(vapply(.aq_models(ctx),
      function(m) identical(.aq_chr(m$module, ""), "ml"), logical(1))),
    facts = function(sid, ctx) {
      out <- list()
      for (m in Filter(function(m) identical(.aq_chr(m$module, ""), "ml"), .aq_models(ctx))) {
        out[[length(out) + 1L]] <- .aq_fact(.aq_chr(m$label_fr), .aq_chr(m$spec_fr, trv("—", "—")))
      }
      out
    },
    note_fr = "Avec prudence, et surtout sans y lire de la causalité.

Ce que l'importance mesure : la contribution d'une variable à la réduction de l'erreur DANS CE MODÈLE, sur CES données. C'est une mesure locale, relative, et dépendante du modèle, pas une propriété de la série.

Trois pièges concrets. D'abord, les variables CORRÉLÉES se partagent l'importance de façon arbitraire : si les retards 12 et 24 portent la même saisonnalité, l'arbre en choisit un et l'autre paraît inutile. Retirer le « inutile » et refaire tourner peut donner un résultat identique : cela ne prouve pas qu'il ne servait à rien, seulement qu'il était redondant.

Ensuite, l'importance par gain favorise MÉCANIQUEMENT les variables à nombreuses modalités (une variable continue comme une tendance a beaucoup de points de coupure possibles, une indicatrice binaire en a un). Ce biais est bien documenté, et il fait paraître importantes des variables qui ne le sont pas.

Enfin, et c'est le point qui compte, l'importance n'est PAS de la causalité. Que le retard 12 soit le prédicteur dominant ne signifie pas que « décembre dernier cause décembre prochain ». Cela signifie que la série est saisonnière, ce que vous saviez déjà depuis l'exploration.

Ce à quoi elle sert vraiment, en revanche : diagnostiquer. Si une variable qui devrait compter ne compte pas, vous l'avez peut-être mal construite. Si une variable suspecte domine, cherchez la fuite : c'est le meilleur détecteur de fuite de données qui soit. Et si les retards longs pèsent zéro, vous pouvez simplifier et récupérer des observations.",
    sources_fr = "Strobl et al. (2007), biais de l'importance ; Molnar, Interpretable Machine Learning.",
    note_en = "With caution, and above all without reading causality into it.

What importance measures: a variable's contribution to reducing the error IN THIS MODEL, on THIS data. It is a local, relative, model-dependent measure, not a property of the series.

Three concrete traps. First, CORRELATED variables share importance arbitrarily: if lags 12 and 24 carry the same seasonality, the tree picks one and the other looks useless. Removing the \"useless\" one and rerunning can give an identical result: that does not prove it was worthless, only that it was redundant.

Second, gain-based importance MECHANICALLY favors variables with many possible split values (a continuous variable like a trend has many possible cut points, a binary indicator has one). This bias is well documented, and it makes unimportant variables look important.

Finally, and this is the point that matters, importance is NOT causality. That lag 12 is the dominant predictor does not mean \"last December causes next December\". It means the series is seasonal, which you already knew from exploration.

What it is actually good for, however: diagnosing. If a variable that should matter does not, you may have built it wrong. If a suspicious variable dominates, look for a leak: it is the best leak detector there is. And if the long lags carry zero weight, you can simplify and recover observations.",
    sources_en = "Strobl et al. (2007), importance bias; Molnar, Interpretable Machine Learning."
  )
)
