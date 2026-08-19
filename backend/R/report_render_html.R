# ==============================================================================
# ISSEA Time Series Studio — Rendu HTML du rapport (P9 / TS-100)
# ------------------------------------------------------------------------------
# Modèle (report_model.R) → document HTML AUTOPORTEUR : SVG en ligne, aucune
# ressource externe, aucune police distante — le fichier s'ouvre hors ligne et
# se transmet en une pièce jointe.
#
# Généré nativement en R, SANS pandoc : pandoc n'est pas visible depuis le
# Rscript qui fait tourner plumber (il n'existe ici que dans le bundle RStudio).
# Ce n'est pas qu'un contournement — pour ce document c'est le meilleur choix :
# nos figures sont déjà du SVG produit par ggplot2, et un passage par pandoc
# les rastériserait ou les perdrait.
#
# THÈME CLAIR FORCÉ (TS-100) : un rapport se lit et s'imprime sur blanc. Les
# couleurs sont lues dans ISSEA_TOKENS$light (gg_theme.R) — mêmes valeurs que
# les tokens CSS du frontend, aucune couleur en dur (TS-001 §5).
#
# Le HTML produit est aussi la SOURCE du PDF (report_render_pdf.R l'imprime via
# un navigateur headless) : d'où les règles @media print et les sauts de page.
# ==============================================================================

# ---- Échappement -------------------------------------------------------------
#' Échappe le texte destiné au HTML. Tout texte du modèle passe par ici : le
#' contexte contient des libellés saisis par l'utilisateur (nom de fichier, de
#' série, titre, auteur) — les injecter bruts ouvrirait une injection HTML.
.rh_esc <- function(x) {
  x <- as.character(x %||% "")
  x <- gsub("&", "&amp;", x, fixed = TRUE)
  x <- gsub("<", "&lt;",  x, fixed = TRUE)
  x <- gsub(">", "&gt;",  x, fixed = TRUE)
  x <- gsub("\"", "&quot;", x, fixed = TRUE)
  x <- gsub("'", "&#39;", x, fixed = TRUE)
  x
}

#' Identifiant d'ancre sûr pour la table des matières.
.rh_anchor <- function(id) paste0("sec-", gsub("[^a-z0-9_-]", "", tolower(as.character(id))))

