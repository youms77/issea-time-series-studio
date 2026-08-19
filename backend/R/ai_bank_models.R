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
        "Pourquoi un modèle stochastique (DS) plutôt que déterministe (TS) ici ?"
      else if (grepl("\\bTS\\b|déterministe", ur, ignore.case = TRUE))
        "Pourquoi un modèle déterministe (TS) plutôt que stochastique (DS) ici ?"
      else "Tendance déterministe ou stochastique : comment trancher ?"
    },
    applies = function(ctx) length(ctx$stationarity %||% list()) > 0,
    facts = function(sid, ctx) {
      out <- list()
      for (s in setdiff(names(ctx$stationarity %||% list()), c("done", "verdict", "summary"))) {
        row <- .aq_stat_row(ctx, s); lbl <- .aq_series_label(ctx, s)
        tf <- .aq_chr((row$trend_form %||% list())$form_fr, "")
        if (nzchar(tf)) out[[length(out) + 1L]] <- .aq_fact(sprintf("Forme de tendance retenue (%s)", lbl), tf)
        ur <- .aq_chr((row$unitroot %||% list())$conclusion_fr, "")
        if (nzchar(ur)) out[[length(out) + 1L]] <- .aq_fact(sprintf("Conclusion du test séquentiel (%s)", lbl), ur)
        io <- row$integration_order %||% list()
        out[[length(out) + 1L]] <- .aq_fact(sprintf("Différenciation appliquée (%s)", lbl),
          sprintf("d = %s, D = %s", .aq_num(io$d %||% 0, 2), .aq_num(io$D %||% 0, 2)))
        if (isTRUE(row$assumed)) out[[length(out) + 1L]] <- .aq_fact(
          sprintf("Attention (%s)", lbl), "stationnarité ASSUMÉE par choix explicite, non établie par les tests")
      }
      brk <- Filter(function(b) nzchar(.aq_chr(b$verdict, "")), (ctx$anomalies %||% list())$breaks %||% list())
      for (b in brk) out[[length(out) + 1L]] <- .aq_fact(
        sprintf("Rupture du %s", .aq_chr(b$date)),
        sprintf("%s : %s", .aq_chr(b$verdict), .aq_chr(b$justification_fr, "—")))
      out
    },
    note_fr = "C'est la question la plus lourde de conséquences de toute l'analyse, parce qu'elle ne porte pas sur un réglage mais sur la NATURE du processus.

Une tendance déterministe (TS, trend-stationary) dit : la série oscille autour d'une trajectoire fixée, et un choc s'estompe : elle revient toujours à sa droite. Une tendance stochastique (DS, difference-stationary) dit l'inverse : il n'y a pas de trajectoire de référence, et un choc s'incorpore DÉFINITIVEMENT au niveau. La série ne « revient » nulle part.

Les deux courbes peuvent être visuellement indiscernables, et pourtant tout les sépare. Sur un TS, on retire la tendance estimée (détrendage) et l'on peut prévoir un retour à la droite ; sur un DS, on différencie, et la prévision de long terme est un palier avec des intervalles qui s'élargissent sans borne. Appliquer le mauvais traitement est coûteux dans les deux sens : différencier un TS (surdifférenciation) injecte une racine unitaire dans la partie MA et gonfle la variance ; détrendre un DS laisse une racine unitaire dans les résidus et conduit à des régressions fallacieuses.

C'est le test de racine unitaire qui tranche, et cette application suit la stratégie SÉQUENTIELLE de Dolado-Jenkinson-Sosvilla-Rivero (modèle avec constante et tendance, puis avec constante, puis nu) plutôt qu'un ADF isolé. La raison est technique mais décisive : les valeurs critiques de l'ADF dépendent des termes déterministes inclus, et tester au mauvais niveau donne un verdict faux, d'où l'arbre 3→2→1 avec les statistiques jointes φ₃ et φ₁.

Deux prudences pour finir. La puissance de ces tests est FAIBLE : ne pas rejeter la racine unitaire n'est pas la prouver, surtout sur un échantillon court. Et une RUPTURE non prise en compte fait conclure à tort à une racine unitaire (Perron, 1989) : c'est exactement pourquoi cette application compare l'ADF standard à un test à rupture (Zivot-Andrews) avant de trancher.",
    sources_fr = "Nelson & Plosser (1982) ; Dickey & Fuller (1979) ; Dolado, Jenkinson & Sosvilla-Rivero (1990) ; Perron (1989) ; Zivot & Andrews (1992) ; Enders, ch. 4."
  ),

  list(
    id = "stat_adf_kpss_contradictoires",
    step = "stationarity",
    label = function(ctx) "Que faire si l'ADF et le KPSS se contredisent ?",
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
          sprintf("Verdict de validation (%s)", .aq_series_label(ctx, s)), stat_verdict_fr(v))
      }
      out
    },
    note_fr = "D'abord comprendre que les deux tests ne posent PAS la même question, et que leurs hypothèses nulles sont inversées.

L'ADF a pour H0 « il y a une racine unitaire » : rejeter, c'est conclure à la stationnarité. Le KPSS a pour H0 « la série est stationnaire » : rejeter, c'est conclure à la non-stationnarité. Ils ne sont donc pas redondants : ils s'éclairent, et c'est pour cela que cette application les affiche ensemble à la validation.

Quatre configurations, dont deux confortables et deux instructives. ADF rejette + KPSS ne rejette pas : stationnaire, les deux tests concordent. ADF ne rejette pas + KPSS rejette : non stationnaire, ils concordent aussi.

Les cas gênants sont les autres. Si AUCUN ne rejette, les données ne sont pas assez informatives pour trancher : c'est presque toujours un problème d'échantillon court, la puissance de l'ADF étant notoirement faible. Ce n'est pas un bug, c'est un aveu, et il faut le reporter comme tel plutôt que de choisir le test qui arrange.

Si les DEUX rejettent, c'est le cas le plus intéressant : il signale généralement que la série n'est ni I(0) ni I(1) au sens simple. Les suspects habituels sont une rupture structurelle (qui fait échouer les deux), une saisonnalité non traitée, ou une mémoire longue (intégration fractionnaire). La bonne réaction n'est pas de différencier au hasard mais de revenir en arrière : la rupture a-t-elle été traitée ? la saisonnalité l'a-t-elle été ?

