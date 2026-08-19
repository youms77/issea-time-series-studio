# ==============================================================================
# ISSEA Time Series Studio — Aides Machine Learning (P6 / TS-070 · Phase 1)
# ------------------------------------------------------------------------------
# « Un modèle algorithmique fait-il mieux ? » — features temporelles CAUSALES sur
# la version PRÉPARÉE FIGÉE (série de niveau, comme econ_scale() sur les modèles
# non-ARMA-purs de P5), validation à ORIGINE GLISSANTE UNIQUEMENT (jamais de
# K-fold aléatoire sur du temporel), baseline naïve/naïve saisonnière SYSTÉMATIQUE,
# anti-fuite stricte.
#
# Invariant d'anti-fuite : les features « lag_k », « lag_s<période> », « roll_mean »,
# « roll_sd » à la ligne i ne lisent JAMAIS y[i] ni rien après — elles ne
# dépendent que de y[i-k], k ≥ 1 (respectivement de la fenêtre [i-w, i-1]). Une
# telle feature calculée UNE FOIS sur toute la série est donc rigoureusement
# ÉQUIVALENTE à la recalculer dans chaque pli d'entraînement (l'ensemble
# d'entraînement d'une origine o est justement { lignes ≤ o }, qui ne consultent
# jamais au-delà d'elles-mêmes). Le vrai risque de fuite est ailleurs : la
# PRÉVISION récursive à h pas doit, elle, être reconstruite pas à pas à partir
# des SEULES valeurs connues à l'origine + des prédictions déjà émises dans la
# même chaîne — jamais des vraies valeurs futures, même si elles existent dans
# le train (cf. ml_forecast_row / ml_rolling_origin_cv).
#
# Dépendances sourcées avant (globalement) : session_store.R, context.R,
# serialization.R, gg_theme.R, import_helpers.R (%||%), explore_helpers.R
# (fill_internal_na, cycle_positions), stationarity_helpers.R
# (stationarity_prepared, sp_vector, sp_label), econometrics_helpers.R
# (econ_build_xreg, réutilisé tel quel pour les indicatrices de rupture/atypique),
# recommend.R (econ_indicators), ml_registry.R (ML_MODEL_REGISTRY, ml_registry_find,
# model_availability).
# ==============================================================================

# ---- Garde commune : session + version préparée (+ série) --------------------

.ml_guard <- function(body, res, need_series = TRUE) {
  sid <- body$sid
  if (is.null(sid) || !session_exists(sid)) {
    res$status <- 404
    return(list(err = list(error = TRUE,
      message_fr = "Session introuvable ou expirée. Importez de nouveau vos données.")))
  }
  sp <- stationarity_prepared(sid)
  if (is.null(sp)) {
    res$status <- 400
    return(list(err = list(error = TRUE,
      message_fr = "Aucune série préparée : terminez d'abord la Préparation puis la Stationnarisation avant le Machine Learning.")))
  }
  s <- NULL
  if (need_series) {
    s <- as.character(body$series %||% "")[1]
    if (!(s %in% names(sp$values))) {
      res$status <- 400
      return(list(err = list(error = TRUE, message_fr = "Série invalide ou absente.")))
    }
  }
  list(sid = sid, sp = sp, series = s)
}

#' Horizon du test réservé à l'import (cohérence de l'horizon de validation).
ml_test_horizon <- function(sid) {
  split <- store_get(sid, "test_split")
  h <- suppressWarnings(as.integer(split$h %||% 0L))
  if (is.na(h) || h < 0L) 0L else h
}

# ==============================================================================
# CONFIGURATION DES FEATURES
# ==============================================================================

