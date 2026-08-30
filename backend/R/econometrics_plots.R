# ==============================================================================
# ISSEA Time Series Studio — Graphiques Modélisation (P5 / TS-060 · Phase 2)
# ------------------------------------------------------------------------------
# Tous les graphiques passent par le thème centralisé (gg_theme.R : theme_issea,
# issea_tokens, gg_render). Aucune couleur en dur : les tokens miroir de index.css
# assurent la cohérence clair/sombre. Rendu SVG transparent via gg_render().
# ==============================================================================

#' Ajusté vs observé (série d'estimation).
plot_fitted_observed <- function(df, mode = "light") {
  tk <- issea_tokens(mode)
  ggplot2::ggplot(df, ggplot2::aes(date, value, colour = serie)) +
    ggplot2::geom_line(ggplot2::aes(linewidth = serie, alpha = serie)) +
    ggplot2::scale_colour_manual(values = stats::setNames(c(tk$fg_muted, tk$accent), c(tr_("econ_plot_observed"), tr_("econ_plot_fitted")))) +
    ggplot2::scale_linewidth_manual(values = stats::setNames(c(0.5, 0.8), c(tr_("econ_plot_observed"), tr_("econ_plot_fitted"))), guide = "none") +
    ggplot2::scale_alpha_manual(values = stats::setNames(c(0.75, 1), c(tr_("econ_plot_observed"), tr_("econ_plot_fitted"))), guide = "none") +
    ggplot2::labs(x = NULL, y = NULL, colour = NULL) +
    theme_issea(mode) +
    ggplot2::theme(legend.position = "top")
}

#' Racines inverses AR/MA dans le cercle unité (stationnarité/inversibilité si
#' tous les points sont DANS le cercle).
plot_inverse_roots <- function(pts, mode = "light") {
  tk <- issea_tokens(mode)
  circle <- data.frame(theta = seq(0, 2 * pi, length.out = 200))
  circle$x <- cos(circle$theta); circle$y <- sin(circle$theta)
  df <- if (length(pts) > 0) do.call(rbind, lapply(pts, function(p)
    data.frame(re = p$re, im = p$im, type = p$type))) else data.frame(re = numeric(0), im = numeric(0), type = character(0))
  g <- ggplot2::ggplot() +
    ggplot2::geom_path(data = circle, ggplot2::aes(x, y), colour = tk$border, linewidth = 0.5) +
    ggplot2::geom_hline(yintercept = 0, colour = tk$border, linewidth = 0.3) +
    ggplot2::geom_vline(xintercept = 0, colour = tk$border, linewidth = 0.3)
  if (nrow(df) > 0) g <- g + ggplot2::geom_point(data = df, ggplot2::aes(re, im, colour = type, shape = type), size = 3, stroke = 1.1) +
    # Deux familles de plus que l'ARIMA : les racines d'un SYSTEME (VAR, VECM), et
    # celles qui sont SUR le cercle. Un VECM de rang r sur k variables en porte
    # k - r par construction : les distinguer evite de lire une instabilite la ou
    # il n'y a que la structure attendue du modele.
    ggplot2::scale_colour_manual(
      values = c("AR" = tk$accent, "MA" = tk$warning,
                 "racine" = tk$accent, "racine unitaire" = tk$danger),
      name = NULL, drop = TRUE) +
    ggplot2::scale_shape_manual(
      values = c("AR" = 16, "MA" = 17, "racine" = 16, "racine unitaire" = 18),
      name = NULL, drop = TRUE)
  g + ggplot2::coord_fixed(xlim = c(-1.15, 1.15), ylim = c(-1.15, 1.15)) +
    ggplot2::labs(x = tr_("econ_plot_real_part"), y = tr_("econ_plot_imag_part")) +
    theme_issea(mode) + ggplot2::theme(legend.position = "top")
}

#' ACF des résidus (barres) avec bande de confiance.
plot_resid_acf <- function(df, ci, mode = "light") {
  tk <- issea_tokens(mode)
  df$sig <- abs(df$value) > ci
  ggplot2::ggplot(df, ggplot2::aes(lag, value)) +
    ggplot2::geom_hline(yintercept = 0, colour = tk$fg_muted, linewidth = 0.4) +
    ggplot2::geom_hline(yintercept = c(-ci, ci), colour = tk$accent, linetype = "dashed", linewidth = 0.4) +
    ggplot2::geom_segment(ggplot2::aes(xend = lag, yend = 0, colour = sig), linewidth = 0.9) +
    ggplot2::scale_colour_manual(values = c(`TRUE` = tk$danger, `FALSE` = tk$fg_muted), guide = "none") +
    ggplot2::labs(x = tr_("econ_plot_lag"), y = tr_("econ_plot_resid_acf")) +
    theme_issea(mode)
}

