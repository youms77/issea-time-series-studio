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
#* @post /api/import/upload
#* @parser multi
#* @serializer unboxedJSON
function(req, res) {
  body <- req$body
  sid_in <- mp_text(body, "sid")
  sheet_in <- mp_text(body, "sheet")
  f <- mp_file(body, "file")

  if (is.null(f)) {
    res$status <- 400
    return(list(error = TRUE, message_fr = "Aucun fichier reçu."))
  }
  if (length(f$raw) > MAX_UPLOAD_BYTES) {
    res$status <- 413
    return(list(error = TRUE, message_fr = "Le fichier dépasse la taille maximale autorisée (50 Mo)."))
  }

  ext <- tolower(tools::file_ext(f$filename))
  if (!(ext %in% c("csv", "xlsx", "xls"))) {
    res$status <- 400
    return(list(error = TRUE,
                message_fr = "Format non reconnu. Formats acceptés : CSV, Excel (.xlsx/.xls)."))
  }

  # Session : réutilise si fournie et valide (nouvel import = donnée amont qui
  # change -> invalidation en cascade si un import précédent était complet).
  invalidated <- character(0)
  sid <- sid_in
  if (!is.null(sid) && session_exists(sid)) {
    if (!is.null(ctx_get(sid)$meta$n_obs)) {
      invalidated <- ctx_invalidate_downstream(sid, "import")
    }
    # Un AUTRE fichier arrive : les séries retenues, les métadonnées et tout ce
    # que le magasin de session a dérivé de l'ancien jeu ne décrivent plus rien.
    # Sans ceci, un fichier déposé puis abandonné avant la confirmation du
    # calendrier laissait l'Exploration servir intégralement l'ancien jeu.
    invalidated <- c(invalidated, ctx_reset_dataset(sid))
    store_reset_dataset(sid)
  } else {
    sid <- new_session()
  }

  if (ext == "csv") {
    parsed <- tryCatch(read_csv_smart(f$raw), error = function(e) e)
    if (inherits(parsed, "error")) {
      res$status <- 400
      return(list(error = TRUE,
                  message_fr = paste0("Lecture du CSV impossible : ", conditionMessage(parsed))))
    }
    df <- parsed$df
    store_set(sid, "import_filename", f$filename)
    store_set(sid, "import_format", "csv")
    store_set(sid, "import_detect", list(sep = parsed$sep, dec = parsed$dec, encoding = parsed$encoding))
    store_set(sid, "import_raw_df", df)
    store_set(sid, "import_working_df", df)
    orientation <- guess_orientation(df)
    store_set(sid, "import_orientation", orientation)

    return(clean_for_json(list(
      sid = sid, format = "csv", filename = f$filename,
      detect = list(separator = parsed$sep, decimal = parsed$dec, encoding = parsed$encoding),
      orientation_guess = orientation,
      date_col_guess = guess_date_col(df),
      preview = preview_of(df),
      invalidated = as.list(invalidated)
    )))
  }

  # Excel
  parsed <- tryCatch(read_excel_smart(f$raw, ext = ext, sheet = sheet_in), error = function(e) e)
  if (inherits(parsed, "error")) {
    res$status <- 400
    return(list(error = TRUE,
                message_fr = paste0("Lecture du fichier Excel impossible : ", conditionMessage(parsed))))
  }

  store_set(sid, "import_filename", f$filename)
  store_set(sid, "import_format", "excel")
  store_set(sid, "import_sheets", parsed$sheets)

  if (is.null(parsed$df)) {
    # Feuille pas encore choisie : on renvoie la liste des feuilles seulement.
    return(clean_for_json(list(
      sid = sid, format = "excel", filename = f$filename,
      sheets = as.list(parsed$sheets),
      invalidated = as.list(invalidated)
    )))
  }

  df <- parsed$df
  store_set(sid, "import_sheet", parsed$sheet)
  store_set(sid, "import_raw_df", df)
  store_set(sid, "import_working_df", df)
  orientation <- guess_orientation(df)
  store_set(sid, "import_orientation", orientation)

  clean_for_json(list(
    sid = sid, format = "excel", filename = f$filename,
    sheets = as.list(parsed$sheets), sheet = parsed$sheet,
    orientation_guess = orientation,
    date_col_guess = guess_date_col(df),
    preview = preview_of(df),
    invalidated = as.list(invalidated)
  ))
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
    return(list(error = TRUE,
                message_fr = "Session introuvable ou expirée. Importez de nouveau votre fichier."))
  }
  df <- store_get(sid, "import_raw_df")
  if (is.null(df)) {
    res$status <- 400
    return(list(error = TRUE, message_fr = "Aucune donnée importée pour cette session."))
  }
  if (length(id_cols) == 0 || length(period_cols) == 0) {
    res$status <- 400
    return(list(error = TRUE,
                message_fr = "Sélectionnez au moins une colonne d'identification et une colonne de période."))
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
    return(list(error = TRUE, message_fr = paste0("Pivot impossible : ", conditionMessage(out))))
  }

  store_set(sid, "import_working_df", out)
  store_set(sid, "import_pivot", list(id_cols = id_cols, period_cols = period_cols))
  ctx_log_decision(sid, "import",
    sprintf("Pivot du format large vers le format long : %d série(s) identifiée(s) par %s.",
            ncol(out) - 1, paste(id_cols, collapse = " + ")))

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
    return(list(error = TRUE,
                message_fr = "Session introuvable ou expirée. Importez de nouveau votre fichier."))
  }
  df <- store_get(sid, "import_working_df")
  if (is.null(df)) {
    res$status <- 400
    return(list(error = TRUE, message_fr = "Aucune donnée importée pour cette session."))
  }
  if (is.null(date_col) || !(date_col %in% names(df))) {
    res$status <- 400
    return(list(error = TRUE, message_fr = "Colonne de date invalide."))
  }
  if (length(value_cols) == 0) {
    res$status <- 400
    return(list(error = TRUE, message_fr = "Sélectionnez au moins une série à analyser."))
  }
  missing_val <- setdiff(value_cols, names(df))
  if (length(missing_val) > 0) {
    res$status <- 400
    return(list(error = TRUE,
                message_fr = paste0("Colonnes de série introuvables : ", paste(missing_val, collapse = ", "))))
  }

  parsed <- parse_period_label(df[[date_col]], format = date_format)
  dates <- parsed$dates
  n_total <- length(dates)
  n_parsed <- sum(!is.na(dates))
  if (n_parsed == 0) {
    res$status <- 400
    return(list(error = TRUE, message_fr = "Aucune date n'a pu être reconnue dans cette colonne."))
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
                message_fr = "La fréquence n'a pas pu être détectée automatiquement : indiquez-la manuellement."))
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
    frequency_fr = unname(FREQ_LABELS_FR[freq_code]),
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

  filename <- store_get(sid, "import_filename") %||% "Jeu de données"
  # ctx_replace et NON ctx_set : ce dernier fusionne (modifyList), donc un
  # `test_mode` d'un import précédent survivait à `test_reserved = FALSE`.
  ctx_replace(sid, "meta", list(
    dataset_name = filename,
    frequency = freq_code,
    frequency_fr = unname(FREQ_LABELS_FR[freq_code]),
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
    sprintf("Import configuré : %d série(s), fréquence %s, %d observations (%s → %s).",
            length(value_cols), unname(FREQ_LABELS_FR[freq_code]), n_obs,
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
    return(list(error = TRUE,
                message_fr = "Session introuvable ou expirée. Importez de nouveau votre fichier."))
  }
  dates <- store_get(sid, "series_dates")
  if (is.null(dates)) {
    res$status <- 400
    return(list(error = TRUE,
                message_fr = "Configurez d'abord le calendrier et les séries avant de réserver le jeu de test."))
  }
  if (!(mode %in% c("none", "h_obs", "percent"))) {
    res$status <- 400
    return(list(error = TRUE, message_fr = "Mode de réservation invalide."))
  }

  n_obs <- length(dates)
  h <- 0L
  if (mode == "h_obs") {
    if (is.na(value) || value < 1) {
      res$status <- 400
      return(list(error = TRUE, message_fr = "Indiquez un nombre d'observations valide."))
    }
    h <- as.integer(round(value))
  } else if (mode == "percent") {
    if (is.na(value) || value <= 0 || value >= 100) {
      res$status <- 400
      return(list(error = TRUE, message_fr = "Indiquez un pourcentage valide (entre 0 et 100)."))
    }
    h <- as.integer(round(n_obs * value / 100))
  }
  if (h >= n_obs) {
    res$status <- 400
    return(list(error = TRUE,
                message_fr = "Le jeu de test ne peut pas couvrir (ou dépasser) toute la série : réduisez sa taille."))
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
      sprintf("Jeu de test réservé : %d observation(s) (%s), à partir du %s.", h, mode, test_start)
    } else {
      "Aucun jeu de test réservé (choix explicite)."
    })

  clean_for_json(list(
    sid = sid, mode = mode, h = h, test_start = test_start,
    n_train = n_obs - h, n_obs = n_obs,
    invalidated = as.list(invalidated),
    journey = journey_states(sid)
  ))
}