#' Normalise la config reçue du frontend (types, valeurs par défaut).
ml_normalize_config <- function(cfg, sp) {
  period <- sp$period %||% 1L
  lags <- suppressWarnings(as.integer(unlist(cfg$lags %||% seq_len(period + 1L))))
  lags <- sort(unique(lags[is.finite(lags) & lags >= 1L]))
  if (length(lags) == 0L) lags <- 1L
  w <- suppressWarnings(as.integer(cfg$roll_window %||% max(2L, period)))
  if (is.na(w) || w < 2L) w <- max(2L, period)
  list(
    lags = lags,
    seasonal_lag = isTRUE(cfg$seasonal_lag %||% (period >= 2L)),
    roll_window = w,
    calendar = isTRUE(cfg$calendar %||% TRUE),
    trend = isTRUE(cfg$trend %||% TRUE),
    include_dummies = as.character(unlist(cfg$include_dummies %||% character(0))),
    other_series = as.character(unlist(cfg$other_series %||% character(0)))
  )
}

# ==============================================================================
# FABRIQUE DE FEATURES (causale) — matrice complète sur le train
# ==============================================================================

#' Construit la matrice de features + cible sur TOUT le train, de façon causale.
#' Renvoie une liste : df (lignes valides, colonnes .idx/date/y/features…),
#' feature_cols, dropped (lignes perdues au « rodage » des retards/fenêtre),
#' n_total, + tout ce qu'il faut pour reconstruire une ligne de prévision
#' récursive (y, dates, det, other_raw, lags, seasonal_lag, roll_window, period).
ml_build_matrix <- function(sid, sp, series, config) {
  y <- fill_internal_na(sp_vector(sp, series))
  dates <- sp$dates
  n <- length(y)
  period <- sp$period %||% 1L

  lags <- config$lags
  seasonal_lag <- isTRUE(config$seasonal_lag) && period >= 2L && !(period %in% lags)
  roll_window <- config$roll_window
  use_calendar <- isTRUE(config$calendar) && period >= 2L
  use_trend <- isTRUE(config$trend)
  other_series <- intersect(config$other_series, setdiff(names(sp$values), series))

  # ---- Colonnes déterministes (calendrier connu à l'avance : aucune fuite) ----
  det <- data.frame(.idx = seq_len(n))
  if (use_calendar) {
    cyc <- cycle_positions(list(dates = dates, freq = sp$freq, period = period))
    ang <- 2 * pi * (cyc - 1) / period
    det$cal_sin <- sin(ang); det$cal_cos <- cos(ang)
  }
  if (use_trend) det$trend <- seq_len(n)
  xr <- econ_build_xreg(sid, series, dates, config$include_dummies)
  if (!is.null(xr$matrix)) for (j in seq_len(ncol(xr$matrix))) det[[colnames(xr$matrix)[j]]] <- xr$matrix[, j]

  other_raw <- stats::setNames(lapply(other_series, function(os) fill_internal_na(sp_vector(sp, os))), other_series)
  other_cols <- paste0("autre_", make.names(other_series, unique = TRUE))
  for (j in seq_along(other_series)) det[[other_cols[j]]] <- c(NA_real_, other_raw[[other_series[j]]][-n])

  max_lag <- max(c(lags, if (seasonal_lag) period else 0L))
  min_i <- max(max_lag, roll_window) + 1L

  base <- list(period = period, lags = lags, seasonal_lag = seasonal_lag,
    roll_window = roll_window, use_calendar = use_calendar, use_trend = use_trend,
    include_dummies = config$include_dummies, other_series = other_series,
    other_cols = other_cols, other_raw = other_raw, det = det, y = y, dates = dates,
    freq = sp$freq, n_total = n)

  if (min_i > n) {
    return(c(base, list(df = det[0, ], feature_cols = character(0), dropped = n,
      error_fr = "Pas assez d'historique pour construire ne serait-ce qu'une ligne de features avec cette configuration (réduisez les retards ou la fenêtre glissante).")))
  }

  idx <- min_i:n
  feat <- data.frame(.idx = idx, date = dates[idx], y = y[idx])
  for (k in lags) feat[[paste0("lag_", k)]] <- y[idx - k]
  if (seasonal_lag) feat[[paste0("lag_s", period)]] <- y[idx - period]
  feat$roll_mean <- vapply(idx, function(i) mean(y[(i - roll_window):(i - 1)]), numeric(1))
  feat$roll_sd   <- vapply(idx, function(i) stats::sd(y[(i - roll_window):(i - 1)]), numeric(1))
  feat <- merge(feat, det, by = ".idx", sort = TRUE)
  feat <- feat[order(feat$.idx), , drop = FALSE]
  rownames(feat) <- NULL

  feature_cols <- setdiff(names(feat), c(".idx", "date", "y"))
  ok <- stats::complete.cases(feat[, feature_cols, drop = FALSE]) & is.finite(feat$y)

  c(base, list(df = feat[ok, , drop = FALSE], feature_cols = feature_cols,
    dropped = sum(!ok) + (min_i - 1L)))
}

