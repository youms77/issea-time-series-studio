# ==============================================================================
# ISSEA Time Series Studio — Point d'entrée plumber (port 8000, préfixe /api)
# ------------------------------------------------------------------------------
# Lancement :  Rscript backend/plumber.R
# Swagger    :  http://localhost:8000/__docs__/
# CORS       :  autorisé pour http://localhost:5173 (dev Vite).
# Erreurs    :  { error: true, message_fr: "..." } — messages actionnables en FR.
# ==============================================================================

library(plumber)
# zoo doit être ATTACHÉ (pas seulement installé) : dynlm::dynlm() (P5 ARDL/ECM,
# P7 test aux bornes/prévision) résout `merge.zoo` par dispatch S3 sur le
# search path — un requireNamespace("zoo") seul échoue ("could not find
# function 'merge.zoo'") dès que d'autres paquets (rugarch, vars, xts…) sont
# chargés. Attaché une fois ici, au démarrage du serveur.
library(zoo)

# Dépendances indispensables dès le démarrage. Sans sodium/jose, le serveur
# pouvait démarrer puis renvoyer un HTTP 500 uniquement à la création d'un
# compte, ce qui masquait la cause réelle côté interface.
required_startup_packages <- c("plumber", "zoo", "uuid", "jsonlite", "RSQLite", "sodium", "jose")
missing_startup_packages <- required_startup_packages[
  !vapply(required_startup_packages, requireNamespace, logical(1), quietly = TRUE)
]
if (length(missing_startup_packages) > 0) {
  stop(
    "Packages R requis mais absents : ", paste(missing_startup_packages, collapse = ", "),
    ". Exécutez : Rscript backend/install_packages.R"
  )
}

# Dossier du backend, en ABSOLU (fonctionne quel que soit le cwd de lancement).
# IMPORTANT : plumber change le répertoire de travail vers le dossier du
# fichier de routes pendant le traitement des requêtes (R/routes/). Un
# BACKEND_DIR relatif se re-résoudrait alors au mauvais endroit à chaque appel
# (ex. base SQLite recréée vide sous R/routes/backend/data/…) — d'où l'absolu.
BACKEND_DIR <- {
  configured <- Sys.getenv("TS_BACKEND_DIR", unset = "")
  if (nzchar(configured)) {
    normalizePath(configured, winslash = "/", mustWork = TRUE)
  } else {
    args <- commandArgs(trailingOnly = FALSE)
    file_arg <- grep("^--file=", args, value = TRUE)
    raw <- if (length(file_arg) > 0) dirname(sub("^--file=", "", file_arg[1])) else "backend"
    normalizePath(raw, winslash = "/", mustWork = FALSE)
  }
}

# ---- Chargement minimal du .env (pas de dépendance à un package "dotenv") ------
load_dotenv <- function(path) {
  if (!file.exists(path)) return(invisible(FALSE))
  for (line in readLines(path, warn = FALSE)) {
    line <- trimws(line)
    if (!nzchar(line) || startsWith(line, "#")) next
    kv <- regmatches(line, regexpr("=", line), invert = NA)
    eq <- regexpr("=", line, fixed = TRUE)
    if (eq < 0) next
    key <- trimws(substr(line, 1, eq - 1))
    value <- trimws(substr(line, eq + 1, nchar(line)))
    if (nzchar(key) && Sys.getenv(key) == "") {
      do.call(Sys.setenv, setNames(list(value), key))
    }
  }
  invisible(TRUE)
}
load_dotenv(file.path(BACKEND_DIR, ".env"))

# ---- Secret JWT ------------------------------------------------------------------
TS_ENV <- Sys.getenv("TS_ENV", "development")
TS_JWT_SECRET <- Sys.getenv("TS_JWT_SECRET", "")
if (!nzchar(TS_JWT_SECRET)) {
  if (identical(TS_ENV, "production")) {
    stop("TS_JWT_SECRET est absent : impossible de démarrer en production.")
  }
  TS_JWT_SECRET <- paste0("dev-ephemeral-", uuid::UUIDgenerate())
  message("TS_JWT_SECRET absent : secret de développement généré (les jetons ",
          "existants seront invalidés à chaque redémarrage). Définissez ",
          "TS_JWT_SECRET dans backend/.env pour un secret stable.")
}

