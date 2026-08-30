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
# Le PREMIER argument reste le libellé français : c'est le nom de champ hérité
# de P10 (`label_fr`), pas une promesse de langue (même convention que les
# `*_fr` du modèle de rapport, T5). `trv()` (i18n.R) est le bon outil ici : ces
# libellés sont trop nombreux et trop ponctuels pour mériter un catalogue MSG.
.aq_fact <- function(label_fr, value_fr) {
  list(label_fr = label_fr, value_fr = as.character(value_fr))
}

# Les marques décimales suivent la langue de la requête (comme .rm_marks() du
# rapport, sourcé avant ce fichier) : "1 234,56" en français, "1,234.56" en
# anglais.
.aq_num <- function(x, d = 4) {
  if (is.null(x) || length(x) == 0) return(trv("n.d.", "n/a"))
  v <- suppressWarnings(as.numeric(x[1]))
  if (is.na(v) || !is.finite(v)) return(trv("n.d.", "n/a"))
  mk <- .rm_marks()
  formatC(v, digits = d, format = "g", big.mark = mk$big, decimal.mark = mk$dec)
}

.aq_chr <- function(x, fallback = NULL) {
  if (is.null(fallback)) fallback <- trv("n.d.", "n/a")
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
  if (length(e) == 0) return(trv("non testée", "not tested"))
  txt <- if (.aq_has_seasonality(ctx, s)) trv("présente", "present") else trv("non détectée", "not detected")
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
    label = function(ctx) trv("Pourquoi réserver un jeu de test dès maintenant ?",
                              "Why reserve a test set right now?"),
    applies = function(ctx) !is.null(ctx$meta$n_obs),
    facts = function(sid, ctx) list(
      .aq_fact(trv("Observations disponibles", "Observations available"), .aq_num(ctx$meta$n_obs, 6)),
      .aq_fact(trv("Jeu de test réservé", "Test set reserved"),
               if (isTRUE(ctx$meta$test_reserved) && (ctx$meta$test_h %||% 0) > 0)
                 sprintf("%s observations", .aq_num(ctx$meta$test_h, 6)) else trv("aucun", "none"))),
    note_fr = "Un modèle est toujours bon sur les données qui ont servi à l'estimer : il en a appris le bruit autant que la structure. La seule mesure honnête de sa capacité à prévoir est son erreur sur des observations qu'il n'a jamais vues.

Réserver le test À L'IMPORT, avant d'avoir rien regardé, protège d'un biais que l'on s'inflige sans s'en rendre compte : si vous voyez le test, vos choix de spécification s'y adaptent, même de bonne foi. On appelle cela une fuite de données, et elle rend la performance annoncée optimiste sans qu'aucune ligne de code ne soit fausse.

Le découpage est TEMPOREL, jamais aléatoire : le test est le bloc final de la série. Un tirage aléatoire mettrait du futur dans l'entraînement et rendrait la prévision triviale : c'est l'erreur la plus fréquente quand on transpose les réflexes du machine learning tabulaire aux séries temporelles.

Combien réserver ? Idéalement l'horizon que vous voulez réellement prévoir, et au moins un cycle saisonnier complet si la série est saisonnière. Trop court, le classement n'est pas fiable ; trop long, il ne reste pas assez pour estimer. (Hyndman & Athanasopoulos, FPP3, ch. 5.)",
    sources_fr = "Hyndman & Athanasopoulos, Forecasting: Principles and Practice, ch. 5.",
    note_en = "A model is always good on the data used to estimate it: it has learned the noise as much as the structure. The only honest measure of its forecasting ability is its error on observations it has never seen.

Reserving the test set AT IMPORT, before looking at anything, protects against a bias you inflict on yourself without noticing: if you see the test, your specification choices adapt to it, even in good faith. This is called data leakage, and it makes the reported performance optimistic without a single line of code being wrong.

The split is CHRONOLOGICAL, never random: the test is the final block of the series. A random draw would put future data into training and make forecasting trivial: this is the most common mistake when transposing tabular machine-learning habits to time series.

How much to reserve? Ideally the horizon you actually want to forecast, and at least one full seasonal cycle if the series is seasonal. Too short, and the ranking is unreliable; too long, and not enough remains for estimation. (Hyndman & Athanasopoulos, FPP3, ch. 5.)",
    sources_en = "Hyndman & Athanasopoulos, Forecasting: Principles and Practice, ch. 5."
  ),

  list(
    id = "import_test_taille",
    step = "import",
    label = function(ctx) sprintf(trv("Mon test de %s observations est-il de bonne taille ?",
                                      "Is my %s-observation test set the right size?"),
                                  .aq_num(ctx$meta$test_h, 6)),
    applies = function(ctx) isTRUE(ctx$meta$test_reserved) && (ctx$meta$test_h %||% 0) > 0,
    facts = function(sid, ctx) {
      ppy <- suppressWarnings(as.integer(unname(FREQ_PERIODS_PER_YEAR[.aq_chr(ctx$meta$frequency, "")])))
      h <- as.integer(ctx$meta$test_h %||% 0)
      n <- as.integer(ctx$meta$n_obs %||% 0)
      list(
        .aq_fact(trv("Taille du test", "Test set size"), sprintf("%d observations", h)),
        .aq_fact(trv("Part de l'échantillon", "Share of the sample"), sprintf("%s %%", .aq_num(100 * h / max(n, 1), 3))),
        .aq_fact(trv("Périodicité", "Periodicity"),
                 if (is.na(ppy)) trv("n.d.", "n/a") else sprintf(trv("%d observations par cycle", "%d observations per cycle"), ppy)),
        .aq_fact(trv("Cycles couverts par le test", "Cycles covered by the test"),
                 if (is.na(ppy) || ppy < 2) trv("sans objet (série non saisonnière)", "not applicable (non-seasonal series)")
                 else .aq_num(h / ppy, 2)),
        .aq_fact(trv("Observations restant pour l'estimation", "Observations left for estimation"), sprintf("%d", n - h)))
    },
    note_fr = "Il n'existe pas de règle universelle, mais trois repères tiennent.

D'abord, le test doit couvrir AU MOINS un cycle saisonnier complet si la série est saisonnière : sinon il ne teste qu'une portion de l'année, et un modèle peut y briller par chance parce qu'il tombe sur les mois faciles.

Ensuite, il doit ressembler à l'usage réel : si vous voulez prévoir à 12 mois, testez sur 12 mois. Un modèle excellent à un pas peut être médiocre à douze : l'erreur ne croît pas de la même façon selon les familles.

Enfin, en dessous d'une dizaine de points, le classement entre deux modèles n'est plus interprétable : l'écart de RMSE devient du bruit d'échantillonnage. C'est précisément pourquoi cette application affiche un test de Diebold-Mariano à l'étape 7 : il dit si l'écart observé tient, et sur un test court il manquera souvent de puissance pour trancher.

En pratique, 10 à 20 % de l'échantillon est un compromis courant, borné par ces trois contraintes.",
    sources_fr = "Hyndman & Athanasopoulos, FPP3, ch. 5 ; Diebold & Mariano (1995).",
    note_en = "There is no universal rule, but three benchmarks hold.

First, the test must cover AT LEAST one full seasonal cycle if the series is seasonal: otherwise it only tests a portion of the year, and a model can shine there by luck, simply because it lands on the easy months.

Second, it must resemble actual use: if you want to forecast 12 months ahead, test on 12 months. A model excellent at one step can be mediocre at twelve: error does not grow the same way across families.

Finally, below about ten points, the ranking between two models is no longer interpretable: the RMSE gap becomes sampling noise. This is precisely why this application shows a Diebold-Mariano test at step 7: it tells whether the observed gap holds, and on a short test it will often lack the power to decide.

In practice, 10 to 20% of the sample is a common compromise, bounded by these three constraints.",
    sources_en = "Hyndman & Athanasopoulos, FPP3, ch. 5; Diebold & Mariano (1995)."
  ),

  list(
    id = "import_frequence",
    step = "import",
    label = function(ctx) trv("La fréquence des données change-t-elle l'analyse ?",
                              "Does the data frequency change the analysis?"),
    applies = function(ctx) !is.null(ctx$meta$frequency),
    facts = function(sid, ctx) {
      ppy <- suppressWarnings(as.integer(unname(FREQ_PERIODS_PER_YEAR[.aq_chr(ctx$meta$frequency, "")])))
      # `frequency_fr` a été STOCKÉ dans la langue de la requête d'importation :
      # relocalisé ici depuis le code (même règle qu'en T5/T6, cf. .rm_freq()).
      freq_lbl <- tryCatch(freq_label(.aq_chr(ctx$meta$frequency, "")), error = function(e) "")
      if (!nzchar(freq_lbl)) freq_lbl <- .aq_chr(ctx$meta$frequency_fr)
      list(
        .aq_fact(trv("Fréquence déclarée", "Declared frequency"), freq_lbl),
        .aq_fact(trv("Périodicité", "Periodicity"), if (is.na(ppy)) trv("n.d.", "n/a") else sprintf("%d", ppy)),
        .aq_fact(trv("Longueur de la série", "Series length"), sprintf("%s observations", .aq_num(ctx$meta$n_obs, 6))),
        .aq_fact(trv("Cycles complets disponibles", "Full cycles available"),
                 if (is.na(ppy) || ppy < 2) trv("sans objet", "not applicable")
                 else .aq_num((ctx$meta$n_obs %||% 0) / ppy, 3)))
    },
    note_fr = "Profondément. La fréquence détermine la périodicité saisonnière (12 en mensuel, 4 en trimestriel, 1 en annuel), et cette périodicité entre dans presque tout ce qui suit : la décomposition, le test de saisonnalité, la différenciation saisonnière D, les ordres P et Q d'un SARIMA, la naïve saisonnière qui sert de référence.

Elle a aussi un effet moins visible sur la puissance des tests. À nombre d'observations égal, une série annuelle couvre beaucoup plus d'années qu'une série mensuelle : les tests de racine unitaire, dont la puissance dépend de la période couverte plus que du nombre de points, y sont donc plus informatifs. Inversement, 60 observations mensuelles ne font que cinq ans, trop peu pour estimer un profil saisonnier stable.

Une série annuelle n'a pas de saisonnalité par construction : les volets qui la concernent sont sans objet, et l'application les signale plutôt que de produire un test vide.

Enfin, agréger (passer du mensuel au trimestriel) lisse la série et peut faire disparaître une dynamique réelle. C'est un choix méthodologique, pas un détail de mise en forme.",
    sources_fr = "Hyndman & Athanasopoulos, FPP3, ch. 2 ; Enders, Applied Econometric Time Series.",
    note_en = "Profoundly. Frequency determines the seasonal periodicity (12 monthly, 4 quarterly, 1 annual), and that periodicity feeds into almost everything that follows: decomposition, the seasonality test, seasonal differencing D, the P and Q orders of a SARIMA, the seasonal naive used as a benchmark.

It also has a less visible effect on test power. For an equal number of observations, an annual series covers far more years than a monthly one: unit-root tests, whose power depends more on the period covered than on the number of points, are therefore more informative there. Conversely, 60 monthly observations only make five years, too few to estimate a stable seasonal profile.

An annual series has no seasonality by construction: the panels concerned with it are moot, and the application flags them as such rather than producing an empty test.

Finally, aggregating (moving from monthly to quarterly) smooths the series and can make real dynamics disappear. This is a methodological choice, not a formatting detail.",
    sources_en = "Hyndman & Athanasopoulos, FPP3, ch. 2; Enders, Applied Econometric Time Series."
  )
)

