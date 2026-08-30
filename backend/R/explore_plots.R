# ==============================================================================
# ISSEA Time Series Studio — Constructeurs de graphiques Exploration (P2 · V2)
# ------------------------------------------------------------------------------
# Fonctions PURES : reçoivent des données déjà extraites (train), renvoient un
# objet ggplot stylé UNIQUEMENT par theme_issea (aucune couleur locale en dur —
# tout vient de issea_tokens / issea_pick_color). Le rendu SVG est fait par
# l'appelant (gg_render) dans routes/explore.R.
# ==============================================================================

FREQ_UNIT_FR <- c(annual = "an(s)", quarterly = "trimestre(s)", monthly = "mois",
                  weekly = "semaine(s)", daily = "jour(s)")

CYCLE_LABELS_FR <- list(
  monthly   = c("Jan","Fév","Mar","Avr","Mai","Jun","Jul","Aoû","Sep","Oct","Nov","Déc"),
  quarterly = c("T1","T2","T3","T4")
)
CYCLE_LABELS_EN <- list(
  monthly   = c("Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"),
  quarterly = c("Q1","Q2","Q3","Q4")
)

#' Étiquettes de position de cycle pour une fréquence donnée, dans la langue
#' de la requête en cours.
cycle_labels_for <- function(freq, period) {
  tbl <- if (identical(lang_get(), "en")) CYCLE_LABELS_EN else CYCLE_LABELS_FR
  tbl[[freq]] %||% as.character(seq_len(period))
}

# ---- 1. Courbe(s) de série (couleur, log, points, moyenne mobile, plage) ------

