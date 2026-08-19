# ==============================================================================
# ISSEA Time Series Studio — Banque de questions de l'assistant (P10 / TS-110)
# ------------------------------------------------------------------------------
# LA pièce de valeur de l'assistant. Ce n'est PAS un modèle ré-entraîné : c'est un
# corpus écrit à la main, sourcé, que le LLM se contente de mettre en forme.
#
# Chaque réponse se construit en TROIS COUCHES :
#   1. LES FAITS   — extraits du contexte par `facts()`. Déterministes. Aucun LLM.
#   2. LA NOTE     — `note_fr`, écrite à la main, sourcée. C'est ici qu'est inscrite
#                    la DOCTRINE de l'application (stratégie séquentielle DJSR,
#                    HEGY qui fait autorité, verdict de rupture différé…), pour que
#                    l'assistant ne CONTREDISE JAMAIS ce que l'app a calculé.
#   3. LE LLM      — tisse (1) et (2) en français. Interdiction absolue d'un chiffre
#                    hors du contexte transmis.
# Conséquence : SANS CLÉ API, les couches 1 et 2 restent servies. Le LLM améliore
# la fluidité, il ne porte pas le savoir.
#
# Chaque question porte un PRÉDICAT `applies(ctx)` : elle n'apparaît que si elle a
# du sens pour CETTE analyse. Son libellé est rempli avec les vraies valeurs
# (`label(ctx)`) — d'où « Pourquoi p=1 et q=1 ici ? » plutôt qu'un intitulé générique.
#
# Sources des notes : Box & Jenkins (1970/2015), Hyndman & Athanasopoulos (FPP3),
# Enders (Applied Econometric Time Series), Lütkepohl (2005), Perron (1989),
# Dickey-Fuller, Kwiatkowski et al. (1992), Hylleberg et al. (1990),
# Diebold & Mariano (1995), Granger (1969), Sims (1980), Chen & Liu (1993).
# Même discipline que les ⓘ de src/content/*Info.js.
#
# Dépendances sourcées avant : context.R, session_store.R, import_helpers.R (%||%),
# econometrics_helpers.R (runs_get), stationarity_helpers.R (fmt_p_fr).
# ==============================================================================

# ---- Fabriques ---------------------------------------------------------------
.aq_fact <- function(label_fr, value_fr) {
  list(label_fr = label_fr, value_fr = as.character(value_fr))
}

.aq_num <- function(x, d = 4) {
  if (is.null(x) || length(x) == 0) return("n.d.")
  v <- suppressWarnings(as.numeric(x[1]))
  if (is.na(v) || !is.finite(v)) return("n.d.")
  formatC(v, digits = d, format = "g", big.mark = " ", decimal.mark = ",")
}

.aq_chr <- function(x, fallback = "n.d.") {
  if (is.null(x) || length(x) == 0) return(fallback)
  v <- as.character(x[1])
  if (is.na(v) || !nzchar(v)) fallback else v
}

# ---- Accès au contexte -------------------------------------------------------
.aq_models <- function(ctx) ctx$models %||% list()

#' Familles ARIMA/SARIMA (les seules qui portent des ordres p,d,q,P,D,Q).
AQ_ARIMA_IDS <- c("ar", "ma", "arma", "arima", "sarima", "auto_arima")

.aq_arima_runs <- function(ctx) {
  Filter(function(m) .aq_chr(m$model_id, "") %in% AQ_ARIMA_IDS, .aq_models(ctx))
}

#' Ordre demandé sur un run (les params sont journalisés tels quels depuis P10).
.aq_ord <- function(m, key) {
  v <- suppressWarnings(as.integer((m$params %||% list())[[key]]))
  if (length(v) == 0 || is.na(v)) 0L else v
}

.aq_series_label <- function(ctx, name) {
  .aq_chr((ctx$series[[name]] %||% list())$label, name)
}

.aq_first_series <- function(ctx) {
  ns <- names(ctx$series %||% list())
  if (length(ns) == 0) NA_character_ else ns[1]
}

