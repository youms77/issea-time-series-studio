# ==============================================================================
# ISSEA Time Series Studio — Authentification (hachage + JWT + filtre plumber)
# ------------------------------------------------------------------------------
# Hachage : sodium::password_store / password_verify (jamais de clair).
# JWT     : package jose, secret TS_JWT_SECRET (variable d'environnement).
# Routes publiques (pas de jeton requis) : /api/health, /api/auth/register,
# /api/auth/login, /api/reviews (GET+POST), /api/demo-plot, la doc Swagger.
# ==============================================================================

`%||%` <- function(a, b) if (is.null(a) || (length(a) == 1 && is.na(a))) b else a

JWT_TTL_SECONDS <- 7 * 24 * 3600

# ---- Mots de passe --------------------------------------------------------------
auth_hash_password <- function(password) sodium::password_store(password)

auth_verify_password <- function(password, hash) {
  tryCatch(sodium::password_verify(hash, password), error = function(e) FALSE)
}

# ---- JWT --------------------------------------------------------------------------
auth_create_token <- function(user_id, email) {
  claim <- jose::jwt_claim(
    user_id = user_id,
    email = email,
    exp = as.numeric(Sys.time()) + JWT_TTL_SECONDS
  )
  jose::jwt_encode_hmac(claim, secret = TS_JWT_SECRET)
}

#' Décode et valide un jeton. Renvoie NULL si invalide ou expiré.
auth_decode_token <- function(token) {
  claim <- tryCatch(jose::jwt_decode_hmac(token, secret = TS_JWT_SECRET),
                     error = function(e) NULL)
  if (is.null(claim)) return(NULL)
  exp <- suppressWarnings(as.numeric(claim$exp))
  if (!is.na(exp) && exp < as.numeric(Sys.time())) return(NULL)
  list(user_id = claim$user_id, email = claim$email)
}

# ---- Routes publiques -------------------------------------------------------------
is_public_path <- function(path) {
  public_exact <- c("/api/health", "/api/demo-plot", "/api/reviews")
  # "/__swagger__" : ancienne URL de la doc, que plumber redirige vers
  # "/__docs__/" — sans cela la redirection répondait 401 au lieu de rediriger.
  public_prefix <- c("/api/auth/register", "/api/auth/login",
                     "/__docs__", "/__swagger__", "/openapi.json")
  if (path %in% public_exact) return(TRUE)
  any(vapply(public_prefix, function(p) startsWith(path, p), logical(1)))
}

# ---- Filtre plumber ------------------------------------------------------------
auth_filter <- function(req, res) {
  if (identical(req$REQUEST_METHOD, "OPTIONS")) return(plumber::forward())

  path <- req$PATH_INFO
  if (is_public_path(path)) return(plumber::forward())

  header <- req$HTTP_AUTHORIZATION
  if (is.null(header) || !startsWith(header, "Bearer ")) {
    res$status <- 401
    return(list(error = TRUE,
                message_fr = "Authentification requise. Connectez-vous pour continuer."))
  }

  token <- sub("^Bearer ", "", header)
  payload <- auth_decode_token(token)
  if (is.null(payload)) {
    res$status <- 401
    return(list(error = TRUE,
                message_fr = "Session expirée ou jeton invalide. Reconnectez-vous."))
  }

  req$user <- payload
  plumber::forward()
}