# ---- Feuille de style --------------------------------------------------------
.rh_css <- function() {
  tk <- issea_tokens("light")
  sprintf('
:root {
  --bg: %s; --surface: %s; --border: %s; --fg: %s;
  --fg-muted: %s; --fg-subtle: %s; --accent: %s;
  --success: %s; --warning: %s; --danger: %s; --info: %s;
}
* { box-sizing: border-box; }
body {
  margin: 0; padding: 0; background: var(--bg); color: var(--fg);
  font-family: system-ui, -apple-system, "Segoe UI", sans-serif;
  font-size: 15px; line-height: 1.65;
}
.page { max-width: 900px; margin: 0 auto; padding: 48px 32px 96px; }

/* Couverture */
.cover { border-bottom: 2px solid var(--border); padding-bottom: 28px; margin-bottom: 36px; }
.cover .eyebrow {
  font-size: 12px; letter-spacing: .09em; text-transform: uppercase;
  color: var(--fg-subtle); margin: 0 0 10px;
}
.cover h1 { font-size: 30px; line-height: 1.25; margin: 0 0 14px; font-weight: 700; }
.cover .meta { color: var(--fg-muted); font-size: 14px; margin: 0; }
.cover .meta strong { color: var(--fg); font-weight: 600; }

/* Sommaire */
.toc { background: var(--surface); border: 1px solid var(--border); border-radius: 12px;
       padding: 20px 24px; margin-bottom: 40px; }
.toc h2 { font-size: 13px; text-transform: uppercase; letter-spacing: .07em;
          color: var(--fg-subtle); margin: 0 0 12px; font-weight: 600; }
.toc ol { margin: 0; padding-left: 20px; }
.toc li { margin: 5px 0; }
.toc a { color: var(--fg); text-decoration: none; }
.toc a:hover { color: var(--accent); text-decoration: underline; }
.toc .badge { margin-left: 8px; }

/* Sections */
section { margin-bottom: 44px; }
h2.sec { font-size: 22px; margin: 0 0 6px; padding-bottom: 8px;
         border-bottom: 1px solid var(--border); font-weight: 650; }
h2.sec .num { color: var(--fg-subtle); font-weight: 500; margin-right: 10px; }
h3 { font-size: 17px; margin: 26px 0 8px; font-weight: 600; }
h4 { font-size: 15px; margin: 20px 0 6px; font-weight: 600; color: var(--fg); }
p { margin: 0 0 12px; }
ul { margin: 0 0 12px; padding-left: 22px; }
li { margin: 4px 0; }

/* Badges de complétude */
.badge { display: inline-block; font-size: 11px; font-weight: 600; padding: 2px 8px;
         border-radius: 999px; border: 1px solid transparent; vertical-align: middle; }
.badge-done    { background: color-mix(in srgb, var(--success) 12%%, transparent);
                 color: var(--success); border-color: color-mix(in srgb, var(--success) 30%%, transparent); }
.badge-partial { background: color-mix(in srgb, var(--warning) 12%%, transparent);
                 color: var(--warning); border-color: color-mix(in srgb, var(--warning) 30%%, transparent); }
.badge-absent  { background: color-mix(in srgb, var(--fg-subtle) 12%%, transparent);
                 color: var(--fg-subtle); border-color: var(--border); }
/* « Sans objet » diffère de « non couverte » : la section ne pouvait pas être
   traitée, ce qui ne constitue pas une lacune. Le libellé les distinguait déjà,
   la couleur non : un « Sans objet » portait la teinte du reproche.
   (Attention, ce bloc vit dans une chaîne R en quotes simples : pas d
   apostrophe droite ici, elle refermerait la chaîne.) */
.badge-na      { background: color-mix(in srgb, var(--info) 10%%, transparent);
                 color: var(--info); border-color: color-mix(in srgb, var(--info) 26%%, transparent); }

/* Tableaux : chiffres en tabular-nums (TS-001 §5) */
table { width: 100%%; border-collapse: collapse; margin: 10px 0 8px; font-size: 13.5px; }
caption { caption-side: top; text-align: left; color: var(--fg-muted);
          font-size: 12.5px; padding-bottom: 6px; font-style: italic; }
th, td { text-align: left; padding: 7px 10px; border-bottom: 1px solid var(--border);
         vertical-align: top; }
th { background: var(--surface); font-weight: 600; font-size: 12.5px;
     color: var(--fg-muted); text-transform: uppercase; letter-spacing: .04em; }
td { font-variant-numeric: tabular-nums; }
tbody tr:last-child td { border-bottom: none; }
table { border: 1px solid var(--border); border-radius: 10px; overflow: hidden; }

/* Figures */
figure { margin: 18px 0; padding: 12px; background: var(--surface);
         border: 1px solid var(--border); border-radius: 12px; }
figure svg { display: block; max-width: 100%%; height: auto; margin: 0 auto; }
figcaption { color: var(--fg-muted); font-size: 12.5px; margin-top: 8px;
             text-align: center; font-style: italic; }

/* Encarts */
.callout { border-left: 3px solid var(--border); background: var(--surface);
           padding: 12px 16px; margin: 14px 0; border-radius: 0 8px 8px 0; }
.callout .t { font-weight: 650; font-size: 14px; margin: 0 0 4px; }
.callout p { margin: 0; font-size: 14px; color: var(--fg-muted); }
.callout-info    { border-left-color: var(--info); }
.callout-warning { border-left-color: var(--warning); }
.callout-success { border-left-color: var(--success); }
.callout-danger  { border-left-color: var(--danger); }

/* Cartes de test (H0/H1/verdict) */
.test { border: 1px solid var(--border); border-radius: 10px; padding: 14px 16px;
        margin: 12px 0; background: var(--surface); }
.test .name { font-weight: 650; font-size: 14px; margin: 0 0 8px; }
.test dl { display: grid; grid-template-columns: auto 1fr; gap: 3px 12px;
           margin: 0 0 8px; font-size: 13.5px; }
.test dt { color: var(--fg-subtle); font-weight: 600; }
.test dd { margin: 0; font-variant-numeric: tabular-nums; }
.test .verdict { margin: 0; font-size: 13.5px; color: var(--fg); font-weight: 500; }

/* Pied de page */
.foot { margin-top: 56px; padding-top: 20px; border-top: 1px solid var(--border);
        color: var(--fg-subtle); font-size: 12px; }

/* Impression (le PDF est produit en imprimant CE document) */
@media print {
  body { background: #fff; font-size: 11pt; }
  .page { max-width: none; padding: 0; }
  .toc { break-inside: avoid; }
  section { break-inside: auto; }
  h2.sec { break-after: avoid; }
  h3, h4 { break-after: avoid; }
  figure, .callout, .test, table { break-inside: avoid; }
  a { color: inherit; text-decoration: none; }
}
@page { margin: 18mm 16mm; }
', tk$bg, tk$surface, tk$border, tk$fg, tk$fg_muted, tk$fg_subtle,
   tk$accent, tk$success, tk$warning, tk$danger, tk$info)
}

# ---- Rendu des blocs ---------------------------------------------------------
.rh_badge <- function(completeness) {
  cls <- switch(completeness, "done" = "badge-done", "partial" = "badge-partial",
                "na" = "badge-na", "badge-absent")
  lbl <- switch(completeness, "done" = "Couverte", "partial" = "Partielle",
                "na" = "Sans objet", "Non couverte")
  sprintf('<span class="badge %s">%s</span>', cls, lbl)
}

.rh_block <- function(b) {
  switch(b$type %||% "",

    "heading" = sprintf("<h%d>%s</h%d>", b$level, .rh_esc(b$text_fr), b$level),

    "paragraph" = sprintf("<p>%s</p>", .rh_esc(b$text_fr)),

    "list" = sprintf("<ul>%s</ul>",
      paste(vapply(b$items_fr, function(i) sprintf("<li>%s</li>", .rh_esc(i)), character(1)),
            collapse = "")),

    "table" = {
      head <- paste(vapply(b$columns, function(c) sprintf("<th>%s</th>", .rh_esc(c)), character(1)),
                    collapse = "")
      body <- paste(vapply(b$rows, function(r)
        sprintf("<tr>%s</tr>", paste(vapply(r, function(c) sprintf("<td>%s</td>", .rh_esc(c)),
                                            character(1)), collapse = "")),
        character(1)), collapse = "")
      sprintf('<table><caption>%s</caption><thead><tr>%s</tr></thead><tbody>%s</tbody></table>',
              .rh_esc(b$caption_fr), head, body)
    },

    # Le SVG vient de svglite (notre propre rendu ggplot2), pas de l'utilisateur :
    # il est injecté tel quel — l'échapper le transformerait en texte.
    "plot" = sprintf('<figure>%s<figcaption>%s</figcaption></figure>',
                     b$svg %||% "", .rh_esc(b$caption_fr)),

    "callout" = sprintf('<div class="callout callout-%s"><p class="t">%s</p><p>%s</p></div>',
                        .rh_esc(b$tone %||% "info"), .rh_esc(b$title_fr), .rh_esc(b$text_fr)),

    "test" = sprintf('<div class="test"><p class="name">%s</p><dl>%s%s%s%s</dl><p class="verdict">%s</p></div>',
      .rh_esc(b$name_fr),
      sprintf("<dt>H0</dt><dd>%s</dd>", .rh_esc(b$h0_fr)),
      sprintf("<dt>H1</dt><dd>%s</dd>", .rh_esc(b$h1_fr)),
      sprintf("<dt>Statistique</dt><dd>%s</dd>", .rh_esc(b$stat_fr)),
      sprintf("<dt>p</dt><dd>%s</dd>", .rh_esc(b$p_fr)),
      .rh_esc(b$verdict_fr)),

    ""  # type inconnu : ignoré silencieusement plutôt que de casser le document
  )
}

.rh_section <- function(s, num) {
  if (!isTRUE(s$included)) return("")
  body <- paste(vapply(s$blocks, .rh_block, character(1)), collapse = "\n")
  sprintf('<section id="%s"><h2 class="sec"><span class="num">%d.</span>%s %s</h2>\n%s</section>',
          .rh_anchor(s$id), num, .rh_esc(s$title_fr), .rh_badge(s$completeness), body)
}

# ---- Document ----------------------------------------------------------------

#' Rend le modèle en un document HTML complet et autoporteur.
#' @param model sortie de report_model()
#' @return chaîne HTML
report_render_html <- function(model) {
  m <- model$meta
  included <- Filter(function(s) isTRUE(s$included), model$sections)

  toc <- paste(vapply(seq_along(included), function(i) {
    s <- included[[i]]
    sprintf('<li><a href="#%s">%s</a> %s</li>',
            .rh_anchor(s$id), .rh_esc(s$title_fr), .rh_badge(s$completeness))
  }, character(1)), collapse = "\n")

  secs <- paste(vapply(seq_along(included), function(i) .rh_section(included[[i]], i),
                       character(1)), collapse = "\n")

  author_html <- if (nzchar(m$author_fr %||% ""))
    sprintf("<strong>%s</strong> · ", .rh_esc(m$author_fr)) else ""

  gaps_html <- if (length(model$gaps_fr) > 0)
    sprintf('<div class="callout callout-warning"><p class="t">Rapport partiel</p><p>%s</p></div>',
            .rh_esc(paste(model$gaps_fr, collapse = " "))) else ""

  decisions_html <- if (!is.null(model$decisions_block))
    sprintf('<section id="%s"><h2 class="sec"><span class="num">A.</span>Annexe : Journal des décisions</h2>
<p>Ce journal retrace les choix effectués au cours de l\'analyse, dans l\'ordre où ils ont été faits. Il est ce qui rend le rapport reproductible : une conclusion sans les décisions qui y mènent n\'est pas vérifiable.</p>
%s</section>',
            .rh_anchor("annexe-decisions"), .rh_block(model$decisions_block)) else ""

  paste0(
'<!DOCTYPE html>
<html lang="fr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>', .rh_esc(m$title_fr), '</title>
<style>', .rh_css(), '</style>
</head>
<body>
<div class="page">

<header class="cover">
  <p class="eyebrow">ISSEA Time Series Studio · Rapport d\'analyse</p>
  <h1>', .rh_esc(m$title_fr), '</h1>
  <p class="meta">', author_html, 'Généré le ', .rh_esc(m$generated_at), '</p>
  <p class="meta">Jeu de données <strong>', .rh_esc(m$dataset_fr), '</strong> · fréquence ',
  .rh_esc(m$frequency_fr), ' · ', .rh_esc(m$period_fr), ' · ', .rh_esc(m$n_obs), ' observations</p>
</header>

', gaps_html, '

<nav class="toc">
  <h2>Sommaire</h2>
  <ol>', toc, '</ol>
</nav>

', secs, '
', decisions_html, '

<footer class="foot">
  <p>Rapport produit automatiquement par ISSEA Time Series Studio à partir de la mémoire d\'analyse de la session.
  Tous les chiffres présentés proviennent des calculs effectués au cours du parcours : aucun n\'a été recalculé
  ni estimé pour ce document. Les sections non couvertes sont signalées comme telles plutôt que comblées.</p>
</footer>

</div>
</body>
</html>')
}