#' Catalogue des features actives, avec une explication FR d'une ligne chacune.
ml_feature_catalog <- function(full) {
  out <- list()
  add <- function(name, label) out[[length(out) + 1L]] <<- list(feature = name, label_fr = label)
  for (k in full$lags) add(paste0("lag_", k),
    sprintf("Retard %d : valeur de la série %d période(s) avant (strictement passée).", k, k))
  if (full$seasonal_lag) add(paste0("lag_s", full$period),
    sprintf("Retard saisonnier : valeur de la série %d période(s) avant (un cycle complet).", full$period))
  add("roll_mean", sprintf("Moyenne mobile des %d valeurs passées (fenêtre glissante, exclut la valeur courante).", full$roll_window))
  add("roll_sd", sprintf("Écart-type mobile des %d valeurs passées.", full$roll_window))
  if (full$use_calendar) {
    add("cal_sin", "Position dans le cycle saisonnier : encodage cyclique (sinus).")
    add("cal_cos", "Position dans le cycle saisonnier : encodage cyclique (cosinus).")
  }
  if (full$use_trend) add("trend", "Indice temporel (tendance) : rang de l'observation dans le train.")
  for (j in seq_along(full$other_series)) add(full$other_cols[j],
    sprintf("Retard 1 de « %s » (prédicteur exogène, retardé pour rester causal).", full$other_series[j]))
  named <- vapply(out, function(x) x$feature, character(1))
  for (dc in setdiff(full$feature_cols, named)) add(dc, "Indicatrice de rupture/atypique confirmée (mémoire d'analyse).")
  out
}

# ==============================================================================
# LIGNE DE FEATURES RÉCURSIVE (prévision pas à pas, jamais de vraie valeur future)
# ==============================================================================

#' Valeurs lag_*/roll_* à partir d'un historique CONNU (vrai passé + prédictions
#' déjà émises dans la même chaîne récursive). y_hist[length(y_hist)] = valeur à
#' t-1 (juste avant la cible).
ml_row_feature_vec <- function(y_hist, lags, seasonal_lag, period, roll_window) {
  m <- length(y_hist)
  out <- list()
  for (k in lags) out[[paste0("lag_", k)]] <- if (k <= m) y_hist[m - k + 1L] else NA_real_
  if (seasonal_lag) out[[paste0("lag_s", period)]] <- if (period <= m) y_hist[m - period + 1L] else NA_real_
  w <- min(roll_window, m)
  win <- if (w >= 1L) y_hist[(m - w + 1L):m] else numeric(0)
  out$roll_mean <- if (length(win) >= 1L) mean(win) else NA_real_
  out$roll_sd   <- if (length(win) >= 2L) stats::sd(win) else NA_real_
  out
}

