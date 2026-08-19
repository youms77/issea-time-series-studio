# ==============================================================================
# ISSEA Time Series Studio — Constructeurs de graphiques Préparation (P3 · V2)
# ------------------------------------------------------------------------------
# Fonctions PURES : reçoivent des données déjà extraites de la copie de travail,
# renvoient un ggplot stylé UNIQUEMENT par theme_issea / issea_tokens (aucune
# couleur locale en dur). Le rendu SVG est fait par l'appelant (gg_render).
# Couleurs sémantiques : warning = trou/manquant, danger = doublon/conflit.
# ==============================================================================

#' Demi-pas temporel médian (en jours) : sert à élargir les surbrillances pour
#' qu'une plage réduite à un seul point reste visible.
.prep_half_step <- function(dates) {
  if (length(dates) < 2) return(0.5)
  d <- stats::median(diff(as.numeric(sort(unique(dates)))))
  if (!is.finite(d) || d <= 0) 0.5 else d / 2
}

# ---- Volet ① : frise du calendrier -------------------------------------------

#' Frise du calendrier : une case par période attendue de la grille régulière,
#' colorée present / gap (trou) / duplicate (doublon). `fr` : data.frame(date,
#' status, value).
plot_calendar_frieze <- function(fr, mode = "light") {
  tk <- issea_tokens(mode)
  fr$status <- factor(fr$status, levels = c("present", "gap", "duplicate"))
  cols <- c(present = tk$fg_subtle, gap = tk$warning, duplicate = tk$danger)
  labs_fr <- c(present = "Présent", gap = "Trou (manquant)", duplicate = "Doublon")
  ggplot2::ggplot(fr, ggplot2::aes(x = date, y = 1, fill = status)) +
    ggplot2::geom_tile(height = 0.7, na.rm = TRUE) +
    ggplot2::scale_fill_manual(values = cols, breaks = names(cols),
                               labels = labs_fr, name = NULL, drop = FALSE) +
    ggplot2::scale_y_continuous(breaks = NULL, limits = c(0.5, 1.5)) +
    ggplot2::labs(x = NULL, y = NULL,
                  caption = "Chaque case représente une période attendue du calendrier régulier.") +
    theme_issea(mode) +
    ggplot2::theme(legend.position = "top",
                   panel.grid = ggplot2::element_blank(),
                   axis.text.y = ggplot2::element_blank(),
                   axis.line.y = ggplot2::element_blank(),
                   axis.ticks.y = ggplot2::element_blank())
}

# ---- Volet ② : manquants surlignés & résultat d'imputation -------------------

#' Série avec plages manquantes surlignées. `df` : data.frame(date, value) sur la
#' copie de travail ; `ranges` : liste de {from, to} (dates ISO).
plot_missing_highlight <- function(df, ranges, mode = "light") {
  tk <- issea_tokens(mode)
  p <- ggplot2::ggplot(df, ggplot2::aes(x = date, y = value))
  if (length(ranges) > 0 && any(is.finite(df$value))) {
    half <- .prep_half_step(df$date)
    yr <- range(df$value, na.rm = TRUE)
    rects <- do.call(rbind, lapply(ranges, function(r) {
      data.frame(xmin = as.Date(r$from) - half, xmax = as.Date(r$to) + half)
    }))
    rects$ymin <- yr[1]; rects$ymax <- yr[2]
    p <- p + ggplot2::geom_rect(data = rects, inherit.aes = FALSE,
             ggplot2::aes(xmin = xmin, xmax = xmax, ymin = ymin, ymax = ymax),
             fill = tk$warning, alpha = 0.18)
  }
  p + ggplot2::geom_line(colour = tk$accent, linewidth = 0.6, na.rm = TRUE) +
    ggplot2::geom_point(colour = tk$accent, size = 0.8, na.rm = TRUE) +
    ggplot2::labs(x = NULL, y = NULL,
                  caption = "Plages de valeurs manquantes surlignées.") +
    theme_issea(mode)
}