#' `df_long` : data.frame(date, series, value, label). opts : list(colors(named
#' hex|NULL), log_y, show_points, ma_order).
#'
#' ÉCHELLE LOGARITHMIQUE — pourquoi les valeurs sont transformées, et pas
#' seulement l'axe. `scale_y_log10()` laisse les étiquettes dans l'unité
#' d'origine (100, 200, 400) : l'utilisateur cochait « échelle log » et ne
#' voyait AUCUN changement d'étiquette, seulement un espacement différent, ce
#' qui est déroutant. On trace donc log(y) et on nomme l'axe « log(valeur) » :
#' le changement est alors explicite et l'échelle se lit sans ambiguïté.
plot_series <- function(df_long, tr, opts, mode = "light") {
  tk <- issea_tokens(mode)
  single <- length(unique(df_long$series)) == 1

  log_on <- isTRUE(opts$log_y)
  if (log_on) df_long$value <- log(df_long$value)

  p <- ggplot2::ggplot(df_long, ggplot2::aes(x = date, y = value))

  if (single) {
    col <- opts$colors[[df_long$series[1]]] %||% tk$accent
    # Aire sous la courbe : donne du corps au graphique sans ajouter
    # d'information. On utilise geom_ribbon et NON geom_area, qui remplit
    # toujours jusqu'à y = 0 : sur une série qui varie entre 65 et 218, cela
    # forçait l'axe à partir de zéro et écrasait la variation ; en échelle
    # logarithmique c'était pire encore (log 0 n'existe pas, l'aire descendait
    # jusqu'à la valeur 1). Le plancher est donc le bas du cadre, pas zéro.
    fin <- df_long$value[is.finite(df_long$value)]
    floor_y <- if (length(fin) > 0) min(fin) - 0.04 * diff(range(fin)) else 0
    p <- p + ggplot2::geom_ribbon(ggplot2::aes(ymin = floor_y, ymax = value),
                                  fill = issea_mix(col, tk$surface, 0.12),
                                  colour = NA, na.rm = TRUE) +
      ggplot2::geom_line(colour = col, linewidth = 0.7, na.rm = TRUE)
    if (isTRUE(opts$show_points)) {
      p <- p + ggplot2::geom_point(colour = col, size = 0.9, na.rm = TRUE)
    }
    if (!is.null(opts$ma_order) && opts$ma_order >= 2) {
      k <- as.integer(opts$ma_order)
      ma <- as.numeric(stats::filter(df_long$value, rep(1 / k, k), sides = 2))
      dma <- data.frame(date = df_long$date, value = ma)
      p <- p + ggplot2::geom_line(data = dma, ggplot2::aes(x = date, y = value),
                                  colour = tk$warning, linewidth = 0.7, na.rm = TRUE)
    }
  } else {
    series_ids <- unique(df_long$series)
    labels <- vapply(series_ids, function(s) df_long$label[df_long$series == s][1], character(1))
    default_cols <- issea_pal_cat(length(series_ids), mode)
    cols <- vapply(seq_along(series_ids), function(i) {
      opts$colors[[series_ids[i]]] %||% default_cols[i]
    }, character(1))
    names(cols) <- series_ids
    p <- p + ggplot2::geom_line(ggplot2::aes(colour = series, group = series),
                                linewidth = 0.6, na.rm = TRUE) +
      ggplot2::scale_colour_manual(values = cols, breaks = series_ids, labels = labels,
                                   name = NULL)
    if (isTRUE(opts$show_points)) {
      p <- p + ggplot2::geom_point(ggplot2::aes(colour = series), size = 0.8, na.rm = TRUE)
    }
  }

  # ---- Zone de test réservée -------------------------------------------------
  # Elle est DESSINÉE, pas seulement écrite : un bandeau gris daté, après la fin
  # de la courbe. On n'y trace rien — c'est tout l'intérêt, le test n'a jamais été
  # regardé — mais on montre où il commence et combien de temps il couvre. Un
  # `caption` sous le graphique disait la même chose et personne ne le lisait.
  if (!is.null(tr$test_start) && !is.null(tr$test_end) && isTRUE(tr$n_test > 0)) {
    t0 <- as.Date(tr$test_start); t1 <- as.Date(tr$test_end)
    p <- p +
      ggplot2::annotate("rect", xmin = t0, xmax = t1, ymin = -Inf, ymax = Inf,
                        fill = issea_mix(tk$fg_subtle, tk$surface, 0.10), colour = NA) +
      ggplot2::annotate("segment", x = t0, xend = t0, y = -Inf, yend = Inf,
                        colour = tk$fg_subtle, linewidth = 0.4, linetype = "22") +
      ggplot2::annotate("text", x = t0, y = Inf,
                        label = tr_("explore_test_reserved_annotation",
                                    format(t0, "%m/%Y"), format(t1, "%m/%Y")),
                        hjust = 0, vjust = 1.4, size = 2.9, colour = tk$fg_subtle)
  }

  # ---- Dernier point, annoté directement -------------------------------------
  # Sur une série unique, la valeur d'arrivée est ce que l'œil cherche en premier.
  # L'écrire au bout de la courbe évite l'aller-retour vers l'axe.
  if (single) {
    fin_idx <- which(is.finite(df_long$value))
    if (length(fin_idx) > 0) {
      last <- df_long[max(fin_idx), , drop = FALSE]
      col <- opts$colors[[df_long$series[1]]] %||% tk$accent
      p <- p +
        ggplot2::geom_point(data = last, ggplot2::aes(x = date, y = value),
                            colour = col, size = 1.9, na.rm = TRUE) +
        ggplot2::geom_text(data = last, ggplot2::aes(x = date, y = value),
                           label = { mk <- lang_marks(); format(round(last$value, 1), big.mark = mk$big,
                                          decimal.mark = mk$dec, trim = TRUE) },
                           hjust = -0.25, vjust = 0.5, size = 3, colour = col,
                           fontface = "bold", na.rm = TRUE)
    }
  }

  # Plus de `caption` : le rappel « train uniquement, N observations réservées »
  # figure déjà en tête de page. Le répéter sous CHAQUE courbe encombrait le
  # graphique d'une information que l'utilisateur a déjà lue.
  # L'étiquette du dernier point déborde à droite : sans marge, elle est rognée.
  p <- p +
    scale_x_date_issea(tr$freq, expand_right = if (single) 0.08 else 0.02) +
    scale_y_num_issea() +
    ggplot2::labs(x = NULL, y = if (log_on) tr_("explore_axis_log_value") else NULL) +
    theme_issea(mode)
  if (!single) p <- p + ggplot2::theme(legend.position = "top")
  p
}

# ---- 2. Buys-Ballot : écart-type vs moyenne par cycle (nuage + droite MCO) -----

