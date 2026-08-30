# ==============================================================================
# ISSEA Time Series Studio — Graphiques Analyse dynamique (P8 / TS-090)
# ------------------------------------------------------------------------------
# Même thème centralisé que partout ailleurs (gg_theme.R) et mêmes conventions
# que les étapes précédentes : ruban d'intervalle = geom_ribbon(fill = accent,
# alpha faible) ; ligne de référence = fg_subtle en pointillés (cf.
# plot_test_comparison de forecast_plots.R). Aucun style local.
# ==============================================================================

#' ① Grille d'IRF : une LIGNE par variable qui répond, une COLONNE par variable
#' choquée (convention de lecture du prompt TS-090). Ruban d'IC bootstrap +
#' ligne zéro : l'IRF est « significative » là où le ruban ne touche pas zéro,
#' d'où la ligne zéro tracée en évidence plutôt qu'en simple grille.
#' `scales = "free_y"` : les variables n'ont aucune raison de partager une unité.
plot_irf_grid <- function(df, mode = "light") {
  tk <- issea_tokens(mode)
  d <- df
  d$response_facet <- sprintf(tr_("dyn_facet_response_of"), d$response_label)
  d$impulse_facet  <- sprintf(tr_("dyn_facet_shock_on"), d$impulse_label)
  ggplot2::ggplot(d, ggplot2::aes(horizon)) +
    ggplot2::geom_ribbon(ggplot2::aes(ymin = lower, ymax = upper),
                         fill = tk$accent, alpha = 0.14) +
    ggplot2::geom_hline(yintercept = 0, colour = tk$fg_subtle,
                        linetype = "dashed", linewidth = 0.4) +
    ggplot2::geom_line(ggplot2::aes(y = value), colour = tk$accent, linewidth = 0.8) +
    ggplot2::facet_grid(response_facet ~ impulse_facet, scales = "free_y") +
    ggplot2::labs(x = tr_("dyn_axis_irf_horizon"), y = NULL) +
    theme_issea(mode) +
    ggplot2::theme(panel.spacing = ggplot2::unit(10, "pt"),
                   strip.text = ggplot2::element_text(size = 9))
}

#' ② FEVD : aires empilées par horizon, une facette par variable expliquée.
#' L'empilement va de 0 à 1 par construction (parts d'une variance) — l'axe est
#' donc en pourcentage fixe, ce qui rend les facettes comparables entre elles.
plot_fevd_area <- function(df, mode = "light") {
  tk <- issea_tokens(mode)
  imps <- unique(df$impulse_label)
  pal <- stats::setNames(issea_pal_cat(length(imps), mode), imps)
  d <- df
  d$response_facet <- sprintf(tr_("dyn_facet_variance_of"), d$response_label)
  ggplot2::ggplot(d, ggplot2::aes(horizon, share, fill = impulse_label)) +
    ggplot2::geom_area(alpha = 0.85, colour = NA) +
    ggplot2::facet_wrap(~response_facet) +
    ggplot2::scale_fill_manual(values = pal, name = tr_("dyn_legend_shocks_on")) +
    ggplot2::scale_y_continuous(labels = function(x) paste0(round(100 * x), " %"),
                                expand = c(0, 0)) +
    ggplot2::scale_x_continuous(expand = c(0, 0)) +
    ggplot2::labs(x = tr_("dyn_axis_fevd_horizon"), y = NULL) +
    theme_issea(mode) +
    ggplot2::theme(legend.position = "top",
                   panel.spacing = ggplot2::unit(10, "pt"),
                   strip.text = ggplot2::element_text(size = 9))
}

#' ④ Scénario : historique récent + trajectoire de RÉFÉRENCE (pointillés,
#' discrète) et trajectoire SOUS CHOC (accent, pleine), une facette par variable.
#' Trait vertical = fin de l'historique ; traits verticaux ambrés = dates des
#' chocs, pour que l'écart se lise à partir du bon instant.
plot_scenario <- function(hist_df, path_df, shock_dates = NULL, mode = "light") {
  tk <- issea_tokens(mode)
  # MÊMES clés que dyn_scenario() : la colonne `kind` du data.frame porte ces
  # textes, et les palettes ci-dessous les retrouvent par leur nom.
  kind_ref <- tr_("dyn_kind_reference"); kind_scen <- tr_("dyn_kind_scenario")
  last_hist <- utils::tail(sort(unique(hist_df$date)), 1)
  h <- hist_df; h$variable_facet <- h$variable_label
  p <- path_df; p$variable_facet <- p$variable_label
  g <- ggplot2::ggplot()
  if (!is.null(shock_dates) && length(shock_dates) > 0) {
    # Indexer plutôt qu'itérer : `for (d in <Date>)` dégrade chaque élément en
    # numérique nu, que l'échelle de dates doit ensuite reconvertir (warning).
    sds <- as.Date(shock_dates)
    for (i in seq_along(sds)) {
      g <- g + ggplot2::geom_vline(xintercept = sds[i], colour = tk$warning,
                                   linetype = "longdash", linewidth = 0.45)
    }
  }
  g +
    ggplot2::geom_vline(xintercept = as.Date(last_hist), colour = tk$fg_subtle,
                        linetype = "dotted", linewidth = 0.5) +
    ggplot2::geom_line(data = h, ggplot2::aes(date, value),
                       colour = tk$fg_muted, linewidth = 0.5) +
    ggplot2::geom_line(data = p, ggplot2::aes(date, value, colour = kind, linetype = kind),
                       linewidth = 0.85) +
    ggplot2::facet_wrap(~variable_facet, scales = "free_y", ncol = 1) +
    ggplot2::scale_colour_manual(values = stats::setNames(c(tk$fg_subtle, tk$accent),
                                                          c(kind_ref, kind_scen)), name = NULL) +
    ggplot2::scale_linetype_manual(values = stats::setNames(c("dashed", "solid"),
                                                            c(kind_ref, kind_scen)), name = NULL) +
    ggplot2::labs(x = NULL, y = NULL) +
    theme_issea(mode) +
    ggplot2::theme(legend.position = "top",
                   panel.spacing = ggplot2::unit(10, "pt"),
                   strip.text = ggplot2::element_text(size = 9))
}
