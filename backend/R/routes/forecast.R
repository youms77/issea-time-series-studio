# ==============================================================================
# ISSEA Time Series Studio — Endpoints Prévision & Comparaison (P7 / TS-080)
# ------------------------------------------------------------------------------
# « Puis-je faire confiance à ces modèles, et que va-t-il se passer ? » — trois
# actions : évaluation sur le TEST réservé (irréversible, fige les runs),
# prévision au-delà de l'échantillon, recommandations FR (improve-hints).
#
# Aides sourcées globalement avant : forecast_helpers.R, forecast_plots.R,
# econometrics_helpers.R (runs_get/runs_set, .tc), ml_helpers.R, context.R,
# serialization.R, session_store.R, db.R (history_insert), gg_theme.R.
# ==============================================================================

#' Le run appartient-il au module ML (context.models$module == "ml") ou à
#' l'économétrie (tous les autres modules) ? Sert à distinguer le libellé de
#' famille affiché au frontend.
.fc_family_label <- function(rec) if (identical(rec$meta$module, "ml")) "ml" else "econometrics"

#' Statut d'hypothèses d'un run. Il n'est PAS dans rec$meta (qui vient de
#' econ_fit) : il est écrit APRÈS coup dans context.models par l'endpoint
#' /api/econometrics/diagnostics. On le relit donc depuis le contexte.
.fc_hypotheses_status <- function(ctx_models, run_id) {
  for (m in ctx_models) {
    if (identical(m$run_id, run_id)) {
      s <- m$hypotheses_status
      return(if (is.null(s) || !nzchar(as.character(s))) NA_character_ else as.character(s))
    }
  }
  NA_character_
}

#' Construit une ligne de résultat homogène {run_id, model_id, label_fr,
#' module, series, metrics, aic, bic, is_frozen} pour UNE série d'un run
#' (explose les runs multivariés en une ligne par série, pour comparaison
#' honnête avec les modèles univariés de la même série).
.fc_result_row <- function(rec, run_id, series1, fc, truth_vec, last_train_value,
                            hypotheses_status = NA_character_) {
  ps <- fc$per_series[[series1]]
  m <- fc_metrics(truth_vec, ps$mean)
  m$theil_u <- fc_theil_u(truth_vec, ps$mean, last_train_value)
  list(run_id = run_id, model_id = rec$model_id, label_fr = rec$meta$label_fr %||% rec$model_id,
       module = rec$meta$module, family = .fc_family_label(rec), series = series1,
       multivariate = length(rec$series) > 1,
       aic = rec$meta$criteria$aic %||% NA_real_, bic = rec$meta$criteria$bic %||% NA_real_,
       hypotheses_status = hypotheses_status,
       metrics = m, mean = ps$mean, errors = truth_vec - ps$mean,
       is_baseline = FALSE, is_frozen = isTRUE(rec$is_frozen))
}

# ==============================================================================
# 1) POST /api/forecast/evaluate-test — L'ACTION (irréversible)
# ==============================================================================