#' Assemble une ligne de prévision complète pour `target_idx`, à l'origine
#' `orig_idx`, à partir de l'historique `y_hist` (vrai jusqu'à orig_idx, prédit
#' au-delà). Calendrier/tendance/indicatrices : déterministes, lus directement
#' (aucune fuite possible, ils ne dépendent que de la date). Prédicteurs d'une
#' AUTRE série au-delà du premier pas : gelés à leur dernière valeur CONNUE à
#' l'origine (on ne prévoit pas les autres séries ici — limite assumée du mode
#' univarié récursif, documentée dans le registre).
ml_forecast_row <- function(full, orig_idx, target_idx, y_hist) {
  row <- ml_row_feature_vec(y_hist, full$lags, full$seasonal_lag, full$period, full$roll_window)
  det_row <- full$det[target_idx, , drop = FALSE]
  for (cn in setdiff(names(det_row), c(".idx", full$other_cols))) row[[cn]] <- det_row[[cn]][1]
  for (j in seq_along(full$other_series)) {
    os <- full$other_series[j]; cn <- full$other_cols[j]
    raw <- full$other_raw[[os]]
    src <- target_idx - 1L
    row[[cn]] <- if (src <= orig_idx) raw[src] else raw[orig_idx]
  }
  row
}

# ==============================================================================
# DISPATCHER D'ENTRAÎNEMENT / PRÉDICTION (xgboost · lightgbm · ranger · lstm)
# ==============================================================================

ml_fit <- function(model_id, train_df, feature_cols, params) {
  X <- as.matrix(train_df[, feature_cols, drop = FALSE]); storage.mode(X) <- "double"
  y <- as.numeric(train_df$y)
  gi <- function(nm, d) { v <- suppressWarnings(as.integer(params[[nm]] %||% d)); if (is.na(v)) d else v }
  gn <- function(nm, d) { v <- suppressWarnings(as.numeric(params[[nm]] %||% d)); if (is.na(v)) d else v }

  if (model_id == "xgboost") {
    dtrain <- xgboost::xgb.DMatrix(data = X, label = y)
    fit <- xgboost::xgb.train(
      params = list(max_depth = gi("max_depth", 4L), eta = gn("eta", 0.1),
                    subsample = gn("subsample", 0.8), colsample_bytree = gn("colsample_bytree", 0.8),
                    min_child_weight = gn("min_child_weight", 1), objective = "reg:squarederror"),
      data = dtrain, nrounds = gi("nrounds", 300L), verbose = 0)
    list(engine = "xgboost", fit = fit)

  } else if (model_id == "lightgbm") {
    dtrain <- lightgbm::lgb.Dataset(data = X, label = y)
    fit <- lightgbm::lgb.train(
      params = list(objective = "regression", num_leaves = gi("num_leaves", 31L),
                    learning_rate = gn("learning_rate", 0.1),
                    feature_fraction = gn("feature_fraction", 0.9),
                    bagging_fraction = gn("bagging_fraction", 0.9),
                    min_data_in_leaf = gi("min_data_in_leaf", 10L), verbosity = -1L),
      data = dtrain, nrounds = gi("num_iterations", 300L))
    list(engine = "lightgbm", fit = fit)

  } else if (model_id == "random_forest") {
    df2 <- as.data.frame(X); df2$.y <- y
    mtry <- gi("mtry", 0L); if (mtry <= 0L) mtry <- NULL
    maxd <- gi("max_depth", 0L); if (maxd <= 0L) maxd <- NULL
    fit <- ranger::ranger(.y ~ ., data = df2, num.trees = gi("num_trees", 500L),
      mtry = mtry, min.node.size = gi("min_node_size", 5L), max.depth = maxd,
      importance = "permutation")
    list(engine = "ranger", fit = fit, col_names = colnames(df2)[colnames(df2) != ".y"])

  } else if (model_id == "lstm") {
    ml_fit_lstm(X, y, params)
  } else stop("Modèle ML inconnu.")
}

