# ==============================================================================
# ISSEA Time Series Studio — Session store (mémoire, TTL 4 h)
# ------------------------------------------------------------------------------
# Environnement en mémoire : les objets R (données, modèles estimés) restent
# ici, JAMAIS sérialisés en JSON. Purge paresseuse à chaque accès.
# ==============================================================================

.SESSIONS <- new.env(parent = emptyenv())
SESSION_TTL_SECONDS <- 4 * 3600

#' Purge paresseuse : supprime les sessions expirées.
purge_sessions <- function() {
  now <- Sys.time()
  for (sid in ls(.SESSIONS)) {
    s <- .SESSIONS[[sid]]
    if (!is.null(s$last_access) &&
        as.numeric(difftime(now, s$last_access, units = "secs")) > SESSION_TTL_SECONDS) {
      rm(list = sid, envir = .SESSIONS)
    }
  }
}

#' Crée une session et renvoie son identifiant (UUID).
new_session <- function() {
  purge_sessions()
  sid <- uuid::UUIDgenerate()
  .SESSIONS[[sid]] <- list(
    created = Sys.time(),
    last_access = Sys.time(),
    data = list()   # objets arbitraires : données, modèles, contexte…
  )
  sid
}

#' La session existe-t-elle (et n'est pas expirée) ?
session_exists <- function(sid) {
  purge_sessions()
  !is.null(sid) && nzchar(sid) && exists(sid, envir = .SESSIONS, inherits = FALSE)
}

#' Lit une valeur de session. NULL si absente.
store_get <- function(sid, key) {
  purge_sessions()
  if (!session_exists(sid)) return(NULL)
  s <- .SESSIONS[[sid]]
  s$last_access <- Sys.time()
  .SESSIONS[[sid]] <- s
  s$data[[key]]
}

#' Écrit une valeur de session. Renvoie TRUE si la session existe.
store_set <- function(sid, key, value) {
  purge_sessions()
  if (!session_exists(sid)) return(FALSE)
  s <- .SESSIONS[[sid]]
  s$last_access <- Sys.time()
  s$data[[key]] <- value
  .SESSIONS[[sid]] <- s
  TRUE
}

#' Liste les clés présentes dans une session.
#' (`%||%` n'est pas encore défini quand ce fichier est sourcé en premier : on
#' s'en passe ici.)
store_keys <- function(sid) {
  if (!session_exists(sid)) return(character(0))
  k <- names(.SESSIONS[[sid]]$data)
  if (is.null(k)) character(0) else k
}

#' Supprime des clés de session. `keys` peut contenir des noms exacts ; les
#' entrées terminées par « * » sont traitées comme des préfixes (ex.
#' "stationary::*" efface la série stationnarisée de TOUTES les séries).
#' Renvoie les clés effectivement supprimées.
store_del <- function(sid, keys) {
  purge_sessions()
  if (!session_exists(sid) || length(keys) == 0) return(character(0))
  s <- .SESSIONS[[sid]]
  present <- names(s$data)
  if (is.null(present)) return(character(0))
  exact <- keys[!endsWith(keys, "*")]
  prefixes <- sub("\\*$", "", keys[endsWith(keys, "*")])
  hit <- present[present %in% exact]
  for (p in prefixes) hit <- union(hit, present[startsWith(present, p)])
  if (length(hit) == 0) return(character(0))
  s$data[hit] <- NULL
  s$last_access <- Sys.time()
  .SESSIONS[[sid]] <- s
  hit
}
