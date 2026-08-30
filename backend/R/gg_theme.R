# ==============================================================================
# ISSEA Time Series Studio — Thème ggplot2 centralisé (clair / sombre)
# ------------------------------------------------------------------------------
# UN SEUL thème pour toute l'app. Valeurs MIROIR des tokens CSS du frontend
# (src/index.css) — si un token change là-bas, on le change ici.
# Aucun graphique ne définit son style localement.
#
# TAILLE DE RENDU — à lire avant de toucher à `base_size`.
# Le SVG produit ici est injecté tel quel dans la page, puis étiré à 100 % de la
# largeur de son conteneur par le CSS. Tant que le backend rendait à une largeur
# FIXE (8 pouces = 768 px), un conteneur de 1400 px agrandissait le dessin de
# 80 % : les étiquettes d'axes devenaient énormes en plein écran alors qu'elles
# étaient justes sur petit écran. Le frontend (GgPlot.jsx) mesure désormais son
# conteneur et demande `width_in = largeur_px / 96` : à 96 dpi, un pouce vaut un
# pouce, le facteur d'étirement vaut 1, et `base_size` correspond enfin à une
# taille de texte réelle. Ne PAS compenser une taille de texte en jouant sur
# width_in : ce serait revenir au problème d'origine.
# ==============================================================================

# ---- Tokens (miroir de index.css) --------------------------------------------
ISSEA_TOKENS <- list(
  light = list(
    bg        = "#faf9f7",  # --bg
    surface   = "#ffffff",  # --surface
    border    = "#e7e4de",  # --border
    grid      = "#eeece7",  # grille : plus clair que la bordure
    fg        = "#1c1b19",  # --fg
    fg_muted  = "#625e57",  # --fg-muted
    fg_subtle = "#928c82",  # --fg-subtle
    accent    = "#2563eb",  # --accent
    success   = "#2f9e6b",
    warning   = "#c8912e",
    danger    = "#c5514b",
    info      = "#3a8db8",
    series    = c("#4646a4", "#6f46a4", "#9846a4", "#a44688",
                  "#a44669", "#9ea446", "#6ca446", "#46a450")
  ),
  dark = list(
    bg        = "#0e0e11",
    surface   = "#17171b",
    border    = "#2a2a30",
    grid      = "#232329",
    fg        = "#edecea",
    fg_muted  = "#a09e99",
    fg_subtle = "#6e6c68",
    accent    = "#3b82f6",
    success   = "#3fb888",
    warning   = "#d8a54a",
    danger    = "#dc6a64",
    info      = "#55a7cf",
    series    = c("#8484d2", "#a684d2", "#c784d2", "#d284ba",
                  "#d284a1", "#ccd284", "#a3d284", "#84d28c")
  )
)

issea_tokens <- function(mode = "light") {
  if (identical(mode, "dark")) ISSEA_TOKENS$dark else ISSEA_TOKENS$light
}

#' Mélange deux couleurs (proportion `w` de `a`). Sert aux voiles et aux aires
#' dégradées, pour rester dans la palette sans introduire de couleur en dur.
issea_mix <- function(a, b, w = 0.5) {
  ca <- grDevices::col2rgb(a); cb <- grDevices::col2rgb(b)
  m <- round(ca * w + cb * (1 - w))
  grDevices::rgb(m[1], m[2], m[3], maxColorValue = 255)
}

# ---- Couleurs choisissables par l'utilisateur (exploration) --------------------
# Quatre teintes proposées à l'utilisateur pour une série unique (vert / rouge /
# bleu / noir). Reprennent les tokens sémantiques + l'accent + le premier plan
# (le « noir » devient quasi-fg en sombre pour rester lisible). Aucune valeur en
# dur ailleurs : ces couleurs restent définies ICI, comme le reste du thème.
ISSEA_PICK_COLORS <- list(
  light = c(green = "#2f9e6b", red = "#c5514b", blue = "#2563eb", black = "#1c1b19"),
  dark  = c(green = "#3fb888", red = "#dc6a64", blue = "#3b82f6", black = "#edecea")
)

