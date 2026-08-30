# ==============================================================================
# ISSEA Time Series Studio — Graphiques Prévision & Comparaison (P7 / TS-080)
# ------------------------------------------------------------------------------
# Même thème centralisé que les autres étapes (gg_theme.R). Conventions
# reprises telles quelles : ruban d'intervalle = geom_ribbon(fill = accent,
# alpha faible) + bornes en tirets (cf. plot_cusum d'econometrics_plots.R) ;
# palette catégorielle = issea_pal_cat() pour une couleur par modèle.
# ==============================================================================

#' Zone de test : historique (fin du train ou période entière) + observé du test
#' + prévisions de chaque modèle sélectionné + ruban d'intervalle.
#'
#' Trois partis pris, corrigeant un graphique devenu illisible dès trois modèles :
#'
#' 1. L'OBSERVÉ DU TEST est un TRAIT TIRETÉ, fin, dans un rouge assourdi (le
#'    `danger` du thème mêlé au fond), et il porte une entrée de LÉGENDE. Il était
#'    auparavant tracé hors échelle de couleurs, en `fg` : un trait noir de plus
#'    au milieu de traits colorés, que rien ne désignait comme la vérité à
#'    laquelle tout le reste se compare. Il faut le reconnaître au premier coup
#'    d'œil, sans qu'il domine : ce sont les PRÉVISIONS qu'on vient examiner, la
#'    vérité n'est que la règle contre laquelle on les mesure. D'où le tireté,
#'    qui distingue par la forme plutôt que par le poids.
#' 2. Les TRAITS SONT FINS (0,45 pour les modèles, 0,4 pour l'observé). L'ancien
#'    0,8 faisait que deux prévisions voisines se confondaient en une bande.
#' 3. Le graphique ne trace QUE les modèles demandés (`forecasts_df` est filtré en
#'    amont) : comparer deux courbes vaut mieux que d'en superposer huit.
plot_test_comparison <- function(hist_df, obs_test_df, forecasts_df, best_ribbon = NULL,
                                  test_start = NULL, mode = "light") {
  tk <- issea_tokens(mode)
  # Résolu ICI, à chaque tracé : la légende suit la langue de la requête, et
  # comme la valeur sert aussi de clé (setdiff, breaks, palette nommée), une
  # seule variable locale garantit que les deux usages restent cohérents.
  OBS_LABEL <- tr_("fc_plot_observed_test")
  models <- unique(as.character(forecasts_df$model))
  models <- setdiff(models, OBS_LABEL)
  # Rouge assourdi : `danger` mêlé au fond, donc plus clair en thème clair et plus
  # sombre en thème sombre. Aucune couleur en dur, la teinte reste celle du thème.
  obs_col <- issea_mix(tk$danger, tk$bg, 0.72)
  pal <- c(stats::setNames(issea_pal_cat(max(1L, length(models)), mode)[seq_along(models)], models),
           stats::setNames(obs_col, OBS_LABEL))
  # Le type de trait est MAPPÉ, pas fixé : sans cela, la couche tiretée dessinerait
  # son tireté par-dessus toutes les clés de légende, y compris celles des modèles.
  lty <- c(stats::setNames(rep("solid", length(models)), models),
           stats::setNames("22", OBS_LABEL))

  # L'observé rejoint l'échelle de couleurs : c'est ce qui lui donne sa place en
  # légende. Il reste dessiné EN DERNIER, donc au premier plan.
  obs_layer <- data.frame(date = obs_test_df$date, value = obs_test_df$value,
                          model = OBS_LABEL, stringsAsFactors = FALSE)

  g <- ggplot2::ggplot()
  if (!is.null(best_ribbon) && nrow(best_ribbon) > 0) {
    g <- g + ggplot2::geom_ribbon(data = best_ribbon, ggplot2::aes(date, ymin = lower, ymax = upper),
                                   fill = tk$accent, alpha = 0.08) +
      ggplot2::geom_line(data = best_ribbon, ggplot2::aes(date, lower), colour = tk$accent,
                          linetype = "dashed", linewidth = 0.25) +
      ggplot2::geom_line(data = best_ribbon, ggplot2::aes(date, upper), colour = tk$accent,
                          linetype = "dashed", linewidth = 0.25)
  }
  if (!is.null(test_start)) {
    g <- g + ggplot2::geom_vline(xintercept = as.numeric(as.Date(test_start)), colour = tk$fg_subtle,
                                  linetype = "dotted", linewidth = 0.5)
  }
  g <- g +
    ggplot2::geom_line(data = hist_df, ggplot2::aes(date, value), colour = tk$fg_muted,
                       linewidth = 0.4, alpha = 0.7)
  if (nrow(forecasts_df) > 0) {
    g <- g + ggplot2::geom_line(data = forecasts_df,
                                ggplot2::aes(date, value, colour = model, linetype = model),
                                linewidth = 0.45)
  }
  g +
    ggplot2::geom_line(data = obs_layer,
                       ggplot2::aes(date, value, colour = model, linetype = model), linewidth = 0.4) +
    # Points sans clé de légende : le trait tireté suffit à identifier l'observé,
    # et un glyphe de point ajouté à CHAQUE clé les rendrait toutes illisibles.
    ggplot2::geom_point(data = obs_layer, ggplot2::aes(date, value, colour = model),
                        size = 0.8, show.legend = FALSE) +
    ggplot2::scale_colour_manual(values = pal, name = NULL, breaks = c(OBS_LABEL, models)) +
    ggplot2::scale_linetype_manual(values = lty, name = NULL, breaks = c(OBS_LABEL, models)) +
    ggplot2::labs(x = NULL, y = NULL) +
    theme_issea(mode) + ggplot2::theme(legend.position = "top")
}