# ==============================================================================
# ÉTAPE 2 — EXPLORATION
# ==============================================================================
AQ_EXPLORE <- list(

  list(
    id = "explore_pourquoi_pas_moments",
    step = "explore",
    label = function(ctx) trv("Pourquoi la moyenne et la variance ne sont-elles pas affichées ici ?",
                              "Why aren't the mean and variance shown here?"),
    applies = function(ctx) TRUE,
    facts = function(sid, ctx) list(
      .aq_fact(trv("Verdict de stationnarité à ce stade", "Stationarity verdict at this stage"),
               trv("pas encore établi (il est posé à l'étape 4)", "not yet established (it is reached at step 4)")),
      .aq_fact(trv("Où les moments apparaissent", "Where the moments appear"),
               trv("étape 4, volet ⑥, après validation de la stationnarité",
                   "step 4, panel 6, after stationarity is validated"))),
    note_fr = "C'est un choix délibéré de cette application, et c'est sans doute son parti pris le plus important.

La moyenne d'une série non stationnaire n'a pas d'interprétation : elle dépend du temps. Calculer « la » moyenne d'une série à tendance croissante revient à moyenner des grandeurs qui ne mesurent pas la même chose : le résultat est un nombre qui n'est la moyenne de rien. Il ne décrit ni le début, ni la fin, ni un niveau vers lequel la série reviendrait. Même chose pour la variance, l'asymétrie et l'aplatissement.

Pire : afficher ce nombre l'installe dans le raisonnement. On se met à comparer des moyennes entre séries, ou à s'étonner d'un écart-type « élevé » qui ne reflète que la tendance.

L'exploration produit donc une carte d'identité (repères qui ne supposent rien : début, fin, amplitude, trous) plutôt que des moments. Les moments réapparaissent à l'étape 4, une fois la série rendue stationnaire, et ils décrivent alors quelque chose de réel, car la stationnarité est exactement l'hypothèse qui rend une moyenne constante dans le temps.

Autrement dit, l'ordre n'est pas cosmétique : c'est la stationnarité qui donne un sens aux moments, pas l'inverse.",
    sources_fr = "Enders, Applied Econometric Time Series, ch. 2 ; Hamilton, Time Series Analysis.",
    note_en = "This is a deliberate choice of this application, and arguably its most important stance.

The mean of a non-stationary series has no interpretation: it depends on time. Computing \"the\" mean of a series with a growing trend amounts to averaging quantities that do not measure the same thing: the result is a number that is the mean of nothing. It describes neither the start, nor the end, nor a level the series would return to. The same holds for the variance, skewness and kurtosis.

Worse: displaying this number installs it in the reasoning. One starts comparing means across series, or getting surprised by a \"high\" standard deviation that only reflects the trend.

Exploration therefore produces an identity card (landmarks that assume nothing: start, end, range, gaps) rather than moments. The moments reappear at step 4, once the series has been made stationary, and only then do they describe something real, because stationarity is exactly the assumption that makes a mean constant over time.

In other words, the order is not cosmetic: it is stationarity that gives the moments meaning, not the other way around.",
    sources_en = "Enders, Applied Econometric Time Series, ch. 2; Hamilton, Time Series Analysis."
  ),

  list(
    id = "explore_transformation",
    step = "explore",
    label = function(ctx) {
      s <- .aq_first_series(ctx)
      if (identical(.aq_transform_reco(ctx, s), "log"))
        trv("Pourquoi une transformation logarithmique est-elle recommandée ?",
            "Why is a logarithmic transformation recommended?")
      else trv("Faut-il transformer ma série (log, Box-Cox) ?",
               "Should I transform my series (log, Box-Cox)?")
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
          sprintf(trv("Recommandation (%s)", "Recommendation (%s)"), lbl),
          if (is.null(tr$lambda) || is.na(suppressWarnings(as.numeric(tr$lambda)))) m
          else sprintf(trv("%s (lambda de Guerrero = %s)", "%s (Guerrero lambda = %s)"), m, .aq_num(tr$lambda, 3)))
        j <- .aq_chr(tr$justification_fr, "")
        if (nzchar(j)) out[[length(out) + 1L]] <- .aq_fact(sprintf(trv("Motif (%s)", "Rationale (%s)"), lbl), j)
        nat <- .aq_seasonality_shape(ctx, s)
        if (nzchar(nat)) out[[length(out) + 1L]] <- .aq_fact(
          sprintf(trv("Nature de la saisonnalité (%s)", "Seasonality nature (%s)"), lbl), nat)
      }
      out
    },
    note_fr = "La question n'est pas esthétique : la plupart des modèles supposent une variance constante (homoscédasticité). Si l'amplitude des oscillations grandit avec le niveau de la série (le cas classique d'une saisonnalité multiplicative), cette hypothèse est violée, et les intervalles de prévision seront trop étroits en fin de série et trop larges au début.

