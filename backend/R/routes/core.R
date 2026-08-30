# ==============================================================================
# ISSEA Time Series Studio — Endpoints du socle (parsés par annotations #*)
# ------------------------------------------------------------------------------
# Ce fichier est chargé via plumber::pr("R/routes/core.R") depuis plumber.R.
# Les fonctions d'aide (session_exists, ctx_get, journey_states, gg_render…)
# doivent être déjà sourcées dans l'environnement global avant cet appel.
# ==============================================================================

#* Santé du backend
#* @get /api/health
function() {
  # frontend_bundled dit si l'image sert AUSSI l'interface, ou seulement l'API.
  # C'est la seule façon de le vérifier depuis l'extérieur, et c'est ce que
  # contrôle la chaîne d'intégration avant de publier l'image.
  list(status = "ok",
       r_version = paste(R.version$major, R.version$minor, sep = "."),
       frontend_bundled = frontend_bundled())
}

#* Mémoire d'analyse d'une session
#* @get /api/context/<sid>
#* @serializer unboxedJSON
function(sid, res) {
  if (!session_exists(sid)) {
    res$status <- 404
    return(list(error = TRUE, message_fr = tr_("core_session_expired")))
  }
  clean_for_json(ctx_public(ctx_get(sid)))
}

#* États des 9 étapes du parcours
#* @get /api/journey/<sid>
#* @serializer unboxedJSON
function(sid, res) {
  if (!session_exists(sid)) {
    res$status <- 404
    return(list(error = TRUE,
                message_fr = tr_("core_session_expired")))
  }
  journey_states(sid)
}

#* Volets sans objet pour ce jeu de données (source unique de la règle)
#* @get /api/journey/applicability/<sid>
#* @serializer unboxedJSON
function(sid, res) {
  if (!session_exists(sid)) {
    res$status <- 404
    return(list(error = TRUE,
                message_fr = tr_("core_session_expired")))
  }
  clean_for_json(journey_applicability(sid))
}

#* Invalidation en cascade après modification d'une étape amont
#* @post /api/journey/invalidate
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  sid <- body$sid; from_step <- body$from_step
  if (is.null(sid) || !session_exists(sid)) {
    res$status <- 404
    return(list(error = TRUE, message_fr = tr_("core_session_expired_short")))
  }
  if (is.null(from_step) || !(from_step %in% STEP_ORDER)) {
    res$status <- 400
    return(list(error = TRUE, message_fr = tr_("core_invalid_step")))
  }
  invalidated <- ctx_invalidate_downstream(sid, from_step)
  list(invalidated = as.list(invalidated),
       journey = journey_states(sid))
}

#* Graphique de démonstration (valide le pipeline ggplot → SVG de bout en bout)
#* @get /api/demo-plot
#* @param theme:str "light" ou "dark"
#* @serializer unboxedJSON
function(theme = "light") {
  mode <- if (identical(theme, "dark")) "dark" else "light"
  tk <- issea_tokens(mode)
  # Série simulée reproductible — clairement étiquetée « démonstration ».
  set.seed(42)
  n <- 120
  df <- data.frame(
    t = seq.Date(as.Date("2015-01-01"), by = "month", length.out = n),
    y = cumsum(rnorm(n, 0.2, 1)) + 10 * sin(seq_len(n) * 2 * pi / 12)
  )
  p <- ggplot2::ggplot(df, ggplot2::aes(t, y)) +
    ggplot2::geom_line(colour = tk$accent, linewidth = 0.7) +
    ggplot2::labs(title = tr_("core_demo_title"),
                  subtitle = tr_("core_demo_subtitle"),
                  x = NULL, y = NULL) +
    theme_issea(mode)
  list(svg = gg_render(p, 8, 4, mode = mode), width = 8, height = 4)
}

# ==============================================================================
# Authentification (P0-3)
# ==============================================================================

#* Inscription
#* @post /api/auth/register
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  email <- trimws(tolower(body$email %||% ""))
  password <- body$password %||% ""

  if (!grepl("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", email, perl = TRUE)) {
    res$status <- 400
    return(list(error = TRUE, message_fr = tr_("core_invalid_email")))
  }
  if (nchar(password) < 8) {
    res$status <- 400
    return(list(error = TRUE, message_fr = tr_("core_password_too_short")))
  }

  con <- db_connect(); on.exit(RSQLite::dbDisconnect(con), add = TRUE)
  existing <- RSQLite::dbGetQuery(con, "SELECT id FROM users WHERE email = ?", params = list(email))
  if (nrow(existing) > 0) {
    res$status <- 409
    return(list(error = TRUE, message_fr = tr_("core_email_taken")))
  }

  hash <- auth_hash_password(password)
  RSQLite::dbExecute(con,
    "INSERT INTO users (email, password_hash, created_at) VALUES (?, ?, ?)",
    params = list(email, hash, format(Sys.time(), "%Y-%m-%dT%H:%M:%S")))
  user_id <- RSQLite::dbGetQuery(con, "SELECT last_insert_rowid() AS id")$id[1]

  list(token = auth_create_token(user_id, email),
       user = list(id = user_id, email = email))
}

