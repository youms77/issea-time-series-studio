# ==============================================================================
# ISSEA Time Series Studio — Rendu Word (.docx) du rapport (P9 / TS-100)
# ------------------------------------------------------------------------------
# Modèle (report_model.R) → .docx NATIF via officer. Aucun pandoc.
#
# Pourquoi pas pandoc, que le prompt TS-100 suggérait ?
#  1. Il n'est pas visible depuis le Rscript qui fait tourner plumber (il
#     n'existe sur ce poste que dans le bundle RStudio).
#  2. Même disponible, il ne résoudrait PAS le problème central : pandoc ne sait
#     pas embarquer du SVG dans un .docx sans rsvg-convert. Nos figures étant
#     toutes du SVG ggplot2, il aurait fallu rastériser de toute façon.
# On rastérise donc nous-mêmes (rsvg), ce qui donne le contrôle de la résolution
# et supprime une dépendance système au lieu d'en ajouter une.
#
# Word n'a pas de tokens CSS : les couleurs sémantiques des encarts sont lues
# dans ISSEA_TOKENS$light (gg_theme.R), comme le reste de l'app (TS-001 §5).
#
# Styles disponibles dans le gabarit officer par défaut (vérifié via
# styles_info()) : Normal · heading 1-3 · centered · Image Caption ·
# Table Caption · table_template · strong. Il n'y a PAS de « heading 4 » : les
# niveaux du modèle sont donc décalés (section → h1, niveau 3 → h2, 4 → h3).
# ==============================================================================

RD_DPI <- 160        # rastérisation des figures : lisible à l'écran comme imprimé
RD_WIDTH_IN <- 6.3   # largeur utile d'une page Word par défaut (marges comprises)

# ---- SVG → PNG ---------------------------------------------------------------
#' Dimensions (en pouces) déclarées par la racine d'un SVG svglite.
#' svglite écrit width/height en points typographiques (72 pt = 1 pouce).
#' Renvoie NULL si l'entête n'est pas exploitable — l'appelant retombe alors sur
#' un ratio par défaut plutôt que de produire une image déformée.
.rd_svg_dims_in <- function(svg) {
  head_txt <- substr(svg, 1, 600)
  gv <- function(attr) {
    m <- regmatches(head_txt, regexpr(sprintf('%s=[\'"][0-9.]+', attr), head_txt))
    if (length(m) == 0) return(NA_real_)
    suppressWarnings(as.numeric(sub(sprintf("^%s=['\"]", attr), "", m)))
  }
  w <- gv("width"); h <- gv("height")
  if (is.na(w) || is.na(h) || w <= 0 || h <= 0) return(NULL)
  list(width_in = w / 72, height_in = h / 72)
}

#' Rastérise un SVG en PNG. Renvoie list(path, width_in, height_in) ou NULL :
#' une figure qui échoue ne doit jamais casser le document.
.rd_svg_to_png <- function(svg, target_width_in = RD_WIDTH_IN) {
  if (is.null(svg) || !nzchar(svg)) return(NULL)
  dims <- .rd_svg_dims_in(svg)
  ratio <- if (is.null(dims)) 0.5 else dims$height_in / dims$width_in
  height_in <- target_width_in * ratio
  out <- tempfile(fileext = ".png")
  ok <- tryCatch({
    rsvg::rsvg_png(charToRaw(svg), file = out,
                   width = as.integer(round(target_width_in * RD_DPI)),
                   height = as.integer(round(height_in * RD_DPI)))
    file.exists(out) && file.info(out)$size > 0
  }, error = function(e) FALSE)
  if (!ok) return(NULL)
  list(path = out, width_in = target_width_in, height_in = height_in)
}

# ---- Blocs -------------------------------------------------------------------
.rd_tone_color <- function(tone) {
  tk <- issea_tokens("light")
  switch(tone %||% "info",
         "warning" = tk$warning, "success" = tk$success,
         "danger" = tk$danger, tk$info)
}

.rd_block <- function(doc, b) {
  tk <- issea_tokens("light")
  type <- b$type %||% ""

  if (identical(type, "heading")) {
    # Le modèle numérote à partir de 3 (les titres de section prennent h1).
    style <- if ((b$level %||% 3L) <= 3L) "heading 2" else "heading 3"
    return(officer::body_add_par(doc, b$text_fr, style = style))
  }

  if (identical(type, "paragraph")) {
    return(officer::body_add_par(doc, b$text_fr, style = "Normal"))
  }

  if (identical(type, "list")) {
    for (i in b$items_fr) {
      doc <- officer::body_add_par(doc, paste0("• ", i), style = "Normal")
    }
    return(doc)
  }

  if (identical(type, "table")) {
    if (length(b$rows) == 0) return(doc)
    cols <- as.character(unlist(b$columns))
    mat <- do.call(rbind, lapply(b$rows, function(r) as.character(unlist(r))))
    df <- as.data.frame(mat, stringsAsFactors = FALSE)
    # Un tableau dont la largeur ne correspond pas aux en-têtes est un bug amont :
    # on préfère l'omettre plutôt que de produire un tableau faux dans un document
    # qui sera lu comme une référence.
    if (ncol(df) != length(cols)) return(doc)
    names(df) <- cols
    doc <- officer::body_add_par(doc, b$caption_fr, style = "Table Caption")
    doc <- officer::body_add_table(doc, value = df, style = "table_template")
    return(officer::body_add_par(doc, "", style = "Normal"))
  }

  if (identical(type, "plot")) {
    png <- .rd_svg_to_png(b$svg)
    if (is.null(png)) {
      return(officer::body_add_par(
        doc, sprintf("[Figure non rendue dans ce format : %s]", b$caption_fr %||% ""),
        style = "Normal"))
    }
    doc <- officer::body_add_img(doc, src = png$path,
                                 width = png$width_in, height = png$height_in,
                                 style = "centered")
    return(officer::body_add_par(doc, b$caption_fr, style = "Image Caption"))
  }

  if (identical(type, "callout")) {
    doc <- officer::body_add_fpar(doc, officer::fpar(
      officer::ftext(b$title_fr %||% "",
                     officer::fp_text(bold = TRUE, font.size = 11,
                                      color = .rd_tone_color(b$tone)))))
    return(officer::body_add_par(doc, b$text_fr %||% "", style = "Normal"))
  }

  if (identical(type, "test")) {
    doc <- officer::body_add_fpar(doc, officer::fpar(
      officer::ftext(b$name_fr %||% "",
                     officer::fp_text(bold = TRUE, font.size = 11, color = tk$fg))))
    doc <- officer::body_add_par(doc, sprintf("H0 : %s", b$h0_fr %||% ""), style = "Normal")
    doc <- officer::body_add_par(doc, sprintf("H1 : %s", b$h1_fr %||% ""), style = "Normal")
    doc <- officer::body_add_par(doc, sprintf("Statistique : %s · p : %s",
                                              b$stat_fr %||% "", b$p_fr %||% ""), style = "Normal")
    return(officer::body_add_par(doc, b$verdict_fr %||% "", style = "Normal"))
  }

  doc  # type inconnu : ignoré
}

