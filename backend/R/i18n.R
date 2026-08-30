# ==============================================================================
# ISSEA Time Series Studio — Langue à portée de requête (FR / EN)
# ------------------------------------------------------------------------------
# plumber traite les requêtes une à la fois (pas de parallélisme intra-processus
# en usage normal) : une variable globale suffit donc à porter la langue de la
# requête EN COURS, sans threader un paramètre `lang` à travers des centaines
# de signatures de fonctions R. lang_set() est appelée par un filtre plumber
# posé tout en tête (voir plumber.R), avant tout routeur.
#
# tr(cle, ...)   : résout un gabarit MSG[[cle]][[langue]] puis lui applique
#                  sprintf(...) — les gabarits FR et EN gardent les mêmes
#                  %s/%d, seul le texte autour change.
# trv(fr, en)    : couple ponctuel FR/EN écrit sur place, pour les cas où créer
#                  une clé dans un catalogue coûterait plus cher qu'écrire les
#                  deux versions à l'endroit de l'appel.
#
# Catalogues de messages : backend/R/i18n_msg_<module>.R, un par module,
# chacun complète la liste MSG (sourcés juste après ce fichier).
# ==============================================================================

.i18n <- new.env(parent = emptyenv())
.i18n$lang <- "fr"

#' Normalise un en-tête Accept-Language (ou toute valeur candidate) vers "fr"
#' ou "en". Toute valeur absente, vide ou ambiguë retombe sur le français :
#' c'est la langue native du projet, et un repli silencieux vers elle ne
#' surprend jamais un utilisateur qui n'a rien demandé de particulier.
#' Accepte aussi bien "en", "en-US" que l'en-tête brut du navigateur
#' ("fr-FR,fr;q=0.9,en;q=0.8") : seul le premier segment avant "-" ou ","
#' est retenu.
lang_normalize <- function(x) {
  if (is.null(x) || !nzchar(trimws(x %||% ""))) return("fr")
  first <- trimws(strsplit(x, "[,;]")[[1]][1])
  first <- tolower(strsplit(first, "-")[[1]][1])
  if (identical(first, "en")) "en" else "fr"
}

`%||%` <- function(a, b) if (is.null(a) || !nzchar(a)) b else a

#' Pose la langue de la requête en cours. Appelée par le filtre "lang" de
#' plumber.R, en tête de chaîne (avant "auth").
lang_set <- function(accept_language_header) {
  .i18n$lang <- lang_normalize(accept_language_header)
  invisible(.i18n$lang)
}

#' Langue de la requête en cours ("fr" ou "en").
lang_get <- function() {
  .i18n$lang
}

#' MSG : catalogue agrégé par les fichiers i18n_msg_*.R (sourcés après ce
#' fichier). Chaque entrée : MSG$cle <- list(fr = "...", en = "...").
MSG <- new.env(parent = emptyenv())

#' tr("cle", ...) : gabarit résolu selon la langue courante, puis sprintf().
#' Une clé absente du catalogue, ou sans variante pour la langue courante,
#' retombe sur le français plutôt que de faire échouer la requête — un texte
#' français resurgi ponctuellement est un défaut visible et corrigible ; une
#' erreur 500 sur un message d'erreur ne l'est pas.
tr <- function(key, ...) {
  entry <- MSG[[key]]
  if (is.null(entry)) {
    warning("i18n: cle manquante dans MSG : ", key)
    return(key)
  }
  tmpl <- entry[[lang_get()]]
  if (is.null(tmpl)) tmpl <- entry[["fr"]]
  args <- list(...)
  if (length(args) == 0) return(tmpl)
  do.call(sprintf, c(list(tmpl), args))
}

#' trv(fr, en) : couple ponctuel, sans passer par le catalogue MSG.
trv <- function(fr, en) {
  if (identical(lang_get(), "en")) en else fr
}

#' Marques de regroupement/décimale selon la langue de la requête : espace
#' fine + virgule en français (« 1 234,56 »), virgule + point en anglais
#' (« 1,234.56 »). Un anglophone lisant 4,6 pour quatre virgule six le lirait
#' 46 : ce n'est pas de la cosmétique. Utilisé partout où un nombre est mis en
#' texte pour un utilisateur (rapport, graphiques serveur, assistant IA).
lang_marks <- function() {
  if (identical(lang_get(), "en")) list(big = ",", dec = ".") else list(big = " ", dec = ",")
}

#' ALIAS DE tr(), OBLIGATOIRE dès qu'une fonction a un paramètre ou une variable
#' locale nommé `tr` — l'idiome du codebase pour « train » (explore_train(),
#' econometrics_train()...). Un paramètre `tr` MASQUE la fonction globale tr()
#' pour tout le corps de la fonction (portée R normale) ; y appeler tr("cle")
#' tente alors d'invoquer les données d'entraînement comme une fonction, et
#' échoue). tr_() ne collisionne avec rien : à utiliser par défaut dans
#' explore_helpers.R, routes/explore.R, et tout module suivant qui reprend ce
#' même idiome (vérifier au cas par cas avec grep avant d'utiliser tr() nu).
tr_ <- tr