# ---- Lecture des champs d'exploration -----------------------------------------
# ATTENTION : ces champs ne portent PAS le nom qu'on croit. Vérifié contre les
# endpoints réels (routes/explore.R) après qu'un test HTTP a révélé la méprise —
# des fixtures inventées avaient masqué le problème en test isolé :
#   seasonality_exists      -> list(value = <LOGIQUE>, p_value)      (pas "oui")
#   seasonality_nature      -> list(nature = "additive"|…, slope, …) (clé `nature`)
#   transform_recommendation-> list(method = "log"|…, lambda, …)     (clé `method`)
# Seul seasonality_nature_temporal (P4) porte bien une clé `value`.

#' Diagnostic d'existence d'une saisonnalité (exploration, volet ④).
#' Tolère le booléen réel comme une chaîne, pour ne pas dépendre d'un format.
.aq_has_seasonality <- function(ctx, s) {
  v <- ((ctx$exploration[[s]] %||% list())$seasonality_exists %||% list())$value
  if (is.null(v) || length(v) == 0) return(FALSE)
  if (is.logical(v)) return(isTRUE(v[1]))
  grepl("^(oui|true|présente|detect)", .aq_chr(v, ""), ignore.case = TRUE)
}

#' Rend l'existence de saisonnalité en français lisible (le contexte porte un
#' booléen : l'afficher tel quel donnerait « TRUE » à l'utilisateur).
.aq_seasonality_fr <- function(ctx, s) {
  e <- (ctx$exploration[[s]] %||% list())$seasonality_exists %||% list()
  if (length(e) == 0) return("non testée")
  txt <- if (.aq_has_seasonality(ctx, s)) "présente" else "non détectée"
  p <- suppressWarnings(as.numeric(e$p_value))
  if (length(p) == 1 && !is.na(p)) sprintf("%s (Kruskal-Wallis, p = %s)", txt, .aq_num(p, 3)) else txt
}

#' Transformation recommandée à l'exploration (clé `method`).
.aq_transform_reco <- function(ctx, s) {
  .aq_chr(((ctx$exploration[[s]] %||% list())$transform_recommendation %||% list())$method, "")
}

#' Nature additive/multiplicative de la saisonnalité (clé `nature`).
.aq_seasonality_shape <- function(ctx, s) {
  .aq_chr(((ctx$exploration[[s]] %||% list())$seasonality_nature %||% list())$nature, "")
}

#' Nature TEMPORELLE de la saisonnalité tranchée par HEGY à l'étape 4 (volet ②).
.aq_seasonality_nature <- function(ctx, s) {
  .aq_chr(((ctx$stationarity[[s]] %||% list())$seasonality_nature_temporal %||% list())$value, "")
}

.aq_stat_row <- function(ctx, s) (ctx$stationarity %||% list())[[s]] %||% list()

.aq_ident <- function(ctx, s) (.aq_stat_row(ctx, s)$identification %||% list())

