# ==============================================================================
# ISSEA Time Series Studio — Le backend sert le frontend compilé
# ------------------------------------------------------------------------------
# En développement, rien ne change : Vite sert l'interface sur le port 5173 et
# relaie /api vers plumber. Le dossier dist/ n'existe pas, et tout ce fichier
# reste inerte (frontend_bundled() vaut FALSE, le filtre laisse passer).
#
# En production conteneurisée, il n'y a plus de Vite. Le backend devient le seul
# serveur, sur une seule origine : une seule URL à communiquer, aucun CORS,
# aucun reverse proxy. /api garde la priorité absolue ; tout le reste est servi
# depuis dist/ ; un chemin inconnu retombe sur index.html pour que le routage
# React survive à un rechargement de page (F5 sur /journey/import).
#
# POURQUOI UN FILTRE ET NON UNE ROUTE. Les filtres plumber s'exécutent avant les
# routeurs montés — donc avant l'attrape-tout monté sur "/" par plumber.R, qui
# ne rend jamais la main — et surtout avant le filtre "auth". Une route servie
# après "auth" exigerait un jeton pour afficher la page d'accueil, c'est-à-dire
# pour afficher l'écran de connexion. C'est aussi le mécanisme qu'emploie
# plumber lui-même dans PlumberStatic.
#
# Renvoyer l'objet `res` court-circuite le sérialiseur JSON : plumber le
# détecte (« PlumberResponse » %in% class(value)) et renvoie la réponse telle
# quelle, corps binaire compris.
# ==============================================================================

# Chemins que le frontend ne doit JAMAIS intercepter.
.SF_RESERVED <- c("/api", "/__docs__", "/__swagger__", "/openapi.json",
                  "/swagger.json")

# Le résultat de la recherche de dist/ ne change pas pendant la vie du serveur :
# sonder le disque à chaque requête serait du gaspillage.
.SF_CACHE <- new.env(parent = emptyenv())

#' Dossier du frontend compilé, en absolu, ou NA s'il n'y en a pas.
#'
#' TS_DIST_DIR permet à l'image Docker de le nommer explicitement. Sans cette
#' variable, on cherche dist/ à la racine du projet (le parent de backend/).
frontend_dist_dir <- function() {
  if (!is.null(.SF_CACHE$dir)) return(.SF_CACHE$dir)

  configured <- Sys.getenv("TS_DIST_DIR", unset = "")
  candidates <- if (nzchar(configured)) {
    configured
  } else {
    c(file.path(dirname(BACKEND_DIR), "dist"), file.path(BACKEND_DIR, "dist"))
  }

  found <- NA_character_
  for (d in candidates) {
    if (dir.exists(d) && file.exists(file.path(d, "index.html"))) {
      found <- normalizePath(d, winslash = "/", mustWork = TRUE)
      break
    }
  }
  .SF_CACHE$dir <- found
  found
}

#' Le frontend est-il embarqué avec le backend ? Exposé par /api/health : c'est
#' la seule façon de distinguer, depuis l'extérieur, une image complète d'une
#' image qui ne servirait qu'une API nue.
frontend_bundled <- function() !is.na(frontend_dist_dir())

#' Type MIME d'un fichier. Une table explicite plutôt qu'une dépendance : la
#' liste des extensions produites par Vite est courte et connue.
sf_content_type <- function(path) {
  known <- c(
    html = "text/html; charset=utf-8",
    js   = "text/javascript; charset=utf-8",
    mjs  = "text/javascript; charset=utf-8",
    css  = "text/css; charset=utf-8",
    json = "application/json",
    map  = "application/json",
    svg  = "image/svg+xml",
    png  = "image/png",
    jpg  = "image/jpeg",
    jpeg = "image/jpeg",
    gif  = "image/gif",
    webp = "image/webp",
    avif = "image/avif",
    ico  = "image/x-icon",
    woff = "font/woff",
    woff2 = "font/woff2",
    ttf  = "font/ttf",
    otf  = "font/otf",
    txt  = "text/plain; charset=utf-8",
    csv  = "text/csv; charset=utf-8",
    xml  = "application/xml",
    webmanifest = "application/manifest+json",
    pdf  = "application/pdf"
  )
  ct <- unname(known[tolower(tools::file_ext(path))])
  if (is.na(ct)) "application/octet-stream" else ct
}

#' Fichier correspondant à un chemin de requête, ou NULL s'il n'existe pas.
#'
#' La comparaison au dossier normalisé est la protection contre la traversée de
#' répertoire : une requête sur /../../etc/passwd sort de dist/ après
#' normalisation, donc `inside` est faux et le chemin est refusé (repli sur
#' index.html, jamais une lecture hors dist/).
sf_resolve <- function(dist_dir, path) {
  rel <- sub("^/+", "", path)
  if (!nzchar(rel)) return(file.path(dist_dir, "index.html"))

  target <- normalizePath(file.path(dist_dir, rel), winslash = "/",
                          mustWork = FALSE)
  inside <- startsWith(target, paste0(dist_dir, "/"))
  if (inside && file.exists(target) && !dir.exists(target)) return(target)
  NULL
}

#' Filtre plumber servant dist/. À poser AVANT "auth" (voir en-tête).
sf_frontend_filter <- function(req, res) {
  dist_dir <- frontend_dist_dir()
  if (is.na(dist_dir)) return(plumber::forward())
  if (!(req$REQUEST_METHOD %in% c("GET", "HEAD"))) return(plumber::forward())

  path <- req$PATH_INFO
  if (is.null(path) || !nzchar(path)) path <- "/"
  if (any(vapply(.SF_RESERVED, function(p) startsWith(path, p), logical(1)))) {
    return(plumber::forward())
  }

  decoded <- tryCatch(httpuv::decodeURIComponent(path),
                      error = function(e) path)
  target <- sf_resolve(dist_dir, decoded)

  # Chemin inconnu : ce n'est PAS une erreur, c'est une route React. On renvoie
  # index.html et l'application décide elle-même quoi afficher, y compris sa
  # propre page « introuvable ».
  is_fallback <- is.null(target)
  if (is_fallback) target <- file.path(dist_dir, "index.html")

  size <- file.info(target)$size
  res$setHeader("Content-Type", sf_content_type(target))
  res$setHeader("Content-Length", size)

  # Les fichiers d'assets/ portent une empreinte dans leur nom : ils ne changent
  # jamais à nom constant, donc on les met en cache un an. index.html, lui, doit
  # être revalidé à chaque visite, sinon un déploiement neuf reste invisible.
  if (!is_fallback && startsWith(decoded, "/assets/")) {
    res$setHeader("Cache-Control", "public, max-age=31536000, immutable")
  } else {
    res$setHeader("Cache-Control", "no-cache")
  }

  res$body <- if (identical(req$REQUEST_METHOD, "HEAD")) {
    NULL
  } else {
    readBin(target, "raw", n = size)
  }
  res$status <- 200L
  res
}