#' Couleur choisie par nom ("green"|"red"|"blue"|"black") ; NULL si inconnue
#' (l'appelant retombe alors sur la palette catégorielle / l'accent).
issea_pick_color <- function(name, mode = "light") {
  if (is.null(name) || is.na(name)) return(NULL)
  pal <- if (identical(mode, "dark")) ISSEA_PICK_COLORS$dark else ISSEA_PICK_COLORS$light
  if (!(name %in% names(pal))) return(NULL)
  unname(pal[[name]])
}

# ---- Palettes -----------------------------------------------------------------
#' Palette catégorielle (cycle au-delà de 8).
issea_pal_cat <- function(n, mode = "light") {
  pal <- issea_tokens(mode)$series
  rep(pal, length.out = n)
}

#' Palette séquentielle (du discret vers l'accent).
issea_pal_seq <- function(n, mode = "light") {
  tk <- issea_tokens(mode)
  grDevices::colorRampPalette(c(tk$border, tk$accent))(n)
}

# ---- Thème --------------------------------------------------------------------
#' theme_issea(mode) : fond transparent, sans-serif, PAS de ligne d'axe, grille
#' horizontale seule et discrète.
#'
#' Choix de composition (et pourquoi) :
#'   - Grille HORIZONTALE seule : sur une série temporelle, on compare des
#'     NIVEAUX ; les verticales n'aident pas à lire une valeur et referment le
#'     dessin. Le quadrillage complet faisait « feuille de calcul ».
#'   - AUCUNE ligne d'axe : le cadre était le trait le plus sombre de la figure
#'     et attirait l'œil avant la courbe. Les graduations suffisent à ancrer.
#'   - Étiquettes d'axes en `fg_subtle` : ce sont des repères, pas le propos.
#'   - Marges généreuses : un graphique posé dans une carte a besoin d'air, et
#'     les étiquettes de dates ne doivent jamais être rognées.
theme_issea <- function(mode = "light", base_size = 11) {
  tk <- issea_tokens(mode)
  ggplot2::theme_minimal(base_size = base_size, base_family = "sans") +
    ggplot2::theme(
      plot.background   = ggplot2::element_rect(fill = "transparent", colour = NA),
      panel.background  = ggplot2::element_rect(fill = "transparent", colour = NA),
      panel.border      = ggplot2::element_blank(),
      panel.grid.major.y = ggplot2::element_line(colour = tk$grid, linewidth = 0.4),
      panel.grid.major.x = ggplot2::element_blank(),
      panel.grid.minor  = ggplot2::element_blank(),
      axis.line         = ggplot2::element_blank(),
      axis.ticks        = ggplot2::element_line(colour = tk$border, linewidth = 0.35),
      axis.ticks.length = ggplot2::unit(3, "pt"),
      axis.text         = ggplot2::element_text(colour = tk$fg_subtle, size = base_size - 1.5),
      axis.text.x       = ggplot2::element_text(margin = ggplot2::margin(t = 4)),
      axis.text.y       = ggplot2::element_text(margin = ggplot2::margin(r = 4)),
      axis.title        = ggplot2::element_text(colour = tk$fg_muted, size = base_size - 0.5),
      axis.title.x      = ggplot2::element_text(margin = ggplot2::margin(t = 8)),
      axis.title.y      = ggplot2::element_text(margin = ggplot2::margin(r = 8)),
      plot.title        = ggplot2::element_text(colour = tk$fg, face = "bold",
                                                size = base_size + 1.5,
                                                margin = ggplot2::margin(b = 3)),
      plot.subtitle     = ggplot2::element_text(colour = tk$fg_muted, size = base_size - 0.5,
                                                margin = ggplot2::margin(b = 8)),
      plot.caption      = ggplot2::element_text(colour = tk$fg_subtle, size = base_size - 2,
                                                hjust = 0, margin = ggplot2::margin(t = 8)),
      plot.title.position = "plot",
      plot.caption.position = "plot",
      plot.margin       = ggplot2::margin(6, 10, 4, 4),
      legend.text       = ggplot2::element_text(colour = tk$fg_muted, size = base_size - 1.5),
      legend.title      = ggplot2::element_blank(),
      legend.background = ggplot2::element_rect(fill = "transparent", colour = NA),
      legend.key        = ggplot2::element_rect(fill = "transparent", colour = NA),
      legend.key.size   = ggplot2::unit(10, "pt"),
      legend.margin     = ggplot2::margin(0, 0, 2, 0),
      legend.justification = "left",
      strip.text        = ggplot2::element_text(colour = tk$fg_muted, face = "bold",
                                                size = base_size - 1.5,
                                                margin = ggplot2::margin(2, 2, 2, 2))
    )
}