# ==============================================================================
# ÉTAPE 1 — IMPORTATION
# ==============================================================================
AQ_IMPORT <- list(

  list(
    id = "import_pourquoi_test",
    step = "import",
    label = function(ctx) "Pourquoi réserver un jeu de test dès maintenant ?",
    applies = function(ctx) !is.null(ctx$meta$n_obs),
    facts = function(sid, ctx) list(
      .aq_fact("Observations disponibles", .aq_num(ctx$meta$n_obs, 6)),
      .aq_fact("Jeu de test réservé",
               if (isTRUE(ctx$meta$test_reserved) && (ctx$meta$test_h %||% 0) > 0)
                 sprintf("%s observations", .aq_num(ctx$meta$test_h, 6)) else "aucun")),
    note_fr = "Un modèle est toujours bon sur les données qui ont servi à l'estimer : il en a appris le bruit autant que la structure. La seule mesure honnête de sa capacité à prévoir est son erreur sur des observations qu'il n'a jamais vues.

Réserver le test À L'IMPORT, avant d'avoir rien regardé, protège d'un biais que l'on s'inflige sans s'en rendre compte : si vous voyez le test, vos choix de spécification s'y adaptent, même de bonne foi. On appelle cela une fuite de données, et elle rend la performance annoncée optimiste sans qu'aucune ligne de code ne soit fausse.

Le découpage est TEMPOREL, jamais aléatoire : le test est le bloc final de la série. Un tirage aléatoire mettrait du futur dans l'entraînement et rendrait la prévision triviale : c'est l'erreur la plus fréquente quand on transpose les réflexes du machine learning tabulaire aux séries temporelles.

Combien réserver ? Idéalement l'horizon que vous voulez réellement prévoir, et au moins un cycle saisonnier complet si la série est saisonnière. Trop court, le classement n'est pas fiable ; trop long, il ne reste pas assez pour estimer. (Hyndman & Athanasopoulos, FPP3, ch. 5.)",
    sources_fr = "Hyndman & Athanasopoulos, Forecasting: Principles and Practice, ch. 5."
  ),

  list(
    id = "import_test_taille",
    step = "import",
    label = function(ctx) sprintf("Mon test de %s observations est-il de bonne taille ?",
                                  .aq_num(ctx$meta$test_h, 6)),
    applies = function(ctx) isTRUE(ctx$meta$test_reserved) && (ctx$meta$test_h %||% 0) > 0,
    facts = function(sid, ctx) {
      ppy <- suppressWarnings(as.integer(unname(FREQ_PERIODS_PER_YEAR[.aq_chr(ctx$meta$frequency, "")])))
      h <- as.integer(ctx$meta$test_h %||% 0)
      n <- as.integer(ctx$meta$n_obs %||% 0)
      list(
        .aq_fact("Taille du test", sprintf("%d observations", h)),
        .aq_fact("Part de l'échantillon", sprintf("%s %%", .aq_num(100 * h / max(n, 1), 3))),
        .aq_fact("Périodicité", if (is.na(ppy)) "n.d." else sprintf("%d observations par cycle", ppy)),
        .aq_fact("Cycles couverts par le test",
                 if (is.na(ppy) || ppy < 2) "sans objet (série non saisonnière)"
                 else .aq_num(h / ppy, 2)),
        .aq_fact("Observations restant pour l'estimation", sprintf("%d", n - h)))
    },
    note_fr = "Il n'existe pas de règle universelle, mais trois repères tiennent.

D'abord, le test doit couvrir AU MOINS un cycle saisonnier complet si la série est saisonnière : sinon il ne teste qu'une portion de l'année, et un modèle peut y briller par chance parce qu'il tombe sur les mois faciles.

Ensuite, il doit ressembler à l'usage réel : si vous voulez prévoir à 12 mois, testez sur 12 mois. Un modèle excellent à un pas peut être médiocre à douze : l'erreur ne croît pas de la même façon selon les familles.

Enfin, en dessous d'une dizaine de points, le classement entre deux modèles n'est plus interprétable : l'écart de RMSE devient du bruit d'échantillonnage. C'est précisément pourquoi cette application affiche un test de Diebold-Mariano à l'étape 7 : il dit si l'écart observé tient, et sur un test court il manquera souvent de puissance pour trancher.

En pratique, 10 à 20 % de l'échantillon est un compromis courant, borné par ces trois contraintes.",
    sources_fr = "Hyndman & Athanasopoulos, FPP3, ch. 5 ; Diebold & Mariano (1995)."
  ),

  list(
    id = "import_frequence",
    step = "import",
    label = function(ctx) "La fréquence des données change-t-elle l'analyse ?",
    applies = function(ctx) !is.null(ctx$meta$frequency),
    facts = function(sid, ctx) {
      ppy <- suppressWarnings(as.integer(unname(FREQ_PERIODS_PER_YEAR[.aq_chr(ctx$meta$frequency, "")])))
      list(
        .aq_fact("Fréquence déclarée", .aq_chr(ctx$meta$frequency_fr)),
        .aq_fact("Périodicité", if (is.na(ppy)) "n.d." else sprintf("%d", ppy)),
        .aq_fact("Longueur de la série", sprintf("%s observations", .aq_num(ctx$meta$n_obs, 6))),
        .aq_fact("Cycles complets disponibles",
                 if (is.na(ppy) || ppy < 2) "sans objet"
                 else .aq_num((ctx$meta$n_obs %||% 0) / ppy, 3)))
    },
    note_fr = "Profondément. La fréquence détermine la périodicité saisonnière (12 en mensuel, 4 en trimestriel, 1 en annuel), et cette périodicité entre dans presque tout ce qui suit : la décomposition, le test de saisonnalité, la différenciation saisonnière D, les ordres P et Q d'un SARIMA, la naïve saisonnière qui sert de référence.

Elle a aussi un effet moins visible sur la puissance des tests. À nombre d'observations égal, une série annuelle couvre beaucoup plus d'années qu'une série mensuelle : les tests de racine unitaire, dont la puissance dépend de la période couverte plus que du nombre de points, y sont donc plus informatifs. Inversement, 60 observations mensuelles ne font que cinq ans, trop peu pour estimer un profil saisonnier stable.

Une série annuelle n'a pas de saisonnalité par construction : les volets qui la concernent sont sans objet, et l'application les signale plutôt que de produire un test vide.

Enfin, agréger (passer du mensuel au trimestriel) lisse la série et peut faire disparaître une dynamique réelle. C'est un choix méthodologique, pas un détail de mise en forme.",
    sources_fr = "Hyndman & Athanasopoulos, FPP3, ch. 2 ; Enders, Applied Econometric Time Series."
  )
)