#' QQ-plot de normalité des résidus.
plot_qq <- function(resid, mode = "light") {
  tk <- issea_tokens(mode)
  resid <- as.numeric(resid); resid <- resid[is.finite(resid)]
  n <- length(resid)
  df <- data.frame(theo = stats::qnorm(stats::ppoints(n)), samp = sort((resid - mean(resid)) / stats::sd(resid)))
  ggplot2::ggplot(df, ggplot2::aes(theo, samp)) +
    ggplot2::geom_abline(slope = 1, intercept = 0, colour = tk$accent, linetype = "dashed", linewidth = 0.5) +
    ggplot2::geom_point(colour = tk$fg_muted, size = 1.3, alpha = 0.8) +
    ggplot2::labs(x = tr_("econ_plot_theoretical_q"), y = tr_("econ_plot_resid_q")) +
    theme_issea(mode)
}

#' Histogramme + densité des résidus, comparé à la densité normale.
plot_resid_hist <- function(resid, mode = "light") {
  tk <- issea_tokens(mode)
  resid <- as.numeric(resid); resid <- resid[is.finite(resid)]
  df <- data.frame(r = resid)
  bw <- (max(resid) - min(resid)) / 20
  xg <- seq(min(resid), max(resid), length.out = 100)
  dn <- data.frame(x = xg, y = stats::dnorm(xg, mean(resid), stats::sd(resid)))
  ggplot2::ggplot(df, ggplot2::aes(r)) +
    ggplot2::geom_histogram(ggplot2::aes(y = ggplot2::after_stat(density)),
                            binwidth = bw, fill = tk$border, colour = tk$surface, linewidth = 0.2) +
    ggplot2::geom_density(colour = tk$accent, linewidth = 0.8) +
    ggplot2::geom_line(data = dn, ggplot2::aes(x, y), colour = tk$warning, linetype = "dashed", linewidth = 0.6) +
    ggplot2::labs(x = tr_("econ_plot_residual"), y = tr_("econ_plot_density")) +
    theme_issea(mode)
}

#' CUSUM avec bande de confiance (5 %).
plot_cusum <- function(cu, mode = "light") {
  tk <- issea_tokens(mode)
  df <- data.frame(t = cu$t, value = cu$value, upper = cu$upper, lower = cu$lower)
  ggplot2::ggplot(df, ggplot2::aes(t)) +
    ggplot2::geom_ribbon(ggplot2::aes(ymin = lower, ymax = upper), fill = tk$accent, alpha = 0.08) +
    ggplot2::geom_line(ggplot2::aes(y = upper), colour = tk$accent, linetype = "dashed", linewidth = 0.4) +
    ggplot2::geom_line(ggplot2::aes(y = lower), colour = tk$accent, linetype = "dashed", linewidth = 0.4) +
    ggplot2::geom_hline(yintercept = 0, colour = tk$border, linewidth = 0.3) +
    ggplot2::geom_line(ggplot2::aes(y = value), colour = tk$fg, linewidth = 0.7) +
    ggplot2::labs(x = tr_("econ_plot_observation"), y = tr_("econ_plot_cusum")) +
    theme_issea(mode)
}

#' Stabilité du VAR : modules des racines vs cercle unité (barres horizontales).
plot_var_stability <- function(roots, mode = "light") {
  tk <- issea_tokens(mode)
  roots <- as.numeric(roots)
  df <- data.frame(idx = factor(seq_along(roots)), modulus = roots,
                   ok = roots < 1)
  ggplot2::ggplot(df, ggplot2::aes(idx, modulus, fill = ok)) +
    ggplot2::geom_col(width = 0.65) +
    ggplot2::geom_hline(yintercept = 1, colour = tk$danger, linetype = "dashed", linewidth = 0.6) +
    ggplot2::scale_fill_manual(values = c(`TRUE` = tk$success, `FALSE` = tk$danger), guide = "none") +
    ggplot2::labs(x = "Racine", y = "Module") +
    theme_issea(mode)
}

#' Probabilités lissées des régimes (Markov-Switching).
plot_regime_probs <- function(dates, prob_list, mode = "light") {
  tk <- issea_tokens(mode)
  df <- do.call(rbind, lapply(seq_along(prob_list), function(j)
    data.frame(date = dates, prob = prob_list[[j]], regime = paste(tr_("econ_plot_regime"), j))))
  ggplot2::ggplot(df, ggplot2::aes(date, prob, colour = regime)) +
    ggplot2::geom_line(linewidth = 0.7) +
    ggplot2::scale_colour_manual(values = issea_pal_cat(length(prob_list), mode), name = NULL) +
    ggplot2::labs(x = NULL, y = tr_("econ_plot_smoothed_prob")) +
    ggplot2::ylim(0, 1) + theme_issea(mode) + ggplot2::theme(legend.position = "top")
}