#' `points` : data.frame(year, mean, sd).
#'
#' Chaque point est une ANNÉE, et c'est l'information qui manquait : un nuage
#' croissant ne dit pas si la dispersion suit le niveau ou simplement le temps.
#' Étiqueter les points répond à la question d'un coup d'œil — si les années se
#' rangent de gauche à droite, la variance croît AVEC le niveau, ce qui est
#' exactement le diagnostic que ce graphique doit rendre.
plot_buys_ballot <- function(points, mode = "light") {
  tk <- issea_tokens(mode)
  p <- ggplot2::ggplot(points, ggplot2::aes(x = mean, y = sd)) +
    ggplot2::geom_smooth(method = "lm", formula = y ~ x, se = TRUE,
                         colour = tk$accent, fill = tk$accent, alpha = 0.10,
                         linewidth = 0.6) +
    ggplot2::geom_point(colour = tk$fg, size = 2, na.rm = TRUE)
  # Au-delà d'une trentaine de cycles, les étiquettes se chevauchent et nuisent
  # plus qu'elles n'aident : on retombe alors sur le nuage seul.
  if (!is.null(points$year) && nrow(points) <= 30) {
    p <- p + ggplot2::geom_text(ggplot2::aes(label = year), size = 2.7,
                                colour = tk$fg_subtle, hjust = -0.25, vjust = 0.4,
                                na.rm = TRUE)
  }
  p +
    ggplot2::scale_x_continuous(breaks = scales::breaks_pretty(n = 5),
                                expand = ggplot2::expansion(mult = c(0.05, 0.10))) +
    ggplot2::labs(x = tr_("explore_axis_cycle_mean"), y = tr_("explore_axis_cycle_sd")) +
    theme_issea(mode)
}

# ---- 3. Décomposition (facettes) ----------------------------------------------

#' Décomposition en facettes empilées.
#'
#' Trois choix de composition, et leur raison :
#'   - **Bandeaux à GAUCHE, sobres** : le nom de la composante se lit dans le sens
#'     de la lecture, à côté de son axe, au lieu d'une barre pleine en haut de
#'     chaque panneau qui découpait la figure en quatre dessins étrangers.
#'   - **Échelle libre SIGNALÉE** : chaque panneau a son propre axe (`free_y`),
#'     sinon le résidu, cent fois plus petit que le niveau, serait une ligne
#'     plate. Mais une échelle libre non dite fait comparer des amplitudes qui ne
#'     sont pas comparables — d'où la mention explicite sous la figure.
#'   - **Hauteurs PONDÉRÉES** : « Observé » et « Tendance » portent la forme ; le
#'     résidu n'a besoin que d'assez de place pour montrer sa structure. À
#'     hauteurs égales, la figure donnait autant d'importance au bruit qu'au
#'     signal. `space = "free_y"` pondère les panneaux par l'étendue de leurs
#'     données, ce qui produit exactement cette hiérarchie sans la coder à la main.
plot_decomposition <- function(dec, mode = "light") {
  tk <- issea_tokens(mode)
  comp <- dec$components
  comp$panel <- factor(comp$panel, levels = dec$panels)

  # `space = "free_y"` donne à chaque panneau une hauteur proportionnelle à
  # l'ÉTENDUE de ses données. Tel quel, un résidu cent fois plus petit que le
  # niveau se réduirait à un filet illisible. On plancherise donc l'étendue de
  # chaque panneau à 40 % de la plus grande, en ajoutant deux points INVISIBLES
  # centrés sur la moyenne du panneau : là où l'étendue naturelle dépasse déjà ce
  # plancher, ces points tombent à l'intérieur et ne changent rien.
  fin <- comp[is.finite(comp$value), , drop = FALSE]
  stat <- do.call(rbind, lapply(split(fin, fin$panel), function(d) {
    if (nrow(d) == 0) return(NULL)
    r <- range(d$value)
    data.frame(panel = d$panel[1], centre = mean(r), demi = diff(r) / 2,
               stringsAsFactors = FALSE)
  }))
  floor_demi <- 0.40 * max(stat$demi, na.rm = TRUE)
  stat$demi_cible <- pmax(stat$demi, floor_demi)
  pad <- do.call(rbind, lapply(seq_len(nrow(stat)), function(i) data.frame(
    date = rep(min(fin$date), 2L), panel = stat$panel[i],
    value = c(stat$centre[i] - stat$demi_cible[i], stat$centre[i] + stat$demi_cible[i]),
    stringsAsFactors = FALSE)))
  pad$panel <- factor(pad$panel, levels = dec$panels)

  ggplot2::ggplot(comp, ggplot2::aes(x = date, y = value)) +
    ggplot2::geom_blank(data = pad) +
    ggplot2::geom_line(colour = tk$accent, linewidth = 0.5, na.rm = TRUE) +
    ggplot2::facet_grid(panel ~ ., scales = "free_y", space = "free_y", switch = "y") +
    ggplot2::labs(x = NULL, y = NULL,
                  caption = tr_("explore_decomp_caption")) +
    theme_issea(mode) +
    ggplot2::theme(
      strip.placement = "outside",
      strip.text.y.left = ggplot2::element_text(angle = 0, hjust = 1,
                                                colour = tk$fg_muted, face = "plain",
                                                margin = ggplot2::margin(r = 8)),
      panel.spacing = ggplot2::unit(12, "pt"))
}

