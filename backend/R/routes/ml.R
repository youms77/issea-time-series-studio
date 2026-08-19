# ==============================================================================
# ISSEA Time Series Studio — Endpoints Machine Learning (P6 / TS-070)
# ------------------------------------------------------------------------------
# « Un modèle algorithmique fait-il mieux ? » — page à 4 blocs (features · choix
# du modèle · validation glissante · résultats). Prérequis identique à P5
# (stationarité posée), mais optionnel dans le parcours. Estimation UNIQUEMENT
# sur le train (validation à origine glissante) ; aucune métrique de test ici.
#
# Aides sourcées globalement avant : ml_registry.R, ml_helpers.R, ml_plots.R,
# stationarity_helpers.R (.stat_guard-like via .ml_guard), econometrics_helpers.R
# (runs_set/runs_get, réutilisés tels quels — le magasin de runs est générique),
# context.R, serialization.R, session_store.R, explore_helpers.R (.exp_mode/.exp_dim).
# ==============================================================================

# ==============================================================================
# PHASE 1 — Registre, features, entraînement, diagnostics
# ==============================================================================

#* Registre des modèles ML (métadonnée + disponibilité calculée à chaud + 3
#* préréglages par modèle). Ne dépend d'aucune session.
#* @get /api/ml/registry
#* @serializer unboxedJSON
function() {
  clean_for_json(ml_registry_public())
}

#* Fabrique de features temporelles causales : aperçu de la matrice + liste des
#* features avec explication FR. Config journalisée au contexte.
#* @post /api/ml/features
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .ml_guard(body, res); if (!is.null(g$err)) return(g$err)
  sid <- g$sid; sp <- g$sp; s <- g$series

  config <- ml_normalize_config(body$config %||% list(), sp)
  full <- ml_build_matrix(sid, sp, s, config)
  if (!is.null(full$error_fr)) {
    res$status <- 400
    return(clean_for_json(list(error = TRUE, message_fr = full$error_fr)))
  }

  ctx_set(sid, c("ml", "features", s), config)
  ctx_mark_visited(sid, "ml")

  preview <- utils::head(full$df[, setdiff(names(full$df), ".idx"), drop = FALSE], 8)
  clean_for_json(list(available = TRUE, series = s, label = sp_label(sp, s),
    n_rows = nrow(full$df), dropped_rows = full$dropped, n_total = full$n_total,
    feature_cols = as.list(full$feature_cols), features = ml_feature_catalog(full),
    preview = preview, config = config))
}

