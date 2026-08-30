# ==============================================================================
# ISSEA Time Series Studio — Endpoints Importation (P1 / TS-020)
# ------------------------------------------------------------------------------
# Chargé via plumber::pr(file.path(BACKEND_DIR, "R", "routes", "import.R")) et
# monté dans plumber.R. Les fonctions d'aide (session_exists, ctx_*, mp_*,
# read_csv_smart, pivot_wide_to_long, parse_period_label, detect_frequency…)
# sont déjà sourcées dans l'environnement global avant cet appel.
#
# Session store (par sid) :
#   import_filename, import_format, import_sheet, import_sheets, import_detect
#   import_orientation, import_raw_df (tel que lu), import_working_df (après
#   pivot éventuel), import_pivot ({id_cols, period_cols})
#   series_dates, series_values, series_freq, series_labels (après configure)
#   test_split ({mode, h}) (après reserve-test)
# ==============================================================================

#* Upload d'un fichier (CSV ou Excel) — détection auto, aperçu, orientation
#*
#* Le corps de l'ingestion vit dans import_ingest_bytes() (import_helpers.R) :
#* cette route ne fait plus que déballer le multipart. La route de démonstration
#* appelle la MÊME fonction, ce qui garantit que les deux portes d'entrée de la
#* plateforme se comportent à l'identique.
#* @post /api/import/upload
#* @parser multi
#* @serializer unboxedJSON
function(req, res) {
  body <- req$body
  f <- mp_file(body, "file")
  if (is.null(f)) {
    res$status <- 400
    return(list(error = TRUE, message_fr = tr("import_no_file")))
  }
  clean_for_json(import_ingest_bytes(
    raw = f$raw, filename = f$filename,
    sid_in = mp_text(body, "sid"), sheet = mp_text(body, "sheet"), res = res))
}

# ==============================================================================
# Jeux de démonstration
# ------------------------------------------------------------------------------
# « Essayer sans apporter ses données » : le fichier reste sur le serveur, et
# l'ingestion passe par import_ingest_bytes(), donc par exactement le même
# chemin qu'un dépôt manuel. La réponse a la même forme : le frontend réutilise
# ses gestionnaires existants sans une ligne de plus.
# ==============================================================================

#* Catalogue des jeux de démonstration disponibles sur ce serveur.
#* Ne dépend d'aucune session.
#* @get /api/import/demo-list
#* @serializer unboxedJSON
function() {
  clean_for_json(list(datasets = demo_datasets_public()))
}

#* Charge un jeu de démonstration comme s'il venait d'être déposé.
#* @post /api/import/demo
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  id <- as.character(body$dataset_id %||% "")[1]

  # LISTE BLANCHE : `id` est une clé de DEMO_DATASETS, jamais un chemin. Un id
  # inconnu, ou un fichier absent du disque, donnent la même réponse.
  path <- demo_dataset_path(id)
  if (is.null(path)) {
    res$status <- 404
    return(clean_for_json(list(error = TRUE, message_fr = tr("import_demo_unknown"))))
  }

  raw <- tryCatch(readBin(path, "raw", n = file.size(path)), error = function(e) NULL)
  if (is.null(raw)) {
    res$status <- 500
    return(clean_for_json(list(error = TRUE, message_fr = tr("import_demo_read_failed"))))
  }

  out <- import_ingest_bytes(
    raw = raw, filename = DEMO_DATASETS[[id]]$file,
    sid_in = body$sid, sheet = body$sheet %||% NULL, res = res)
  if (isTRUE(out$error)) return(clean_for_json(out))

  # `demo` marque la provenance : le rapport final doit pouvoir dire que
  # l'analyse porte sur un jeu de démonstration et non sur des données propres.
  store_set(out$sid, "import_is_demo", id)
  clean_for_json(c(out, list(demo = TRUE, dataset_id = id)))
}

#* Bascule un jeu large (Banque mondiale) vers le format long
#* @post /api/import/pivot
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  sid <- body$sid
  id_cols <- as.character(body$id_cols %||% character(0))
  period_cols <- as.character(body$period_cols %||% character(0))

  if (is.null(sid) || !session_exists(sid)) {
    res$status <- 404
    return(list(error = TRUE, message_fr = tr("import_session_expired")))
  }
  df <- store_get(sid, "import_raw_df")
  if (is.null(df)) {
    res$status <- 400
    return(list(error = TRUE, message_fr = tr("import_no_data")))
  }
  if (length(id_cols) == 0 || length(period_cols) == 0) {
    res$status <- 400
    return(list(error = TRUE,
                message_fr = tr("import_select_id_period_cols")))
  }

  invalidated <- character(0)
  if (!is.null(ctx_get(sid)$meta$n_obs)) {
    invalidated <- ctx_invalidate_downstream(sid, "import")
  }
  # Le pivot redéfinit les colonnes du jeu : mêmes raisons qu'à l'upload.
  invalidated <- c(invalidated, ctx_reset_dataset(sid))
  store_reset_dataset(sid)

  out <- tryCatch(pivot_wide_to_long(df, id_cols, period_cols), error = function(e) e)
  if (inherits(out, "error")) {
    res$status <- 400
    return(list(error = TRUE, message_fr = tr("import_pivot_failed", conditionMessage(out))))
  }

  store_set(sid, "import_working_df", out)
  store_set(sid, "import_pivot", list(id_cols = id_cols, period_cols = period_cols))
  ctx_log_decision(sid, "import",
    tr("import_decision_pivot", ncol(out) - 1, paste(id_cols, collapse = " + ")))

  clean_for_json(list(
    sid = sid,
    n_series = ncol(out) - 1,
    series_names = as.list(names(out)[-1]),
    date_col_guess = "period",
    preview_before = preview_of(df),
    preview_after = preview_of(out),
    invalidated = as.list(invalidated)
  ))
}