#* Évalue les runs sélectionnés sur le jeu de test réservé à l'import : fige
#* ces runs (is_frozen:true — réestimation refusée ensuite), inverse les
#* transformations pour comparer à l'échelle d'origine, calcule les métriques
#* de test (RMSE/MAE/MAPE/SMAPE/Theil U), les baselines naïves, le test de
#* Diebold-Mariano entre toutes les paires, un classement, un graphique de la
#* zone de test, et journalise une ligne d'historique léger.
#* @post /api/forecast/evaluate-test
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .fc_guard(body, res); if (!is.null(g$err)) return(g$err)
  sid <- g$sid; sp <- g$sp
  mode <- .exp_mode(body$theme)
  w <- .exp_dim(body$width_in, 9); h_in <- .exp_dim(body$height_in, 4)

  # REDESSIN (`replot`) : PORTE LA PLUS IMPORTANTE DE L'APPLICATION. L'évaluation
  # sur le test est l'action irréversible du parcours — elle fige les runs,
  # réécrit `context.evaluation` et insère une ligne dans l'historique en base.
  # La rejouer parce que la fenêtre a changé de taille aurait ajouté une ligne
  # d'historique à chaque coup de souris sur le bord de l'écran, et redaté un
  # verdict que l'utilisateur croyait figé. On se contente donc de re-rendre les
  # données mémorisées au moment de l'évaluation.
  # Le redessin sert aussi de commande d'AFFICHAGE : quels modèles montrer
  # (`show_runs`) et sur quelle profondeur d'historique (`hist_full`). Ces deux
  # réglages ne touchent que le dessin — métriques, classement et Diebold-Mariano
  # restent ceux de l'évaluation, calculés sur tous les modèles retenus.
  if (isTRUE(body$replot)) {
    cds <- store_get(sid, "forecast_eval_charts")
    if (is.null(cds)) return(clean_for_json(list(available = TRUE, ok = FALSE, replot = TRUE,
      message_fr = "Rien à redessiner : aucune évaluation en mémoire.")))
    show_runs <- as.character(unlist(body$show_runs %||% character(0)))
    hist_full <- isTRUE(body$hist_full)
    charts <- lapply(cds, function(cd) fc_test_chart_svg(cd, mode, w, h_in,
                                                         show_runs = show_runs, hist_full = hist_full))
    return(clean_for_json(list(available = TRUE, ok = TRUE, replot = TRUE,
      charts = charts, width = w, height = h_in)))
  }

  run_ids <- as.character(unlist(body$run_ids %||% character(0)))
  if (length(run_ids) == 0) {
    res$status <- 400
    return(clean_for_json(list(error = TRUE, message_fr = "Sélectionnez au moins un modèle à évaluer.")))
  }
  metric_used <- as.character(body$metric %||% "rmse")[1]
  if (!(metric_used %in% c("rmse", "mae", "mape", "smape"))) metric_used <- "rmse"

  ts <- forecast_test_set(sid, sp)
  if (is.null(ts)) {
    res$status <- 400
    return(clean_for_json(list(error = TRUE,
      message_fr = "Aucun test n'a été réservé à l'import : la comparaison honnête sur le test est impossible. Repli proposé : comparez les modèles ML par leur validation glissante (étape 6) et les modèles économétriques par AIC/BIC (étape 5) ; ce ne sont pas des métriques comparables entre familles, à interpréter avec prudence.",
      fallback = list(note_fr = "Repli honnête : pas de comparaison sur le test."))))
  }
  if (isTRUE(ts$misaligned)) {
    res$status <- 400
    return(clean_for_json(list(error = TRUE,
      message_fr = "Le nombre d'observations préparées ne correspond plus au train + test réservé (la Préparation a peut-être changé la fréquence, ex. agrégation de calendrier) : le test n'est plus aligné. Vérifiez la Préparation ou réservez un nouveau test à l'import.")))
  }

  recs <- stats::setNames(lapply(run_ids, function(rid) runs_get(sid, rid)), run_ids)
  missing_ids <- run_ids[vapply(recs, is.null, logical(1))]
  if (length(missing_ids) > 0) {
    res$status <- 404
    return(clean_for_json(list(error = TRUE, message_fr = sprintf(
      "Modèle(s) introuvable(s) (expiré ou run_id invalide) : %s.", paste(missing_ids, collapse = ", ")))))
  }

  ctx_models <- ctx_get(sid)$models %||% list()
  rows <- list(); forecasts_by_series <- list(); failures <- list()
  for (rid in run_ids) {
    rec <- recs[[rid]]
    fc <- forecast_dispatch(sid, sp, rec, ts$test_dates)
    if (!isTRUE(fc$available)) { failures[[rid]] <- fc$message_fr %||% "Échec de prévision."; next }
    for (s in names(fc$per_series)) {
      truth_vec <- as.numeric(ts$test_values[[s]])
      last_train <- utils::tail(as.numeric(store_get(sid, "series_values")[[s]])[seq_len(length(store_get(sid,"series_dates")) - ts$h)], 1)
      row <- .fc_result_row(rec, rid, s, fc, truth_vec, last_train,
                             .fc_hypotheses_status(ctx_models, rid))
      row$detail_fr <- fc$detail_fr; row$warnings_fr <- as.list(fc$warnings_fr %||% character(0))
      rows[[length(rows) + 1L]] <- row
      forecasts_by_series[[s]] <- forecasts_by_series[[s]] %||% list()
      forecasts_by_series[[s]][[length(forecasts_by_series[[s]]) + 1L]] <- list(
        run_id = rid, label_fr = rec$meta$label_fr %||% rec$model_id, mean = fc$per_series[[s]]$mean,
        lower95 = fc$per_series[[s]]$lower[["95"]], upper95 = fc$per_series[[s]]$upper[["95"]])
    }
  }
  if (length(rows) == 0) {
    res$status <- 400
    return(clean_for_json(list(error = TRUE, message_fr = "Aucun des modèles sélectionnés n'a pu être évalué.",
      failures = failures)))
  }

  # ---- Séries couvertes : baselines + classement + DM + graphique, par série ----
  all_series <- unique(vapply(rows, function(r) r$series, character(1)))
  by_series <- list(); chart_data <- list()
  for (s in all_series) {
    s_rows <- Filter(function(r) identical(r$series, s), rows)
    truth_vec <- as.numeric(ts$test_values[[s]])
    period <- sp$period %||% 1L
    last_train <- utils::tail(as.numeric(store_get(sid, "series_values")[[s]])[seq_len(length(store_get(sid,"series_dates")) - ts$h)], 1)

    for (kind in c("naive", "snaive")) {
      bfc <- forecast_baseline(sid, s, ts$test_dates, period, kind)
      m <- fc_metrics(truth_vec, bfc$per_series[[s]]$mean)
      m$theil_u <- fc_theil_u(truth_vec, bfc$per_series[[s]]$mean, last_train)
      s_rows[[length(s_rows) + 1L]] <- list(run_id = NA_character_, model_id = kind,
        label_fr = bfc$label_fr, module = "baseline", family = "baseline", series = s,
        multivariate = FALSE, aic = NA_real_, bic = NA_real_, hypotheses_status = NA_character_,
        metrics = m, mean = bfc$per_series[[s]]$mean, errors = truth_vec - bfc$per_series[[s]]$mean,
        is_baseline = TRUE, is_frozen = TRUE, detail_fr = bfc$detail_fr, warnings_fr = list())
    }
    ranked <- fc_rank_rows(s_rows, metric_used)

    dm_tests <- list()
    non_base <- Filter(function(r) !isTRUE(r$is_baseline), ranked)
    if (length(non_base) >= 2) {
      for (i in seq_len(length(non_base) - 1L)) for (j in seq(i + 1L, length(non_base))) {
        a <- non_base[[i]]; b <- non_base[[j]]
        tc <- fc_dm_testcard(a$label_fr, b$label_fr, a$errors, b$errors, h_ahead = 1L)
        if (!is.null(tc)) dm_tests[[length(dm_tests) + 1L]] <- c(tc, list(run_id_a = a$run_id, run_id_b = b$run_id))
      }
    }
    hints <- forecast_improve_hints(ranked, metric_used)

    # ---- Graphique : zone de test, observé + prévisions superposées + ruban ----
    inv <- function(x) invert_p3_transform(x, sp$transform[[s]] %||% list(method = "none"))
    all_vals <- fill_internal_na(sp_vector(sp, s))
    n_hist_show <- min(length(sp$dates), max(3L * (sp$period %||% 1L), 24L))
    hist_df <- data.frame(date = as.Date(utils::tail(sp$dates, n_hist_show)),
                          value = inv(utils::tail(all_vals, n_hist_show)))
    # L'historique ENTIER est mémorisé lui aussi : l'utilisateur doit pouvoir
    # basculer entre « zone de test » et « période complète » sans que
    # l'application ait à ré-évaluer quoi que ce soit.
    hist_all_df <- data.frame(date = as.Date(sp$dates), value = inv(all_vals))
    obs_test_df <- data.frame(date = as.Date(ts$test_dates), value = truth_vec)
    fseries <- forecasts_by_series[[s]] %||% list()
    # `run_id` accompagne désormais chaque courbe : c'est lui qui permet de
    # n'afficher qu'une sélection de modèles au redessin.
    fc_df <- if (length(fseries) > 0) do.call(rbind, lapply(fseries, function(f)
      data.frame(date = as.Date(ts$test_dates), value = f$mean, model = f$label_fr,
                 run_id = f$run_id, stringsAsFactors = FALSE))) else
      data.frame(date = as.Date(character(0)), value = numeric(0),
                 model = character(0), run_id = character(0), stringsAsFactors = FALSE)
    # Un ruban PAR modèle : quand un seul est affiché, c'est le sien qu'on veut voir.
    ribbons <- list()
    for (f in fseries) if (!is.null(f$lower95) && !is.null(f$upper95))
      ribbons[[f$run_id]] <- data.frame(date = as.Date(ts$test_dates),
                                        lower = f$lower95, upper = f$upper95)
    best_id <- if (length(non_base) > 0) non_base[[1]]$run_id else NA_character_
    best_ribbon <- if (!is.na(best_id)) ribbons[[best_id]] else NULL

    # Données du graphique mémorisées puis rendues : le redessin à une autre
    # largeur repartira EXACTEMENT d'ici, sans ré-évaluer (cf. porte `replot`).
    chart_data[[s]] <- list(hist_df = hist_df, hist_all_df = hist_all_df,
                            obs_test_df = obs_test_df, fc_df = fc_df,
                            ribbons = ribbons, best_ribbon = best_ribbon,
                            best_run_id = best_id, test_start = ts$test_dates[1])
    chart_svg <- fc_test_chart_svg(chart_data[[s]], mode, w, h_in)

    by_series[[s]] <- list(series = s, label = sp_label(sp, s), ranking = ranked, dm_tests = dm_tests,
      improve_hints = hints, chart_svg = chart_svg)
  }
  store_set(sid, "forecast_eval_charts", chart_data)

  # ---- Figeage (is_frozen) des runs évalués + context.evaluation + historique ----
  for (rid in run_ids) if (is.null(failures[[rid]])) {
    rec <- recs[[rid]]; rec$is_frozen <- TRUE
    runs_set(sid, rid, rec)
  }
  primary_series <- all_series[1]
  best_row <- by_series[[primary_series]]$ranking
  best_row <- if (length(best_row) > 0) Filter(function(r) !isTRUE(r$is_baseline), best_row) else list()
  best_summary <- if (length(best_row) > 0) best_row[[1]] else NULL

  ctx_meta <- ctx_get(sid)$meta %||% list()

  # Classement ALLÉGÉ journalisé au contexte (série principale). L'évaluation est
  # irréversible : ce qu'elle établit doit être retrouvable sans la relancer.
  # Sans cela le rapport (P9) devrait ré-évaluer pour afficher un classement —
  # or TS-001 §2 fait du contexte la source de vérité, et une ré-évaluation
  # serait à la fois coûteuse et contraire à l'esprit du figeage. On retire
  # `errors`/`mean` (vecteurs bruts, lourds et sans usage en aval).
  lean_rank <- lapply(by_series[[primary_series]]$ranking, function(r) list(
    rank = r$rank, run_id = r$run_id %||% NA_character_, label_fr = r$label_fr,
    module = r$module %||% NA_character_, is_baseline = isTRUE(r$is_baseline),
    rmse = r$metrics$rmse %||% NA_real_, mae = r$metrics$mae %||% NA_real_,
    mape = r$metrics$mape %||% NA_real_, smape = r$metrics$smape %||% NA_real_,
    theil_u = r$metrics$theil_u %||% NA_real_,
    aic = r$aic %||% NA_real_, bic = r$bic %||% NA_real_,
    hypotheses_status = r$hypotheses_status %||% NA_character_))
  lean_dm <- lapply(by_series[[primary_series]]$dm_tests, function(t) list(
    label_fr = t$label_fr, h0_fr = t$h0_fr, h1_fr = t$h1_fr,
    statistic = if (length(t$stats) > 0) t$stats[[1]]$value else NA_real_,
    p_value = t$p_value %||% NA_real_, reject = isTRUE(t$reject),
    message_fr = t$message_fr %||% ""))

  ctx_set(sid, "evaluation", list(
    metric_used = metric_used, primary_series = primary_series,
    best_model = if (!is.null(best_summary)) best_summary$label_fr else NA_character_,
    best_metric_value = if (!is.null(best_summary)) best_summary$metrics[[metric_used]] else NA_real_,
    test_h = ts$h,
    ranking = lean_rank, dm_tests = lean_dm,
    run_ids = as.list(run_ids), at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S")))
  ctx_mark_visited(sid, "forecast")
  ctx_log_decision(sid, "forecast", sprintf(
    "Évaluation sur le test (%d observation(s)) : %d modèle(s) figé(s), meilleur = %s (%s = %s).",
    ts$h, length(run_ids) - length(failures),
    if (!is.null(best_summary)) best_summary$label_fr else "n.d.", toupper(metric_used),
    if (!is.null(best_summary)) formatC(best_summary$metrics[[metric_used]], digits = 4, format = "g") else "n.d."))

  # NOTE : `<-` et NON `<<-` ici. L'expression d'un tryCatch() est évaluée dans
  # le CADRE APPELANT (ce handler) : un `<<-` y sauterait donc directement à
  # l'environnement englobant (le global) et créerait une variable parasite, en
  # laissant la locale à FALSE — l'insertion réussissait mais le drapeau
  # renvoyé au frontend restait faux.
  history_written <- FALSE
  if (!is.null(req$user) && !is.null(best_summary)) {
    tryCatch({
      history_insert(req$user$user_id, ctx_meta$dataset_name %||% NA_character_,
        ctx_meta$n_series %||% length(sp$values), ctx_meta$n_obs %||% NA_integer_,
        ctx_meta$frequency %||% sp$freq, best_summary$label_fr, metric_used,
        as.numeric(best_summary$metrics[[metric_used]]))
      history_written <- TRUE
    }, error = function(e) NULL)
  }

  # ---- Nettoyage des champs internes (errors/mean bruts) avant sérialisation ----
  strip_internal <- function(r) { r$errors <- NULL; r$mean <- NULL; r }
  for (s in names(by_series)) by_series[[s]]$ranking <- lapply(by_series[[s]]$ranking, strip_internal)

  clean_for_json(list(available = TRUE, test_h = ts$h, test_dates = ts$test_dates,
    metric_used = metric_used, series = all_series, primary_series = primary_series,
    by_series = by_series, failures = failures, history_written = history_written,
    width = w, height = h_in))
}

# ==============================================================================
# 2) POST /api/forecast/future — prévision AU-DELÀ de l'échantillon
# ==============================================================================

#* Prévoit `run_id` sur `h` pas au-delà de la fin du train (intervalles 80/95 %,
#* transformations inversées, panneau volatilité pour GARCH, scénario optionnel
#* pour VAR/VECM/ARDL). Refuse si le run n'est pas figé ET qu'un test existait
#* (il faut d'abord évaluer) ; autorisé directement si aucun test n'a jamais
#* existé (signalé).
#* @post /api/forecast/future
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .fc_guard(body, res); if (!is.null(g$err)) return(g$err)
  sid <- g$sid; sp <- g$sp
  run_id <- as.character(body$run_id %||% "")[1]

  # REDESSIN : on re-rend l'éventail depuis les données mémorisées, sans
  # re-prévoir. Re-prévoir aurait remplacé `context.forecast` (donc le tableau du
  # rapport) et, pour les familles dé-stationnarisées de l'extérieur, RETIRÉ 400
  # trajectoires — dont les quantiles empiriques auraient légèrement bougé : le
  # dessin élargi n'aurait alors plus été celui commenté par l'utilisateur.
  if (isTRUE(body$replot)) {
    cd <- store_get(sid, paste0("forecast_future_charts::", run_id))
    if (is.null(cd)) return(clean_for_json(list(available = TRUE, ok = FALSE, replot = TRUE,
      message_fr = "Rien à redessiner : aucune prévision en mémoire pour ce modèle.")))
    w <- .exp_dim(body$width_in, 9); h_in <- .exp_dim(body$height_in, 4)
    return(clean_for_json(list(available = TRUE, ok = TRUE, replot = TRUE, run_id = run_id,
      svgs = fc_future_svgs(cd, .exp_mode(body$theme), w, h_in), width = w, height = h_in)))
  }

  rec <- runs_get(sid, run_id)
  if (is.null(rec)) {
    res$status <- 404
    return(clean_for_json(list(error = TRUE, message_fr = "Modèle introuvable : il a peut-être expiré (session de 4 h) ou le run_id est invalide.")))
  }
  h <- suppressWarnings(as.integer(body$h %||% 12L)); if (is.na(h) || h < 1L) h <- 12L
  h <- min(h, 120L)
  test_h <- forecast_test_reserved(sid)
  had_test_but_not_frozen <- test_h > 0 && !isTRUE(rec$is_frozen)
  if (had_test_but_not_frozen) {
    res$status <- 400
    return(clean_for_json(list(error = TRUE,
      message_fr = "Un test a été réservé à l'import : évaluez d'abord ce modèle sur le test (« Évaluer sur le jeu de test ») avant de prévoir le futur : on ne prévoit pas un modèle qui n'a pas encore fait ses preuves.")))
  }
  mode <- .exp_mode(body$theme)
  w <- .exp_dim(body$width_in, 9); h_in <- .exp_dim(body$height_in, 4)
  scenario <- body$scenario %||% NULL
  if (!is.null(scenario) && is.list(scenario) && length(scenario) > 0 && is.null(names(scenario))) scenario <- NULL

  last_date <- utils::tail(sp$dates, 1)
  dates <- forecast_future_dates(last_date, sp$freq, h)

  fc <- forecast_dispatch(sid, sp, rec, dates, scenario)
  if (!isTRUE(fc$available)) {
    res$status <- 400
    return(clean_for_json(list(error = TRUE, message_fr = fc$message_fr %||% "La prévision a échoué.")))
  }

  series_out <- list(); svgs <- list(); chart_data <- list(panels = list())
  for (s in names(fc$per_series)) {
    ps <- fc$per_series[[s]]
    n_hist_show <- min(length(sp$dates), max(3L * (sp$period %||% 1L), 24L))
    hist_vals <- invert_p3_transform(utils::tail(fill_internal_na(sp_vector(sp, s)), n_hist_show),
                                      sp$transform[[s]] %||% list(method = "none"))
    hist_df <- data.frame(date = as.Date(utils::tail(sp$dates, n_hist_show)), value = hist_vals)
    has_bands <- !is.null(ps$lower[["80"]]) && !is.null(ps$lower[["95"]])
    table_rows <- if (has_bands)
      data.frame(date = dates, mean = ps$mean, lower80 = ps$lower[["80"]], upper80 = ps$upper[["80"]],
                 lower95 = ps$lower[["95"]], upper95 = ps$upper[["95"]])
    else data.frame(date = dates, mean = ps$mean)
    if (has_bands) {
      fc_df <- data.frame(date = dates, mean = ps$mean, lower80 = ps$lower[["80"]], upper80 = ps$upper[["80"]],
                          lower95 = ps$lower[["95"]], upper95 = ps$upper[["95"]])
      chart_data$panels[[s]] <- list(hist_df = hist_df, fc_df = fc_df)
    }
    series_out[[s]] <- list(series = s, label = sp_label(sp, s), dates = dates,
      mean = ps$mean, lower80 = ps$lower[["80"]], upper80 = ps$upper[["80"]],
      lower95 = ps$lower[["95"]], upper95 = ps$upper[["95"]], table = table_rows)
  }
  if (!is.null(fc$sigma)) { chart_data$sigma <- fc$sigma; chart_data$sigma_dates <- dates }

  # Données mémorisées puis rendues : le redessin à une autre largeur repartira
  # EXACTEMENT d'ici, sans re-prévoir (cf. porte `replot`).
  store_set(sid, paste0("forecast_future_charts::", run_id), chart_data)
  svgs <- fc_future_svgs(chart_data, mode, w, h_in)

  # Journalisation de la prévision retenue (série principale) : sans elle, le
  # rapport (P9) devrait re-prévoir pour restituer un tableau — ce que TS-001 §2
  # interdit en faisant du contexte la source de vérité. Une nouvelle prévision
  # REMPLACE la précédente : c'est bien la dernière affichée à l'utilisateur qui
  # doit figurer au rapport, pas un empilement d'essais.
  fc_primary <- names(fc$per_series)[1]
  if (!is.null(fc_primary)) {
    ps <- fc$per_series[[fc_primary]]
    fc_rows <- lapply(seq_along(ps$mean), function(i) list(
      date = format(dates[i], "%Y-%m-%d"), point = ps$mean[i],
      lo80 = ps$lower[["80"]][i] %||% NA_real_, hi80 = ps$upper[["80"]][i] %||% NA_real_,
      lo95 = ps$lower[["95"]][i] %||% NA_real_, hi95 = ps$upper[["95"]][i] %||% NA_real_))
    ctx_set(sid, "forecast", list(
      run_id = run_id, model_fr = rec$meta$label_fr %||% rec$model_id,
      series = fc_primary, series_label = sp_label(sp, fc_primary),
      horizon = h, rows = fc_rows,
      has_intervals = !is.null(ps$lower[["80"]]),
      note_fr = fc$note_fr %||% "",
      warnings_fr = as.list(fc$warnings_fr %||% character(0)),
      no_test_existed = test_h == 0,
      at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S")))
  }

  ctx_log_decision(sid, "forecast", sprintf("Prévision future : %s sur %d pas (%s).",
    rec$meta$label_fr %||% rec$model_id, h, if (test_h == 0) "aucun test n'existait" else "modèle figé"))

  clean_for_json(list(available = TRUE, run_id = run_id, model_id = rec$model_id,
    label_fr = rec$meta$label_fr %||% rec$model_id, h = h, series = series_out,
    sigma = fc$sigma, detail_fr = fc$detail_fr, warnings_fr = as.list(fc$warnings_fr %||% character(0)),
    note_fr = fc$note_fr %||% "", no_test_existed = test_h == 0, svgs = svgs,
    width = w, height = h_in))
}

# ==============================================================================
# 3) POST /api/forecast/improve-hints — recommandations FR par règles
# ==============================================================================

#* Recommandations FR une fois le classement disponible (context.evaluation).
#* Recalculées à la demande à partir des mêmes runs déjà évalués.
#* @post /api/forecast/improve-hints
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  sid <- body$sid
  if (is.null(sid) || !session_exists(sid)) {
    res$status <- 404
    return(clean_for_json(list(error = TRUE, message_fr = "Session introuvable ou expirée. Importez de nouveau vos données.")))
  }
  ctx <- ctx_get(sid)
  ev <- ctx$evaluation
  if (is.null(ev) || is.null(ev$run_ids) || length(ev$run_ids) == 0) {
    res$status <- 400
    return(clean_for_json(list(error = TRUE, message_fr = "Aucune évaluation sur le test disponible : évaluez d'abord des modèles.")))
  }
  sp <- stationarity_prepared(sid)
  ts <- forecast_test_set(sid, sp)
  if (is.null(ts) || isTRUE(ts$misaligned)) {
    res$status <- 400
    return(clean_for_json(list(error = TRUE, message_fr = "Le test réservé n'est plus disponible ou alignable.")))
  }
  s <- ev$primary_series
  truth_vec <- as.numeric(ts$test_values[[s]])
  last_train <- utils::tail(as.numeric(store_get(sid, "series_values")[[s]])[seq_len(length(store_get(sid,"series_dates")) - ts$h)], 1)
  period <- sp$period %||% 1L
  rows <- list()
  for (rid in unlist(ev$run_ids)) {
    rec <- runs_get(sid, rid); if (is.null(rec)) next
    fc <- forecast_dispatch(sid, sp, rec, ts$test_dates)
    if (!isTRUE(fc$available) || is.null(fc$per_series[[s]])) next
    rows[[length(rows) + 1L]] <- .fc_result_row(rec, rid, s, fc, truth_vec, last_train)
  }
  for (kind in c("naive", "snaive")) {
    bfc <- forecast_baseline(sid, s, ts$test_dates, period, kind)
    m <- fc_metrics(truth_vec, bfc$per_series[[s]]$mean)
    rows[[length(rows) + 1L]] <- list(run_id = NA_character_, model_id = kind, label_fr = bfc$label_fr,
      module = "baseline", metrics = m, is_baseline = TRUE)
  }
  ranked <- fc_rank_rows(rows, ev$metric_used %||% "rmse")
  hints <- forecast_improve_hints(ranked, ev$metric_used %||% "rmse")
  clean_for_json(list(available = TRUE, series = s, headline_fr = hints$headline_fr, hints_fr = hints$hints_fr))
}