Enfin, ne différenciez jamais uniquement parce qu'un test le suggère. Vérifiez qu'après différenciation l'ACF ne présente pas un pic négatif marqué au retard 1 (≈ -0,5) : c'est la signature d'une surdifférenciation.",
    sources_fr = "Kwiatkowski, Phillips, Schmidt & Shin (1992) ; Dickey & Fuller (1979) ; Hyndman & Athanasopoulos, FPP3, ch. 9."
  ),

  list(
    id = "stat_pourquoi_d1_pas_d2",
    step = "stationarity",
    label = function(ctx) {
      s <- .aq_first_series(ctx)
      d <- (.aq_stat_row(ctx, s)$integration_order %||% list())$d %||% 0
      sprintf("Pourquoi d = %s et pas davantage ?", .aq_num(d, 2))
    },
    applies = function(ctx) any(vapply(setdiff(names(ctx$stationarity %||% list()),
                                               c("done", "verdict", "summary")),
      function(s) !is.null((.aq_stat_row(ctx, s)$integration_order %||% list())$d), logical(1))),
    facts = function(sid, ctx) {
      out <- list()
      for (s in setdiff(names(ctx$stationarity %||% list()), c("done", "verdict", "summary"))) {
        io <- .aq_stat_row(ctx, s)$integration_order %||% list()
        out[[length(out) + 1L]] <- .aq_fact(sprintf("Ordres (%s)", .aq_series_label(ctx, s)),
          sprintf("d = %s, D = %s", .aq_num(io$d %||% 0, 2), .aq_num(io$D %||% 0, 2)))
        v <- .aq_chr(.aq_stat_row(ctx, s)$verdict, "")
        if (nzchar(v)) out[[length(out) + 1L]] <- .aq_fact(
          sprintf("Validation après différenciation (%s)", .aq_series_label(ctx, s)), v)
      }
      out
    },
    note_fr = "Parce qu'on différencie le MINIMUM nécessaire, et qu'une différenciation de trop coûte cher.

La règle est simple à énoncer : on différencie jusqu'à ce que les tests ne rejettent plus la stationnarité, et on s'arrête là. En pratique, d = 1 suffit pour l'immense majorité des séries économiques ; d = 2 se rencontre sur des séries à tendance elle-même croissante (une accélération), et se justifie rarement au-delà.

Le danger porte un nom : la SURDIFFÉRENCIATION. Différencier une série déjà stationnaire ne la « stationnarise » pas davantage : cela introduit une racine unitaire dans la partie MOYENNE MOBILE du processus. Concrètement, le modèle devient non inversible, l'estimation devient instable, et la variance de la série différenciée AUGMENTE au lieu de diminuer.

Deux signatures permettent de le détecter, et il faut les vérifier. D'abord l'ACF de la série différenciée : un pic négatif marqué au retard 1, proche de -0,5, est la trace typique d'une différenciation de trop. Ensuite la variance : si différencier une fois de plus l'augmente, vous êtes allé trop loin : revenez en arrière.

Notez enfin que d et D traitent des problèmes distincts et ne se substituent pas. D (différence saisonnière) retire une saisonnalité stochastique ; d retire la tendance. Le modèle « airline » classique de Box-Jenkins, d = 1 et D = 1, est un excellent point de départ pour une série mensuelle à tendance et saisonnalité, et c'est d'ailleurs la spécification que cette application propose sur AirPassengers.",
    sources_fr = "Box & Jenkins, Time Series Analysis ; Hyndman & Athanasopoulos, FPP3, ch. 9.1."
  ),

  list(
    id = "stat_hegy_pourquoi",
    step = "stationarity",
    label = function(ctx) "Saisonnalité déterministe ou stochastique : pourquoi ce test ?",
    applies = function(ctx) any(vapply(names(ctx$series %||% list()),
                                       function(s) .aq_has_seasonality(ctx, s), logical(1))),
    facts = function(sid, ctx) {
      out <- list()
      for (s in names(ctx$series %||% list())) {
        lbl <- .aq_series_label(ctx, s)
        out[[length(out) + 1L]] <- .aq_fact(
          sprintf("Existence d'une saisonnalité (%s)", lbl), .aq_seasonality_fr(ctx, s))
        nt <- (.aq_stat_row(ctx, s)$seasonality_nature_temporal %||% list())
        if (nzchar(.aq_chr(nt$value, ""))) {
          out[[length(out) + 1L]] <- .aq_fact(sprintf("Nature temporelle (%s)", lbl), .aq_chr(nt$value))
          if (nzchar(.aq_chr(nt$justification_fr, ""))) out[[length(out) + 1L]] <- .aq_fact(
            sprintf("Motif (%s)", lbl), .aq_chr(nt$justification_fr))
        }
        D <- (.aq_stat_row(ctx, s)$integration_order %||% list())$D %||% 0
        out[[length(out) + 1L]] <- .aq_fact(sprintf("Différence saisonnière appliquée (%s)", lbl),
                                            sprintf("D = %s", .aq_num(D, 2)))
      }
      out
    },
    note_fr = "Attention à ne pas confondre deux questions distinctes, que l'application traite d'ailleurs à deux étapes différentes.

« Y a-t-il une saisonnalité ? » a été tranchée à l'exploration, par un test de Kruskal-Wallis sur la série détrendée : il compare les distributions par mois (ou par trimestre) et dit si elles diffèrent. C'est une question d'EXISTENCE.

« Cette saisonnalité est-elle déterministe ou stochastique ? » est une tout autre question, et c'est celle que HEGY tranche. Une saisonnalité DÉTERMINISTE est un motif fixe : chaque décembre ressemble au précédent, à un bruit près. On la traite avec des indicatrices saisonnières, et on ne différencie pas. Une saisonnalité STOCHASTIQUE dérive : le profil de décembre évolue lentement au fil des années. Il y a alors une racine unitaire aux fréquences saisonnières, et il faut différencier (D = 1).

Se tromper coûte dans les deux sens, exactement comme pour la tendance. Différencier une saisonnalité déterministe surdifférencie et injecte une racine unitaire dans le MA saisonnier. Mettre des indicatrices sur une saisonnalité stochastique laisse la racine unitaire en place et produit des résidus non stationnaires.

Le test HEGY (Hylleberg, Engle, Granger & Yoo, 1990) teste la présence de racines unitaires à CHAQUE fréquence saisonnière séparément : c'est ce qui le distingue d'un test global. Dans cette application, c'est HEGY qui FAIT AUTORITÉ ; une ACF à décroissance lente aux retards saisonniers ou une suggestion automatique de D ne viennent qu'en appui. En cas de désaccord, suivez HEGY.",
    sources_fr = "Hylleberg, Engle, Granger & Yoo (1990), Journal of Econometrics ; Enders, ch. 2."
  ),

  list(
    id = "stat_rupture_verdict",
    step = "stationarity",
    label = function(ctx) {
      brk <- (ctx$anomalies %||% list())$breaks %||% list()
      conf <- Filter(function(b) identical(.aq_chr(b$verdict, ""), "confirmée"), brk)
      if (length(conf) > 0) "Pourquoi cette rupture est-elle confirmée, et qu'est-ce que ça change ?"
      else "Comment une rupture candidate est-elle confirmée ou écartée ?"
    },
    applies = function(ctx) length((ctx$anomalies %||% list())$breaks %||% list()) > 0,
    facts = function(sid, ctx) {
      out <- list()
      for (b in (ctx$anomalies %||% list())$breaks %||% list()) {
        out[[length(out) + 1L]] <- .aq_fact(
          sprintf("Rupture candidate du %s (%s)", .aq_chr(b$date),
                  .aq_series_label(ctx, .aq_chr(b$series))),
          sprintf("verdict : %s (%s)", .aq_chr(b$verdict, "en attente"),
                  .aq_chr(b$justification_fr, "—")))
      }
      out
    },
    note_fr = "Le verdict repose sur une comparaison, et non sur un test isolé : c'est tout l'intérêt de la démarche.

Le problème de départ est celui identifié par Perron en 1989 : un test ADF standard appliqué à une série STATIONNAIRE AUTOUR D'UNE TENDANCE AVEC RUPTURE ne rejette presque jamais la racine unitaire. La rupture crée une persistance apparente que le test interprète comme une racine unitaire. On conclut « DS » alors que la série est « TS + rupture ». Le résultat symétrique existe (Nunes, Kuan & Newbold, 1995) : une vraie marche aléatoire engendre des ruptures apparentes que les tests de rupture détectent volontiers.

Les deux questions sont donc inséparables, et c'est pourquoi cette application DIFFÈRE le verdict des ruptures repérées à l'étape 3 jusqu'à l'étape 4, où elle les tranche conjointement avec la racine unitaire. La logique est celle-ci : si un test à rupture (Zivot-Andrews) REJETTE la racine unitaire là où l'ADF standard échoue, c'est la rupture qui explique la persistance apparente : elle est CONFIRMÉE, et la série est TS avec rupture. Si les deux tests échouent à rejeter, la rupture n'apporte rien : elle est ÉCARTÉE, et la série est DS.

Ce que ça change en aval est considérable. Une rupture confirmée devient une indicatrice dans les modèles de l'étape 5 ; sans elle, les paramètres estimés sont une moyenne entre deux régimes qui ne décrit correctement ni l'un ni l'autre. Une rupture écartée est retirée de la suite, explicitement, et ne pollue plus rien. Et il reste une limite honnête : une rupture confirmée signifie que la structure a changé une fois, donc qu'elle peut changer encore : toute prévision suppose que non.",
    sources_fr = "Perron (1989) ; Zivot & Andrews (1992) ; Nunes, Kuan & Newbold (1995) ; Bai & Perron (1998)."
  ),

  list(
    id = "stat_identification_pq",
    step = "stationarity",
    label = function(ctx) {
      s <- .aq_first_series(ctx); id <- .aq_ident(ctx, s)
      if (!is.null(id$p) || !is.null(id$q))
        sprintf("D'où viennent les ordres suggérés p = %s et q = %s ?",
                .aq_num(id$p %||% 0, 2), .aq_num(id$q %||% 0, 2))
      else "Comment lire l'ACF et la PACF pour identifier p et q ?"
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
          sprintf("Ordres identifiés (%s)", .aq_series_label(ctx, s)),
          sprintf("p = %s (part autorégressive), q = %s (part moyenne mobile)",
                  .aq_num(id$p %||% 0, 2), .aq_num(id$q %||% 0, 2)))
      }
      out
    },
    note_fr = "Ces ordres viennent de la lecture croisée de deux corrélogrammes, calculés sur la série DÉJÀ STATIONNARISÉE, et c'est essentiel : sur la série brute, ils ne voudraient rien dire.

