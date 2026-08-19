# ==============================================================================
# ISSEA Time Series Studio — Graphiques Stationnarisation (P4 · V2)
# ------------------------------------------------------------------------------
# Fonctions PURES (données déjà extraites → ggplot stylé par theme_issea /
# issea_tokens, aucune couleur locale en dur). Rendu SVG par l'appelant
# (gg_render). Les ACF/PACF d'identification (volet ⑥) réutilisent
# plot_acf_pacf() d'explore_plots.R.
# ==============================================================================

# ---- Volet ① : série + tendances ajustées superposées ------------------------

#' Série préparée + ajustements linéaire/quadratique/cubique superposés.
#' `df_series` : data.frame(date, value) ; `df_fits` : data.frame(date, value,
#' forme[facteur]). Légende par couleur (SVG statique — la runtime ggiraph n'est
#' pas câblée, cf. précédent P2 ; la légende reste lisible et distingue les formes).
plot_trend_fits <- function(df_series, df_fits, mode = "light") {
  tk <- issea_tokens(mode)
  forms <- levels(df_fits$forme)
  pal <- stats::setNames(issea_pal_cat(length(forms), mode), forms)
  ggplot2::ggplot() +
    ggplot2::geom_line(data = df_series, ggplot2::aes(x = date, y = value),
                       colour = tk$fg_subtle, linewidth = 0.5, na.rm = TRUE) +
    ggplot2::geom_line(data = df_fits,
                       ggplot2::aes(x = date, y = value, colour = forme),
                       linewidth = 0.8, na.rm = TRUE) +
    ggplot2::scale_colour_manual(values = pal, name = NULL) +
    ggplot2::labs(x = NULL, y = NULL,
                  caption = "Série préparée (gris) et tendances polynomiales ajustées (MCO).") +
    theme_issea(mode) +
    ggplot2::theme(legend.position = "top")
}

# ---- Volet ② : ACF aux retards saisonniers -----------------------------------

#' ACF jusqu'à 3 cycles, retards saisonniers (s, 2s, 3s) mis en évidence.
#' `df` : data.frame(lag, value) ; `ci` : bande de significativité ; `seas_lags`.
plot_seasonal_acf <- function(df, ci, seas_lags, mode = "light") {
  tk <- issea_tokens(mode)
  df$is_seasonal <- df$lag %in% seas_lags
  ggplot2::ggplot(df, ggplot2::aes(x = lag, y = value)) +
    ggplot2::geom_hline(yintercept = 0, colour = tk$fg_subtle, linewidth = 0.3) +
    ggplot2::geom_hline(yintercept = c(ci, -ci), linetype = "dashed",
                        colour = tk$accent, linewidth = 0.4) +
    ggplot2::geom_segment(ggplot2::aes(xend = lag, yend = 0, colour = is_seasonal),
                          linewidth = 0.7, na.rm = TRUE) +
    ggplot2::scale_colour_manual(values = c(`TRUE` = tk$danger, `FALSE` = tk$fg_muted),
                                 breaks = c(TRUE, FALSE),
                                 labels = c("Retard saisonnier", "Autre retard"), name = NULL) +
    ggplot2::labs(x = "Retard", y = "ACF",
                  caption = "Une ACF encore forte aux retards saisonniers signale une saisonnalité stochastique.") +
    theme_issea(mode) +
    ggplot2::theme(legend.position = "top")
}

# ---- Volet ④ : avant / après mise en stationnarité ---------------------------

#' Deux panneaux « Avant (préparée) » / « Après (stationnarisée) », échelles y
#' indépendantes. `df` : data.frame(date, value, panel[facteur ordonné]).
plot_stationarize_before_after <- function(df, mode = "light") {
  tk <- issea_tokens(mode)
  df$panel <- factor(df$panel, levels = unique(df$panel))
  ggplot2::ggplot(df, ggplot2::aes(x = date, y = value)) +
    ggplot2::geom_hline(yintercept = 0, colour = tk$fg_subtle, linewidth = 0.3) +
    ggplot2::geom_line(colour = tk$accent, linewidth = 0.6, na.rm = TRUE) +
    ggplot2::facet_grid(panel ~ ., scales = "free_y", switch = "y") +
    ggplot2::labs(x = NULL, y = NULL) +
    theme_issea(mode) +
    ggplot2::theme(strip.placement = "outside",
                   panel.spacing = ggplot2::unit(10, "pt"))
}