Le logarithme transforme un schéma multiplicatif en schéma additif : une variation de 10 % devient un écart constant, quel que soit le niveau. C'est ce qui stabilise la variance. Box-Cox généralise avec un paramètre λ estimé (méthode de Guerrero) ; λ ≈ 0 correspond au logarithme, λ = 1 à aucune transformation.

Cette application recommande le logarithme dès que λ est proche de 0 (seuil retenu : 0,30), parce qu'un log se lit et se communique (les coefficients s'interprètent en pourcentages) là où un λ = -0,29 ne veut rien dire pour un lecteur.

Deux contraintes. Le log exige des valeurs strictement positives : sur des données pouvant être nulles ou négatives, l'application refuse et propose un décalage. Et la transformation doit être INVERSÉE pour revenir à l'échelle d'origine au moment de prévoir, ce que l'étape 7 fait automatiquement, en simulant quand une simple inversion des bornes serait fausse.",
    sources_fr = "Box & Cox (1964) ; Guerrero (1993) ; Hyndman & Athanasopoulos, FPP3, ch. 3.",
    note_en = "The question is not about aesthetics: most models assume constant variance (homoskedasticity). If the amplitude of the oscillations grows with the series' level (the classic case of multiplicative seasonality), that assumption is violated, and the forecast intervals will be too narrow at the end of the series and too wide at the start.