# ---- 4. Saisonnalité : profil moyen (boîtes + moyennes) & spaghetti annuel -----

#' Profil saisonnier moyen : boîtes des valeurs DÉTRENDÉES par position de cycle,
#' + point de moyenne relié par une ligne. `df` : data.frame(cycle, value).
plot_seasonal_profile <- function(df, labels, mode = "light") {
  tk <- issea_tokens(mode)
  df$cyclef <- factor(df$cycle, levels = seq_along(labels), labels = labels)
  means <- stats::aggregate(value ~ cycle, data = df, FUN = mean)
  means$cyclef <- factor(means$cycle, levels = seq_along(labels), labels = labels)
  ggplot2::ggplot(df, ggplot2::aes(x = cyclef, y = value)) +
    ggplot2::geom_hline(yintercept = 0, colour = tk$fg_subtle, linewidth = 0.3) +
    ggplot2::geom_boxplot(colour = tk$fg_muted, fill = tk$accent, alpha = 0.12,
                          outlier.size = 0.6, linewidth = 0.4, na.rm = TRUE) +
    ggplot2::geom_line(data = means, ggplot2::aes(x = cyclef, y = value, group = 1),
                       colour = tk$warning, linewidth = 0.7) +
    ggplot2::geom_point(data = means, ggplot2::aes(x = cyclef, y = value),
                        colour = tk$warning, size = 1.8) +
    ggplot2::labs(x = NULL, y = tr_("explore_axis_detrended")) +
    theme_issea(mode)
}

#' Spaghetti saisonnier : une courbe par année, superposée sur le cycle.
#'
#' On ne trace QUE les `n_edge` premières et `n_edge` dernières années.
#' Superposer les 40 années d'une série longue produit un plat de spaghettis
#' illisible où plus rien ne se distingue ; or la question posée par ce
#' graphique est précise : « l'amplitude du motif saisonnier a-t-elle changé
#' entre le DÉBUT et la FIN de la période ? ». Ce sont donc les deux extrémités
#' qui portent l'information, et les années intermédiaires ne font que masquer
#' la comparaison. Les deux groupes sont distingués par la couleur (froide au
#' début, chaude à la fin) plutôt que par une légende de 40 entrées.
#'
#' `df` : data.frame(cycle, value, year).
plot_seasonal_spaghetti <- function(df, labels, mode = "light", n_edge = 5L) {
  tk <- issea_tokens(mode)
  years <- sort(unique(df$year))
  n_y <- length(years)

  if (n_y > 2 * n_edge) {
    first_y <- utils::head(years, n_edge)
    last_y <- utils::tail(years, n_edge)
    df <- df[df$year %in% c(first_y, last_y), , drop = FALSE]
    df$groupe <- ifelse(df$year %in% first_y,
                        tr_("explore_first_years", n_edge),
                        tr_("explore_last_years", n_edge))
    lv <- c(tr_("explore_first_years", n_edge), tr_("explore_last_years", n_edge))
    df$groupe <- factor(df$groupe, levels = lv)
    cols <- stats::setNames(c(tk$info, tk$danger), lv)
    subtitle <- tr_("explore_spaghetti_subtitle",
                        min(first_y), max(first_y), min(last_y), max(last_y), n_y)
  } else {
    all_years_lbl <- tr_("explore_all_years")
    df$groupe <- factor(all_years_lbl)
    cols <- stats::setNames(tk$accent, all_years_lbl)
    subtitle <- NULL
  }

  df$yearf <- factor(df$year)
  ggplot2::ggplot(df, ggplot2::aes(x = cycle, y = value, group = yearf, colour = groupe)) +
    ggplot2::geom_line(linewidth = 0.6, alpha = 0.75, na.rm = TRUE) +
    ggplot2::scale_colour_manual(values = cols, name = NULL) +
    ggplot2::scale_x_continuous(breaks = seq_along(labels), labels = labels) +
    scale_y_num_issea() +
    ggplot2::labs(x = NULL, y = NULL, subtitle = subtitle) +
    theme_issea(mode) +
    ggplot2::theme(legend.position = "top")
}

# ---- 5. ACF / PACF -------------------------------------------------------------