#* Entraîne un modèle ML par validation à ORIGINE GLISSANTE (jamais de K-fold
#* aléatoire) : baselines naïve/naïve saisonnière systématiques, métriques
#* RMSE/MAE/MAPE/SMAPE (moyenne ± écart-type sur les origines), importance des
#* variables, graphique des prévisions par origine. Réentraîne ensuite sur tout
#* le train (run stocké, is_frozen:false) et journalise dans context.models
#* (liste PARTAGÉE avec l'économétrie — la comparaison de l'étape 7 lira les deux).
#* @post /api/ml/train
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .ml_guard(body, res); if (!is.null(g$err)) return(g$err)
  sid <- g$sid; sp <- g$sp; s <- g$series

  # REDESSIN (`replot`) : les graphiques sont nés d'un entraînement, mais la
  # fenêtre a changé de taille depuis. On les reconstruit depuis le run stocké.
  # Rejouer l'entraînement relancerait la validation à origine glissante — un
  # ajustement du modèle PAR ORIGINE — et inscrirait un run de plus dans le
  # panneau « Modèles estimés », partagé avec l'économétrie.
  if (isTRUE(body$replot)) {
    rec <- runs_get(sid, as.character(body$run_id %||% "")[1])
    if (is.null(rec) || !identical(rec$meta$module, "ml"))
      return(clean_for_json(list(available = TRUE, ok = FALSE, replot = TRUE,
        message_fr = "Rien à redessiner : ce modèle entraîné n'est plus en mémoire.")))
    mode <- .exp_mode(body$theme)
    w <- .exp_dim(body$width_in, 8); h_in <- .exp_dim(body$height_in, 3.4)
    return(clean_for_json(list(available = TRUE, ok = TRUE, replot = TRUE,
      run_id = as.character(body$run_id)[1],
      svgs = ml_run_svgs(rec$meta, mode, w, h_in), width = w, height = h_in)))
  }

  model_id <- as.character(body$model_id %||% "")[1]
  m <- ml_registry_find(model_id)
  if (is.null(m)) {
    res$status <- 400
    return(clean_for_json(list(error = TRUE, message_fr = "Modèle ML inconnu.")))
  }
  av <- model_availability(m)
  if (!isTRUE(av$available)) {
    res$status <- 400
    return(clean_for_json(list(error = TRUE, message_fr = av$unavailable_reason_fr)))
  }

  config <- ml_normalize_config(body$config %||% list(), sp)
  preset_id <- as.character(body$preset %||% "")[1]
  preset_vals <- if (nzchar(preset_id)) (m$presets[[preset_id]] %||% list()) else list()
  defaults <- list(); for (p in m$params) if (!is.null(p$default)) defaults[[p$name]] <- p$default
  params <- utils::modifyList(utils::modifyList(defaults, preset_vals), body$params %||% list())

  mode <- .exp_mode(body$theme)
  w <- .exp_dim(body$width_in, 8); h_in <- .exp_dim(body$height_in, 3.4)

  full <- ml_build_matrix(sid, sp, s, config)
  if (!is.null(full$error_fr)) {
    res$status <- 400
    return(clean_for_json(list(error = TRUE, message_fr = full$error_fr)))
  }

  cv <- ml_rolling_origin_cv(full, model_id, params, body$cv %||% list(), res)
  if (!is.null(cv$err)) return(cv$err)

  metrics <- ml_aggregate_metrics(cv$folds)
  beats_naive  <- metrics$model$rmse$mean < metrics$naive$rmse$mean
  beats_snaive <- metrics$model$rmse$mean < metrics$snaive$rmse$mean

  final_fit <- tryCatch(ml_fit(model_id, full$df, full$feature_cols, params), error = function(e) e)
  if (inherits(final_fit, "error")) {
    res$status <- 400
    return(clean_for_json(list(error = TRUE, message_fr = sprintf(
      "L'entraînement final (sur tout le train) a échoué : %s", conditionMessage(final_fit)))))
  }
  importance <- ml_variable_importance(model_id, final_fit, full$feature_cols)
  spec_fr <- ml_spec_fr(model_id, m$label_fr, params, length(full$feature_cols))

  run_id <- uuid::UUIDgenerate()
  meta <- list(module = "ml", model_id = model_id, label_fr = m$label_fr, series = s,
    spec_fr = spec_fr, config = config, params = params, preset = preset_id,
    feature_cols = as.list(full$feature_cols), cv_folds = cv$folds,
    cv_info = list(h = cv$h, initial = cv$initial, step = cv$step, n_origins = cv$n_origins),
    metrics = metrics, beats_naive = beats_naive, beats_snaive = beats_snaive,
    importance = importance, period = full$period)

  # Même constructeur que le redessin, alimenté par le `meta` qui vient d'être
  # bâti : ce qui est dessiné ici et ce qui le sera plus tard à une autre largeur
  # ne peuvent pas diverger.
  svgs <- ml_run_svgs(meta, mode, w, h_in)

  runs_set(sid, run_id, list(
    object = list(fit = final_fit, feature_cols = full$feature_cols, config = config, model_id = model_id),
    meta = meta, is_frozen = FALSE, model_id = model_id, series = s, params = params,
    at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S")))

  ctx_append(sid, "models", list(run_id = run_id, model_id = model_id, label_fr = m$label_fr,
    module = "ml", series = list(s), multivariate = FALSE, spec_fr = spec_fr,
    aic = NA_real_, bic = NA_real_, hypotheses_status = NA_character_,
    at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S")))
  ctx_mark_visited(sid, "ml")
  ctx_log_decision(sid, "ml", sprintf(
    "Modèle ML entraîné : %s sur %s (validation glissante, %d origine(s), h=%d), RMSE %s vs naïve saisonnière %s (%s la naïve saisonnière).",
    m$label_fr, s, cv$n_origins, cv$h,
    formatC(metrics$model$rmse$mean, digits = 4, format = "g"),
    formatC(metrics$snaive$rmse$mean, digits = 4, format = "g"),
    if (beats_snaive) "bat" else "ne bat pas"))

  clean_for_json(list(available = TRUE, run_id = run_id, model_id = model_id, label_fr = m$label_fr,
    series = s, spec_fr = spec_fr, config = config, params = params,
    feature_cols = as.list(full$feature_cols), cv_info = meta$cv_info,
    metrics = metrics, beats_naive = beats_naive, beats_snaive = beats_snaive,
    importance = importance, svgs = svgs, width = w, height = h_in))
}

#* Diagnostics de la validation glissante d'un run ML : ACF des erreurs à un
#* pas, erreurs par origine (dégradation ?), prédit vs observé.
#* @post /api/ml/diagnostics
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  sid <- body$sid
  if (is.null(sid) || !session_exists(sid)) {
    res$status <- 404
    return(clean_for_json(list(error = TRUE, message_fr = "Session introuvable ou expirée. Importez de nouveau vos données.")))
  }
  run_id <- as.character(body$run_id %||% "")[1]
  rec <- runs_get(sid, run_id)
  if (is.null(rec) || !identical(rec$meta$module, "ml")) {
    res$status <- 404
    return(clean_for_json(list(error = TRUE,
      message_fr = "Modèle ML introuvable : il a peut-être expiré (session de 4 h) ou le run_id est invalide. Réentraînez le modèle.")))
  }
  mode <- .exp_mode(body$theme)
  w <- .exp_dim(body$width_in, 8); h_in <- .exp_dim(body$height_in, 3.2)

  folds <- rec$meta$cv_folds
  h1_resid <- vapply(folds, function(f) f$truth[1] - f$pred[1], numeric(1))
  h1_truth <- vapply(folds, function(f) f$truth[1], numeric(1))
  h1_pred  <- vapply(folds, function(f) f$pred[1], numeric(1))
  origin_dates <- vapply(folds, function(f) f$origin_date, character(1))
  errors_by_origin <- vapply(folds, function(f) sqrt(mean((f$truth - f$pred)^2)), numeric(1))

  n_resid <- sum(is.finite(h1_resid))
  tests <- list()
  svgs <- list()

  if (n_resid >= 8) {
    ac <- stats::acf(h1_resid[is.finite(h1_resid)], plot = FALSE, na.action = stats::na.pass)
    df_acf <- data.frame(lag = as.integer(ac$lag[-1]), value = as.numeric(ac$acf[-1]))
    ci <- stats::qnorm(0.975) / sqrt(n_resid)
    svgs$resid_acf <- gg_render(plot_resid_acf(df_acf, ci, mode), w, h_in, mode = mode)

    ljb <- tryCatch(stats::Box.test(h1_resid[is.finite(h1_resid)],
      lag = min(10L, max(1L, floor(n_resid / 2))), type = "Ljung-Box"), error = function(e) NULL)
    if (!is.null(ljb)) {
      reject <- unname(ljb$p.value) < 0.05
      tests[[length(tests) + 1L]] <- list(id = "ljung_box_h1",
        label_fr = "Ljung-Box sur les erreurs à un pas",
        h0_fr = "Les erreurs de prévision à un pas ne sont pas autocorrélées.",
        h1_fr = "Il reste une structure temporelle exploitable dans les erreurs.",
        stats = list(list(label = "Q", value = round(unname(ljb$statistic), 3))),
        p_value = unname(ljb$p.value), reject = reject, status = if (reject) "warning" else "ok",
        message_fr = if (reject)
          "Autocorrélation résiduelle détectée : une structure temporelle reste non captée ; augmentez les retards ou la fenêtre glissante."
          else "Pas d'autocorrélation résiduelle notable sur les erreurs à un pas.")
    }
  }
  svgs$errors_by_origin <- gg_render(plot_ml_errors_by_origin(origin_dates, errors_by_origin, mode), w, h_in, mode = mode)
  svgs$pred_vs_observed <- gg_render(plot_ml_pred_vs_observed(h1_truth, h1_pred, mode), w, h_in, mode = mode)

  degrade <- FALSE
  if (length(errors_by_origin) >= 4) {
    half <- floor(length(errors_by_origin) / 2)
    degrade <- mean(utils::tail(errors_by_origin, half)) > 1.15 * mean(utils::head(errors_by_origin, half))
  }
  degrade_fr <- if (degrade)
    "L'erreur par origine s'aggrave sur la seconde moitié de la période de validation : le modèle se dégrade dans le temps (dérive possible, ou tendance qui s'éloigne du domaine observé)."
    else "L'erreur par origine ne montre pas de dégradation nette dans le temps."

  # REDESSIN : tout ce qui précède est un recalcul déterministe et bon marché à
  # partir des plis déjà stockés, mais la journalisation, elle, ne doit pas être
  # rejouée : sans cette porte, chaque redimensionnement de la fenêtre aurait
  # ajouté une ligne « Diagnostics ML de … » au journal des décisions, donc au
  # rapport de l'étape 9.
  if (isTRUE(body$replot)) {
    return(clean_for_json(list(available = TRUE, ok = TRUE, replot = TRUE,
      run_id = run_id, svgs = svgs, width = w, height = h_in)))
  }

  ctx_log_decision(sid, "ml", sprintf("Diagnostics ML de « %s » : %s",
    rec$meta$label_fr %||% rec$model_id, if (degrade) "dégradation dans le temps observée" else "pas de dégradation nette"))

  clean_for_json(list(available = TRUE, run_id = run_id, model_id = rec$model_id,
    label_fr = rec$meta$label_fr, tests = tests, degradation = degrade, degradation_fr = degrade_fr,
    svgs = svgs, width = w, height = h_in))
}

#* Liste des runs estimés dans la session (panneau « Modèles estimés », partagé
#* avec l'économétrie — même magasin context.models).
#* @post /api/ml/runs
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  sid <- body$sid
  if (is.null(sid) || !session_exists(sid)) {
    res$status <- 404
    return(clean_for_json(list(error = TRUE, message_fr = "Session introuvable ou expirée. Importez de nouveau vos données.")))
  }
  ctx <- ctx_get(sid)
  clean_for_json(list(models = ctx$models %||% list()))
}