# ==============================================================================
# ÉTAPE 2 — EXPLORATION
# ==============================================================================
AQ_EXPLORE <- list(

  list(
    id = "explore_pourquoi_pas_moments",
    step = "explore",
    label = function(ctx) "Pourquoi la moyenne et la variance ne sont-elles pas affichées ici ?",
    applies = function(ctx) TRUE,
    facts = function(sid, ctx) list(
      .aq_fact("Verdict de stationnarité à ce stade", "pas encore établi (il est posé à l'étape 4)"),
      .aq_fact("Où les moments apparaissent", "étape 4, volet ⑥, après validation de la stationnarité")),
    note_fr = "C'est un choix délibéré de cette application, et c'est sans doute son parti pris le plus important.

La moyenne d'une série non stationnaire n'a pas d'interprétation : elle dépend du temps. Calculer « la » moyenne d'une série à tendance croissante revient à moyenner des grandeurs qui ne mesurent pas la même chose : le résultat est un nombre qui n'est la moyenne de rien. Il ne décrit ni le début, ni la fin, ni un niveau vers lequel la série reviendrait. Même chose pour la variance, l'asymétrie et l'aplatissement.

Pire : afficher ce nombre l'installe dans le raisonnement. On se met à comparer des moyennes entre séries, ou à s'étonner d'un écart-type « élevé » qui ne reflète que la tendance.

L'exploration produit donc une carte d'identité (repères qui ne supposent rien : début, fin, amplitude, trous) plutôt que des moments. Les moments réapparaissent à l'étape 4, une fois la série rendue stationnaire, et ils décrivent alors quelque chose de réel, car la stationnarité est exactement l'hypothèse qui rend une moyenne constante dans le temps.

Autrement dit, l'ordre n'est pas cosmétique : c'est la stationnarité qui donne un sens aux moments, pas l'inverse.",
    sources_fr = "Enders, Applied Econometric Time Series, ch. 2 ; Hamilton, Time Series Analysis."
  ),

  list(
    id = "explore_transformation",
    step = "explore",
    label = function(ctx) {
      s <- .aq_first_series(ctx)
      if (identical(.aq_transform_reco(ctx, s), "log"))
        "Pourquoi une transformation logarithmique est-elle recommandée ?"
      else "Faut-il transformer ma série (log, Box-Cox) ?"
    },
    applies = function(ctx) any(vapply(names(ctx$exploration %||% list()),
      function(s) nzchar(.aq_transform_reco(ctx, s)), logical(1))),
    facts = function(sid, ctx) {
      out <- list()
      for (s in names(ctx$exploration %||% list())) {
        lbl <- .aq_series_label(ctx, s)
        tr <- (ctx$exploration[[s]] %||% list())$transform_recommendation %||% list()
        m <- .aq_transform_reco(ctx, s)
        if (nzchar(m)) out[[length(out) + 1L]] <- .aq_fact(
          sprintf("Recommandation (%s)", lbl),
          if (is.null(tr$lambda) || is.na(suppressWarnings(as.numeric(tr$lambda)))) m
          else sprintf("%s (lambda de Guerrero = %s)", m, .aq_num(tr$lambda, 3)))
        j <- .aq_chr(tr$justification_fr, "")
        if (nzchar(j)) out[[length(out) + 1L]] <- .aq_fact(sprintf("Motif (%s)", lbl), j)
        nat <- .aq_seasonality_shape(ctx, s)
        if (nzchar(nat)) out[[length(out) + 1L]] <- .aq_fact(
          sprintf("Nature de la saisonnalité (%s)", lbl), nat)
      }
      out
    },
    note_fr = "La question n'est pas esthétique : la plupart des modèles supposent une variance constante (homoscédasticité). Si l'amplitude des oscillations grandit avec le niveau de la série (le cas classique d'une saisonnalité multiplicative), cette hypothèse est violée, et les intervalles de prévision seront trop étroits en fin de série et trop larges au début.

Le logarithme transforme un schéma multiplicatif en schéma additif : une variation de 10 % devient un écart constant, quel que soit le niveau. C'est ce qui stabilise la variance. Box-Cox généralise avec un paramètre λ estimé (méthode de Guerrero) ; λ ≈ 0 correspond au logarithme, λ = 1 à aucune transformation.

Cette application recommande le logarithme dès que λ est proche de 0 (seuil retenu : 0,30), parce qu'un log se lit et se communique (les coefficients s'interprètent en pourcentages) là où un λ = -0,29 ne veut rien dire pour un lecteur.

Deux contraintes. Le log exige des valeurs strictement positives : sur des données pouvant être nulles ou négatives, l'application refuse et propose un décalage. Et la transformation doit être INVERSÉE pour revenir à l'échelle d'origine au moment de prévoir, ce que l'étape 7 fait automatiquement, en simulant quand une simple inversion des bornes serait fausse.",
    sources_fr = "Box & Cox (1964) ; Guerrero (1993) ; Hyndman & Athanasopoulos, FPP3, ch. 3."
  ),

  list(
    id = "explore_lire_acf",
    step = "explore",
    label = function(ctx) "Comment lire l'autocorrélogramme (ACF) de ma série ?",
    applies = function(ctx) any(vapply(ctx$exploration %||% list(),
                                       function(e) length(e$acf_readings %||% list()) > 0, logical(1))),
    facts = function(sid, ctx) {
      out <- list()
      for (s in names(ctx$exploration %||% list())) {
        rd <- (ctx$exploration[[s]] %||% list())$acf_readings %||% list()
        for (r in rd) out[[length(out) + 1L]] <- .aq_fact(
          sprintf("Lecture (%s)", .aq_series_label(ctx, s)), .aq_chr(r))
      }
      out
    },
    note_fr = "L'ACF mesure la corrélation entre la série et elle-même décalée de k périodes. Trois signatures suffisent à l'essentiel.

Une décroissance TRÈS LENTE, presque linéaire, signale une série non stationnaire : le passé lointain reste corrélé au présent parce qu'une tendance ou une racine unitaire les lie tous les deux. Ce n'est pas un diagnostic de racine unitaire : c'est un indice qui appelle un test formel à l'étape 4.

Des PICS aux multiples de la période (12, 24, 36 en mensuel) signalent une saisonnalité.

Une décroissance RAPIDE vers zéro indique une série déjà stationnaire, dont la mémoire est courte.

Deux prudences. À ce stade, l'ACF est calculée sur une série non stationnaire : elle décrit ce que l'on voit, pas les propriétés d'un processus stable ; c'est pourquoi l'ACF qui sert à IDENTIFIER les ordres (p, q) est celle de l'étape 4, calculée après stationnarisation. Et les bandes de confiance supposent un bruit blanc : sur une série autocorrélée, elles sont trop étroites, donc plus de pics « sortent » qu'il n'y a de structure réelle.",
    sources_fr = "Box & Jenkins, Time Series Analysis ; Hyndman & Athanasopoulos, FPP3, ch. 2 et 9."
  ),

  list(
    id = "explore_anomalies_candidates",
    step = "explore",
    label = function(ctx) "Pourquoi les anomalies détectées sont-elles seulement « candidates » ?",
    applies = function(ctx) !is.null((ctx$anomalies %||% list())$scan),
    facts = function(sid, ctx) {
      sc <- (ctx$anomalies %||% list())$scan %||% list()
      list(
        .aq_fact("Atypiques candidats repérés", sprintf("%d", length(sc$outliers %||% list()))),
        .aq_fact("Ruptures candidates repérées", sprintf("%d", length(sc$breaks %||% list()))),
        .aq_fact("Statut à ce stade", "aucun verdict : l'exploration observe et ne modifie rien"))
    },
    note_fr = "Parce qu'un balayage automatique ne peut pas trancher, et que prétendre le contraire ferait plus de dégâts que de service.

Le balayage repère des points dont le résidu s'écarte beaucoup de la décomposition (au-delà de 3 fois l'écart interquartile). Mais un tel point peut être trois choses très différentes : une erreur de saisie, un événement réel et légitime (une crise, une grève, un changement de politique), ou simplement la queue d'une distribution un peu épaisse. Aucune statistique ne distingue ces cas : seule la connaissance du domaine le peut. C'est vous qui savez ce qui s'est passé à cette date.