#* Configure calendrier, fréquence et séries retenues.
#* Si `frequency` est omis : détecte et renvoie une suggestion SANS l'imposer
#* (configured=false). Si fourni : parse, construit les séries et écrit le
#* Context (configured=true).
#* @post /api/import/configure
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  sid <- body$sid
  date_col <- body$date_col
  date_format <- body$date_format %||% NULL
  frequency <- body$frequency %||% NULL
  value_cols <- as.character(body$value_cols %||% character(0))
  series_labels <- body$series_labels %||% list()

  if (is.null(sid) || !session_exists(sid)) {
    res$status <- 404
    return(list(error = TRUE, message_fr = tr("import_session_expired")))
  }
  df <- store_get(sid, "import_working_df")
  if (is.null(df)) {
    res$status <- 400
    return(list(error = TRUE, message_fr = tr("import_no_data")))
  }
  if (is.null(date_col) || !(date_col %in% names(df))) {
    res$status <- 400
    return(list(error = TRUE, message_fr = tr("import_invalid_date_col")))
  }
  if (length(value_cols) == 0) {
    res$status <- 400
    return(list(error = TRUE, message_fr = tr("import_select_series")))
  }
  missing_val <- setdiff(value_cols, names(df))
  if (length(missing_val) > 0) {
    res$status <- 400
    return(list(error = TRUE,
                message_fr = tr("import_series_cols_not_found", paste(missing_val, collapse = ", "))))
  }

  parsed <- parse_period_label(df[[date_col]], format = date_format)
  dates <- parsed$dates
  n_total <- length(dates)
  n_parsed <- sum(!is.na(dates))
  if (n_parsed == 0) {
    res$status <- 400
    return(list(error = TRUE, message_fr = tr("import_no_date_recognized")))
  }

  err_idx <- which(is.na(dates))
  parse_errors <- if (length(err_idx) > 0) {
    utils::head(data.frame(row = err_idx, value = as.character(df[[date_col]][err_idx]),
                            stringsAsFactors = FALSE), 20)
  } else NULL

  detected <- detect_frequency(dates)
  freq_code <- frequency %||% detected$code
  if (is.na(freq_code) || !(freq_code %in% names(FREQ_LABELS_FR))) {
    res$status <- 400
    return(list(error = TRUE,
                message_fr = tr("import_frequency_not_detected")))
  }

  keep <- !is.na(dates)
  ord <- order(dates[keep])
  ord_dates <- dates[keep][ord]
  series_df <- df[keep, value_cols, drop = FALSE][ord, , drop = FALSE]
  series_df[] <- lapply(series_df, function(col) {
    if (is.numeric(col)) return(col)
    suppressWarnings(as.numeric(gsub(",", ".", as.character(col), fixed = TRUE)))
  })

  warnings_cal <- calendar_warnings(ord_dates, freq_code)
  n_obs <- length(ord_dates)
  n_missing <- sum(is.na(series_df))

  labels <- lapply(value_cols, function(v) {
    lbl <- series_labels[[v]]
    if (is.null(lbl) || !nzchar(trimws(as.character(lbl)))) v else as.character(lbl)
  })
  names(labels) <- value_cols

  ppy <- unname(FREQ_PERIODS_PER_YEAR[freq_code])
  suggested_h <- max(1L, min(round(0.2 * n_obs), round(2 * ppy), n_obs - 1L))

  response <- list(
    sid = sid,
    configured = !is.null(frequency),
    frequency_detected = detected$code,
    frequency_detected_fr = detected$label_fr,
    frequency = freq_code,
    frequency_fr = freq_label(freq_code),
    n_obs = n_obs, n_parsed = n_parsed, n_total = n_total,
    parse_errors = parse_errors,
    start = format(ord_dates[1], "%Y-%m-%d"),
    end = format(ord_dates[n_obs], "%Y-%m-%d"),
    warnings = warnings_cal,
    suggested_test_h = suggested_h,
    n_missing = n_missing,
    series = labels
  )

  # Tant que l'utilisateur n'a pas confirmé la fréquence, on ne persiste rien :
  # c'est une prévisualisation (jamais imposée silencieusement, TS-020 §3).
  if (is.null(frequency)) {
    return(clean_for_json(response))
  }

  invalidated <- character(0)
  if (!is.null(ctx_get(sid)$meta$n_obs)) {
    invalidated <- ctx_invalidate_downstream(sid, "import")
  }
  # Reconfigurer le calendrier redéfinit la liste des séries retenues : ce qui a
  # été dérivé de la précédente (copie de travail, version figée, séries
  # stationnarisées, caches de tracé) ne s'y applique plus.
  store_reset_dataset(sid)

  store_set(sid, "series_dates", ord_dates)
  store_set(sid, "series_values", series_df)
  store_set(sid, "series_freq", freq_code)
  store_set(sid, "series_labels", labels)

  filename <- store_get(sid, "import_filename") %||% tr("import_dataset_fallback_label")
  # ctx_replace et NON ctx_set : ce dernier fusionne (modifyList), donc un
  # `test_mode` d'un import précédent survivait à `test_reserved = FALSE`.
  ctx_replace(sid, "meta", list(
    dataset_name = filename,
    frequency = freq_code,
    frequency_fr = freq_label(freq_code),
    start = format(ord_dates[1], "%Y-%m-%d"),
    end = format(ord_dates[n_obs], "%Y-%m-%d"),
    n_obs = n_obs,
    n_series = length(value_cols),
    n_missing = n_missing,
    test_reserved = FALSE,
    test_h = 0
  ))
  series_ctx <- lapply(value_cols, function(v) list(label = labels[[v]], unit = NULL))
  names(series_ctx) <- value_cols
  # LA correction de la fuite des séries. ctx_set() fusionne par modifyList(),
  # qui CONSERVE les clés absentes de la nouvelle valeur : chaque validation du
  # bloc 3 ajoutait donc ses séries aux précédentes au lieu de les remplacer, et
  # l'Exploration (qui lit Object.keys(ctx.series)) affichait l'union de tous les
  # imports de la session, avec des chips que les calculs refusaient ensuite.
  ctx_replace(sid, "series", series_ctx)
  ctx_mark_visited(sid, "import")
  ctx_log_decision(sid, "import",
    tr("import_decision_configured",
       length(value_cols), freq_label(freq_code), n_obs,
       format(ord_dates[1], "%Y-%m-%d"), format(ord_dates[n_obs], "%Y-%m-%d")))

  response$invalidated <- as.list(invalidated)
  response$journey <- journey_states(sid)
  clean_for_json(response)
}