# ---- Document ----------------------------------------------------------------

#' Rend le modèle en fichier .docx.
#' @param model sortie de report_model()
#' @param out_path chemin du fichier à écrire
#' @return le chemin écrit
report_render_docx <- function(model, out_path) {
  tk <- issea_tokens("light")
  m <- model$meta
  doc <- officer::read_docx()

  # --- Couverture ---
  doc <- officer::body_add_fpar(doc, officer::fpar(
    officer::ftext("ISSEA TIME SERIES STUDIO · RAPPORT D'ANALYSE",
                   officer::fp_text(font.size = 9, color = tk$fg_subtle, bold = TRUE))))
  doc <- officer::body_add_par(doc, m$title_fr, style = "heading 1")

  sub <- if (nzchar(m$author_fr %||% ""))
    sprintf("%s · Généré le %s", m$author_fr, m$generated_at)
    else sprintf("Généré le %s", m$generated_at)
  doc <- officer::body_add_fpar(doc, officer::fpar(
    officer::ftext(sub, officer::fp_text(font.size = 10, color = tk$fg_muted))))
  doc <- officer::body_add_fpar(doc, officer::fpar(
    officer::ftext(sprintf("Jeu de données %s · fréquence %s · %s · %s observations",
                           m$dataset_fr, m$frequency_fr, m$period_fr, m$n_obs),
                   officer::fp_text(font.size = 10, color = tk$fg_muted))))

  if (length(model$gaps_fr) > 0) {
    doc <- officer::body_add_par(doc, "", style = "Normal")
    doc <- officer::body_add_fpar(doc, officer::fpar(
      officer::ftext("Rapport partiel",
                     officer::fp_text(bold = TRUE, font.size = 11, color = tk$warning))))
    doc <- officer::body_add_par(doc, paste(model$gaps_fr, collapse = " "), style = "Normal")
  }

  # --- Sommaire (statique : les champs TOC de Word exigent une actualisation
  #     manuelle à l'ouverture, ce qu'on ne peut pas demander au lecteur) ---
  included <- Filter(function(s) isTRUE(s$included), model$sections)
  doc <- officer::body_add_par(doc, "Sommaire", style = "heading 2")
  for (i in seq_along(included)) {
    s <- included[[i]]
    etat <- switch(s$completeness, "done" = "couverte", "partial" = "partielle",
                   "na" = "sans objet", "non couverte")
    doc <- officer::body_add_par(doc, sprintf("%d. %s (%s)", i, s$title_fr, etat),
                                 style = "Normal")
  }

  # --- Sections ---
  for (i in seq_along(included)) {
    s <- included[[i]]
    doc <- officer::body_add_break(doc)
    etat <- switch(s$completeness, "done" = "couverte", "partial" = "partielle",
                   "na" = "sans objet", "non couverte")
    doc <- officer::body_add_par(doc, sprintf("%d. %s", i, s$title_fr), style = "heading 1")
    doc <- officer::body_add_fpar(doc, officer::fpar(
      officer::ftext(sprintf("Section %s", etat),
                     officer::fp_text(font.size = 9, italic = TRUE, color = tk$fg_subtle))))
    for (b in s$blocks) doc <- .rd_block(doc, b)
  }

  # --- Annexe : journal des décisions ---
  if (!is.null(model$decisions_block)) {
    doc <- officer::body_add_break(doc)
    doc <- officer::body_add_par(doc, "Annexe : Journal des décisions", style = "heading 1")
    doc <- officer::body_add_par(doc, paste(
      "Ce journal retrace les choix effectués au cours de l'analyse, dans l'ordre où ils ont",
      "été faits. Il est ce qui rend le rapport reproductible : une conclusion sans les",
      "décisions qui y mènent n'est pas vérifiable."), style = "Normal")
    doc <- .rd_block(doc, model$decisions_block)
  }

  # --- Pied ---
  doc <- officer::body_add_par(doc, "", style = "Normal")
  doc <- officer::body_add_fpar(doc, officer::fpar(
    officer::ftext(paste(
      "Rapport produit automatiquement par ISSEA Time Series Studio à partir de la mémoire",
      "d'analyse de la session. Tous les chiffres proviennent des calculs effectués au cours",
      "du parcours : aucun n'a été recalculé ni estimé pour ce document."),
      officer::fp_text(font.size = 8, color = tk$fg_subtle))))

  print(doc, target = out_path)
  out_path
}