La règle de Box-Jenkins repose sur une asymétrie. Pour un processus AR(p) pur, la PACF (autocorrélation partielle) se coupe NET après le retard p, tandis que l'ACF décroît progressivement. Pour un MA(q) pur, c'est l'inverse : l'ACF se coupe net après q, la PACF décroît. Pour un ARMA mixte, les deux décroissent sans coupure franche, et c'est le cas le plus fréquent en pratique.

D'où l'honnêteté nécessaire : une coupure nette est rare sur des données réelles. Ces ordres sont un POINT DE DÉPART, pas une réponse. Ils vous évitent de partir de rien, ils ne vous dispensent pas de comparer.

La démarche recommandée est donc celle-ci. Partez des ordres suggérés, estimez, puis regardez les RÉSIDUS : s'ils ne sont pas du bruit blanc (test de Ljung-Box significatif), le modèle rate une structure : augmentez p ou q. S'ils sont propres, essayez plus SIMPLE et comparez : le principe de parcimonie de Box-Jenkins veut qu'entre deux modèles aux résidus également propres, on garde le plus petit. Un paramètre de trop, c'est de la variance d'estimation, donc des prévisions plus instables.

Un dernier point, souvent oublié : le test de résidus prime sur le critère d'information. Un modèle au meilleur AIC mais aux résidus autocorrélés n'est pas un bon modèle : il est simplement moins mauvais qu'un autre modèle également invalide.",
    sources_fr = "Box & Jenkins, Time Series Analysis ; Hyndman & Athanasopoulos, FPP3, ch. 9.5."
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
    label = function(ctx) "Comment choisir entre toutes les familles de modèles proposées ?",
    applies = function(ctx) TRUE,
    facts = function(sid, ctx) {
      out <- list(.aq_fact("Séries disponibles", sprintf("%d", length(ctx$series %||% list()))))
      for (s in setdiff(names(ctx$stationarity %||% list()), c("done", "verdict", "summary"))) {
        lbl <- .aq_series_label(ctx, s)
        io <- .aq_stat_row(ctx, s)$integration_order %||% list()
        out[[length(out) + 1L]] <- .aq_fact(sprintf("Verdict de stationnarité (%s)", lbl),
          .aq_chr(.aq_stat_row(ctx, s)$verdict, "non établi"))
        out[[length(out) + 1L]] <- .aq_fact(sprintf("Ordres d'intégration (%s)", lbl),
          sprintf("d = %s, D = %s", .aq_num(io$d %||% 0, 2), .aq_num(io$D %||% 0, 2)))
        nat <- .aq_seasonality_nature(ctx, s)
        out[[length(out) + 1L]] <- .aq_fact(sprintf("Saisonnalité (%s)", lbl),
          sprintf("%s%s", .aq_seasonality_fr(ctx, s),
                  if (nzchar(nat)) sprintf(" · nature temporelle : %s", nat) else ""))
      }
      out
    },
    note_fr = "Le choix n'est pas une affaire de goût : il découle de ce que les étapes 2 à 4 ont établi, et il tient en quatre questions posées dans cet ordre.

PREMIÈRE QUESTION : combien de séries ? Une seule, et tout le côté multivarié est hors sujet. Plusieurs, et la vraie question devient : voulez-vous expliquer une variable PAR les autres (un système), ou simplement prévoir chacune de son côté ? Un VAR n'est justifié que si vous croyez à des allers-retours entre les variables ; sinon, un modèle univarié par série est plus simple et souvent meilleur.

DEUXIÈME QUESTION : quelle est la nature de la non-stationnarité ? C'est le verdict de l'étape 4, et c'est le pivot. Une série TS, stationnaire AUTOUR d'une tendance déterministe, appelle une régression sur le temps avec indicatrices saisonnières : la tendance est une donnée du problème, pas un aléa. Une série DS, à racine unitaire, appelle au contraire une différenciation, donc un ARIMA : la tendance y est stochastique, elle change de direction sans prévenir, et la modéliser comme une droite reviendrait à promettre un futur qu'on ne peut pas tenir.

TROISIÈME QUESTION : la saisonnalité, si elle existe, est-elle déterministe ou stochastique ? Déterministe, on la capte par des indicatrices (chaque décembre ressemble au précédent). Stochastique, il faut une différenciation saisonnière et une partie SARMA (le profil saisonnier lui-même dérive au fil des années). HEGY tranche cette question à l'étape 4.

QUATRIÈME QUESTION : la variance est-elle stable ? Si la série connaît des périodes agitées suivies de périodes calmes (le cas courant des rendements financiers), la moyenne n'est plus l'essentiel : c'est la variance qu'il faut modéliser, et le module Volatilité est là pour cela. Le pré-test ARCH-LM le vérifie avant que vous n'estimiez quoi que ce soit.