ml_predict <- function(model_id, fitobj, row, feature_cols) {
  x <- matrix(vapply(feature_cols, function(f) {
    v <- row[[f]]; if (is.null(v) || length(v) == 0L || !is.finite(v)) NA_real_ else as.numeric(v)
  }, numeric(1)), nrow = 1)
  colnames(x) <- feature_cols

  if (model_id == "xgboost") as.numeric(stats::predict(fitobj$fit, x))
  else if (model_id == "lightgbm") as.numeric(stats::predict(fitobj$fit, x))
  else if (model_id == "random_forest") {
    nd <- as.data.frame(x); colnames(nd) <- fitobj$col_names
    as.numeric(stats::predict(fitobj$fit, data = nd)$predictions)
  } else if (model_id == "lstm") ml_predict_lstm(fitobj, x)
  else stop("Modèle ML inconnu.")
}

#' Importance des variables (adaptée au moteur) ; liste vide si non disponible.
ml_variable_importance <- function(model_id, fitobj, feature_cols) {
  if (model_id == "xgboost") {
    imp <- tryCatch(xgboost::xgb.importance(model = fitobj$fit), error = function(e) NULL)
    if (is.null(imp) || nrow(imp) == 0L) return(list())
    lapply(seq_len(nrow(imp)), function(i) list(feature = imp$Feature[i], importance = as.numeric(imp$Gain[i])))
  } else if (model_id == "lightgbm") {
    imp <- tryCatch(lightgbm::lgb.importance(fitobj$fit), error = function(e) NULL)
    if (is.null(imp) || nrow(imp) == 0L) return(list())
    lapply(seq_len(nrow(imp)), function(i) list(feature = imp$Feature[i], importance = as.numeric(imp$Gain[i])))
  } else if (model_id == "random_forest") {
    vi <- fitobj$fit$variable.importance
    if (is.null(vi) || length(vi) == 0L) return(list())
    vi <- sort(vi, decreasing = TRUE)
    lapply(seq_along(vi), function(i) list(feature = names(vi)[i], importance = as.numeric(unname(vi[i]))))
  } else list()
}

# ---- LSTM (torch, optionnel) --------------------------------------------------

#' LSTM sur le MÊME tableau de features retardées que les autres modèles,
#' traité comme une séquence dégénérée à un pas (cf. limits_fr du registre) :
#' garde la comparaison homogène entre les quatre modèles.
ml_fit_lstm <- function(X, y, params) {
  hidden <- suppressWarnings(as.integer(params$hidden_size %||% 16L)); if (is.na(hidden)) hidden <- 16L
  epochs <- suppressWarnings(as.integer(params$epochs %||% 60L)); if (is.na(epochs)) epochs <- 60L
  lr <- suppressWarnings(as.numeric(params$lr %||% 0.01)); if (is.na(lr)) lr <- 0.01
  n <- nrow(X); p <- ncol(X)

  mu <- colMeans(X); sdv <- apply(X, 2, stats::sd); sdv[!is.finite(sdv) | sdv == 0] <- 1
  Xs <- sweep(sweep(X, 2, mu, "-"), 2, sdv, "/")
  ymu <- mean(y); ysd <- stats::sd(y); if (!is.finite(ysd) || ysd == 0) ysd <- 1
  ys <- (y - ymu) / ysd

  x_t <- torch::torch_tensor(array(Xs, dim = c(n, 1L, p)), dtype = torch::torch_float())
  y_t <- torch::torch_tensor(matrix(ys, ncol = 1), dtype = torch::torch_float())

  net <- torch::nn_module(
    initialize = function(input_size, hidden_size) {
      self$lstm <- torch::nn_lstm(input_size = input_size, hidden_size = hidden_size, batch_first = TRUE)
      self$head <- torch::nn_linear(hidden_size, 1)
    },
    forward = function(x) {
      out <- self$lstm(x)
      h <- out[[1]][, -1, ]
      self$head(h)
    }
  )
  model <- net(p, hidden)
  opt <- torch::optim_adam(model$parameters, lr = lr)
  for (e in seq_len(epochs)) {
    opt$zero_grad()
    pred <- model(x_t)
    loss <- torch::nnf_mse_loss(pred, y_t)
    loss$backward()
    opt$step()
  }
  list(engine = "lstm", model = model, mu = mu, sdv = sdv, ymu = ymu, ysd = ysd, p = p)
}