# ---- Échelles normalisées -------------------------------------------------------
#' Axe des dates adapté à la fréquence : une série annuelle n'a pas besoin du
#' mois, une série quotidienne n'a pas la place de l'année sur chaque étiquette.
#' Sans cela, ggplot choisit un format générique qui surcharge l'axe.
#' `expand_right` : marge à droite, en proportion de la largeur. Le défaut (2 %)
#' suffit à une courbe qui s'arrête au bord ; il faut l'augmenter quand une
#' ÉTIQUETTE est posée sur le dernier point, sinon elle sort du cadre et se
#' retrouve rognée au rendu SVG.
scale_x_date_issea <- function(freq = "monthly", n_breaks = 6, expand_right = 0.02) {
  fmt <- switch(freq,
    annual    = "%Y",
    quarterly = "%Y",
    monthly   = "%Y",
    weekly    = "%b %Y",
    daily     = "%b %Y",
    "%Y")
  ggplot2::scale_x_date(date_labels = fmt,
                        breaks = scales::breaks_pretty(n = n_breaks),
                        expand = ggplot2::expansion(mult = c(0.01, expand_right)))
}

#' Axe des valeurs, marques de milliers/décimale selon la langue de la
#' requête (lang_marks(), i18n.R) : un axe anglais en notation française
#' détonnait autant que l'inverse.
scale_y_num_issea <- function(n_breaks = 5, ...) {
  ggplot2::scale_y_continuous(
    breaks = scales::breaks_pretty(n = n_breaks),
    labels = function(x) {
      mk <- lang_marks()
      format(x, big.mark = mk$big, decimal.mark = mk$dec,
             trim = TRUE, scientific = FALSE)
    },
    expand = ggplot2::expansion(mult = c(0.05, 0.08)),
    ...
  )
}

# ---- Rendu SVG ------------------------------------------------------------------
#' Rend un ggplot en chaîne SVG (fond transparent).
#' `width_in`/`height_in` doivent correspondre à la taille RÉELLE d'affichage
#' (voir la note en tête de fichier) : le frontend les calcule à partir de la
#' largeur mesurée du conteneur, divisée par 96.
gg_render <- function(plot, width_in = 8, height_in = 4.5, dpi = 96, mode = "light") {
  tmp <- tempfile(fileext = ".svg")
  on.exit(unlink(tmp), add = TRUE)
  svglite::svglite(tmp, width = width_in, height = height_in, bg = "transparent")
  print(plot)
  grDevices::dev.off()
  paste(readLines(tmp, warn = FALSE), collapse = "\n")
}

#' Variante interactive (ggiraph) : renvoie le HTML du widget.
gg_render_interactive <- function(plot, width_in = 8, height_in = 4.5, mode = "light") {
  w <- ggiraph::girafe(ggobj = plot, width_svg = width_in, height_svg = height_in,
                       bg = "transparent")
  as.character(htmltools::renderTags(w)$html)
}