Deux remarques pour finir. Les familles de lissage (SES, Holt, Holt-Winters, ETS) ne demandent presque rien et prévoient souvent très bien : ce sont d'excellents concurrents, pas des jouets. Et vous n'avez pas à choisir UN modèle : estimez-en plusieurs, l'étape 7 les départagera sur des données qu'aucun d'eux n'aura vues. C'est la seule comparaison qui vaille.",
    sources_fr = "Hyndman & Athanasopoulos, FPP3, ch. 7-9 ; Enders, Applied Econometric Time Series, ch. 2-4 ; Hylleberg et al. (1990)."
  ),

  list(
    id = "econ_pourquoi_recommande",
    step = "econometrics",
    label = function(ctx) "Pourquoi ces modèles me sont-ils recommandés, et puis-je en choisir un autre ?",
    applies = function(ctx) length(ctx$stationarity %||% list()) > 0,
    facts = function(sid, ctx) {
      out <- list()
      recs <- tryCatch((recommend_models(sid) %||% list())$recommendations %||% list(),
                       error = function(e) list())
      if (length(recs) == 0) out[[1L]] <- .aq_fact("Recommandations", "aucune pour l'instant")
      for (r in recs) {
        out[[length(out) + 1L]] <- .aq_fact(sprintf("Recommandé : %s", .aq_chr(r$label)),
          paste(as.character(r$reasons_fr %||% character(0)), collapse = " · "))
      }
      out
    },
    note_fr = "Le bandeau des recommandations n'est PAS un modèle de langue, et il n'a rien deviné. C'est un moteur de règles : il lit ce que vos étapes précédentes ont inscrit dans la mémoire d'analyse : le verdict de stationnarité, les ordres d et D, la nature de la saisonnalité, les ruptures que vous avez confirmées, les ordres p et q suggérés par l'ACF et la PACF, puis applique à ces faits des règles de décision écrites à l'avance. Les raisons affichées sont donc littéralement les prémisses de chaque règle, pas des justifications reconstruites après coup.

Conséquence directe : vous pouvez toujours choisir autre chose, et cela n'a rien d'une désobéissance. Le moteur ne connaît que ce qui a été mesuré. Il ignore ce que vous savez du domaine, et cette connaissance-là vaut souvent plus que le diagnostic statistique. Si vous savez qu'une réforme a changé le régime de la série en 2015, ou qu'une saisonnalité tient à un calendrier administratif appelé à disparaître, aucune règle automatique ne peut le deviner.

Une seule chose ne se négocie pas : la cohérence entre le modèle et le diagnostic. Estimer un ARIMA avec d = 0 sur une série que l'étape 4 a déclarée à racine unitaire produira des résidus autocorrélés et une régression fallacieuse : pas une opinion différente, une erreur. Les diagnostics de résidus sont là pour rattraper ce genre d'écart : si vous vous écartez de la recommandation, regardez-les d'autant plus attentivement.

Et si aucune recommandation n'apparaît, ce n'est pas une panne : c'est que le diagnostic n'est pas encore assez avancé pour trancher. Tous les modèles restent accessibles.",
    sources_fr = "Principe TS-000 « l'analyse guide le modèle » ; Box & Jenkins (1970) ; Granger & Newbold (1974) sur la régression fallacieuse."
  ),

  list(
    id = "econ_arima_sarima_auto",
    step = "econometrics",
    label = function(ctx) "Quelle différence entre ARIMA, SARIMA et Auto-ARIMA ?",
    applies = function(ctx) TRUE,
    facts = function(sid, ctx) {
      out <- list(.aq_fact("Périodicité de la série", .aq_chr(ctx$meta$frequency_fr)))
      for (s in setdiff(names(ctx$stationarity %||% list()), c("done", "verdict", "summary"))) {
        id <- .aq_ident(ctx, s)
        io <- .aq_stat_row(ctx, s)$integration_order %||% list()
        lbl <- .aq_series_label(ctx, s)
        out[[length(out) + 1L]] <- .aq_fact(sprintf("Ordres suggérés à l'étape 4 (%s)", lbl),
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
    sources_fr = "Box & Jenkins (1970) ; Hyndman & Khandakar (2008), Journal of Statistical Software ; FPP3, ch. 9."
  ),

  list(
    id = "econ_hypotheses_violees_et_alors",
    step = "econometrics",
    label = function(ctx) "Que se passe-t-il si les hypothèses de mon modèle sont violées ?",
    applies = function(ctx) TRUE,
    facts = function(sid, ctx) {
      out <- list()
      for (m in .aq_models(ctx)) {
        hs <- .aq_chr(m$hypotheses_status, "")
        out[[length(out) + 1L]] <- .aq_fact(.aq_chr(m$label_fr),
          if (nzchar(hs) && !identical(hs, "NA")) sprintf("hypothèses %s", hs) else "diagnostics non encore consultés")
      }
      if (length(out) == 0) out[[1L]] <- .aq_fact("Modèles estimés", "aucun pour l'instant")
      out
    },
    note_fr = "Toutes les hypothèses ne pèsent pas le même poids, et confondre leurs conséquences fait perdre beaucoup de temps.

UNE SEULE hypothèse invalide vraiment un modèle de prévision : l'absence d'autocorrélation des résidus. La rejeter signifie qu'il reste du PRÉVISIBLE dans les erreurs : le modèle n'a pas fini son travail. C'est le seul cas où il faut changer quelque chose avant d'aller plus loin : ajouter un ordre là où l'ACF des résidus sort de sa bande, ou revenir aux étapes 3 et 4 si le coupable est une rupture non traitée.

Les autres hypothèses portent sur les INTERVALLES, pas sur la moyenne prévue. Des résidus non normaux ou hétéroscédastiques laissent les prévisions ponctuelles inchangées ; ils rendent seulement les intervalles à 95 % trompeurs : trop étroits en période agitée, trop larges en période calme. C'est important quand vous communiquez un risque, secondaire quand vous communiquez une tendance centrale. D'où le vocabulaire de cette application : « violées » est réservé à l'autocorrélation, tout le reste donne des « réserves ».

Un point de méthode, enfin, parce qu'il explique ce que vous verrez à l'écran. Un test rejette pour deux raisons possibles : le défaut existe, ou le test s'est trompé (au seuil de 5 %, il se trompe une fois sur vingt même quand tout va bien). C'est pourquoi un SECOND test, d'une autre famille, est calculé dès qu'un premier rejette : Breusch-Godfrey derrière Ljung-Box, Shapiro-Wilk ou Anderson-Darling derrière Jarque-Bera, McLeod-Li derrière ARCH-LM. Quand les deux rejettent, le problème est réel. Quand ils divergent, le rejet est limite et n'appelle qu'une vigilance. Le second test n'est jamais lancé si le premier ne rejette pas : chercher jusqu'à trouver un test qui rejette serait exactement la faute symétrique.

Et rien ne vous bloque : l'application signale, elle n'interdit pas. Un modèle imparfait dont vous connaissez les limites vaut mieux qu'un modèle parfait sur le papier dont vous ne savez rien.",
    sources_fr = "Ljung & Box (1978) ; Breusch (1978) et Godfrey (1978) ; Jarque & Bera (1980) ; Engle (1982) ; FPP3, ch. 5.4-5.5."
  ),

  # --- LA question de l'utilisateur : pourquoi p=1 et q=1 ? --------------------
  list(
    id = "econ_pourquoi_ces_pq",
    step = "econometrics",
    label = function(ctx) {
      runs <- .aq_arima_runs(ctx)
      if (length(runs) == 0) return("Pourquoi ces ordres p et q ?")
      m <- runs[[1]]
      sprintf("Pourquoi p = %d et q = %d pour ce modèle ?", .aq_ord(m, "p"), .aq_ord(m, "q"))
    },
    applies = function(ctx) length(.aq_arima_runs(ctx)) > 0,
    facts = function(sid, ctx) {
      out <- list()
      runs <- .aq_arima_runs(ctx)
      for (m in runs) {
        out[[length(out) + 1L]] <- .aq_fact(sprintf("Modèle estimé (%s)", .aq_chr(m$label_fr)),
          sprintf("%s · p = %d, d = %d, q = %d · AIC = %s · BIC = %s",
                  .aq_chr(m$spec_fr, "—"), .aq_ord(m, "p"), .aq_ord(m, "d"), .aq_ord(m, "q"),
                  .aq_num(m$aic), .aq_num(m$bic)))
        hs <- .aq_chr(m$hypotheses_status, "")
        out[[length(out) + 1L]] <- .aq_fact(sprintf("Diagnostics des résidus (%s)", .aq_chr(m$label_fr)),
          if (nzchar(hs)) hs else "non consultés")
      }
      # Ce que l'identification de l'étape 4 avait suggéré : la comparaison est
      # le cœur de la réponse.
      for (s in setdiff(names(ctx$stationarity %||% list()), c("done", "verdict", "summary"))) {
        id <- .aq_ident(ctx, s)
        if (length(id) == 0) next
        out[[length(out) + 1L]] <- .aq_fact(
          sprintf("Ordres SUGGÉRÉS par l'ACF/PACF à l'étape 4 (%s)", .aq_series_label(ctx, s)),
          sprintf("p = %s, q = %s", .aq_num(id$p %||% 0, 2), .aq_num(id$q %||% 0, 2)))
      }
      if (length(runs) > 1) out[[length(out) + 1L]] <- .aq_fact(
        "Modèles concurrents estimés",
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
    sources_fr = "Box & Jenkins (1970) ; Ljung & Box (1978) ; Hyndman & Athanasopoulos, FPP3, ch. 9.5-9.7."
  ),

  # --- LA question du chemin non pris : pourquoi pas de P et Q ? ---------------
  list(
    id = "econ_pourquoi_pas_PQ",
    step = "econometrics",
    label = function(ctx) "Pourquoi pas de partie saisonnière (P et Q) dans ce modèle ?",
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
        out[[length(out) + 1L]] <- .aq_fact(sprintf("Modèle sans partie saisonnière (%s)", .aq_chr(m$label_fr)),
          sprintf("%s · P = 0, D = %d, Q = 0", .aq_chr(m$spec_fr, "—"), .aq_ord(m, "D")))
      }
      for (s in names(ctx$series %||% list())) {
        lbl <- .aq_series_label(ctx, s)
        out[[length(out) + 1L]] <- .aq_fact(
          sprintf("Saisonnalité à l'exploration (%s)", lbl), .aq_seasonality_fr(ctx, s))
        nat <- .aq_seasonality_nature(ctx, s)
        out[[length(out) + 1L]] <- .aq_fact(
          sprintf("Nature temporelle selon HEGY (%s)", lbl),
          if (nzchar(nat)) nat else "non tranchée (volet ② de l'étape 4 non parcouru)")
        D <- (.aq_stat_row(ctx, s)$integration_order %||% list())$D %||% 0
        out[[length(out) + 1L]] <- .aq_fact(sprintf("Différence saisonnière appliquée (%s)", lbl),
                                            sprintf("D = %s", .aq_num(D, 2)))
      }
      dm <- unique(unlist(lapply(.aq_models(ctx), function(m) as.character(m$dummies %||% character(0)))))
      out[[length(out) + 1L]] <- .aq_fact("Indicatrices incluses dans les modèles",
        if (length(dm) == 0) "aucune" else paste(dm, collapse = " · "))
      out
    },
    note_fr = "Absence de P et Q ne veut pas dire saisonnalité ignorée. Il y a exactement trois raisons LÉGITIMES de ne pas mettre de partie saisonnière stochastique, et les faits ci-dessus disent laquelle s'applique à votre analyse.

PREMIÈRE RAISON : la saisonnalité est DÉTERMINISTE. Si HEGY conclut à une saisonnalité déterministe, le motif est fixe : chaque décembre ressemble au précédent. On le capte alors avec des INDICATRICES saisonnières (ou les effets de calendrier de l'étape 3), pas avec un SARMA. Mettre des P et Q ici serait une erreur : on modéliserait comme aléatoire un motif qui ne l'est pas, et l'on risquerait de surdifférencier.

DEUXIÈME RAISON : la différence saisonnière D a DÉJÀ fait le travail. Si D = 1, la saisonnalité stochastique a été retirée par différenciation. La série sur laquelle porte l'ARMA n'est plus saisonnière. Il reste souvent un Q = 1 saisonnier (le fameux modèle « airline » de Box-Jenkins), mais pas toujours : si la PACF et l'ACF ne montrent plus rien aux retards saisonniers après différenciation, il n'y a plus rien à modéliser. Ajouter un P ou un Q pour la forme reviendrait à ajuster du bruit.

TROISIÈME RAISON : il n'y a pas de saisonnalité du tout, ou l'échantillon ne permet pas de l'estimer. Un profil saisonnier a besoin d'au moins trois cycles complets pour être estimé sérieusement ; en dessous, un SARMA ajuste du bruit avec beaucoup de paramètres.

Ce qui serait vraiment problématique, en revanche, c'est de n'être dans AUCUN de ces trois cas : une saisonnalité stochastique établie, D = 0, aucune indicatrice, et pas de P ni Q. Les résidus le diraient immédiatement : le test de Ljung-Box rejetterait, avec des pics d'ACF aux retards saisonniers. Si vos diagnostics sont propres, la saisonnalité est traitée, d'une façon ou d'une autre.",
    sources_fr = "Box & Jenkins (1970), modèle « airline » ; Hylleberg et al. (1990) ; Hyndman & Athanasopoulos, FPP3, ch. 9.9."
  ),

  list(
    id = "econ_aic_ou_bic",
    step = "econometrics",
    label = function(ctx) "AIC ou BIC : lequel suivre pour choisir mon modèle ?",
    applies = function(ctx) length(.aq_models(ctx)) > 0,
    facts = function(sid, ctx) {
      out <- list(.aq_fact("Observations d'estimation", .aq_num(ctx$meta$n_obs, 6)))
      for (m in .aq_models(ctx)) out[[length(out) + 1L]] <- .aq_fact(
        .aq_chr(m$label_fr), sprintf("AIC = %s · BIC = %s · %s",
          .aq_num(m$aic), .aq_num(m$bic), .aq_chr(m$spec_fr, "—")))
      out
    },
    note_fr = "Les deux pénalisent la complexité, mais ils ne poursuivent pas le même but, et c'est pour cela qu'ils désignent parfois des modèles différents.

L'AIC vise la PRÉVISION : il cherche le modèle qui minimisera l'erreur de prédiction, en acceptant un peu de complexité si elle aide. Sa pénalité est 2k. Le BIC vise la VÉRITÉ : il cherche le « vrai » modèle en supposant qu'il est dans la liste des candidats, avec une pénalité log(n)·k qui devient beaucoup plus sévère quand l'échantillon grandit.

Conséquence directe : dès que n dépasse 8, log(n) > 2, et le BIC choisit systématiquement des modèles plus petits que l'AIC. Sur 144 observations, la pénalité du BIC est près de 2,5 fois celle de l'AIC. Chacun a d'ailleurs son défaut connu : l'AIC tend à surparamétrer (il n'est pas consistant : il garde une probabilité non nulle de choisir trop gros même avec une infinité de données), le BIC tend à sous-paramétrer sur les petits échantillons.

En prévision, l'AIC (ou mieux, l'AICc corrigé pour les petits échantillons) est généralement recommandé. Mais aucun des deux ne devrait avoir le dernier mot dans cette application, et c'est le point essentiel : ils se calculent sur les données d'ESTIMATION. Le seul juge honnête de la capacité à prévoir est le jeu de test réservé, à l'étape 7.

Enfin, deux règles à ne pas enfreindre. Ne comparez jamais des AIC entre modèles estimés sur des d ou D différents : la variable dépendante change, les valeurs ne sont pas comparables. Et un écart de moins de 2 points d'AIC n'est pas une différence : les deux modèles sont équivalents, préférez le plus simple.",
    sources_fr = "Akaike (1974) ; Schwarz (1978) ; Hyndman & Athanasopoulos, FPP3, ch. 5.5 et 9.7."
  ),

  list(
    id = "econ_ljung_box_significatif",
    step = "econometrics",
    label = function(ctx) "Mon test de Ljung-Box est significatif : que faire ?",
    applies = function(ctx) any(vapply(.aq_models(ctx),
      function(m) .aq_chr(m$hypotheses_status, "") %in% c("reserves", "réserves", "violees", "violées"),
      logical(1))),
    facts = function(sid, ctx) {
      out <- list()
      for (m in .aq_models(ctx)) {
        hs <- .aq_chr(m$hypotheses_status, "")
        if (!nzchar(hs)) next
        out[[length(out) + 1L]] <- .aq_fact(.aq_chr(m$label_fr),
          sprintf("%s · %s", .aq_chr(m$spec_fr, "—"), hs))
      }
      out
    },
    note_fr = "Un Ljung-Box significatif dit une chose précise : les résidus sont encore autocorrélés, donc le modèle laisse de la structure qu'il n'a pas captée. H0 est « les résidus sont un bruit blanc jusqu'au retard h » ; la rejeter, c'est constater qu'il reste de l'information exploitable dans les erreurs.

La conséquence pratique est double. Les prévisions ne sont pas optimales, puisqu'une part prévisible est ignorée. Et surtout, les intervalles de prévision sont FAUX, trop étroits, parce qu'ils supposent des erreurs indépendantes.

Que faire ? Regardez d'abord OÙ l'ACF des résidus sort des bandes, car le retard vous dit quoi ajouter. Un pic au retard 1 ou 2 appelle un p ou un q ordinaire supplémentaire. Un pic au retard 12 (en mensuel) appelle une partie SAISONNIÈRE (P ou Q) que vous n'avez peut-être pas mise. Des pics dispersés et faibles peuvent n'être que du hasard : sur 20 retards testés au seuil de 5 %, on en attend un qui sort par pure chance.

Trois pièges à connaître. D'abord, ne bourrez pas le modèle de paramètres jusqu'à faire taire le test : vous ajusteriez le bruit, et le jeu de test vous le ferait payer. Ensuite, un Ljung-Box significatif peut ne pas venir des ordres du tout, mais d'une rupture non traitée ou d'un atypique laissé brut : revenez alors aux étapes 3 et 4 plutôt que d'ajouter un retard. Enfin, sur un grand échantillon, le test devient très puissant et rejette pour des autocorrélations minuscules et sans portée pratique : regardez l'AMPLITUDE des pics de l'ACF, pas seulement la p-valeur.

Un mot sur les degrés de liberté, car c'est une erreur classique : ils doivent être ajustés du nombre de paramètres ARMA estimés. Cette application le fait ; un test brut appliqué à des résidus de modèle est trop conservateur.",
    sources_fr = "Ljung & Box (1978), Biometrika ; Hyndman & Athanasopoulos, FPP3, ch. 5.4."
  ),

  list(
    id = "econ_normalite_residus",
    step = "econometrics",
    label = function(ctx) "Mes résidus ne sont pas normaux : est-ce grave ?",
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
    sources_fr = "Jarque & Bera (1980) ; Hyndman & Athanasopoulos, FPP3, ch. 5.5 ; Engle (1982)."
  ),

  list(
    id = "econ_arch_ou_garch",
    step = "econometrics",
    label = function(ctx) "ARCH ou GARCH : lequel choisir ?",
    applies = function(ctx) any(vapply(.aq_models(ctx),
      function(m) identical(.aq_chr(m$module, ""), "volatilite"), logical(1))) ||
      any(vapply(.aq_models(ctx), function(m)
        .aq_chr(m$model_id, "") %in% c("arch", "garch", "egarch", "tgarch", "igarch"), logical(1))),
    facts = function(sid, ctx) {
      out <- list()
      for (m in Filter(function(m) .aq_chr(m$model_id, "") %in%
                       c("arch", "garch", "egarch", "tgarch", "igarch"), .aq_models(ctx))) {
        out[[length(out) + 1L]] <- .aq_fact(.aq_chr(m$label_fr),
          sprintf("%s · AIC = %s · diagnostics : %s", .aq_chr(m$spec_fr, "—"), .aq_num(m$aic),
                  .aq_chr(m$hypotheses_status, "non consultés")))
      }
      out
    },
    note_fr = "GARCH, presque toujours, et pour une raison de parcimonie, pas de mode.

Un ARCH(q) fait dépendre la variance d'aujourd'hui des q derniers chocs au carré. Le problème est empirique : sur des données financières réelles, la volatilité a une mémoire longue, et il faut un q élevé (souvent 5 à 10) pour la capter. Beaucoup de paramètres, tous à estimer, et une contrainte de positivité difficile à tenir.

Le GARCH(1,1) de Bollerslev ajoute la variance de la veille comme régresseur. C'est une astuce d'une efficacité remarquable : par substitution récursive, un GARCH(1,1) équivaut à un ARCH d'ordre infini avec des poids décroissant géométriquement. Deux paramètres au lieu de dix, pour une mémoire plus longue. C'est pourquoi le GARCH(1,1) est devenu la référence empirique : il est très difficile à battre.

Comment les lire ? α mesure la réaction aux chocs récents, β la persistance de la volatilité. La somme α + β mesure la persistance totale : proche de 1 (0,95 et plus est courant en finance), les chocs de volatilité s'estompent très lentement. Si α + β ≥ 1, la variance n'est plus stationnaire : c'est le cas IGARCH, et il faut le signaler plutôt que l'ignorer.

Quand aller au-delà ? Quand le test de biais de signe (Engle & Ng) détecte un EFFET DE LEVIER : une mauvaise nouvelle augmente plus la volatilité qu'une bonne nouvelle d'ampleur égale. Le GARCH standard, qui ne travaille que sur des carrés, en est aveugle par construction. EGARCH et TGARCH traitent ce cas.

Un préalable enfin : ne posez un modèle de volatilité que si le test ARCH-LM détecte réellement de l'hétéroscédasticité conditionnelle. Sinon vous modélisez un effet qui n'existe pas.",
    sources_fr = "Engle (1982) ; Bollerslev (1986) ; Engle & Ng (1993) ; Nelson (1991)."
  ),

  list(
    id = "econ_var_nb_retards",
    step = "econometrics",
    label = function(ctx) "Combien de retards pour mon VAR ?",
    applies = function(ctx) any(vapply(.aq_models(ctx),
      function(m) .aq_chr(m$model_id, "") %in% c("var", "vecm"), logical(1))),
    facts = function(sid, ctx) {
      out <- list()
      for (m in Filter(function(m) .aq_chr(m$model_id, "") %in% c("var", "vecm"), .aq_models(ctx))) {
        k <- length(m$series %||% list())
        p <- .aq_ord(m, "p"); if (p == 0L) p <- .aq_ord(m, "lag")
        out[[length(out) + 1L]] <- .aq_fact(.aq_chr(m$label_fr),
          sprintf("%s · %d variables · AIC = %s", .aq_chr(m$spec_fr, "—"), k, .aq_num(m$aic)))
        if (p > 0 && k > 0) out[[length(out) + 1L]] <- .aq_fact(
          sprintf("Coût en paramètres (%s)", .aq_chr(m$label_fr)),
          sprintf("%d équations × %d coefficients = %d paramètres estimés (hors constantes)",
                  k, k * p, k * k * p))
      }
      out[[length(out) + 1L]] <- .aq_fact("Observations disponibles", .aq_num(ctx$meta$n_obs, 6))
      out
    },
    note_fr = "Le VAR est vorace, et c'est le fait central à garder en tête : un VAR à k variables et p retards estime k²p coefficients. Trois variables et quatre retards, c'est déjà 36 paramètres ; sur 100 observations, chaque coefficient est estimé avec très peu d'information, et les réponses aux impulsions deviennent erratiques.

La sélection se fait par critères d'information, calculés sur tous les retards jusqu'à un maximum. AIC et FPE tendent à choisir plus de retards, BIC (Schwarz) et Hannan-Quinn moins. Sur un échantillon modeste, suivez plutôt le BIC ou HQ : la parcimonie paie davantage dans un VAR qu'ailleurs, précisément parce que le coût en paramètres est quadratique en k.

Mais le critère ne fait pas tout, et deux vérifications s'imposent après coup. La première est la STABILITÉ : toutes les racines inverses doivent être dans le cercle unité. Un VAR instable produit des IRF qui explosent au lieu de converger, et rien de ce qu'il raconte n'est interprétable. La seconde est l'ABSENCE D'AUTOCORRÉLATION RÉSIDUELLE, par un test Portmanteau multivarié : si les résidus sont encore corrélés, ajoutez un retard : c'est la seule bonne raison de s'écarter du critère vers le haut.

Un compromis pratique, enfin : partez du retard suggéré par le BIC, vérifiez stabilité et résidus, et n'augmentez que si les résidus l'exigent. Et si k²p approche le tiers du nombre d'observations, la vraie question n'est plus le nombre de retards mais le nombre de variables.",
    sources_fr = "Sims (1980) ; Lütkepohl (2005), New Introduction to Multiple Time Series Analysis, ch. 4."
  ),

  list(
    id = "econ_var_ou_vecm",
    step = "econometrics",
    label = function(ctx) "VAR ou VECM : comment savoir ?",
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
        out[[length(out) + 1L]] <- .aq_fact(sprintf("Ordre d'intégration (%s)", .aq_series_label(ctx, s)),
          sprintf("d = %s · verdict : %s", .aq_num(io$d %||% 0, 2),
                  .aq_chr(.aq_stat_row(ctx, s)$verdict, "n.d.")))
      }
      for (m in Filter(function(m) .aq_chr(m$model_id, "") %in% c("var", "vecm"), .aq_models(ctx))) {
        out[[length(out) + 1L]] <- .aq_fact(sprintf("Modèle multivarié estimé (%s)", .aq_chr(m$label_fr)),
                                            .aq_chr(m$spec_fr, "—"))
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
    sources_fr = "Engle & Granger (1987) ; Johansen (1991) ; Lütkepohl (2005), ch. 6-7."
  )
)

# ==============================================================================
# ÉTAPE 6 — MACHINE LEARNING
# ==============================================================================
AQ_ML <- list(

  list(
    id = "ml_ne_bat_pas_naive",
    step = "ml",
    label = function(ctx) "Pourquoi mon modèle de machine learning ne bat-il pas la naïve saisonnière ?",
    applies = function(ctx) any(vapply(.aq_models(ctx),
      function(m) identical(.aq_chr(m$module, ""), "ml"), logical(1))),
    facts = function(sid, ctx) {
      out <- list(.aq_fact("Observations disponibles", .aq_num(ctx$meta$n_obs, 6)))
      for (m in Filter(function(m) identical(.aq_chr(m$module, ""), "ml"), .aq_models(ctx))) {
        out[[length(out) + 1L]] <- .aq_fact(.aq_chr(m$label_fr), .aq_chr(m$spec_fr, "—"))
      }
      ev <- ctx$evaluation %||% list()
      for (r in ev$ranking %||% list()) out[[length(out) + 1L]] <- .aq_fact(
        sprintf("Test : %s%s", .aq_chr(r$label_fr), if (isTRUE(r$is_baseline)) " (référence naïve)" else ""),
        sprintf("RMSE = %s · U de Theil = %s", .aq_num(r$rmse), .aq_num(r$theil_u)))
      out
    },
    note_fr = "Ce n'est ni un bug ni un échec : c'est le résultat le plus fréquent en prévision de séries temporelles, et il est instructif.

La raison principale est la taille de l'échantillon. XGBoost ou LightGBM ont des milliers de paramètres à ajuster ; une série mensuelle de 144 points en offre… 144. Ces modèles sont conçus pour des dizaines de milliers d'observations et de nombreuses variables explicatives. Sur une série courte et univariée, ils n'ont pas de quoi apprendre, et ils ajustent le bruit.

La deuxième raison est structurelle, et c'est la plus importante : les modèles à base d'ARBRES NE PEUVENT PAS EXTRAPOLER. Un arbre prédit en moyennant les feuilles apprises ; il ne produira jamais une valeur au-delà de la plage observée. Sur une série à tendance croissante, il plafonnera systématiquement, alors qu'un ARIMA prolonge la tendance sans difficulté. C'est une limite de nature, pas de réglage : aucun hyperparamètre ne la corrige. C'est pourquoi cette application affiche un avertissement d'extrapolation en permanence sur ces modèles.

La troisième raison est que la naïve saisonnière est une référence REDOUTABLE, et non un homme de paille. Sur une série fortement saisonnière et régulière, « la même chose que l'an dernier au même mois » capte l'essentiel du signal. La battre demande une vraie structure supplémentaire.

Que faire de ce constat ? L'accepter et le reporter. Un modèle simple qui bat un modèle complexe est un RÉSULTAT, pas une déception, et le rapport de l'étape 9 le restituera tel quel. Le machine learning devient intéressant quand vous avez beaucoup d'observations, plusieurs séries explicatives, ou des non-linéarités franches. Sinon, l'économétrie classique est mieux armée.",
    sources_fr = "Makridakis, Spiliotis & Assimakopoulos (2018), compétition M4 ; Hyndman & Athanasopoulos, FPP3, ch. 5.2."
  ),

  list(
    id = "ml_pourquoi_pas_kfold",
    step = "ml",
    label = function(ctx) "Pourquoi une validation à origine glissante et pas une validation croisée k-fold ?",
    applies = function(ctx) any(vapply(.aq_models(ctx),
      function(m) identical(.aq_chr(m$module, ""), "ml"), logical(1))) ||
      length(ctx$ml %||% list()) > 0,
    facts = function(sid, ctx) list(
      .aq_fact("Méthode de validation utilisée", "origine glissante (rolling origin), la seule proposée"),
      .aq_fact("Observations", .aq_num(ctx$meta$n_obs, 6)),
      .aq_fact("Jeu de test réservé (distinct de la validation)",
               if ((ctx$meta$test_h %||% 0) > 0) sprintf("%s observations", .aq_num(ctx$meta$test_h, 6))
               else "aucun")),
    note_fr = "Parce qu'un k-fold aléatoire sur une série temporelle est tout simplement FAUX, et que le chiffre qu'il produit est un mensonge confortable.

Le k-fold découpe les observations au hasard. Sur des données temporelles, cela met du FUTUR dans l'entraînement et du PASSÉ dans la validation. Le modèle apprend alors la valeur de mars 2020 et de mai 2020, puis on lui demande de « prédire » avril 2020, encadré des deux côtés. Ce n'est plus de la prévision, c'est de l'interpolation. Le score obtenu est excellent et ne veut rien dire : aucun de vos modèles ne connaîtra jamais le futur en production.

La validation à ORIGINE GLISSANTE respecte la flèche du temps : on entraîne sur [1..t], on prévoit [t+1..t+h], on avance l'origine, on recommence. Chaque prévision n'utilise que le passé, exactement comme en usage réel. On obtient plusieurs erreurs indépendantes que l'on peut moyenner, et surtout ventiler PAR HORIZON, ce qui est précieux, car un modèle bon à un pas peut être mauvais à douze.

Un point subtil que cette application documente explicitement : une variable purement rétrospective (un retard, une moyenne mobile passée) peut être calculée UNE FOIS sur toute la série sans créer de fuite, puisqu'elle ne regarde que le passé. En revanche, la prévision récursive multi-pas doit reconstruire chaque pas à partir des seules valeurs connues et des prédictions déjà émises, jamais de la vérité future, même si elle existe dans le fichier. C'est là que les fuites se glissent, et elles sont invisibles dans les métriques.

Enfin, ne confondez pas validation et test. La validation glissante sert à régler le modèle ; le jeu de test réservé à l'import sert à le juger, une seule fois, à l'étape 7.",
    sources_fr = "Hyndman & Athanasopoulos, FPP3, ch. 5.10 ; Bergmeir & Benítez (2012)."
  ),

  list(
    id = "ml_combien_retards",
    step = "ml",
    label = function(ctx) "Combien de retards mettre dans les variables explicatives ?",
    applies = function(ctx) length(ctx$ml %||% list()) > 0 ||
      any(vapply(.aq_models(ctx), function(m) identical(.aq_chr(m$module, ""), "ml"), logical(1))),
    facts = function(sid, ctx) {
      out <- list(.aq_fact("Observations", .aq_num(ctx$meta$n_obs, 6)))
      ppy <- suppressWarnings(as.integer(unname(FREQ_PERIODS_PER_YEAR[.aq_chr(ctx$meta$frequency, "")])))
      out[[length(out) + 1L]] <- .aq_fact("Périodicité", if (is.na(ppy)) "n.d." else sprintf("%d", ppy))
      for (s in names(ctx$ml$features %||% list())) {
        cfgn <- ctx$ml$features[[s]]
        out[[length(out) + 1L]] <- .aq_fact(sprintf("Configuration (%s)", .aq_series_label(ctx, s)),
          sprintf("retards : %s", .aq_chr(cfgn$n_lags %||% cfgn$lags, "n.d.")))
      }
      for (s in setdiff(names(ctx$stationarity %||% list()), c("done", "verdict", "summary"))) {
        id <- .aq_ident(ctx, s)
        if (length(id) > 0) out[[length(out) + 1L]] <- .aq_fact(
          sprintf("Ordres identifiés à l'étape 4 (%s)", .aq_series_label(ctx, s)),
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
    sources_fr = "Hyndman & Athanasopoulos, FPP3, ch. 7 et 12 ; Box & Jenkins (identification par la PACF)."
  ),

  list(
    id = "ml_importance_variables",
    step = "ml",
    label = function(ctx) "Comment interpréter l'importance des variables ?",
    applies = function(ctx) any(vapply(.aq_models(ctx),
      function(m) identical(.aq_chr(m$module, ""), "ml"), logical(1))),
    facts = function(sid, ctx) {
      out <- list()
      for (m in Filter(function(m) identical(.aq_chr(m$module, ""), "ml"), .aq_models(ctx))) {
        out[[length(out) + 1L]] <- .aq_fact(.aq_chr(m$label_fr), .aq_chr(m$spec_fr, "—"))
      }
      out
    },
    note_fr = "Avec prudence, et surtout sans y lire de la causalité.

Ce que l'importance mesure : la contribution d'une variable à la réduction de l'erreur DANS CE MODÈLE, sur CES données. C'est une mesure locale, relative, et dépendante du modèle, pas une propriété de la série.

Trois pièges concrets. D'abord, les variables CORRÉLÉES se partagent l'importance de façon arbitraire : si les retards 12 et 24 portent la même saisonnalité, l'arbre en choisit un et l'autre paraît inutile. Retirer le « inutile » et refaire tourner peut donner un résultat identique : cela ne prouve pas qu'il ne servait à rien, seulement qu'il était redondant.

Ensuite, l'importance par gain favorise MÉCANIQUEMENT les variables à nombreuses modalités (une variable continue comme une tendance a beaucoup de points de coupure possibles, une indicatrice binaire en a un). Ce biais est bien documenté, et il fait paraître importantes des variables qui ne le sont pas.

Enfin, et c'est le point qui compte, l'importance n'est PAS de la causalité. Que le retard 12 soit le prédicteur dominant ne signifie pas que « décembre dernier cause décembre prochain ». Cela signifie que la série est saisonnière, ce que vous saviez déjà depuis l'exploration.

Ce à quoi elle sert vraiment, en revanche : diagnostiquer. Si une variable qui devrait compter ne compte pas, vous l'avez peut-être mal construite. Si une variable suspecte domine, cherchez la fuite : c'est le meilleur détecteur de fuite de données qui soit. Et si les retards longs pèsent zéro, vous pouvez simplifier et récupérer des observations.",
    sources_fr = "Strobl et al. (2007), biais de l'importance ; Molnar, Interpretable Machine Learning."
  )
)