ml_predict_lstm <- function(fitobj, x_row) {
  xs <- sweep(sweep(x_row, 2, fitobj$mu, "-"), 2, fitobj$sdv, "/")
  xt <- torch::torch_tensor(array(xs, dim = c(1L, 1L, fitobj$p)), dtype = torch::torch_float())
  fitobj$model$eval()
  out <- fitobj$model(xt)
  as.numeric(as.array(out)) * fitobj$ysd + fitobj$ymu
}

# ==============================================================================
# VALIDATION À ORIGINE GLISSANTE (jamais de K-fold aléatoire sur du temporel)
# ==============================================================================

#' Rolling-origin CV : entraîne `model_id` à chaque origine sur { lignes ≤ o },
#' prévoit récursivement h pas (aucune vraie valeur future utilisée), compare à
#' la naïve et à la naïve saisonnière évaluées SUR LES MÊMES origines.
ml_rolling_origin_cv <- function(full, model_id, params, cv_spec, res) {
  df <- full$df; n <- nrow(df)
  if (n < 15L) {
    res$status <- 400
    return(list(err = list(error = TRUE, message_fr =
      "Pas assez d'observations après construction des features pour une validation croisée fiable. Réduisez les retards ou la fenêtre glissante.")))
  }
  h <- suppressWarnings(as.integer(cv_spec$horizon %||% NA))
  if (is.na(h) || h < 1L) h <- max(1L, full$period)
  initial <- suppressWarnings(as.integer(cv_spec$initial %||% NA))
  if (is.na(initial) || initial < 1L) initial <- max(ceiling(0.6 * n), length(full$feature_cols) + 5L, 10L)
  initial <- min(initial, n - 1L)
  step <- suppressWarnings(as.integer(cv_spec$step %||% NA))
  if (is.na(step) || step < 1L) step <- max(1L, h)

  last_origin <- n - h
  if (last_origin < initial) {
    res$status <- 400
    return(list(err = list(error = TRUE, message_fr = sprintf(
      "Pas assez d'observations pour au moins une origine de validation avec cet horizon (h = %d) : %d ligne(s) de features, fenêtre initiale %d. Réduisez l'horizon, les retards ou la fenêtre glissante.",
      h, n, initial))))
  }
  origins <- seq(initial, last_origin, by = step)

  folds <- vector("list", length(origins))
  for (oi in seq_along(origins)) {
    o <- origins[oi]
    train_df <- df[seq_len(o), , drop = FALSE]
    orig_idx <- train_df$.idx[o]

    fit <- tryCatch(ml_fit(model_id, train_df, full$feature_cols, params), error = function(e) e)
    if (inherits(fit, "error")) {
      res$status <- 400
      return(list(err = list(error = TRUE, message_fr = sprintf(
        "L'entraînement a échoué à l'origine %s : %s", as.character(full$dates[orig_idx]), conditionMessage(fit)))))
    }

    y_hist <- full$y[seq_len(orig_idx)]
    preds <- numeric(h); naive_hat <- numeric(h); snaive_hat <- numeric(h)
    for (j in seq_len(h)) {
      target_idx <- orig_idx + j
      row <- ml_forecast_row(full, orig_idx, target_idx, y_hist)
      p <- suppressWarnings(ml_predict(model_id, fit, row, full$feature_cols))
      if (length(p) != 1L || !is.finite(p)) p <- utils::tail(y_hist, 1)
      preds[j] <- p
      y_hist <- c(y_hist, p)
      naive_hat[j] <- full$y[orig_idx]
      snaive_hat[j] <- if (j <= full$period) full$y[orig_idx + j - full$period] else snaive_hat[j - full$period]
    }
    truth <- full$y[(orig_idx + 1L):(orig_idx + h)]
    folds[[oi]] <- list(origin_idx = orig_idx, origin_date = as.character(full$dates[orig_idx]),
      origin_value = full$y[orig_idx], h_dates = as.character(full$dates[(orig_idx + 1L):(orig_idx + h)]),
      truth = truth, pred = preds, naive = naive_hat, snaive = snaive_hat)
  }
  list(folds = folds, h = h, initial = initial, step = step, n_origins = length(origins))
}

