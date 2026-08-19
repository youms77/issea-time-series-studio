# ==============================================================================
# ISSEA Time Series Studio — Analysis Context (mémoire d'analyse)
# ------------------------------------------------------------------------------
# Liste R nommée par session, source de vérité du parcours. Structure :
#   meta            : {dataset_name, frequency, n_obs, n_series, test_h, ...}
#   series          : {nom -> {unit, start, end, ...}}
#   anomalies       : {missing:[], outliers:[], breaks:[]}
#   transformations : [ {series, type, params, at} ]
#   stationarity    : {verdict, verdict_fr, tests:[], assumed}
#   models          : [ {id, family, spec, multivariate, at} ]
#   dynamics        : {irf, fevd, granger, scenarios:[], order_fr, ...}  (étape 8)
#   decisions       : [ {step, text_fr, at} ]
#   steps_visited   : c("import", "explore", ...)  (marque le passage)
#
# Les états des 9 étapes (locked/available/in_progress/done) sont DÉRIVÉS de ce
# contexte par journey_states(), selon les règles TS-002 §1.
# ==============================================================================

STEP_ORDER <- c("import", "explore", "prepare", "stationarity",
                "econometrics", "ml", "forecast", "dynamics", "report")

#' Contexte vierge.
empty_context <- function() {
  list(
    meta = list(),
    series = list(),
    anomalies = list(missing = list(), outliers = list(), breaks = list()),
    exploration = list(),   # par série : diagnostics d'exploration (volets ②→⑤)
    transformations = list(),
    stationarity = list(),
    models = list(),
    evaluation = list(),    # étape 7 : classement figé sur le test réservé
    forecast = list(),      # étape 7 : prévision du futur retenue
    dynamics = list(scenarios = list()),   # étape 8 : IRF/FEVD/Granger/scénarios
    decisions = list(),
    steps_visited = character(0)
  )
}

#' Lit le contexte d'une session (le crée s'il n'existe pas encore).
ctx_get <- function(sid) {
  ctx <- store_get(sid, "context")
  if (is.null(ctx)) ctx <- empty_context()
  ctx
}

#' Écrit une valeur à un chemin du contexte (path = vecteur de noms).
ctx_set <- function(sid, path, value) {
  ctx <- ctx_get(sid)
  ctx <- modifyList(ctx, path_to_list(path, value))
  store_set(sid, "context", ctx)
}

#' Ajoute un élément à une liste du contexte (ex. anomalies$breaks).
ctx_append <- function(sid, path, value) {
  ctx <- ctx_get(sid)
  target <- ctx
  for (p in path) target <- target[[p]]
  if (is.null(target)) target <- list()
  target[[length(target) + 1L]] <- value
  # Réaffectation récursive DIRECTE du chemin. On n'utilise pas modifyList() ici :
  # celui-ci fusionne récursivement et IGNORE les éléments non nommés — or ajouter
  # un élément à une liste-tableau (decisions, transformations, anomalies…) crée
  # justement un élément sans nom, que modifyList() perdrait silencieusement. Les
  # niveaux intermédiaires du chemin existent toujours (créés par empty_context()).
  ctx[[path]] <- target
  store_set(sid, "context", ctx)
}

#' Remplace INTÉGRALEMENT la valeur à un chemin (réaffectation directe, PAS de
#' fusion). Nécessaire pour réécrire un tableau du contexte (ex. anomalies$breaks
#' dont on retranche/modifie des éléments) : ctx_set() s'appuie sur modifyList(),
#' qui fusionne récursivement et IGNORE les éléments non nommés — il laisserait donc
#' un tableau inchangé (même piège que ctx_append, cf. commentaire ci-dessus). Ici
#' `ctx[[path]] <- value` fait l'affectation récursive indexée que l'on veut.
ctx_replace <- function(sid, path, value) {
  ctx <- ctx_get(sid)
  ctx[[path]] <- value
  store_set(sid, "context", ctx)
}