#* Connexion
#* @post /api/auth/login
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  email <- trimws(tolower(body$email %||% ""))
  password <- body$password %||% ""

  con <- db_connect(); on.exit(RSQLite::dbDisconnect(con), add = TRUE)
  row <- RSQLite::dbGetQuery(con, "SELECT id, password_hash FROM users WHERE email = ?",
                             params = list(email))

  if (nrow(row) == 0 || !auth_verify_password(password, row$password_hash[1])) {
    res$status <- 401
    return(list(error = TRUE, message_fr = tr_("core_login_failed")))
  }

  list(token = auth_create_token(row$id[1], email),
       user = list(id = row$id[1], email = email))
}

#* Profil courant + historique léger
#* @get /api/auth/me
#* @serializer unboxedJSON
function(req, res) {
  if (is.null(req$user)) {
    res$status <- 401
    return(list(error = TRUE, message_fr = tr_("auth_required")))
  }
  con <- db_connect(); on.exit(RSQLite::dbDisconnect(con), add = TRUE)
  hist <- RSQLite::dbGetQuery(con, "
    SELECT dataset_name, n_series, n_obs, frequency, best_model, metric_name, metric_value, created_at
    FROM history WHERE user_id = ? ORDER BY created_at DESC LIMIT 20
  ", params = list(req$user$user_id))

  list(user = list(id = req$user$user_id, email = req$user$email),
       history = clean_for_json(hist))
}

# ==============================================================================
# Avis (P0-4)
# ==============================================================================

#* Envoyer un avis
#* @post /api/reviews
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  rating <- suppressWarnings(as.integer(body$rating %||% NA))
  comment <- body$comment %||% ""

  if (is.na(rating) || rating < 1 || rating > 5) {
    res$status <- 400
    return(list(error = TRUE, message_fr = tr_("core_review_rating_range")))
  }
  if (nchar(comment) > 1000) {
    res$status <- 400
    return(list(error = TRUE, message_fr = tr_("core_review_comment_too_long")))
  }

  ip <- req$REMOTE_ADDR %||% "inconnu"
  last <- .REVIEW_RATE[[ip]]
  now <- Sys.time()
  if (!is.null(last) && as.numeric(difftime(now, last, units = "secs")) < 300) {
    res$status <- 429
    return(list(error = TRUE, message_fr = tr_("core_review_rate_limited")))
  }
  .REVIEW_RATE[[ip]] <- now

  user_id <- if (!is.null(req$user)) req$user$user_id else NA_integer_
  con <- db_connect(); on.exit(RSQLite::dbDisconnect(con), add = TRUE)
  RSQLite::dbExecute(con,
    "INSERT INTO reviews (user_id, rating, comment, ip, created_at) VALUES (?, ?, ?, ?, ?)",
    params = list(user_id, rating, comment, ip, format(now, "%Y-%m-%dT%H:%M:%S")))

  list(ok = TRUE)
}

#* Avis récents + note moyenne
#* @get /api/reviews
#* @param limit:int
#* @serializer unboxedJSON
function(limit = 10) {
  limit <- suppressWarnings(as.integer(limit)); if (is.na(limit) || limit < 1) limit <- 10

  con <- db_connect(); on.exit(RSQLite::dbDisconnect(con), add = TRUE)
  stats <- RSQLite::dbGetQuery(con, "SELECT AVG(rating) AS avg_rating, COUNT(*) AS n FROM reviews")
  rows <- RSQLite::dbGetQuery(con, "
    SELECT r.id, r.rating, r.comment, r.created_at, u.email
    FROM reviews r LEFT JOIN users u ON u.id = r.user_id
    ORDER BY r.created_at DESC LIMIT ?
  ", params = list(limit))

  mask_email <- function(e) {
    if (is.na(e) || !nzchar(e)) return(tr_("core_anonymous"))
    parts <- strsplit(e, "@")[[1]]
    if (length(parts) != 2) return(tr_("core_anonymous"))
    paste0(substr(parts[1], 1, 1), "***@", parts[2])
  }
  rows$email_masked <- vapply(rows$email, mask_email, character(1))
  rows$email <- NULL

  list(average = if (nrow(stats) > 0) stats$avg_rating[1] else NULL,
       count = if (nrow(stats) > 0) as.integer(stats$n[1]) else 0L,
       reviews = clean_for_json(rows))
}