#' Série complétée avec les points imputés en surbrillance. `df` :
#' data.frame(date, value, imputed[logical]).
plot_impute_result <- function(df, mode = "light") {
  tk <- issea_tokens(mode)
  imp <- df[which(df$imputed), , drop = FALSE]
  p <- ggplot2::ggplot(df, ggplot2::aes(x = date, y = value)) +
    ggplot2::geom_line(colour = tk$accent, linewidth = 0.6, na.rm = TRUE)
  if (nrow(imp) > 0) {
    p <- p + ggplot2::geom_point(data = imp, ggplot2::aes(x = date, y = value),
             colour = tk$warning, size = 1.7, na.rm = TRUE)
  }
  p + ggplot2::labs(x = NULL, y = NULL,
                    caption = "Valeurs imputées en surbrillance.") +
    theme_issea(mode)
}

# ---- Volet ③ : avant / après transformation ----------------------------------

#' Deux panneaux facettés « Avant » (échelle d'origine) / « Après » (transformée),
#' échelles y indépendantes. `df` : data.frame(date, value, panel[facteur ordonné]).
#' UN seul panneau du couple avant/après, pour un affichage en DEUX graphiques
#' côte à côte plutôt qu'en facettes empilées. Empilées, les deux courbes se
#' partagent la hauteur et deviennent illisibles sur un écran large ; côte à côte,
#' chacune garde sa hauteur et l'œil compare des FORMES, ce qui est le propos.
#' `which` vaut 1 (avant) ou 2 (après) et indexe les panneaux dans leur ordre de
#' construction, jamais par leur libellé, qui contient le λ et change.
plot_transform_panel <- function(df, which = 1L, mode = "light") {
  tk <- issea_tokens(mode)
  panels <- unique(df$panel)
  keep <- panels[min(max(1L, as.integer(which)), length(panels))]
  d <- df[df$panel == keep, , drop = FALSE]
  ggplot2::ggplot(d, ggplot2::aes(x = date, y = value)) +
    ggplot2::geom_line(colour = if (which == 1L) tk$fg_muted else tk$accent,
                       linewidth = 0.6, na.rm = TRUE) +
    ggplot2::labs(x = NULL, y = NULL, title = keep) +
    theme_issea(mode)
}

plot_transform_before_after <- function(df, mode = "light") {
  tk <- issea_tokens(mode)
  df$panel <- factor(df$panel, levels = unique(df$panel))
  ggplot2::ggplot(df, ggplot2::aes(x = date, y = value)) +
    ggplot2::geom_line(colour = tk$accent, linewidth = 0.6, na.rm = TRUE) +
    ggplot2::facet_grid(panel ~ ., scales = "free_y", switch = "y") +
    ggplot2::labs(x = NULL, y = NULL) +
    theme_issea(mode) +
    ggplot2::theme(strip.placement = "outside",
                   panel.spacing = ggplot2::unit(10, "pt"))
}

# ---- Volet ④ : atypiques par type --------------------------------------------

#' Série (transformée) avec marqueurs distincts par type d'atypique. `df` :
#' data.frame(date, value) ; `outliers` : liste de {date, type, type_fr}.
plot_outliers <- function(df, outliers, mode = "light") {
  tk <- issea_tokens(mode)
  p <- ggplot2::ggplot(df, ggplot2::aes(x = date, y = value)) +
    ggplot2::geom_line(colour = tk$accent, linewidth = 0.6, na.rm = TRUE)
  if (length(outliers) > 0) {
    od <- do.call(rbind, lapply(outliers, function(o) {
      d <- as.Date(o$date)
      data.frame(date = d, value = df$value[match(d, df$date)],
                 type = o$type, type_fr = o$type_fr %||% o$type,
                 stringsAsFactors = FALSE)
    }))
    labs_fr <- c(AO = "Choc ponctuel (AO)", LS = "Changement de niveau (LS)",
                 TC = "Choc transitoire (TC)", IO = "Choc innovationnel (IO)")
    p <- p + ggplot2::geom_point(data = od,
             ggplot2::aes(x = date, y = value, shape = type),
             colour = tk$danger, size = 2.8, stroke = 0.9, na.rm = TRUE) +
      ggplot2::scale_shape_manual(values = c(AO = 16, LS = 17, TC = 15, IO = 18),
                                  breaks = names(labs_fr), labels = labs_fr, name = NULL)
  }
  p + ggplot2::labs(x = NULL, y = NULL,
                    caption = "Points atypiques repérés sur la série transformée.") +
    theme_issea(mode) +
    ggplot2::theme(legend.position = "top")
}