#' Journalise une décision utilisateur (horodatée, en français).
ctx_log_decision <- function(sid, step, text_fr) {
  ctx_append(sid, "decisions",
             list(step = step, text_fr = text_fr,
                  at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S")))
}

#' Marque une étape comme visitée.
ctx_mark_visited <- function(sid, step) {
  ctx <- ctx_get(sid)
  ctx$steps_visited <- union(ctx$steps_visited, step)
  store_set(sid, "context", ctx)
}

# Aide interne : construit une liste imbriquée path -> value pour modifyList.
path_to_list <- function(path, value) {
  out <- value
  for (p in rev(path)) {
    tmp <- list()
    tmp[[p]] <- out
    out <- tmp
  }
  out
}

# ------------------------------------------------------------------------------
# Invalidation en cascade : modifier une étape amont vide les sections des
# étapes AVAL et renvoie (en français) la liste de ce qui a été invalidé.
# ------------------------------------------------------------------------------
ctx_invalidate_downstream <- function(sid, from_step) {
  idx <- match(from_step, STEP_ORDER)
  if (is.na(idx)) return(character(0))
  downstream <- STEP_ORDER[STEP_ORDER > ""][seq_along(STEP_ORDER) > idx]

  ctx <- ctx_get(sid)
  invalidated <- character(0)

  # Sections rattachées à chaque étape aval
  # L'exploration écrit un diagnostic PAR SÉRIE (transform_recommendation,
  # seasonality_*, lectures d'ACF). Il décrit le train : dès que celui-ci change
  # (nouvel import, autre découpage du test), il ne décrit plus rien. Il n'était
  # cité nulle part ici, donc les diagnostics d'anciennes séries survivaient et
  # étaient relus par la Synthèse ⑥, le rapport (P9) et les banques de l'IA.
  if ("explore" %in% downstream && length(ctx$exploration) > 0) {
    ctx$exploration <- list()
    invalidated <- c(invalidated, "Exploration : diagnostics par série effacés")
  }
  # `anomalies$scan` (balayage de l'exploration) n'entrait pas dans la condition :
  # un scan seul, sans transformation ni atypique décidé, échappait à l'effacement.
  if ("prepare" %in% downstream &&
      (length(ctx$transformations) > 0 || !is.null(ctx$anomalies$scan) ||
       length(ctx$anomalies$missing) > 0 ||
       length(ctx$anomalies$outliers) > 0 || length(ctx$anomalies$breaks) > 0)) {
    ctx$transformations <- list()
    ctx$anomalies <- list(missing = list(), outliers = list(), breaks = list())
    invalidated <- c(invalidated, "Préparation : anomalies et transformations effacées")
  }
  if ("stationarity" %in% downstream && length(ctx$stationarity) > 0) {
    ctx$stationarity <- list()
    invalidated <- c(invalidated, "Stationnarisation : verdict et tests effacés")
  }
  if (any(c("econometrics", "ml") %in% downstream) && length(ctx$models) > 0) {
    ctx$models <- list()
    invalidated <- c(invalidated, "Modélisation : modèles estimés effacés")
  }
  # L'évaluation et la prévision sont ENTIÈREMENT adossées à des runs : leurs
  # `run_id` ne désignent plus rien dès que les modèles tombent, et le classement
  # décrirait des modèles qui n'existent plus. Tant que rien ne les relisait le
  # défaut restait invisible ; le rapport (P9), lui, les lit — un classement
  # périmé y deviendrait un chiffre faux présenté comme vrai (règle d'or n° 4).
  if ("forecast" %in% downstream &&
      (length(ctx$evaluation %||% list()) > 0 || length(ctx$forecast %||% list()) > 0)) {
    ctx$evaluation <- list()
    ctx$forecast <- list()
    invalidated <- c(invalidated,
                     "Prévision : évaluation sur le test et prévision du futur effacées")
  }
  # L'analyse dynamique est ENTIÈREMENT dérivée d'un run VAR/VECM : dès que les
  # modèles tombent, ses résultats ne décrivent plus rien d'existant.
  dyn <- ctx$dynamics %||% list()
  if ("dynamics" %in% downstream &&
      (length(dyn$scenarios %||% list()) > 0 || !is.null(dyn$irf) ||
       !is.null(dyn$fevd) || !is.null(dyn$granger))) {
    ctx$dynamics <- list(scenarios = list())
    invalidated <- c(invalidated,
                     "Analyse dynamique : réponses aux impulsions, décomposition de la variance, causalités et scénarios effacés")
  }

  # Les étapes aval ne sont plus « visitées »
  ctx$steps_visited <- setdiff(ctx$steps_visited, downstream)

  store_set(sid, "context", ctx)
  invalidated
}

# ------------------------------------------------------------------------------
# Nouveau JEU DE DONNÉES : remise à zéro de ce qui décrit l'ancien.
# ------------------------------------------------------------------------------
# À distinguer soigneusement de ctx_invalidate_downstream() : celle-ci efface les
# étapes AVAL d'une étape modifiée, et `reserve-test` l'appelle sans réécrire
# `series` ensuite. Effacer la liste des séries là-dedans la ferait donc
# disparaître au premier changement de découpage du test. Ici, au contraire, on
# sait qu'un AUTRE fichier arrive : `series` et `meta` ne décrivent plus rien.
#
# C'est le correctif de fond de la fuite des séries : `ctx_set()` s'appuie sur
# modifyList(), qui FUSIONNE — la liste des séries retenues grossissait donc à
# chaque import (le sid étant conservé côté navigateur), et l'Exploration
# affichait l'union de tous les imports de la session.
ctx_reset_dataset <- function(sid) {
  ctx <- ctx_get(sid)
  had <- length(ctx$series) > 0 || length(ctx$meta) > 0
  ctx$meta <- list()
  ctx$series <- list()
  ctx$exploration <- list()
  store_set(sid, "context", ctx)
  if (had) "Jeu de données : séries retenues et métadonnées de l'import précédent effacées" else character(0)
}

# Clés du magasin de session décrivant le jeu de données CONFIGURÉ (et tout ce
# que les étapes suivantes en ont dérivé). Un fichier déposé puis abandonné avant
# la confirmation du calendrier laissait sinon l'Exploration servir intégralement
# l'ancien jeu, puisque l'upload n'écrit que les clés `import_*`.
DATASET_SESSION_KEYS <- c(
  "series_dates", "series_values", "series_freq", "series_labels", "test_split",
  "prepare_work", "prepared",
  "stationary::*", "prepare_supf::*", "prepare_bp::*",
  "forecast_eval_charts", "forecast_future_charts::*", "dynamics_plot::*"
)

#' Efface du magasin de session tout ce qui dérive du jeu de données configuré.
store_reset_dataset <- function(sid) store_del(sid, DATASET_SESSION_KEYS)

# ------------------------------------------------------------------------------
# APPLICABILITÉ des volets : quels sous-parcours n'ont pas d'objet pour ce jeu.
# ------------------------------------------------------------------------------
# Une seule règle, un seul endroit. Le parcours a été bâti sur des données
# mensuelles ; en fréquence annuelle, quatre volets se contentaient d'afficher un
# refus, chacun avec son propre idiome (available:false, skip:true, status:"na").
# Le frontend avait la donnée (`meta.frequency`) et ne s'en servait jamais pour
# structurer le parcours. Cette fonction est la source unique : le frontend en
# retire les volets à masquer, et le rapport (P9) y lit de quoi écrire « sans
# objet » au lieu d'un « n.d. » muet.
#
# DÉRIVÉE, jamais stockée : une copie dans le contexte pourrait contredire
# `meta.frequency` après une reconfiguration du calendrier.
journey_applicability <- function(sid) {
  ctx <- ctx_get(sid)
  meta <- ctx$meta %||% list()
  freq <- meta$frequency %||% NA_character_
  freq_fr <- meta$frequency_fr %||% NA_character_
  ppy <- if (is.na(freq)) NA_real_ else unname(FREQ_PERIODS_PER_YEAR[[freq]] %||% NA_real_)
  n_series <- suppressWarnings(as.integer(
    meta$n_series %||% length(ctx$series %||% list())))
  if (is.na(n_series)) n_series <- 0L

  na_list <- list()
  add <- function(step, volet, reason_fr) {
    na_list[[length(na_list) + 1L]] <<- list(step = step, volet = volet,
                                             reason_fr = reason_fr)
  }

  # Fréquence annuelle (ou toute fréquence à moins de deux observations par an) :
  # il n'y a pas de cycle intra-annuel à observer. Ce n'est pas une saisonnalité
  # indétectable, c'est une saisonnalité qui n'existe pas par construction.
  if (!is.na(ppy) && ppy < 2) {
    lib <- if (is.na(freq_fr)) "annuelle" else tolower(freq_fr)
    motif_saison <- sprintf(
      paste0("Fréquence %s : une seule observation par an, donc aucun cycle ",
             "intra-annuel à observer. La saisonnalité n'est pas indétectable ",
             "ici, elle n'existe pas par construction."), lib)
    add("explore", "saisonnalite", motif_saison)
    add("stationarity", "saisonnalite", paste0(
      motif_saison, " Il n'y a donc pas de racine unitaire saisonnière à tester ",
      "(HEGY suppose une fréquence infra-annuelle)."))
    add("prepare", "calendrier", sprintf(
      paste0("Fréquence %s : les effets de calendrier (jours ouvrables, année ",
             "bissextile) se mesurent à l'intérieur d'une année. Ils sont sans ",
             "objet sur des données annuelles."), lib))
  }

  list(
    frequency = freq,
    frequency_fr = freq_fr,
    periods_per_year = ppy,
    seasonal_possible = !is.na(ppy) && ppy >= 2,
    n_series = n_series,
    multivariate = n_series >= 2L,
    na = na_list
  )
}

#' Le volet <volet> de l'étape <step> est-il sans objet pour cette session ?
journey_volet_na <- function(sid, step, volet) {
  app <- journey_applicability(sid)
  hit <- Filter(function(x) identical(x$step, step) && identical(x$volet, volet), app$na)
  if (length(hit) == 0) NULL else hit[[1]]$reason_fr
}

# ------------------------------------------------------------------------------
# États des 9 étapes, dérivés du contexte (règles TS-002 §1).
# ------------------------------------------------------------------------------
journey_states <- function(sid) {
  ctx <- ctx_get(sid)
  visited <- ctx$steps_visited
  has_data <- length(ctx$meta) > 0 && !is.null(ctx$meta$n_obs)
  stationarity_done <- isTRUE(ctx$stationarity$done) ||
                       !is.null(ctx$stationarity$verdict) ||
                       isTRUE(ctx$stationarity$assumed)
  n_models <- length(ctx$models)
  # Étape 8 : « ≥ 1 modèle multivarié (VAR/VECM) estimé » (TS-002 §1). Un ARDL/ECM
  # est bien multivarié, mais ne porte NI réponses aux impulsions NI décomposition
  # de variance : il ne déverrouille donc pas l'analyse dynamique.
  has_multivar <- any(vapply(ctx$models, function(m)
    isTRUE(m$multivariate) && (m$model_id %||% "") %in% c("var", "vecm"), logical(1)))

  state_of <- function(id, unlocked, done) {
    if (done) "done" else if (unlocked) "available" else "locked"
  }

  list(
    steps = list(
      list(id = "import",
           state = state_of("import", TRUE, has_data)),
      list(id = "explore",
           state = state_of("explore", has_data, "explore" %in% visited)),
      list(id = "prepare",
           state = state_of("prepare", "explore" %in% visited,
                            "prepare" %in% visited)),
      list(id = "stationarity",
           state = state_of("stationarity", "prepare" %in% visited,
                            stationarity_done)),
      list(id = "econometrics",
           state = state_of("econometrics", stationarity_done,
                            "econometrics" %in% visited && n_models > 0)),
      list(id = "ml",
           state = state_of("ml", stationarity_done, "ml" %in% visited)),
      list(id = "forecast",
           state = state_of("forecast", n_models >= 1,
                            "forecast" %in% visited)),
      list(id = "dynamics",
           state = state_of("dynamics", has_multivar,
                            "dynamics" %in% visited)),
      list(id = "report",
           state = state_of("report", "explore" %in% visited,
                            "report" %in% visited))
    )
  )
}