source(file.path(BACKEND_DIR, "R", "i18n.R"))
source(file.path(BACKEND_DIR, "R", "i18n_msg_core.R"))
source(file.path(BACKEND_DIR, "R", "i18n_msg_import.R"))
source(file.path(BACKEND_DIR, "R", "i18n_msg_explore.R"))
source(file.path(BACKEND_DIR, "R", "i18n_msg_prepare.R"))
source(file.path(BACKEND_DIR, "R", "i18n_msg_stationarity.R"))
source(file.path(BACKEND_DIR, "R", "i18n_msg_econometrics.R"))
source(file.path(BACKEND_DIR, "R", "i18n_msg_ml.R"))
source(file.path(BACKEND_DIR, "R", "i18n_msg_forecast.R"))
source(file.path(BACKEND_DIR, "R", "i18n_msg_dynamics.R"))
source(file.path(BACKEND_DIR, "R", "i18n_msg_report.R"))
source(file.path(BACKEND_DIR, "R", "i18n_msg_ai.R"))
# Service du frontend compilé (dist/) par le backend lui-même. Inerte tant que
# dist/ n'existe pas : en développement, c'est Vite qui sert l'interface.
source(file.path(BACKEND_DIR, "R", "static_frontend.R"))
source(file.path(BACKEND_DIR, "R", "session_store.R"))
source(file.path(BACKEND_DIR, "R", "serialization.R"))
source(file.path(BACKEND_DIR, "R", "context.R"))
source(file.path(BACKEND_DIR, "R", "gg_theme.R"))
source(file.path(BACKEND_DIR, "R", "db.R"))
source(file.path(BACKEND_DIR, "R", "auth.R"))
source(file.path(BACKEND_DIR, "R", "import_helpers.R"))
source(file.path(BACKEND_DIR, "R", "explore_helpers.R"))
source(file.path(BACKEND_DIR, "R", "explore_plots.R"))
source(file.path(BACKEND_DIR, "R", "prepare_helpers.R"))
source(file.path(BACKEND_DIR, "R", "prepare_plots.R"))
source(file.path(BACKEND_DIR, "R", "stationarity_helpers.R"))
source(file.path(BACKEND_DIR, "R", "stationarity_plots.R"))
# Couche transversale (k series ensemble) : lit le contexte, la copie de travail
# et le cache des series stationnarisees, donc APRES stationarity_helpers.
source(file.path(BACKEND_DIR, "R", "multivariate_helpers.R"))
source(file.path(BACKEND_DIR, "R", "model_registry.R"))
source(file.path(BACKEND_DIR, "R", "recommend.R"))
source(file.path(BACKEND_DIR, "R", "econometrics_helpers.R"))
source(file.path(BACKEND_DIR, "R", "econometrics_plots.R"))
source(file.path(BACKEND_DIR, "R", "ml_registry.R"))
source(file.path(BACKEND_DIR, "R", "ml_helpers.R"))
source(file.path(BACKEND_DIR, "R", "ml_plots.R"))
source(file.path(BACKEND_DIR, "R", "forecast_helpers.R"))
source(file.path(BACKEND_DIR, "R", "forecast_plots.R"))
source(file.path(BACKEND_DIR, "R", "dynamics_helpers.R"))
source(file.path(BACKEND_DIR, "R", "dynamics_plots.R"))
# Rapport (P9) : le modèle lit le contexte, les rendus le traduisent. À sourcer
# APRÈS tous les *_plots.R et *_helpers.R : report_model.R réutilise leurs
# fabriques de graphiques (plot_series, plot_fitted_observed) et dyn_interpretation_scaffold().
source(file.path(BACKEND_DIR, "R", "report_model.R"))
source(file.path(BACKEND_DIR, "R", "report_render_html.R"))
source(file.path(BACKEND_DIR, "R", "report_render_docx.R"))
source(file.path(BACKEND_DIR, "R", "report_render_pdf.R"))
# Assistant IA (P10). La banque de questions se lit en trois fichiers ; ai_helpers.R
# les ASSEMBLE et doit donc être sourcé après. La clé LLM n'est jamais ici : elle
# est lue dans TS_LLM_API_KEY (backend/.env, hors dépôt).
source(file.path(BACKEND_DIR, "R", "ai_client.R"))
source(file.path(BACKEND_DIR, "R", "ai_prompts.R"))
source(file.path(BACKEND_DIR, "R", "ai_question_bank.R"))
source(file.path(BACKEND_DIR, "R", "ai_bank_models.R"))
source(file.path(BACKEND_DIR, "R", "ai_bank_results.R"))
source(file.path(BACKEND_DIR, "R", "ai_helpers.R"))

db_init()
db_seed_demo_user()