The logarithm turns a multiplicative pattern into an additive one: a 10% change becomes a constant gap, whatever the level. That is what stabilizes the variance. Box-Cox generalizes this with an estimated parameter λ (Guerrero method); λ ≈ 0 corresponds to the logarithm, λ = 1 to no transformation.

This application recommends the logarithm as soon as λ is close to 0 (threshold used: 0.30), because a log is easy to read and communicate (coefficients are interpreted as percentages), whereas a λ = -0.29 means nothing to a reader.

Two constraints. The log requires strictly positive values: on data that can be zero or negative, the application refuses and offers a shift instead. And the transformation must be INVERTED to return to the original scale at forecast time, which step 7 does automatically, simulating whenever a plain inversion of the bounds would be wrong.",
    sources_en = "Box & Cox (1964); Guerrero (1993); Hyndman & Athanasopoulos, FPP3, ch. 3."
  ),

  list(
    id = "explore_lire_acf",
    step = "explore",
    label = function(ctx) trv("Comment lire l'autocorrélogramme (ACF) de ma série ?",
                              "How do I read my series' autocorrelation plot (ACF)?"),
    applies = function(ctx) any(vapply(ctx$exploration %||% list(),
                                       function(e) length(e$acf_readings %||% list()) > 0, logical(1))),
    facts = function(sid, ctx) {
      out <- list()
      for (s in names(ctx$exploration %||% list())) {
        rd <- (ctx$exploration[[s]] %||% list())$acf_readings %||% list()
        for (r in rd) out[[length(out) + 1L]] <- .aq_fact(
          sprintf(trv("Lecture (%s)", "Reading (%s)"), .aq_series_label(ctx, s)), .aq_chr(r))
      }
      out
    },
    note_fr = "L'ACF mesure la corrélation entre la série et elle-même décalée de k périodes. Trois signatures suffisent à l'essentiel.

Une décroissance TRÈS LENTE, presque linéaire, signale une série non stationnaire : le passé lointain reste corrélé au présent parce qu'une tendance ou une racine unitaire les lie tous les deux. Ce n'est pas un diagnostic de racine unitaire : c'est un indice qui appelle un test formel à l'étape 4.

Des PICS aux multiples de la période (12, 24, 36 en mensuel) signalent une saisonnalité.

Une décroissance RAPIDE vers zéro indique une série déjà stationnaire, dont la mémoire est courte.

Deux prudences. À ce stade, l'ACF est calculée sur une série non stationnaire : elle décrit ce que l'on voit, pas les propriétés d'un processus stable ; c'est pourquoi l'ACF qui sert à IDENTIFIER les ordres (p, q) est celle de l'étape 4, calculée après stationnarisation. Et les bandes de confiance supposent un bruit blanc : sur une série autocorrélée, elles sont trop étroites, donc plus de pics « sortent » qu'il n'y a de structure réelle.",
    sources_fr = "Box & Jenkins, Time Series Analysis ; Hyndman & Athanasopoulos, FPP3, ch. 2 et 9.",
    note_en = "The ACF measures the correlation between the series and itself shifted by k periods. Three signatures cover the essentials.

A VERY SLOW, nearly linear decay signals a non-stationary series: the distant past stays correlated with the present because a trend or a unit root links them both. This is not a unit-root diagnostic: it is a clue that calls for a formal test at step 4.

PEAKS at multiples of the period (12, 24, 36 monthly) signal seasonality.

A FAST decay toward zero indicates an already-stationary series with short memory.

Two caveats. At this stage, the ACF is computed on a non-stationary series: it describes what is seen, not the properties of a stable process; that is why the ACF used to IDENTIFY the orders (p, q) is the one from step 4, computed after stationarization. And the confidence bands assume white noise: on an autocorrelated series, they are too narrow, so more peaks \"stick out\" than there is real structure.",
    sources_en = "Box & Jenkins, Time Series Analysis; Hyndman & Athanasopoulos, FPP3, ch. 2 and 9."
  ),

  list(
    id = "explore_anomalies_candidates",
    step = "explore",
    label = function(ctx) trv("Pourquoi les anomalies détectées sont-elles seulement « candidates » ?",
                              "Why are detected anomalies only \"candidates\"?"),
    applies = function(ctx) !is.null((ctx$anomalies %||% list())$scan),
    facts = function(sid, ctx) {
      sc <- (ctx$anomalies %||% list())$scan %||% list()
      list(
        .aq_fact(trv("Atypiques candidats repérés", "Candidate outliers flagged"), sprintf("%d", length(sc$outliers %||% list()))),
        .aq_fact(trv("Ruptures candidates repérées", "Candidate breaks flagged"), sprintf("%d", length(sc$breaks %||% list()))),
        .aq_fact(trv("Statut à ce stade", "Status at this stage"),
                 trv("aucun verdict : l'exploration observe et ne modifie rien",
                     "no verdict: exploration observes and changes nothing")))
    },
    note_fr = "Parce qu'un balayage automatique ne peut pas trancher, et que prétendre le contraire ferait plus de dégâts que de service.

Le balayage repère des points dont le résidu s'écarte beaucoup de la décomposition (au-delà de 3 fois l'écart interquartile). Mais un tel point peut être trois choses très différentes : une erreur de saisie, un événement réel et légitime (une crise, une grève, un changement de politique), ou simplement la queue d'une distribution un peu épaisse. Aucune statistique ne distingue ces cas : seule la connaissance du domaine le peut. C'est vous qui savez ce qui s'est passé à cette date.

