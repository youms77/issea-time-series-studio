# ==============================================================================
# ISSEA Time Series Studio — Graphiques Machine Learning (P6 / TS-070)
# ------------------------------------------------------------------------------
# Même thème centralisé que les autres étapes (gg_theme.R). L'ACF des erreurs à
# un pas réutilise plot_resid_acf() d'econometrics_plots.R (déjà générique sur
# lag/value/ci) — aucune duplication nécessaire.
# ==============================================================================

#' Prévisions par origine superposées à l'observé (schéma de la validation
#' glissante). Une ligne par origine (accent, semi-transparente), l'observé en
#' continu (premier plan). Point à chaque origine.
plot_ml_forecasts_by_origin <- function(folds, mode = "light") {
  tk <- issea_tokens(mode)
  obs <- do.call(rbind, lapply(folds, function(f) rbind(
    data.frame(date = as.Date(f$origin_date), value = f$origin_value),
    data.frame(date = as.Date(f$h_dates), value = f$truth))))
  obs <- obs[!duplicated(obs$date), , drop = FALSE]
  obs <- obs[order(obs$date), , drop = FALSE]

  fc <- do.call(rbind, lapply(seq_along(folds), function(i) {
    f <- folds[[i]]
    rbind(data.frame(date = as.Date(f$origin_date), value = f$origin_value, origin = i),
          data.frame(date = as.Date(f$h_dates), value = f$pred, origin = i))
  }))
  fc$origin <- factor(fc$origin)
  origins_pts <- do.call(rbind, lapply(folds, function(f)
    data.frame(date = as.Date(f$origin_date), value = f$origin_value)))

  ggplot2::ggplot() +
    ggplot2::geom_line(data = obs, ggplot2::aes(date, value), colour = tk$fg, linewidth = 0.7) +
    ggplot2::geom_line(data = fc, ggplot2::aes(date, value, group = origin),
                       colour = tk$accent, linewidth = 0.5, alpha = 0.65) +
    ggplot2::geom_point(data = origins_pts, ggplot2::aes(date, value),
                        colour = tk$fg_muted, size = 1.3) +
    ggplot2::labs(x = NULL, y = NULL) +
    theme_issea(mode)
}

#' Importance des variables (barres horizontales, triées), avec le garde-fou FR
#' affiché à part par le frontend (l'importance mesure l'utilité prédictive, pas
#' le sens ni la force d'un effet).
plot_ml_importance <- function(importance, mode = "light") {
  tk <- issea_tokens(mode)
  df <- data.frame(
    feature = vapply(importance, function(x) x$feature, character(1)),
    importance = vapply(importance, function(x) as.numeric(x$importance), numeric(1)))
  df <- df[order(df$importance), , drop = FALSE]
  df <- utils::tail(df, 15)
  df$feature <- factor(df$feature, levels = df$feature)
  ggplot2::ggplot(df, ggplot2::aes(feature, importance)) +
    ggplot2::geom_col(fill = tk$accent, width = 0.7) +
    ggplot2::coord_flip() +
    ggplot2::labs(x = NULL, y = "Importance") +
    theme_issea(mode)
}

#' Erreur (RMSE) par origine — dégradation dans le temps ?
plot_ml_errors_by_origin <- function(origin_dates, errors, mode = "light") {
  tk <- issea_tokens(mode)
  df <- data.frame(date = as.Date(origin_dates), rmse = errors)
  ggplot2::ggplot(df, ggplot2::aes(date, rmse)) +
    ggplot2::geom_line(colour = tk$fg_muted, linewidth = 0.5) +
    ggplot2::geom_point(colour = tk$accent, size = 1.6) +
    ggplot2::labs(x = tr_("ml_axis_origin"), y = tr_("ml_axis_rmse_origin")) +
    theme_issea(mode)
}

#' Prédit vs observé (résidus à un pas, une origine = un point) + diagonale.
plot_ml_pred_vs_observed <- function(truth, pred, mode = "light") {
  tk <- issea_tokens(mode)
  df <- data.frame(truth = truth, pred = pred)
  rng <- range(c(df$truth, df$pred), finite = TRUE)
  ggplot2::ggplot(df, ggplot2::aes(truth, pred)) +
    ggplot2::geom_abline(slope = 1, intercept = 0, colour = tk$accent, linetype = "dashed", linewidth = 0.5) +
    ggplot2::geom_point(colour = tk$fg_muted, size = 1.6, alpha = 0.85) +
    ggplot2::coord_fixed(xlim = rng, ylim = rng) +
    ggplot2::labs(x = tr_("ml_axis_observed_h1"), y = tr_("ml_axis_pred_h1")) +
    theme_issea(mode)
}