#' Corrélogramme (ACF ou PACF), rendu SEUL.
#'
#' Deux changements par rapport à la version facettée précédente :
#'   - un corrélogramme par graphique, pour que la page puisse les poser côte à
#'     côte dans deux colonnes lisibles plutôt que dans un panneau écrasé ;
#'   - AUCUNE annotation dessinée dans le panneau. Les constats textuels
#'     ("décroissance lente : tendance probable") vivent désormais sous le
#'     graphique, dans le flux de la page : un texte incrusté dans un SVG n'est
#'     ni sélectionnable, ni lisible par un lecteur d'écran, ni redimensionnable,
#'     et il recouvre les barres dès que la série est courte.
#'
#' `df` : data.frame(lag, value). `ci` : demi-bande de confiance.
#' `period` : période saisonnière, pour marquer discrètement les retards
#' saisonniers, qui sont ce que l'œil doit trouver en premier.
plot_correlogram <- function(df, ci, mode = "light", kind = "ACF", period = NULL) {
  tk <- issea_tokens(mode)
  seas <- if (!is.null(period) && is.finite(period) && period > 1) {
    df$lag[df$lag %% period == 0]
  } else numeric(0)
  df$is_seasonal <- df$lag %in% seas

  ggplot2::ggplot(df, ggplot2::aes(x = lag, y = value)) +
    # Bande de confiance ombrée : plus lisible que deux tirets, et elle dit
    # visuellement « à l'intérieur = indistinguable de zéro ».
    ggplot2::annotate("rect", xmin = -Inf, xmax = Inf, ymin = -ci, ymax = ci,
                      fill = tk$accent, alpha = 0.10) +
    ggplot2::geom_hline(yintercept = 0, colour = tk$fg_subtle, linewidth = 0.35) +
    # BARRES et non segments : à largeur constante, l'épaisseur d'un trait ne dit
    # rien de l'échelle des retards, et sur 36 retards les traits ronds se
    # touchaient. Une barre occupe une fraction fixe du pas, donc le dessin reste
    # lisible qu'il y ait 12 retards ou 48.
    ggplot2::geom_col(ggplot2::aes(fill = is_seasonal), width = 0.62) +
    ggplot2::scale_fill_manual(values = c(`FALSE` = tk$fg_muted, `TRUE` = tk$accent),
                               guide = "none") +
    ggplot2::scale_x_continuous(breaks = scales::breaks_pretty(n = 6)) +
    ggplot2::labs(x = tr_("explore_axis_lag"), y = kind) +
    theme_issea(mode)
}

#' Conservée pour les appelants qui affichent encore les deux ensemble.
plot_acf_pacf <- function(df, ci, mode = "light", annotations = character(0), lag_max = NULL) {
  tk <- issea_tokens(mode)
  df$type <- factor(df$type, levels = c("ACF", "PACF"))
  ggplot2::ggplot(df, ggplot2::aes(x = lag, y = value)) +
    ggplot2::annotate("rect", xmin = -Inf, xmax = Inf, ymin = -ci, ymax = ci,
                      fill = tk$accent, alpha = 0.10) +
    ggplot2::geom_hline(yintercept = 0, colour = tk$fg_subtle, linewidth = 0.35) +
    ggplot2::geom_col(fill = tk$fg_muted, width = 0.62) +
    ggplot2::facet_wrap(~type, nrow = 1) +
    ggplot2::labs(x = tr_("explore_axis_lag"), y = NULL) +
    theme_issea(mode)
}

#' Co-mouvement : k séries ramenées à une base 100 commune.
#'
#' Sans mise en base, une série en milliers de milliards écrase toute autre sur
#' le même axe et la comparaison est illisible. La ligne de référence à 100
#' rappelle le point de départ commun.
plot_comovement <- function(df, mode = "light", freq = "annual") {
  tk <- issea_tokens(mode)
  noms <- unique(df$serie)
  cols <- stats::setNames(issea_pal_cat(length(noms), mode), noms)
  ggplot2::ggplot(df, ggplot2::aes(date, value, colour = serie)) +
    ggplot2::geom_hline(yintercept = 100, colour = tk$border, linetype = "dashed",
                        linewidth = 0.45) +
    ggplot2::geom_line(linewidth = 0.75) +
    ggplot2::scale_colour_manual(values = cols, name = NULL) +
    scale_x_date_issea(freq = freq) +
    ggplot2::labs(x = NULL, y = tr_("explore_axis_base100")) +
    theme_issea(mode) + ggplot2::theme(legend.position = "top")
}