# ---- Volet ⑤ : ruptures (candidates) -----------------------------------------

#' Trajectoire du F (sup-F/Quandt-Andrews) au fil du temps + seuil d'Andrews +
#' date la plus probable. `df_f` : data.frame(date, F).
plot_break_fstats <- function(df_f, threshold, break_date, reject, mode = "light") {
  tk <- issea_tokens(mode)
  df_f <- df_f[is.finite(df_f$date) & is.finite(df_f$F), , drop = FALSE]
  p <- ggplot2::ggplot(df_f, ggplot2::aes(x = date, y = F)) +
    ggplot2::geom_line(colour = tk$accent, linewidth = 0.6, na.rm = TRUE)
  if (is.finite(threshold))
    p <- p + ggplot2::geom_hline(yintercept = threshold, colour = tk$warning,
                                 linetype = "dashed", linewidth = 0.5)
  if (isTRUE(reject) && !is.null(break_date) && !is.na(break_date))
    p <- p + ggplot2::geom_vline(xintercept = as.Date(break_date),
                                 colour = tk$danger, linewidth = 0.6)
  # Pas de `caption` : le commentaire de lecture vit sous le graphique, dans le
  # flux de la page, avec le verdict du test.
  p + ggplot2::labs(x = NULL, y = "Statistique F") +
    theme_issea(mode)
}

#' RSS, BIC et LWZ en fonction du nombre de ruptures (Bai-Perron).
#'
#' Trois facettes, pas deux. Le point RETENU est marqué sur la facette LWZ, qui
#' est le critère qui tranche ; l'argmin du BIC est marqué séparément (cercle
#' creux) pour que le désaccord entre les deux se VOIE, au lieu d'être seulement
#' écrit dans le verdict. Le plafond autorisé est signalé par une ligne verticale :
#' un argmin qui tombe dessus n'est pas un choix, c'est une butée.
#'
#' `df` : data.frame(n_breaks, value, critere[RSS|BIC|LWZ], optimal, best_bic).
plot_break_bic <- function(df, mode = "light", at_cap = FALSE, max_breaks = NA_integer_) {
  tk <- issea_tokens(mode)
  df$critere <- factor(df$critere, levels = c("RSS", "BIC", "LWZ"))
  opt <- df[df$optimal & df$critere == "LWZ", , drop = FALSE]
  optb <- df[df$best_bic & df$critere == "BIC", , drop = FALSE]
  p <- ggplot2::ggplot(df, ggplot2::aes(x = n_breaks, y = value)) +
    { if (isTRUE(at_cap) && is.finite(max_breaks))
        ggplot2::geom_vline(xintercept = max_breaks, colour = tk$warning,
                            linetype = "dotted", linewidth = 0.55) } +
    ggplot2::geom_line(colour = tk$accent, linewidth = 0.6) +
    ggplot2::geom_point(colour = tk$accent, size = 1.6) +
    { if (nrow(optb) > 0) ggplot2::geom_point(data = optb, shape = 21, size = 3,
                                              colour = tk$fg_subtle, fill = NA, stroke = 0.9) } +
    { if (nrow(opt) > 0) ggplot2::geom_point(data = opt, colour = tk$danger, size = 2.8) } +
    ggplot2::facet_wrap(~ critere, ncol = 1, scales = "free_y") +
    ggplot2::scale_x_continuous(breaks = sort(unique(df$n_breaks))) +
    ggplot2::labs(x = "Nombre de ruptures", y = NULL,
                  caption = paste0(
                    "Point plein : nombre retenu (LWZ). Cercle creux : argmin du BIC. ",
                    "Chaque facette a sa propre echelle verticale."))
  p + theme_issea(mode)
}