Pour les ruptures, la raison est plus technique et plus profonde : une rupture non prise en compte fait conclure à tort à une racine unitaire (Perron, 1989), et symétriquement une racine unitaire peut engendrer des ruptures fictives (Nunes, Kuan & Newbold, 1995). Les deux questions ne peuvent donc pas être tranchées séparément. C'est pourquoi cette application DIFFÈRE volontairement le verdict des ruptures jusqu'à l'étape 4, où il est rendu conjointement avec celui de la racine unitaire, en comparant un test standard et un test à rupture (Zivot-Andrews).

Une anomalie candidate est une question posée, pas une réponse.",
    sources_fr = "Chen & Liu (1993) ; Perron (1989) ; Nunes, Kuan & Newbold (1995).",
    note_en = "Because an automatic scan cannot decide, and pretending otherwise would do more harm than good.

The scan flags points whose residual deviates a lot from the decomposition (beyond 3 times the interquartile range). But such a point can be three very different things: a data-entry error, a real and legitimate event (a crisis, a strike, a policy change), or simply the tail of a somewhat thick distribution. No statistic distinguishes these cases: only domain knowledge can. You are the one who knows what happened on that date.

For breaks, the reason is more technical and deeper: an unaccounted break wrongly leads to concluding there is a unit root (Perron, 1989), and symmetrically a unit root can generate spurious breaks (Nunes, Kuan & Newbold, 1995). The two questions cannot therefore be settled separately. That is why this application deliberately DEFERS the verdict on breaks until step 4, where it is delivered jointly with the unit-root verdict, comparing a standard test and a break test (Zivot-Andrews).