# ---- Métriques -----------------------------------------------------------------

ml_metrics_one <- function(truth, pred) {
  e <- truth - pred
  rmse <- sqrt(mean(e^2, na.rm = TRUE))
  mae <- mean(abs(e), na.rm = TRUE)
  mape_terms <- abs(e / truth) * 100; mape_terms[!is.finite(mape_terms)] <- NA
  smape_terms <- 200 * abs(e) / (abs(truth) + abs(pred)); smape_terms[!is.finite(smape_terms)] <- NA
  list(rmse = rmse, mae = mae, mape = mean(mape_terms, na.rm = TRUE), smape = mean(smape_terms, na.rm = TRUE))
}

#' Agrège (moyenne ± écart-type sur les origines) pour le modèle et les 2 baselines.
ml_aggregate_metrics <- function(folds) {
  per_origin <- function(key) lapply(folds, function(f) ml_metrics_one(f$truth, f[[key]]))
  summarize <- function(ms) {
    out <- list()
    for (k in c("rmse", "mae", "mape", "smape")) {
      v <- vapply(ms, function(m) m[[k]], numeric(1))
      out[[k]] <- list(mean = mean(v, na.rm = TRUE), sd = stats::sd(v, na.rm = TRUE))
    }
    out
  }
  list(model = summarize(per_origin("pred")), naive = summarize(per_origin("naive")),
       snaive = summarize(per_origin("snaive")))
}

#' Libellé FR compact de la spécification estimée (affiché en tête des résultats).
ml_spec_fr <- function(model_id, label_fr, params, n_features) {
  if (model_id == "xgboost") sprintf("%s : %s arbres, profondeur %s, η=%s (%d variables)",
    label_fr, params$nrounds, params$max_depth, params$eta, n_features)
  else if (model_id == "lightgbm") sprintf("%s : %s arbres, %s feuilles, taux %s (%d variables)",
    label_fr, params$num_iterations, params$num_leaves, params$learning_rate, n_features)
  else if (model_id == "random_forest") sprintf("%s : %s arbres (%d variables)",
    label_fr, params$num_trees, n_features)
  else if (model_id == "lstm") sprintf("%s : état caché %s, %s itérations (%d variables en entrée)",
    label_fr, params$hidden_size, params$epochs, n_features)
  else label_fr
}

#' Graphiques d'un run ML, construits en UN SEUL endroit.
#'
#' `train` les produit après la validation glissante ; le redessin à une autre
#' largeur les reconstruit depuis le `meta` du run stocké, SANS relancer la
#' validation — qui réajuste le modèle à chaque origine — et sans créer un second
#' run_id ni une seconde ligne dans `context.models`.
ml_run_svgs <- function(meta, mode = "light", w = 8, h = 3.4) {
  svgs <- list()
  folds <- meta$cv_folds
  if (length(folds) > 0)
    svgs$forecasts_by_origin <- gg_render(plot_ml_forecasts_by_origin(folds, mode), w, h, mode = mode)
  if (length(meta$importance) > 0)
    svgs$importance <- gg_render(plot_ml_importance(meta$importance, mode), w, h * 0.95, mode = mode)
  svgs
}