#' Série + TENDANCES SEGMENTÉES : la lecture qui rend une rupture visible.
#'
#' Une ligne verticale seule ne montre pas grand-chose : elle dit « ici », pas
#' « voilà ce qui change ». On ajuste donc, par MCO et INDÉPENDAMMENT sur chaque
#' segment délimité par les ruptures, la tendance locale, et on la trace en
#' trait épais par-dessus la série en trait fin. Le changement de niveau ou de
#' pente saute alors aux yeux, et l'on voit immédiatement si la rupture est
#' franche ou anecdotique.
#'
#' `spec` : "level" ajuste une constante par segment (rupture de moyenne),
#' "trend" ajuste une droite par segment (rupture de tendance).
#'
#' `df_series` : data.frame(date, value) ; `break_dates` : vecteur de dates ISO.
#' `ci` (optionnel) : data.frame(low, high) en dates, une ligne par rupture, dans
#' le même ordre que `break_dates`. Une date de rupture est une ESTIMATION, et
#' souvent une estimation imprécise : la trait pointillé seul laissait croire à
#' une date connue au mois près. La bande d'incertitude le dit sans un mot.
plot_break_segments <- function(df_series, break_dates, mode = "light", spec = "trend", ci = NULL) {
  tk <- issea_tokens(mode)
  df <- df_series[is.finite(df_series$value), , drop = FALSE]
  ord <- order(as.Date(break_dates[!is.na(break_dates)]))
  bd <- sort(as.Date(break_dates[!is.na(break_dates)]))

  p <- ggplot2::ggplot(df, ggplot2::aes(x = date, y = value)) +
    ggplot2::geom_line(colour = issea_mix(tk$accent, tk$surface, 0.45),
                       linewidth = 0.45, na.rm = TRUE)

  # La bande passe SOUS les segments ajustés : elle situe, elle ne masque pas.
  if (!is.null(ci) && nrow(ci) > 0 && length(bd) > 0) {
    cid <- ci[ord[ord <= nrow(ci)], , drop = FALSE]
    for (i in seq_len(nrow(cid))) {
      lo <- suppressWarnings(as.Date(cid$low[i])); hi <- suppressWarnings(as.Date(cid$high[i]))
      if (is.na(lo) || is.na(hi) || hi <= lo) next
      p <- p + ggplot2::annotate("rect", xmin = lo, xmax = hi, ymin = -Inf, ymax = Inf,
                                 fill = issea_mix(tk$fg, tk$surface, 0.08), colour = NA)
    }
  }

  if (length(bd) > 0) {
    # Bornes des segments : début de série, chaque rupture, fin de série.
    bounds <- c(min(df$date), bd, max(df$date) + 1)
    seg_list <- list()
    for (i in seq_len(length(bounds) - 1L)) {
      inseg <- df$date >= bounds[i] & df$date < bounds[i + 1L]
      d <- df[inseg, , drop = FALSE]
      # Un segment d'une seule observation ne porte aucune tendance estimable.
      if (nrow(d) < 2L) next
      if (identical(spec, "level")) {
        d$fit <- mean(d$value)
      } else {
        tt <- as.numeric(d$date - min(d$date))
        fit <- stats::lm(d$value ~ tt)
        d$fit <- as.numeric(stats::predict(fit))
      }
      d$segment <- as.character(i)
      seg_list[[length(seg_list) + 1L]] <- d[, c("date", "fit", "segment")]
    }
    if (length(seg_list) > 0) {
      segs <- do.call(rbind, seg_list)
      p <- p + ggplot2::geom_line(data = segs,
               ggplot2::aes(x = date, y = fit, group = segment),
               colour = tk$warning, linewidth = 1.4, lineend = "round", na.rm = TRUE)
    }
    p <- p + ggplot2::geom_vline(xintercept = bd, colour = tk$fg,
                                 linetype = "dashed", linewidth = 0.5)
  }

  p + scale_y_num_issea() +
    ggplot2::labs(x = NULL, y = NULL) +
    theme_issea(mode)
}