#' Éventail de prévision future : historique (trait fin) + moyenne (accent,
#' gras) + rubans 80 %/95 % dégradés (95 % plus large et plus transparent).
plot_future_fan <- function(hist_df, fc_df, mode = "light") {
  tk <- issea_tokens(mode)
  last_hist <- utils::tail(hist_df$date, 1)
  ggplot2::ggplot() +
    ggplot2::geom_ribbon(data = fc_df, ggplot2::aes(date, ymin = lower95, ymax = upper95),
                         fill = tk$accent, alpha = 0.08) +
    ggplot2::geom_ribbon(data = fc_df, ggplot2::aes(date, ymin = lower80, ymax = upper80),
                         fill = tk$accent, alpha = 0.18) +
    ggplot2::geom_vline(xintercept = as.numeric(as.Date(last_hist)), colour = tk$fg_subtle,
                        linetype = "dotted", linewidth = 0.5) +
    ggplot2::geom_line(data = hist_df, ggplot2::aes(date, value), colour = tk$fg_muted, linewidth = 0.5) +
    ggplot2::geom_line(data = fc_df, ggplot2::aes(date, mean), colour = tk$accent, linewidth = 0.9) +
    ggplot2::labs(x = NULL, y = NULL) +
    theme_issea(mode)
}

#' Panneau volatilité (GARCH) : prévision de sigma (écart-type conditionnel)
#' sur l'horizon demandé.
plot_volatility_forecast <- function(dates, sigma, mode = "light") {
  tk <- issea_tokens(mode)
  df <- data.frame(date = as.Date(dates), sigma = as.numeric(sigma))
  ggplot2::ggplot(df, ggplot2::aes(date, sigma)) +
    ggplot2::geom_area(fill = tk$warning, alpha = 0.12) +
    ggplot2::geom_line(colour = tk$warning, linewidth = 0.9) +
    ggplot2::geom_point(colour = tk$warning, size = 1.4) +
    ggplot2::labs(x = NULL, y = tr_("fc_plot_sigma_axis")) +
    theme_issea(mode)
}