# ---- Routeur --------------------------------------------------------------------
# Construit depuis les fichiers annotés (#* @get / @post…) : c'est CE mécanisme
# (et non pr() vide) qui enregistre effectivement les routes. Un routeur par
# étape du parcours (R/routes/*.R), monté sur le routeur principal.
#
# IMPORTANT : pr_mount() ne fait hériter au sous-routeur monté ni le
# sérialiseur ni le gestionnaire d'erreur du routeur parent (seuls les
# filtres, posés plus bas, s'appliquent à l'ensemble puisqu'ils s'exécutent
# avant la délégation). Il faut donc poser sérialiseur + gestion d'erreur sur
# CHAQUE routeur avant le montage, sous peine de voir les erreurs des
# sous-routeurs remonter au client sous la forme brute de plumber au lieu du
# message français attendu.
#
# NOM HÉRITÉ : le champ reste "message_fr" (une centaine de sites de lecture
# côté frontend) mais contient désormais le message dans la langue de la
# requête (tr(), via le filtre "lang" posé plus bas, avant "auth").
error_handler <- function(req, res, err) {
  message("Erreur API [", req$REQUEST_METHOD, " ", req$PATH_INFO, "] : ", conditionMessage(err))
  res$status <- 500
  list(error = TRUE,
       message_fr = tr("internal_error", conditionMessage(err)))
}

pr_core         <- pr(file.path(BACKEND_DIR, "R", "routes", "core.R"))
pr_import       <- pr(file.path(BACKEND_DIR, "R", "routes", "import.R"))
pr_explore      <- pr(file.path(BACKEND_DIR, "R", "routes", "explore.R"))
pr_prepare      <- pr(file.path(BACKEND_DIR, "R", "routes", "prepare.R"))
pr_stationarity <- pr(file.path(BACKEND_DIR, "R", "routes", "stationarity.R"))
pr_econometrics <- pr(file.path(BACKEND_DIR, "R", "routes", "econometrics.R"))
pr_ml           <- pr(file.path(BACKEND_DIR, "R", "routes", "ml.R"))
pr_forecast     <- pr(file.path(BACKEND_DIR, "R", "routes", "forecast.R"))
pr_dynamics     <- pr(file.path(BACKEND_DIR, "R", "routes", "dynamics.R"))
pr_report       <- pr(file.path(BACKEND_DIR, "R", "routes", "report.R"))
pr_ai           <- pr(file.path(BACKEND_DIR, "R", "routes", "ai.R"))

pr_core         <- pr_set_serializer(pr_core, serializer_unboxed_json())
pr_import       <- pr_set_serializer(pr_import, serializer_unboxed_json())
pr_explore      <- pr_set_serializer(pr_explore, serializer_unboxed_json())
pr_prepare      <- pr_set_serializer(pr_prepare, serializer_unboxed_json())
pr_stationarity <- pr_set_serializer(pr_stationarity, serializer_unboxed_json())
pr_econometrics <- pr_set_serializer(pr_econometrics, serializer_unboxed_json())
pr_ml           <- pr_set_serializer(pr_ml, serializer_unboxed_json())
pr_forecast     <- pr_set_serializer(pr_forecast, serializer_unboxed_json())
pr_dynamics     <- pr_set_serializer(pr_dynamics, serializer_unboxed_json())
pr_report       <- pr_set_serializer(pr_report, serializer_unboxed_json())
pr_ai           <- pr_set_serializer(pr_ai, serializer_unboxed_json())
pr_core         <- pr_set_error(pr_core, error_handler)
pr_import       <- pr_set_error(pr_import, error_handler)
pr_explore      <- pr_set_error(pr_explore, error_handler)
pr_prepare      <- pr_set_error(pr_prepare, error_handler)
pr_stationarity <- pr_set_error(pr_stationarity, error_handler)
pr_econometrics <- pr_set_error(pr_econometrics, error_handler)
pr_ml           <- pr_set_error(pr_ml, error_handler)
pr_forecast     <- pr_set_error(pr_forecast, error_handler)
pr_dynamics     <- pr_set_error(pr_dynamics, error_handler)
pr_report       <- pr_set_error(pr_report, error_handler)
pr_ai           <- pr_set_error(pr_ai, error_handler)