#* Réserve (et verrouille) le jeu de test — découpage temporel strict
#* @post /api/import/reserve-test
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  sid <- body$sid
  mode <- body$mode %||% "none"
  value <- suppressWarnings(as.numeric(body$value %||% NA))

  if (is.null(sid) || !session_exists(sid)) {
    res$status <- 404
    return(list(error = TRUE, message_fr = tr("import_session_expired")))
  }
  dates <- store_get(sid, "series_dates")
  if (is.null(dates)) {
    res$status <- 400
    return(list(error = TRUE,
                message_fr = tr("import_configure_calendar_first")))
  }
  if (!(mode %in% c("none", "h_obs", "percent"))) {
    res$status <- 400
    return(list(error = TRUE, message_fr = tr("import_invalid_reserve_mode")))
  }

  n_obs <- length(dates)
  h <- 0L
  if (mode == "h_obs") {
    if (is.na(value) || value < 1) {
      res$status <- 400
      return(list(error = TRUE, message_fr = tr("import_invalid_obs_count")))
    }
    h <- as.integer(round(value))
  } else if (mode == "percent") {
    if (is.na(value) || value <= 0 || value >= 100) {
      res$status <- 400
      return(list(error = TRUE, message_fr = tr("import_invalid_percent")))
    }
    h <- as.integer(round(n_obs * value / 100))
  }
  if (h >= n_obs) {
    res$status <- 400
    return(list(error = TRUE, message_fr = tr("import_test_set_too_large")))
  }

  prev_meta <- ctx_get(sid)$meta
  invalidated <- character(0)
  if (isTRUE(prev_meta$test_reserved)) {
    invalidated <- ctx_invalidate_downstream(sid, "import")
    prev_meta <- ctx_get(sid)$meta
  }

  test_start <- if (h > 0) format(dates[n_obs - h + 1], "%Y-%m-%d") else NULL
  store_set(sid, "test_split", list(mode = mode, h = h))

  updated_meta <- modifyList(prev_meta, list(test_reserved = TRUE, test_mode = mode, test_h = h))
  ctx_set(sid, "meta", updated_meta)
  ctx_log_decision(sid, "import",
    if (h > 0) {
      tr("import_decision_test_reserved", h, mode, test_start)
    } else {
      tr("import_decision_test_none")
    })

  clean_for_json(list(
    sid = sid, mode = mode, h = h, test_start = test_start,
    n_train = n_obs - h, n_obs = n_obs,
    invalidated = as.list(invalidated),
    journey = journey_states(sid)
  ))
}