A candidate anomaly is a question raised, not an answer.",
    sources_en = "Chen & Liu (1993); Perron (1989); Nunes, Kuan & Newbold (1995)."
  )
)

# ==============================================================================
# ÉTAPE 3 — PRÉPARATION
# ==============================================================================
AQ_PREPARE <- list(

  list(
    id = "prep_outlier_supprimer_ou_garder",
    step = "prepare",
    label = function(ctx) trv("Faut-il supprimer un point atypique ou le garder avec une indicatrice ?",
                              "Should I remove an outlier or keep it with an indicator?"),
    applies = function(ctx) length((ctx$anomalies %||% list())$outliers %||% list()) > 0 ||
                            length(((ctx$anomalies %||% list())$scan %||% list())$outliers %||% list()) > 0,
    facts = function(sid, ctx) {
      outs <- (ctx$anomalies %||% list())$outliers %||% list()
      out <- list(.aq_fact(trv("Atypiques traités", "Outliers treated"), sprintf("%d", length(outs))))
      for (o in outs) out[[length(out) + 1L]] <- .aq_fact(
        sprintf("%s (%s)", .aq_series_label(ctx, .aq_chr(o$series)), .aq_chr(o$date)),
        sprintf(trv("type %s · %s", "type %s · %s"), .aq_chr(o$type),
                .aq_chr(o$treatment_fr %||% o$treatment, trv("non traité", "not treated"))))
      out
    },
    note_fr = "Trois options, et le choix dépend de ce qu'EST le point, pas de sa taille.

Si c'est une ERREUR de mesure (saisie, unité, doublon), corrigez ou imputez : la valeur ne mesure rien de réel, la garder revient à modéliser un bug.

Si c'est un ÉVÉNEMENT RÉEL (un confinement, une crise, une réforme), ne le supprimez pas. Il fait partie de l'histoire de la série, et l'effacer revient à raconter un passé qui n'a pas eu lieu : le modèle apprendra alors un monde plus calme que le vrai, et ses intervalles de prévision seront trop étroits. La bonne réponse est une INDICATRICE : une variable binaire qui absorbe l'effet à cette date. Le modèle « sait » alors qu'il s'est passé quelque chose d'exceptionnel, sans que cet événement contamine l'estimation des paramètres ordinaires.

Si c'est du BRUIT ordinaire, ne faites rien. Une distribution à queues épaisses produit naturellement des valeurs extrêmes ; les traiter toutes revient à fabriquer une série artificiellement lisse, donc artificiellement prévisible.

Cette application détecte les atypiques par la méthode de Chen & Liu, qui estime CONJOINTEMENT un ARIMA et les effets (AO ponctuel, LS changement de niveau, TC transitoire, IO innovationnel). Le type détecté est en soi une information : un LS n'est pas un point aberrant, c'est le signe d'un changement de régime, et l'application en fait d'ailleurs un candidat de rupture pour l'étape suivante.",
    sources_fr = "Chen & Liu (1993), Journal of the American Statistical Association.",
    note_en = "Three options, and the choice depends on what the point IS, not on its size.

If it is a measurement ERROR (data entry, unit, duplicate), correct or impute it: the value measures nothing real, and keeping it amounts to modelling a bug.

If it is a REAL EVENT (a lockdown, a crisis, a reform), do not remove it. It is part of the series' history, and erasing it amounts to telling a past that did not happen: the model would then learn a calmer world than the real one, and its forecast intervals would be too narrow. The right answer is an INDICATOR: a binary variable that absorbs the effect at that date. The model then \"knows\" something exceptional happened, without that event contaminating the estimation of the ordinary parameters.

If it is ordinary NOISE, do nothing. A thick-tailed distribution naturally produces extreme values; treating all of them amounts to manufacturing an artificially smooth, hence artificially predictable, series.

This application detects outliers with the Chen & Liu method, which jointly estimates an ARIMA and the effects (pointwise AO, level-shift LS, transient TC, innovational IO). The detected type is itself informative: an LS is not an outlier, it is the sign of a regime change, and the application in fact turns it into a break candidate for the next step.",
    sources_en = "Chen & Liu (1993), Journal of the American Statistical Association."
  ),

  list(
    id = "prep_imputation",
    step = "prepare",
    label = function(ctx) trv("Quelle méthode d'imputation choisir pour mes valeurs manquantes ?",
                              "Which imputation method should I choose for my missing values?"),
    applies = function(ctx) as.integer((ctx$prepare$summary %||% list())$n_imputations %||% 0) > 0 ||
                            as.integer(ctx$meta$n_missing %||% 0) > 0,
    facts = function(sid, ctx) list(
      .aq_fact(trv("Valeurs manquantes à l'import", "Missing values at import"), .aq_num(ctx$meta$n_missing %||% 0, 6)),
      .aq_fact(trv("Imputations effectuées", "Imputations performed"),
               .aq_num((ctx$prepare$summary %||% list())$n_imputations %||% 0, 6)),
      .aq_fact(trv("Observations totales", "Total observations"), .aq_num(ctx$meta$n_obs, 6))),
    note_fr = "D'abord un principe : sur une série temporelle, on n'efface pas une observation manquante. Supprimer la ligne décalerait tout ce qui suit et détruirait le calendrier : l'ordre et l'espacement sont l'information même.

Le choix de la méthode dépend de la structure de la série. Sur une série sans saisonnalité et à trou court, une interpolation linéaire suffit et ne prétend rien de plus que ce qu'elle fait. Sur une série saisonnière, une interpolation linéaire est franchement mauvaise : elle traverse le motif saisonnier en ligne droite et fabrique un creux ou une bosse artificiels : il faut alors une méthode qui tienne compte de la saisonnalité (imputation après désaisonnalisation, ou lissage de Kalman sur un modèle structurel). Le report de la dernière valeur (LOCF) est le dernier recours : il crée des paliers plats que les tests de racine unitaire lisent comme de la persistance.

Une prudence enfin, et elle vaut pour toutes les méthodes : une valeur imputée n'est pas une observation. C'est une prédiction du modèle d'imputation, sans son incertitude. Elle réduit donc la variabilité apparente de la série et la rend plus lisse, donc plus prévisible, qu'elle ne l'est réellement. C'est pour cela que le rapport de l'étape 9 mentionne systématiquement le nombre d'imputations dans ses limites. Si les trous sont nombreux ou groupés, la question à se poser n'est plus « quelle méthode ? » mais « cette série est-elle exploitable ? ».",
    sources_fr = "Moritz & Bartz-Beielstein (2017), imputeTS ; Hyndman & Athanasopoulos, FPP3.",
    note_en = "First a principle: on a time series, a missing observation is not erased. Dropping the row would shift everything that follows and destroy the calendar: order and spacing ARE the information.

The choice of method depends on the series' structure. On a non-seasonal series with a short gap, linear interpolation is enough and claims nothing more than what it does. On a seasonal series, linear interpolation is frankly bad: it crosses the seasonal pattern in a straight line and creates an artificial dip or bump; a method that accounts for seasonality is then needed (imputation after deseasonalizing, or Kalman smoothing on a structural model). Carrying the last value forward (LOCF) is the last resort: it creates flat plateaus that unit-root tests read as persistence.

One caveat, finally, valid for every method: an imputed value is not an observation. It is a prediction from the imputation model, without its uncertainty. It therefore reduces the series' apparent variability and makes it smoother, hence more predictable, than it really is. That is why the step-9 report systematically mentions the number of imputations among its limitations. If the gaps are numerous or clustered, the question is no longer \"which method?\" but \"is this series usable at all?\"",
    sources_en = "Moritz & Bartz-Beielstein (2017), imputeTS; Hyndman & Athanasopoulos, FPP3."
  ),

  list(
    id = "prep_ordre_operations",
    step = "prepare",
    label = function(ctx) trv("Pourquoi cet ordre : transformation avant atypiques et ruptures ?",
                              "Why this order: transformation before outliers and breaks?"),
    applies = function(ctx) TRUE,
    facts = function(sid, ctx) {
      su <- ctx$prepare$summary %||% list()
      list(
        .aq_fact(trv("Transformations appliquées", "Transformations applied"), .aq_num(su$n_transforms %||% 0, 6)),
        .aq_fact(trv("Atypiques traités", "Outliers treated"), .aq_num(su$n_outliers %||% 0, 6)),
        .aq_fact(trv("Ruptures candidates", "Candidate breaks"), .aq_num(su$n_breaks_candidates %||% 0, 6)))
    },
    note_fr = "L'ordre est contraint, et chaque contrainte a une raison précise.

La transformation vient AVANT la détection des atypiques parce qu'une variance qui croît avec le niveau fabrique de faux atypiques : en fin de série, où l'amplitude est grande, des points parfaitement normaux dépassent un seuil calibré sur le début. Stabilisez la variance d'abord, et ces faux positifs disparaissent d'eux-mêmes.

Elle vient AVANT la détection des ruptures pour une raison voisine : une tendance non linéaire (exponentielle, par exemple) est très bien approchée par deux droites séparées par une « rupture » qui n'existe pas. Linéariser en passant au log évite d'inventer cette rupture.

Le traitement des manquants vient AVANT la transformation parce que Box-Cox exige des valeurs positives et que le λ de Guerrero s'estime mal sur une série trouée.

Enfin les ruptures viennent en DERNIER de la préparation, et leur verdict est même différé à l'étape suivante : rupture et racine unitaire s'expliquent mutuellement, on ne peut trancher l'une sans l'autre.

Cet ordre n'est donc pas une préférence de présentation : le violer produit des diagnostics faux, pas seulement moins jolis.",
    sources_fr = "Guerrero (1993) ; Perron (1989) ; Nunes, Kuan & Newbold (1995).",
    note_en = "The order is constrained, and each constraint has a precise reason.

The transformation comes BEFORE outlier detection because a variance that grows with the level manufactures false outliers: late in the series, where the amplitude is large, perfectly normal points exceed a threshold calibrated on the start. Stabilize the variance first, and these false positives disappear on their own.

It comes BEFORE break detection for a related reason: a non-linear trend (exponential, for instance) is very well approximated by two straight lines separated by a \"break\" that does not exist. Linearizing with a log transform avoids inventing that break.

Handling missing values comes BEFORE the transformation because Box-Cox requires positive values and Guerrero's λ is poorly estimated on a series with gaps.

Finally, breaks come LAST in preparation, and their verdict is even deferred to the next step: a break and a unit root explain each other, and one cannot be settled without the other.

This order is therefore not a presentation preference: violating it produces diagnostics that are wrong, not merely less tidy.",
    sources_en = "Guerrero (1993); Perron (1989); Nunes, Kuan & Newbold (1995)."
  ),

  list(
    id = "prep_indicatrice_effet",
    step = "prepare",
    label = function(ctx) trv("Que fait exactement une indicatrice dans le modèle ?",
                              "What exactly does an indicator do in the model?"),
    applies = function(ctx) length((ctx$anomalies %||% list())$outliers %||% list()) > 0 ||
                            length((ctx$anomalies %||% list())$breaks %||% list()) > 0,
    facts = function(sid, ctx) {
      brk <- Filter(function(b) identical(.aq_chr(b$verdict, ""), "confirmée"),
                    (ctx$anomalies %||% list())$breaks %||% list())
      list(
        .aq_fact(trv("Atypiques disponibles comme indicatrices", "Outliers available as indicators"),
                 sprintf("%d", length((ctx$anomalies %||% list())$outliers %||% list()))),
        .aq_fact(trv("Ruptures confirmées disponibles comme indicatrices", "Confirmed breaks available as indicators"),
                 sprintf("%d", length(brk))))
    },
    note_fr = "Une indicatrice est une colonne de zéros avec un (ou plusieurs) un. Elle entre dans le modèle comme n'importe quelle variable explicative, et son coefficient mesure l'effet de l'événement.

Sa forme encode ce qu'on croit être arrivé, et c'est là que se joue la modélisation. Un 1 sur une seule date dit « ce mois-là a été exceptionnel, puis tout est revenu comme avant » : c'est un choc ponctuel. Un 0 avant une date et 1 après dit « à partir de ce moment, le niveau a changé durablement » : c'est un changement de niveau, la forme adaptée à une rupture confirmée. Une décroissance géométrique dit « le choc s'est estompé progressivement ».

L'intérêt est double. Le coefficient devient une ESTIMATION chiffrée de l'événement : combien a coûté la crise, en unités de la série. Et surtout, l'événement cesse de contaminer le reste : sans indicatrice, un choc violent tire les paramètres AR et MA vers des valeurs qui décrivent mal les périodes normales, et gonfle la variance résiduelle, donc les intervalles de prévision.

La contrepartie à connaître : une indicatrice est estimée sur le passé et vaut zéro dans le futur. Elle nettoie l'estimation, elle ne prédit pas le prochain choc.",
    sources_fr = "Chen & Liu (1993) ; Enders, Applied Econometric Time Series, ch. 3.",
    note_en = "An indicator is a column of zeros with one (or more) ones. It enters the model like any other explanatory variable, and its coefficient measures the effect of the event.

Its shape encodes what is believed to have happened, and that is where the modelling choice matters. A single 1 on one date says \"that month was exceptional, then everything went back to normal\": a pointwise shock. A 0 before a date and 1 after says \"from that point on, the level changed durably\": a level shift, the shape suited to a confirmed break. A geometric decay says \"the shock faded progressively\".

The benefit is twofold. The coefficient becomes a NUMERIC ESTIMATE of the event: how much the crisis cost, in the series' units. And, more importantly, the event stops contaminating the rest: without an indicator, a violent shock pulls the AR and MA parameters toward values that poorly describe normal periods, and inflates the residual variance, hence the forecast intervals.

The trade-off to know: an indicator is estimated on the past and equals zero in the future. It cleans up the estimation; it does not predict the next shock.",
    sources_en = "Chen & Liu (1993); Enders, Applied Econometric Time Series, ch. 3."
  )
)