Pour les ruptures, la raison est plus technique et plus profonde : une rupture non prise en compte fait conclure à tort à une racine unitaire (Perron, 1989), et symétriquement une racine unitaire peut engendrer des ruptures fictives (Nunes, Kuan & Newbold, 1995). Les deux questions ne peuvent donc pas être tranchées séparément. C'est pourquoi cette application DIFFÈRE volontairement le verdict des ruptures jusqu'à l'étape 4, où il est rendu conjointement avec celui de la racine unitaire, en comparant un test standard et un test à rupture (Zivot-Andrews).

Une anomalie candidate est une question posée, pas une réponse.",
    sources_fr = "Chen & Liu (1993) ; Perron (1989) ; Nunes, Kuan & Newbold (1995)."
  )
)

# ==============================================================================
# ÉTAPE 3 — PRÉPARATION
# ==============================================================================
AQ_PREPARE <- list(

  list(
    id = "prep_outlier_supprimer_ou_garder",
    step = "prepare",
    label = function(ctx) "Faut-il supprimer un point atypique ou le garder avec une indicatrice ?",
    applies = function(ctx) length((ctx$anomalies %||% list())$outliers %||% list()) > 0 ||
                            length(((ctx$anomalies %||% list())$scan %||% list())$outliers %||% list()) > 0,
    facts = function(sid, ctx) {
      outs <- (ctx$anomalies %||% list())$outliers %||% list()
      out <- list(.aq_fact("Atypiques traités", sprintf("%d", length(outs))))
      for (o in outs) out[[length(out) + 1L]] <- .aq_fact(
        sprintf("%s (%s)", .aq_series_label(ctx, .aq_chr(o$series)), .aq_chr(o$date)),
        sprintf("type %s · %s", .aq_chr(o$type), .aq_chr(o$treatment_fr %||% o$treatment, "non traité")))
      out
    },
    note_fr = "Trois options, et le choix dépend de ce qu'EST le point, pas de sa taille.

Si c'est une ERREUR de mesure (saisie, unité, doublon), corrigez ou imputez : la valeur ne mesure rien de réel, la garder revient à modéliser un bug.

Si c'est un ÉVÉNEMENT RÉEL (un confinement, une crise, une réforme), ne le supprimez pas. Il fait partie de l'histoire de la série, et l'effacer revient à raconter un passé qui n'a pas eu lieu : le modèle apprendra alors un monde plus calme que le vrai, et ses intervalles de prévision seront trop étroits. La bonne réponse est une INDICATRICE : une variable binaire qui absorbe l'effet à cette date. Le modèle « sait » alors qu'il s'est passé quelque chose d'exceptionnel, sans que cet événement contamine l'estimation des paramètres ordinaires.

Si c'est du BRUIT ordinaire, ne faites rien. Une distribution à queues épaisses produit naturellement des valeurs extrêmes ; les traiter toutes revient à fabriquer une série artificiellement lisse, donc artificiellement prévisible.

Cette application détecte les atypiques par la méthode de Chen & Liu, qui estime CONJOINTEMENT un ARIMA et les effets (AO ponctuel, LS changement de niveau, TC transitoire, IO innovationnel). Le type détecté est en soi une information : un LS n'est pas un point aberrant, c'est le signe d'un changement de régime, et l'application en fait d'ailleurs un candidat de rupture pour l'étape suivante.",
    sources_fr = "Chen & Liu (1993), Journal of the American Statistical Association."
  ),

  list(
    id = "prep_imputation",
    step = "prepare",
    label = function(ctx) "Quelle méthode d'imputation choisir pour mes valeurs manquantes ?",
    applies = function(ctx) as.integer((ctx$prepare$summary %||% list())$n_imputations %||% 0) > 0 ||
                            as.integer(ctx$meta$n_missing %||% 0) > 0,
    facts = function(sid, ctx) list(
      .aq_fact("Valeurs manquantes à l'import", .aq_num(ctx$meta$n_missing %||% 0, 6)),
      .aq_fact("Imputations effectuées",
               .aq_num((ctx$prepare$summary %||% list())$n_imputations %||% 0, 6)),
      .aq_fact("Observations totales", .aq_num(ctx$meta$n_obs, 6))),
    note_fr = "D'abord un principe : sur une série temporelle, on n'efface pas une observation manquante. Supprimer la ligne décalerait tout ce qui suit et détruirait le calendrier : l'ordre et l'espacement sont l'information même.

Le choix de la méthode dépend de la structure de la série. Sur une série sans saisonnalité et à trou court, une interpolation linéaire suffit et ne prétend rien de plus que ce qu'elle fait. Sur une série saisonnière, une interpolation linéaire est franchement mauvaise : elle traverse le motif saisonnier en ligne droite et fabrique un creux ou une bosse artificiels : il faut alors une méthode qui tienne compte de la saisonnalité (imputation après désaisonnalisation, ou lissage de Kalman sur un modèle structurel). Le report de la dernière valeur (LOCF) est le dernier recours : il crée des paliers plats que les tests de racine unitaire lisent comme de la persistance.

Une prudence enfin, et elle vaut pour toutes les méthodes : une valeur imputée n'est pas une observation. C'est une prédiction du modèle d'imputation, sans son incertitude. Elle réduit donc la variabilité apparente de la série et la rend plus lisse, donc plus prévisible, qu'elle ne l'est réellement. C'est pour cela que le rapport de l'étape 9 mentionne systématiquement le nombre d'imputations dans ses limites. Si les trous sont nombreux ou groupés, la question à se poser n'est plus « quelle méthode ? » mais « cette série est-elle exploitable ? ».",
    sources_fr = "Moritz & Bartz-Beielstein (2017), imputeTS ; Hyndman & Athanasopoulos, FPP3."
  ),

  list(
    id = "prep_ordre_operations",
    step = "prepare",
    label = function(ctx) "Pourquoi cet ordre : transformation avant atypiques et ruptures ?",
    applies = function(ctx) TRUE,
    facts = function(sid, ctx) {
      su <- ctx$prepare$summary %||% list()
      list(
        .aq_fact("Transformations appliquées", .aq_num(su$n_transforms %||% 0, 6)),
        .aq_fact("Atypiques traités", .aq_num(su$n_outliers %||% 0, 6)),
        .aq_fact("Ruptures candidates", .aq_num(su$n_breaks_candidates %||% 0, 6)))
    },
    note_fr = "L'ordre est contraint, et chaque contrainte a une raison précise.

La transformation vient AVANT la détection des atypiques parce qu'une variance qui croît avec le niveau fabrique de faux atypiques : en fin de série, où l'amplitude est grande, des points parfaitement normaux dépassent un seuil calibré sur le début. Stabilisez la variance d'abord, et ces faux positifs disparaissent d'eux-mêmes.

Elle vient AVANT la détection des ruptures pour une raison voisine : une tendance non linéaire (exponentielle, par exemple) est très bien approchée par deux droites séparées par une « rupture » qui n'existe pas. Linéariser en passant au log évite d'inventer cette rupture.

Le traitement des manquants vient AVANT la transformation parce que Box-Cox exige des valeurs positives et que le λ de Guerrero s'estime mal sur une série trouée.

Enfin les ruptures viennent en DERNIER de la préparation, et leur verdict est même différé à l'étape suivante : rupture et racine unitaire s'expliquent mutuellement, on ne peut trancher l'une sans l'autre.

Cet ordre n'est donc pas une préférence de présentation : le violer produit des diagnostics faux, pas seulement moins jolis.",
    sources_fr = "Guerrero (1993) ; Perron (1989) ; Nunes, Kuan & Newbold (1995)."
  ),

  list(
    id = "prep_indicatrice_effet",
    step = "prepare",
    label = function(ctx) "Que fait exactement une indicatrice dans le modèle ?",
    applies = function(ctx) length((ctx$anomalies %||% list())$outliers %||% list()) > 0 ||
                            length((ctx$anomalies %||% list())$breaks %||% list()) > 0,
    facts = function(sid, ctx) {
      brk <- Filter(function(b) identical(.aq_chr(b$verdict, ""), "confirmée"),
                    (ctx$anomalies %||% list())$breaks %||% list())
      list(
        .aq_fact("Atypiques disponibles comme indicatrices",
                 sprintf("%d", length((ctx$anomalies %||% list())$outliers %||% list()))),
        .aq_fact("Ruptures confirmées disponibles comme indicatrices", sprintf("%d", length(brk))))
    },
    note_fr = "Une indicatrice est une colonne de zéros avec un (ou plusieurs) un. Elle entre dans le modèle comme n'importe quelle variable explicative, et son coefficient mesure l'effet de l'événement.

Sa forme encode ce qu'on croit être arrivé, et c'est là que se joue la modélisation. Un 1 sur une seule date dit « ce mois-là a été exceptionnel, puis tout est revenu comme avant » : c'est un choc ponctuel. Un 0 avant une date et 1 après dit « à partir de ce moment, le niveau a changé durablement » : c'est un changement de niveau, la forme adaptée à une rupture confirmée. Une décroissance géométrique dit « le choc s'est estompé progressivement ».

L'intérêt est double. Le coefficient devient une ESTIMATION chiffrée de l'événement : combien a coûté la crise, en unités de la série. Et surtout, l'événement cesse de contaminer le reste : sans indicatrice, un choc violent tire les paramètres AR et MA vers des valeurs qui décrivent mal les périodes normales, et gonfle la variance résiduelle, donc les intervalles de prévision.

La contrepartie à connaître : une indicatrice est estimée sur le passé et vaut zéro dans le futur. Elle nettoie l'estimation, elle ne prédit pas le prochain choc.",
    sources_fr = "Chen & Liu (1993) ; Enders, Applied Econometric Time Series, ch. 3."
  )
)