# Montage IMBRIQUÉ (tous à "/", annotations absolues). Les mounts plumber sont
# indexés par chemin : deux routeurs montés au même "/" sur le MÊME parent se
# remplaceraient l'un l'autre. On empile donc les routeurs en CHAÎNE (chacun n'a
# alors qu'un seul mount "/") : prepare sous explore, explore sous import, import
# sous core. La délégation cascade core → import → explore → prepare ; chaque
# routeur porte déjà son propre sérialiseur et gestionnaire d'erreur, et les
# filtres (CORS/auth) posés sur le routeur final s'exécutent en amont pour tous.
pr_report       <- pr_mount(pr_report, "/", pr_ai)
pr_dynamics     <- pr_mount(pr_dynamics, "/", pr_report)
pr_forecast     <- pr_mount(pr_forecast, "/", pr_dynamics)
pr_ml           <- pr_mount(pr_ml, "/", pr_forecast)
pr_econometrics <- pr_mount(pr_econometrics, "/", pr_ml)
pr_stationarity <- pr_mount(pr_stationarity, "/", pr_econometrics)
pr_prepare <- pr_mount(pr_prepare, "/", pr_stationarity)
pr_explore <- pr_mount(pr_explore, "/", pr_prepare)
pr_import  <- pr_mount(pr_import, "/", pr_explore)

# Réservation de la place de la doc AVANT le montage attrape-tout ci-dessous.
# plumber essaie les montages dans leur ORDRE D'INSERTION, et celui posé à "/"
# accepte tous les chemins sans jamais rendre la main (pas de forward()). Or
# pr_run() ne monte la doc Swagger (sur "/__docs__/") qu'au démarrage, donc
# APRÈS : sans cette réservation, http://localhost:8000/__docs__/ part dans la
# chaîne des routeurs API et répond « 404 - Resource Not Found ». On insère donc
# d'abord un routeur vide à cette clé ; pr_run() se contentera de remplacer sa
# valeur, et une liste nommée R conserve la position d'une clé réécrite — la doc
# est ainsi testée avant l'attrape-tout. (pr_run() signale ce remplacement par
# « Overwritting existing `/__docs__/` mount » : c'est attendu, pas une erreur.)
pr_core$mount("/__docs__/", pr())

pr <- pr_mount(pr_core, "/", pr_import)

# Frontend compilé : posé en PREMIER filtre, donc AVANT "auth". Un filtre posé
# après refuserait la page d'accueil faute de jeton, c'est-à-dire refuserait
# d'afficher l'écran de connexion. Sans dist/, il se contente de transmettre.
pr <- pr_filter(pr, "frontend", sf_frontend_filter)

# CORS (dev uniquement) : Vite tourne sur 5173.
pr <- pr_filter(pr, "cors", function(req, res) {
  res$setHeader("Access-Control-Allow-Origin", "http://localhost:5173")
  res$setHeader("Access-Control-Allow-Methods", "GET, POST, PUT, DELETE, OPTIONS")
  # Accept-Language : le frontend l'envoie sur CHAQUE appel (src/lib/api.js,
  # buildHeaders()) pour que le backend réponde dans la langue active.
  res$setHeader("Access-Control-Allow-Headers", "Content-Type, Authorization, Accept-Language")
  if (identical(req$REQUEST_METHOD, "OPTIONS")) {
    res$status <- 200
    return(list())
  }
  forward()
})

# Langue de la requête : posé AVANT "auth" pour que même une réponse 401 (jeton
# absent/expiré) soit déjà dans la bonne langue. lang_set() range la langue
# dans une variable de portée requête (backend/R/i18n.R) : tr(), utilisé par
# n'importe quel helper en aval, la lit sans qu'on lui passe rien.
pr <- pr_filter(pr, "lang", function(req, res) {
  lang_set(req$HTTP_ACCEPT_LANGUAGE)
  forward()
})

# Authentification : jeton requis sauf routes publiques (voir R/auth.R).
pr <- pr_filter(pr, "auth", auth_filter)
pr <- pr_set_serializer(pr, serializer_unboxed_json())
pr <- pr_set_error(pr, error_handler)

# ---- Lancement -------------------------------------------------------------------
print(BACKEND_DIR)
# PORT sans préfixe est la convention des hébergeurs de conteneurs (Hugging Face
# Spaces, Cloud Run, Render) : ils imposent le port par l'environnement et ne
# connaissent pas TS_PORT. TS_PORT reste prioritaire pour le poste de travail.
TS_PORT <- suppressWarnings(as.integer(Sys.getenv("TS_PORT", Sys.getenv("PORT", "8000"))))
if (is.na(TS_PORT)) TS_PORT <- 8000L

message("ISSEA Time Series Studio, backend démarré sur http://localhost:", TS_PORT)
pr_run(pr, host = "0.0.0.0", port = TS_PORT)
