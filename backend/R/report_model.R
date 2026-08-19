# ==============================================================================
# ISSEA Time Series Studio — Modèle de rapport (P9 / TS-100)
# ------------------------------------------------------------------------------
# Le rapport est DÉRIVÉ de l'Analysis Context, jamais recalculé (TS-001 §2 :
# le contexte est la source de vérité ; règle d'or n° 4 : ne jamais inventer un
# résultat). Ce fichier produit un MODÈLE structuré et neutre du document ; les
# rendus (HTML, docx, PDF) ne font que le traduire dans leur format.
#
# Pourquoi un modèle intermédiaire plutôt qu'un gabarit R Markdown par format ?
#  1. `GET /report/preview` et `POST /report/build` lisent le MÊME modèle : le
#     sommaire annoncé à l'utilisateur ne peut pas diverger du document produit.
#  2. Trois rendus (HTML/docx/PDF) sur un gabarit unique évitent la triple
#     maintenance et les écarts de contenu entre formats.
#  3. pandoc n'est PAS disponible depuis un Rscript nu (il n'existe ici que dans
#     le bundle RStudio, invisible du backend plumber) — l'approche
#     « rmarkdown + pandoc » du prompt TS-100 n'est donc pas tenable telle
#     quelle. Voir report_render_*.R pour les routes de rendu retenues.
#
# ÉCART ASSUMÉ AU PROMPT TS-100 : celui-ci suppose des SVG « déjà produits,
# stockés au fil du parcours ». Ils ne le sont pas (audit du dépôt : aucun
# store_set() de graphique) — et ils ne DEVRAIENT pas l'être, car le prompt
# demande aussi un document en thème CLAIR : un SVG capturé pendant que
# l'utilisateur navigue en thème sombre porterait les mauvaises couleurs. Les
# figures sont donc RE-RENDUES ici en clair, à partir de données déjà en
# mémoire de session. Aucun résultat n'est recalculé pour autant : les CHIFFRES
# viennent tous du contexte ; seuls les PIXELS sont refaits.
#
# Dépendances sourcées avant ce fichier : session_store.R, context.R,
# gg_theme.R, import_helpers.R (%||%), explore_helpers.R (explore_train),
# explore_plots.R, econometrics_helpers.R (runs_get), econometrics_plots.R,
# stationarity_helpers.R (sp_label, fmt_p_fr).
# ==============================================================================

REPORT_MODE <- "light"   # le document est toujours en thème clair (TS-100)

# ---- Catalogue des sections (ordre du parcours) ------------------------------
REPORT_SECTIONS <- list(
  list(id = "donnees",       title_fr = "Données"),
  list(id = "exploration",   title_fr = "Exploration"),
  list(id = "preparation",   title_fr = "Préparation"),
  list(id = "stationnarite", title_fr = "Nature de la série et stationnarisation"),
  list(id = "modeles",       title_fr = "Modèles estimés"),
  list(id = "evaluation",    title_fr = "Évaluation et comparaison"),
  list(id = "prevision",     title_fr = "Prévision"),
  list(id = "dynamique",     title_fr = "Analyse dynamique"),
  list(id = "limites",       title_fr = "Limites et honnêteté méthodologique")
)

REPORT_SECTION_IDS <- vapply(REPORT_SECTIONS, function(s) s$id, character(1))

# ---- Fabriques de blocs ------------------------------------------------------
# Un bloc est une liste typée. Les rendus dispatchent sur `type` : tout type
# inconnu d'un rendu est ignoré silencieusement plutôt que de casser le document.
.rb_head    <- function(text_fr, level = 3L) list(type = "heading", level = as.integer(level), text_fr = text_fr)
.rb_par     <- function(text_fr) list(type = "paragraph", text_fr = text_fr)
.rb_list    <- function(items_fr) list(type = "list", items_fr = as.list(as.character(items_fr)))
.rb_plot    <- function(caption_fr, svg) list(type = "plot", caption_fr = caption_fr, svg = svg)
.rb_callout <- function(tone, title_fr, text_fr) list(type = "callout", tone = tone, title_fr = title_fr, text_fr = text_fr)

#' Tableau : `columns` = en-têtes ; `rows` = liste de vecteurs caractères de même
#' longueur. Les cellules sont déjà formatées en français par l'appelant (le
#' rendu ne fait aucune mise en forme numérique — il ne saurait pas quoi arrondir).
.rb_table <- function(caption_fr, columns, rows) {
  list(type = "table", caption_fr = caption_fr,
       columns = as.list(as.character(columns)),
       rows = lapply(rows, function(r) as.list(as.character(r))))
}

#' Tableau clé/valeur (carte d'identité, spécification d'un modèle…).
.rb_kv <- function(caption_fr, pairs) {
  .rb_table(caption_fr, c("Élément", "Valeur"),
            lapply(names(pairs), function(k) c(k, as.character(pairs[[k]]))))
}

#' Test statistique rendu avec H0/H1 et verdict (TS-001 §9).
.rb_test <- function(name_fr, h0_fr, h1_fr, stat_fr, p_fr, verdict_fr) {
  list(type = "test", name_fr = name_fr, h0_fr = h0_fr, h1_fr = h1_fr,
       stat_fr = stat_fr, p_fr = p_fr, verdict_fr = verdict_fr)
}

# ---- Aides de formatage ------------------------------------------------------
.rm_num <- function(x, digits = 4) {
  if (is.null(x) || length(x) == 0) return("n.d.")
  v <- suppressWarnings(as.numeric(x[1]))
  if (is.na(v) || !is.finite(v)) return("n.d.")
  formatC(v, digits = digits, format = "g", big.mark = " ", decimal.mark = ",")
}

.rm_int <- function(x) {
  if (is.null(x) || length(x) == 0) return("n.d.")
  v <- suppressWarnings(as.integer(x[1]))
  if (is.na(v)) return("n.d.")
  formatC(v, format = "d", big.mark = " ")
}

.rm_chr <- function(x, fallback = "n.d.") {
  if (is.null(x) || length(x) == 0) return(fallback)
  v <- as.character(x[1])
  if (is.na(v) || !nzchar(v)) fallback else v
}

#' Liste R → vecteur caractère sûr (les champs du contexte peuvent être des
#' listes de longueur 1 ou des vecteurs — cf. pièges jsonlite documentés en P3).
.rm_as_chr_vec <- function(x) {
  if (is.null(x)) return(character(0))
  unname(vapply(as.list(x), function(e) .rm_chr(e), character(1)))
}

# ---- Rendu de figure (thème clair forcé, échec non bloquant) -----------------
#' Rend un ggplot en SVG. Un graphique qui échoue ne doit JAMAIS casser le
#' rapport : on renvoie NULL et la section se passe de la figure.
.rm_svg <- function(expr, width_in = 7.5, height_in = 3.8) {
  tryCatch(gg_render(expr, width_in, height_in, mode = REPORT_MODE),
           error = function(e) NULL)
}

#' Bloc figure, ou NULL si le rendu a échoué (l'appelant filtre les NULL).
.rm_fig <- function(caption_fr, expr, width_in = 7.5, height_in = 3.8) {
  svg <- .rm_svg(expr, width_in, height_in)
  if (is.null(svg)) NULL else .rb_plot(caption_fr, svg)
}

.rm_compact <- function(blocks) Filter(Negate(is.null), blocks)

# ==============================================================================
# Sections
# Chaque constructeur renvoie list(completeness = "done"|"partial"|"absent",
# blocks = list(...)). « absent » = l'étape n'a pas été faite : le rapport le dit
# au lieu de combler le trou.
# ==============================================================================

# ---- 1. Données --------------------------------------------------------------
.rm_sec_donnees <- function(sid, ctx, with_plots) {
  meta <- ctx$meta %||% list()
  if (is.null(meta$n_obs)) {
    return(list(completeness = "absent", blocks = list(
      .rb_par("Aucune donnée n'a été importée : cette section reste vide."))))
  }

  test_fr <- if (isTRUE(meta$test_reserved) && (meta$test_h %||% 0) > 0) {
    sprintf("%s observation(s) réservée(s) à l'évaluation finale", .rm_int(meta$test_h))
  } else "aucun jeu de test réservé"

  blocks <- list(
    .rb_par(sprintf(
      "L'analyse porte sur le jeu de données « %s », à fréquence %s, couvrant la période du %s au %s, soit %s observations et %s série(s).",
      .rm_chr(meta$dataset_name), .rm_chr(meta$frequency_fr),
      .rm_chr(meta$start), .rm_chr(meta$end),
      .rm_int(meta$n_obs), .rm_int(meta$n_series))),
    .rb_kv("Carte d'identité du jeu de données", list(
      "Jeu de données"       = .rm_chr(meta$dataset_name),
      "Fréquence"            = .rm_chr(meta$frequency_fr),
      "Début"                = .rm_chr(meta$start),
      "Fin"                  = .rm_chr(meta$end),
      "Observations"         = .rm_int(meta$n_obs),
      "Séries"               = .rm_int(meta$n_series),
      "Valeurs manquantes"   = .rm_int(meta$n_missing %||% 0),
      "Jeu de test"          = test_fr))
  )

  series <- ctx$series %||% list()
  if (length(series) > 0) {
    rows <- lapply(names(series), function(s)
      c(.rm_chr(series[[s]]$label, s), s))
    blocks <- c(blocks, list(.rb_table("Séries retenues", c("Libellé", "Identifiant"), rows)))
  }

  if (isTRUE(meta$test_reserved) && (meta$test_h %||% 0) > 0) {
    blocks <- c(blocks, list(.rb_callout("info", "Jeu de test réservé dès l'importation",
      sprintf("Le découpage est temporel (les %s dernières observations), jamais aléatoire. Ce jeu est resté invisible jusqu'à l'étape d'évaluation : aucune métrique de test n'a pu influencer le choix des modèles.",
              .rm_int(meta$test_h)))))
  } else {
    blocks <- c(blocks, list(.rb_callout("warning", "Aucun jeu de test réservé",
      "Faute de test réservé à l'importation, aucune évaluation hors échantillon n'est possible : les performances affichées, s'il y en a, portent sur les données d'estimation et sont donc optimistes.")))
  }

  if (with_plots) {
    tr <- tryCatch(explore_train(sid), error = function(e) NULL)
    if (!is.null(tr) && length(tr$dates) > 0) {
      snames <- names(tr$values)
      df_long <- do.call(rbind, lapply(snames, function(s)
        data.frame(date = tr$dates, series = s, label = series_label(tr, s),
                   value = as.numeric(tr$values[[s]]), stringsAsFactors = FALSE)))
      note <- if (tr$n_test > 0)
        sprintf("Train uniquement : les %d dernière(s) observation(s) sont réservées au test.", tr$n_test)
        else "Aucun jeu de test réservé : la totalité de la série est affichée."
      fig <- .rm_fig("Série(s) importée(s), sur la partie d'estimation",
                     plot_series(df_long, tr, list(colors = list(), log_y = FALSE,
                                                   show_points = FALSE, ma_order = 0,
                                                   note = note), REPORT_MODE))
      blocks <- c(blocks, list(fig))
    }
  }

  list(completeness = "done", blocks = .rm_compact(blocks))
}

# ---- 2. Exploration ----------------------------------------------------------
.rm_sec_exploration <- function(sid, ctx, with_plots) {
  expl <- ctx$exploration %||% list()
  scan <- (ctx$anomalies %||% list())$scan %||% NULL
  visited <- "explore" %in% (ctx$steps_visited %||% character(0))

  if (length(expl) == 0 && is.null(scan)) {
    return(list(completeness = "absent", blocks = list(
      .rb_par("L'étape d'exploration n'a pas été parcourue : aucun diagnostic n'est disponible."))))
  }

  blocks <- list(.rb_par(
    "L'exploration observe et diagnostique sans rien modifier. Elle établit la nature de la série (variance, saisonnalité, structure de dépendance) et identifie des anomalies candidates, que les étapes suivantes trancheront."))

  if (length(expl) > 0) {
    # ATTENTION aux noms de champs : vérifiés contre routes/explore.R.
    # `transform_recommendation` porte `method` (et non `value`),
    # `seasonality_nature` porte `nature`, et `seasonality_exists$value` est un
    # BOOLÉEN — l'afficher tel quel écrirait « TRUE » dans le rapport.
    # « Sans objet » n'est pas « non testée ». Sur une série annuelle le volet de
    # saisonnalité est retiré du parcours : sans cette distinction, le rapport
    # reprocherait à l'analyse une question qu'elle ne pouvait pas poser. Même
    # règle que pour la section d'analyse dynamique en univarié.
    seas_na <- !isTRUE(journey_applicability(sid)$seasonal_possible)
    rows <- lapply(names(expl), function(s) {
      e <- expl[[s]]
      se <- e$seasonality_exists %||% list()
      seas_fr <- if (seas_na) "sans objet (série annuelle)"
        else if (length(se) == 0) "non testée"
        else if (isTRUE(se$value)) "présente" else "non détectée"
      c(.rm_chr((ctx$series[[s]] %||% list())$label, s),
        .rm_chr((e$transform_recommendation %||% list())$method, "aucune"),
        seas_fr,
        if (seas_na) "sans objet" else .rm_chr((e$seasonality_nature %||% list())$nature, "—"))
    })
    blocks <- c(blocks, list(.rb_table(
      "Diagnostics d'exploration, par série",
      c("Série", "Transformation recommandée", "Saisonnalité", "Nature"), rows)))

    for (s in names(expl)) {
      just <- (expl[[s]]$transform_recommendation %||% list())$justification_fr
      # (le motif de la recommandation est déjà rédigé en français par P2)
      if (!is.null(just) && nzchar(.rm_chr(just, ""))) {
        blocks <- c(blocks, list(.rb_par(sprintf(
          "%s : %s", .rm_chr((ctx$series[[s]] %||% list())$label, s), .rm_chr(just)))))
      }
      readings <- .rm_as_chr_vec(expl[[s]]$acf_readings)
      if (length(readings) > 0) {
        blocks <- c(blocks, list(
          .rb_head(sprintf("Lecture des corrélogrammes : %s",
                           .rm_chr((ctx$series[[s]] %||% list())$label, s)), 4L),
          .rb_list(readings)))
      }
    }
  }

  if (!is.null(scan)) {
    n_out <- length(scan$outliers %||% list())
    n_brk <- length(scan$breaks %||% list())
    blocks <- c(blocks, list(
      .rb_head("Anomalies candidates repérées", 4L),
      .rb_par(sprintf(
        "Le balayage a repéré %s atypique(s) candidat(s) et %s rupture(s) candidate(s). Ces éléments sont des CANDIDATS : ils n'ont pas de valeur de verdict à ce stade : l'étape de préparation les examine et l'étape de stationnarisation tranche le cas des ruptures.",
        .rm_int(n_out), .rm_int(n_brk)))))
  }

  list(completeness = if (visited) "done" else "partial", blocks = .rm_compact(blocks))
}

# ---- 3. Préparation ----------------------------------------------------------
.rm_sec_preparation <- function(sid, ctx, with_plots) {
  prep <- ctx$prepare %||% list()
  anom <- ctx$anomalies %||% list()
  trs  <- ctx$transformations %||% list()

  if (!isTRUE(prep$done) && length(trs) == 0) {
    return(list(completeness = "absent", blocks = list(
      .rb_par("L'étape de préparation n'a pas été finalisée : aucune correction n'a été figée."))))
  }

  blocks <- list(.rb_par(
    "La préparation corrige ce qui doit l'être, dans un ordre méthodologique contraint : structure du calendrier, valeurs manquantes, stabilisation de la variance, atypiques, puis ruptures candidates. Elle travaille sur une copie de travail ; les données importées restent intactes."))

  summ <- prep$summary %||% NULL
  if (!is.null(summ)) {
    blocks <- c(blocks, list(.rb_kv("Ce que la préparation a fait", list(
      "Séries préparées"        = .rm_int(summ$n_series),
      "Imputations"             = .rm_int(summ$n_imputations),
      "Transformations"         = .rm_int(summ$n_transforms),
      "Atypiques traités"       = .rm_int(summ$n_outliers),
      "Ruptures candidates"     = .rm_int(summ$n_breaks_candidates)))))
  }

  if (length(trs) > 0) {
    rows <- lapply(trs, function(t) c(
      .rm_chr((ctx$series[[.rm_chr(t$series)]] %||% list())$label, .rm_chr(t$series)),
      .rm_chr(t$type), .rm_chr(t$params_fr %||% t$params, "—")))
    blocks <- c(blocks, list(.rb_table(
      "Transformations appliquées", c("Série", "Transformation", "Paramètres"), rows)))
  }

  outs <- anom$outliers %||% list()
  if (length(outs) > 0) {
    rows <- lapply(outs, function(o) c(
      .rm_chr((ctx$series[[.rm_chr(o$series)]] %||% list())$label, .rm_chr(o$series)),
      .rm_chr(o$date), .rm_chr(o$type), .rm_chr(o$treatment_fr %||% o$treatment, "—")))
    blocks <- c(blocks, list(.rb_table(
      "Points atypiques détectés et traités", c("Série", "Date", "Type", "Traitement"), rows)))
  }

  brks <- anom$breaks %||% list()
  if (length(brks) > 0) {
    rows <- lapply(brks, function(b) c(
      .rm_chr((ctx$series[[.rm_chr(b$series)]] %||% list())$label, .rm_chr(b$series)),
      .rm_chr(b$date), .rm_chr(b$verdict, "en attente"),
      .rm_chr(b$justification_fr, "—")))
    blocks <- c(blocks, list(
      .rb_table("Ruptures candidates et verdict", c("Série", "Date", "Verdict", "Justification"), rows),
      .rb_par("Le verdict d'une rupture est délibérément différé à l'étape de stationnarisation : une rupture non prise en compte peut faire conclure à tort à une racine unitaire (biais de Perron), et inversement une racine unitaire peut simuler une rupture fictive.")))
  }

  list(completeness = if (isTRUE(prep$done)) "done" else "partial", blocks = .rm_compact(blocks))
}

# ---- 4. Stationnarisation ----------------------------------------------------
.rm_sec_stationnarite <- function(sid, ctx, with_plots) {
  st <- ctx$stationarity %||% list()
  summ <- st$summary %||% NULL

  if (!isTRUE(st$done) && is.null(summ)) {
    return(list(completeness = "absent", blocks = list(
      .rb_par("L'étape de stationnarisation n'a pas été finalisée : aucun verdict de stationnarité n'a été posé."))))
  }

  blocks <- list(.rb_par(
    "Cette étape établit la NATURE de la série (tendance déterministe ou stochastique, saisonnalité déterministe ou stochastique) puis la met en conformité avec les hypothèses des modèles. Le verdict de racine unitaire suit une stratégie séquentielle, et tranche conjointement le cas des ruptures candidates."))

  if (!is.null(summ)) {
    # Cf. section Exploration : « sans objet » plutôt qu'un tiret muet, quand la
    # fréquence interdit toute saisonnalité.
    seas_na_st <- !isTRUE(journey_applicability(sid)$seasonal_possible)
    rows <- lapply(summ, function(r) c(
      .rm_chr(r$label, .rm_chr(r$series)),
      .rm_chr(r$verdict),
      .rm_chr(r$trend_form, "—"),
      if (seas_na_st) "sans objet" else .rm_chr(r$seasonality, "—"),
      sprintf("d = %s, D = %s", .rm_int(r$d), .rm_int(r$D)),
      sprintf("p = %s, q = %s", .rm_int(r$p), .rm_int(r$q))))
    blocks <- c(blocks, list(.rb_table(
      "Verdict et mise en stationnarité, par série",
      c("Série", "Verdict", "Forme de tendance", "Saisonnalité", "Différenciation", "Ordres identifiés"),
      rows)))
  }

  # Détail par série : ce que les tests ont réellement dit.
  for (s in names(st)) {
    if (s %in% c("done", "verdict", "summary")) next
    row <- st[[s]]
    lbl <- .rm_chr((ctx$series[[s]] %||% list())$label, s)
    sub <- list()

    ur <- row$unitroot %||% NULL
    if (!is.null(ur) && nzchar(.rm_chr(ur$conclusion_fr, ""))) {
      sub <- c(sub, list(.rb_par(sprintf("Racine unitaire : %s", .rm_chr(ur$conclusion_fr)))))
    }
    sn <- row$seasonality_nature_temporal %||% NULL
    if (!is.null(sn) && nzchar(.rm_chr(sn$justification_fr, ""))) {
      sub <- c(sub, list(.rb_par(sprintf("Saisonnalité : %s", .rm_chr(sn$justification_fr)))))
    }
    if (isTRUE(row$assumed)) {
      sub <- c(sub, list(.rb_callout("warning", "Stationnarité assumée, non démontrée",
        sprintf("Pour « %s », la stationnarité a été assumée par choix explicite plutôt qu'établie par les tests. Les résultats des modèles qui en dépendent doivent être lus avec cette réserve.", lbl))))
    }
    if (length(sub) > 0) {
      blocks <- c(blocks, list(.rb_head(sprintf("Détail : %s", lbl), 4L)), sub)
    }
  }

  list(completeness = if (isTRUE(st$done)) "done" else "partial", blocks = .rm_compact(blocks))
}

# ---- 5. Modèles estimés ------------------------------------------------------
.rm_sec_modeles <- function(sid, ctx, with_plots) {
  models <- ctx$models %||% list()
  if (length(models) == 0) {
    return(list(completeness = "absent", blocks = list(
      .rb_par("Aucun modèle n'a été estimé : cette section reste vide."))))
  }

  hyp_fr <- function(x) switch(.rm_chr(x, "n.d."),
    "satisfaites" = "Hypothèses satisfaites",
    "reserves"    = "Hypothèses avec réserves",
    "réserves"    = "Hypothèses avec réserves",
    "violees"     = "Hypothèses violées",
    "violées"     = "Hypothèses violées",
    "Diagnostics non consultés")

  rows <- lapply(models, function(m) c(
    .rm_chr(m$label_fr),
    .rm_chr(m$spec_fr, "—"),
    paste(.rm_as_chr_vec(m$series), collapse = ", "),
    .rm_chr(m$module, "—"),
    .rm_num(m$aic, 6), .rm_num(m$bic, 6),
    hyp_fr(m$hypotheses_status)))

  blocks <- list(
    .rb_par(sprintf(
      "%s modèle(s) ont été estimés. Les critères AIC et BIC sont calculés sur les données d'estimation : ils mesurent l'ajustement pénalisé, pas la capacité de prévision ; cette dernière est établie à la section « Évaluation et comparaison », sur le jeu de test réservé.",
      .rm_int(length(models)))),
    .rb_table("Modèles estimés",
              c("Modèle", "Spécification", "Série(s)", "Module", "AIC", "BIC", "Diagnostics"),
              rows))

  # Figure « ajusté vs observé » par run : les données sont déjà en mémoire
  # (meta du run) — aucune ré-estimation.
  if (with_plots) {
    for (m in models) {
      rec <- tryCatch(runs_get(sid, .rm_chr(m$run_id)), error = function(e) NULL)
      meta <- rec$meta %||% NULL
      if (is.null(meta) || is.null(meta$observed) || is.null(meta$fitted)) next
      if (length(meta$fitted) != length(meta$observed) || length(meta$observed) < 2) next
      df <- rbind(
        data.frame(date = meta$dates, value = as.numeric(meta$observed), serie = "Observé", stringsAsFactors = FALSE),
        data.frame(date = meta$dates, value = as.numeric(meta$fitted),   serie = "Ajusté",  stringsAsFactors = FALSE))
      df <- df[is.finite(df$value), , drop = FALSE]
      if (nrow(df) < 4) next
      fig <- .rm_fig(sprintf("Ajusté contre observé : %s", .rm_chr(m$label_fr)),
                     plot_fitted_observed(df, REPORT_MODE))
      if (!is.null(fig)) blocks <- c(blocks, list(fig))
    }
  }

  n_diag <- length(Filter(function(m) !is.na(m$hypotheses_status %||% NA), models))
  list(completeness = if (n_diag == length(models)) "done" else "partial",
       blocks = .rm_compact(blocks))
}

# ---- 6. Évaluation & comparaison ---------------------------------------------
.rm_sec_evaluation <- function(sid, ctx, with_plots) {
  ev <- ctx$evaluation %||% list()
  if (length(ev) == 0) {
    return(list(completeness = "absent", blocks = list(
      .rb_par("Le jeu de test n'a pas été ouvert : aucune évaluation hors échantillon n'a été réalisée. Les modèles n'ont donc pas été confrontés à des données qu'ils n'avaient jamais vues."))))
  }

  blocks <- list(
    .rb_par(sprintf(
      "L'évaluation a été menée sur le jeu de test réservé à l'importation, resté invisible jusque-là. La métrique de classement retenue est %s. Cette action est irréversible : les modèles évalués ont été figés.",
      toupper(.rm_chr(ev$metric_used)))),
    .rb_kv("Résultat de l'évaluation", list(
      "Série principale"        = .rm_chr(ev$primary_series),
      "Métrique de classement"  = toupper(.rm_chr(ev$metric_used)),
      "Meilleur modèle"         = .rm_chr(ev$best_model),
      "Valeur de la métrique"   = .rm_num(ev$best_metric_value),
      "Modèles évalués"         = .rm_int(length(ev$run_ids %||% list())))))

  # Classement complet : journalisé par P7 (context.evaluation$ranking).
  rk <- ev$ranking %||% list()
  if (length(rk) > 0) {
    rows <- lapply(rk, function(r) c(
      .rm_int(r$rank), .rm_chr(r$label_fr),
      .rm_num(r$rmse), .rm_num(r$mae), .rm_num(r$mape), .rm_num(r$theil_u),
      if (isTRUE(r$is_baseline)) "Référence naïve" else "Modèle"))
    blocks <- c(blocks, list(.rb_table(
      "Classement sur le jeu de test",
      c("Rang", "Modèle", "RMSE", "MAE", "MAPE", "U de Theil", "Nature"), rows)))
    blocks <- c(blocks, list(.rb_par(
      "Le U de Theil vaut 1 pour une marche aléatoire : en dessous de 1, le modèle fait mieux que la persistance naïve ; au-dessus, il fait moins bien. Les lignes « Référence naïve » ne sont pas des modèles estimés mais les repères que tout modèle doit battre pour justifier sa complexité.")))
  }

  dm <- ev$dm_tests %||% list()
  if (length(dm) > 0) {
    blocks <- c(blocks, list(.rb_head("Les écarts sont-ils significatifs ?", 4L)))
    for (t in dm) {
      blocks <- c(blocks, list(.rb_test(
        .rm_chr(t$label_fr), .rm_chr(t$h0_fr), .rm_chr(t$h1_fr),
        .rm_num(t$statistic), fmt_p_fr(t$p_value %||% NA_real_),
        .rm_chr(t$message_fr))))
    }
    blocks <- c(blocks, list(.rb_par(
      "Un écart de métrique n'est pas une preuve de supériorité : sur un test court, deux modèles peuvent être départagés par le hasard. Le test de Diebold-Mariano est ce qui permet de dire si l'écart observé tient.")))
  }

  list(completeness = "done", blocks = .rm_compact(blocks))
}

# ---- 7. Prévision ------------------------------------------------------------
.rm_sec_prevision <- function(sid, ctx, with_plots) {
  fc <- ctx$forecast %||% list()
  if (length(fc) == 0) {
    return(list(completeness = "absent", blocks = list(
      .rb_par("Aucune prévision du futur n'a été produite et retenue : cette section reste vide."))))
  }

  blocks <- list(.rb_par(sprintf(
    "Prévision produite avec le modèle « %s », sur un horizon de %s période(s), ramenée à l'échelle d'origine des données.",
    .rm_chr(fc$model_fr), .rm_int(fc$horizon))))

  rows <- fc$rows %||% list()
  if (length(rows) > 0) {
    trows <- lapply(rows, function(r) c(
      .rm_chr(r$date), .rm_num(r$point),
      .rm_num(r$lo80), .rm_num(r$hi80), .rm_num(r$lo95), .rm_num(r$hi95)))
    blocks <- c(blocks, list(.rb_table(
      "Valeurs prévues et intervalles",
      c("Date", "Prévision", "Borne basse 80 %", "Borne haute 80 %", "Borne basse 95 %", "Borne haute 95 %"),
      trows)))
  }

  blocks <- c(blocks, list(.rb_callout("warning", "Ce que la prévision ne dit pas",
    "L'intervalle s'élargit avec l'horizon parce que l'incertitude s'accumule. Il ne couvre QUE l'aléa du modèle retenu : il suppose que la structure estimée sur le passé reste valable, et n'intègre ni les ruptures futures, ni les erreurs de spécification, ni les chocs inédits.")))

  list(completeness = "done", blocks = .rm_compact(blocks))
}

# ---- 8. Analyse dynamique ----------------------------------------------------
.rm_sec_dynamique <- function(sid, ctx, with_plots) {
  d <- ctx$dynamics %||% list()
  has <- !is.null(d$irf) || !is.null(d$fevd) || !is.null(d$granger) ||
         length(d$scenarios %||% list()) > 0
  if (!has) {
    # Avec une seule série, l'analyse dynamique n'a pas été « omise » : elle est
    # IMPOSSIBLE (il n'y a pas d'interactions à étudier). La compter comme une
    # lacune ferait porter à tout rapport univarié — le cas le plus courant — un
    # avertissement « rapport partiel » pour une section infaisable, ce qui
    # userait l'avertissement là où il compte vraiment.
    n_series <- as.integer((ctx$meta %||% list())$n_series %||% length(ctx$series %||% list()))
    if (!is.na(n_series) && n_series < 2) {
      return(list(completeness = "na", blocks = list(
        .rb_par("L'analyse dynamique étudie comment plusieurs variables réagissent les unes aux autres. Elle est sans objet ici : l'analyse ne porte que sur une seule série, et une variable n'interagit pas avec elle-même."))))
    }
    return(list(completeness = "absent", blocks = list(
      .rb_par("L'analyse dynamique n'a pas été menée : elle suppose un modèle multivarié (VAR ou VECM) estimé à l'étape de modélisation. Cette section reste donc vide."))))
  }

  # Le squelette d'interprétation de P8 est DÉJÀ la forme structurée voulue :
  # on le réutilise tel quel plutôt que de relire le contexte une seconde fois
  # avec un risque de divergence.
  sc <- tryCatch(dyn_interpretation_scaffold(sid), error = function(e) NULL)
  if (is.null(sc)) {
    return(list(completeness = "partial", blocks = list(
      .rb_par("Les résultats de l'analyse dynamique n'ont pas pu être relus."))))
  }

  blocks <- list(
    .rb_par(sprintf(
      "Analyse conduite sur le modèle %s (%s), à l'échelle %s. Ordre d'identification retenu : %s.",
      .rm_chr(sc$model_fr), .rm_chr(sc$representation_fr),
      .rm_chr(sc$scale_fr), .rm_chr(sc$order_fr))),
    .rb_callout("info", "L'ordre d'identification est une hypothèse",
      "Les réponses aux impulsions orthogonalisées dépendent de l'ordre choisi : il postule quelle variable ne réagit pas dans la période aux autres. Changer cet ordre change les résultats : ce n'est pas un réglage d'affichage mais une hypothèse économique à défendre."))

  for (s in sc$sections %||% list()) {
    pts <- .rm_as_chr_vec(s$points_fr)
    blocks <- c(blocks, list(.rb_head(.rm_chr(s$title_fr), 4L)))
    if (length(pts) > 0) blocks <- c(blocks, list(.rb_list(pts)))
    note <- .rm_chr(s$note_fr, "")
    if (nzchar(note)) blocks <- c(blocks, list(.rb_par(note)))
  }

  gaps <- .rm_as_chr_vec(sc$gaps_fr)
  if (length(gaps) > 0) {
    blocks <- c(blocks, list(.rb_callout("warning", "Analyse dynamique partielle",
                                         paste(gaps, collapse = " "))))
  }

  list(completeness = if (length(gaps) == 0) "done" else "partial",
       blocks = .rm_compact(blocks))
}

# ==============================================================================
# 9. Limites & honnêteté méthodologique — GÉNÉRÉE PAR RÈGLES
# ------------------------------------------------------------------------------
# C'est la section qui rend le rapport crédible. Chaque limite est déduite d'un
# fait du contexte, jamais d'une impression. Une limite qui ne s'applique pas
# n'est pas mentionnée : on ne remplit pas la section pour faire sérieux.
# ==============================================================================
.rm_sec_limites <- function(sid, ctx, with_plots) {
  meta   <- ctx$meta %||% list()
  st     <- ctx$stationarity %||% list()
  models <- ctx$models %||% list()
  ev     <- ctx$evaluation %||% list()
  anom   <- ctx$anomalies %||% list()
  lims   <- list()

  add <- function(titre, texte) lims[[length(lims) + 1L]] <<- list(titre = titre, texte = texte)

  # (a) Pas de test réservé → aucune évaluation honnête possible.
  if (!isTRUE(meta$test_reserved) || (meta$test_h %||% 0) == 0) {
    add("Aucune évaluation hors échantillon",
        "Aucun jeu de test n'a été réservé à l'importation. Les modèles n'ont donc jamais été confrontés à des données inconnues d'eux : tout jugement de qualité repose sur l'ajustement aux données d'estimation, qui favorise mécaniquement les modèles les plus complexes.")
  } else if (length(ev) == 0 && length(models) > 0) {
    add("Jeu de test réservé mais non ouvert",
        sprintf("%s observation(s) avaient été réservées à l'évaluation, mais l'évaluation sur le test n'a pas été lancée. Les modèles présentés ne sont donc comparés que sur des critères d'ajustement (AIC/BIC), pas sur leur capacité de prévision.",
                .rm_int(meta$test_h)))
  }

  # (b) Test court : une comparaison sur trop peu de points ne départage rien.
  th <- as.integer(meta$test_h %||% 0)
  if (th > 0 && th < 8) {
    add("Jeu de test très court",
        sprintf("Le jeu de test ne compte que %s observation(s). Un classement établi sur si peu de points est fragile : l'écart entre deux modèles peut relever du hasard d'échantillonnage. Le test de Diebold-Mariano est ici le seul juge recevable, et il manquera souvent de puissance.",
                .rm_int(th)))
  }

  # (c) Échantillon court au regard de la saisonnalité.
  n_obs <- as.integer(meta$n_obs %||% 0)
  ppy <- suppressWarnings(as.integer(unname(FREQ_PERIODS_PER_YEAR[.rm_chr(meta$frequency, "")])))
  if (!is.na(ppy) && ppy >= 2 && n_obs > 0 && n_obs < 3 * ppy) {
    add("Échantillon court au regard de la saisonnalité",
        sprintf("La série compte %s observations pour une périodicité de %s : moins de trois cycles complets. L'estimation d'un profil saisonnier et les tests de saisonnalité manquent alors de puissance, et un modèle saisonnier risque d'ajuster du bruit.",
                .rm_int(n_obs), .rm_int(ppy)))
  } else if (n_obs > 0 && n_obs < 30) {
    add("Échantillon court",
        sprintf("La série ne compte que %s observations. Les tests de racine unitaire ont une puissance faible sur de tels échantillons : ne pas rejeter l'hypothèse de racine unitaire n'y prouve pas grand-chose.",
                .rm_int(n_obs)))
  }

  # (d) Stationnarité assumée plutôt que démontrée.
  assumed <- Filter(function(s) isTRUE((st[[s]] %||% list())$assumed),
                    setdiff(names(st), c("done", "verdict", "summary")))
  if (length(assumed) > 0) {
    labs <- vapply(assumed, function(s) .rm_chr((ctx$series[[s]] %||% list())$label, s), character(1))
    add("Stationnarité assumée, non établie",
        sprintf("Pour %s, la stationnarité a été assumée par choix explicite plutôt qu'établie par les tests. Tous les résultats qui en dépendent (ordres identifiés, modèles ARMA, inférence sur les coefficients) héritent de cette hypothèse non vérifiée.",
                paste(sprintf("« %s »", labs), collapse = ", ")))
  }

  # (e) Diagnostics de résidus : hypothèses violées ou sous réserve.
  bad <- Filter(function(m) .rm_chr(m$hypotheses_status, "") %in% c("violees", "violées"), models)
  warn <- Filter(function(m) .rm_chr(m$hypotheses_status, "") %in% c("reserves", "réserves"), models)
  if (length(bad) > 0) {
    add("Modèles dont les hypothèses sont violées",
        sprintf("%s : les diagnostics de résidus rejettent une ou plusieurs hypothèses du modèle. L'inférence sur les coefficients (écarts-types, tests de significativité) et les intervalles de prévision n'y sont pas valides ; les prévisions ponctuelles peuvent rester utilisables, mais leur incertitude est mal mesurée.",
                paste(vapply(bad, function(m) sprintf("« %s »", .rm_chr(m$label_fr)), character(1)), collapse = ", ")))
  }
  if (length(warn) > 0) {
    add("Modèles conservés malgré des réserves",
        sprintf("%s : au moins une hypothèse est rejetée sans que l'ensemble le soit. Le cas le plus fréquent est la non-normalité des résidus, qui affecte les intervalles de prévision plus que les prévisions ponctuelles.",
                paste(vapply(warn, function(m) sprintf("« %s »", .rm_chr(m$label_fr)), character(1)), collapse = ", ")))
  }
  n_undiag <- length(Filter(function(m) is.na(m$hypotheses_status %||% NA), models))
  if (n_undiag > 0) {
    add("Modèles dont les diagnostics n'ont pas été consultés",
        sprintf("%s modèle(s) n'ont pas fait l'objet d'un examen de leurs résidus. Un modèle dont on n'a pas vérifié les hypothèses n'est pas un modèle validé, quel que soit son AIC.",
                .rm_int(n_undiag)))
  }

  # (f) Modèles estimés APRÈS l'ouverture du test : le test n'est plus vierge.
  if (length(ev) > 0 && nzchar(.rm_chr(ev$at, ""))) {
    later <- Filter(function(m) nzchar(.rm_chr(m$at, "")) && .rm_chr(m$at) > .rm_chr(ev$at), models)
    if (length(later) > 0) {
      add("Modèles estimés après l'ouverture du jeu de test",
          sprintf("%s modèle(s) ont été estimés APRÈS que le jeu de test a été ouvert. Leur conception a donc pu être influencée, même involontairement, par la connaissance des données de test : pour ces modèles, le test n'est plus un jeu vierge et leur performance annoncée est optimiste.",
                  .rm_int(length(later))))
    }
  }

  # (g) Ruptures confirmées : la structure a changé pendant la période.
  brk_conf <- Filter(function(b) identical(.rm_chr(b$verdict, ""), "confirmée"), anom$breaks %||% list())
  if (length(brk_conf) > 0) {
    add("Ruptures structurelles confirmées",
        sprintf("%s rupture(s) ont été confirmées. La série ne suit donc pas le même régime sur toute la période : les paramètres estimés sont une moyenne entre des régimes différents, et une prévision les prolonge en supposant qu'aucune nouvelle rupture ne surviendra.",
                .rm_int(length(brk_conf))))
  }

  # (h) Imputations : des valeurs ont été fabriquées.
  n_imp <- as.integer((ctx$prepare$summary %||% list())$n_imputations %||% 0)
  if (n_imp > 0) {
    add("Valeurs manquantes imputées",
        sprintf("%s valeur(s) ont été imputées. Une valeur imputée est une valeur reconstruite par un modèle, pas une observation : elle réduit artificiellement la variabilité apparente et peut rendre la série plus lisse, donc plus prévisible, qu'elle ne l'est réellement.",
                .rm_int(n_imp)))
  }

  # (i) Parcours incomplet.
  visited <- ctx$steps_visited %||% character(0)
  if (!("explore" %in% visited)) {
    add("Exploration non conduite",
        "L'étape d'exploration n'a pas été parcourue : la nature de la série (variance, saisonnalité, anomalies) n'a pas été diagnostiquée avant modélisation.")
  }

  if (length(lims) == 0) {
    return(list(completeness = "done", blocks = list(
      .rb_par("Aucune réserve automatique n'a été déclenchée par les règles d'audit de cette application : jeu de test réservé et ouvert, hypothèses des modèles satisfaites, échantillon de taille suffisante, stationnarité établie par les tests."),
      .rb_callout("info", "L'absence de réserve automatique n'est pas un quitus",
        "Ces règles ne détectent que ce qui est mesurable dans le parcours. Elles ne disent rien de la pertinence des variables retenues, de la qualité de la source, ni de la validité du modèle pour la question posée, qui restent votre responsabilité."))))
  }

  blocks <- list(.rb_par(
    "Cette section est produite automatiquement à partir de ce que le parcours a réellement établi. Elle recense les réserves qui pèsent sur les résultats présentés ci-dessus. La liste est là pour être lue avec les conclusions, pas pour les annuler."))

  for (l in lims) {
    blocks <- c(blocks, list(.rb_head(l$titre, 4L), .rb_par(l$texte)))
  }

  list(completeness = "done", blocks = .rm_compact(blocks))
}

# ==============================================================================
# Journal des décisions (annexe systématique)
# ==============================================================================
.rm_decisions_block <- function(ctx) {
  dec <- ctx$decisions %||% list()
  if (length(dec) == 0) return(NULL)
  step_fr <- c(import = "Importation", explore = "Exploration", prepare = "Préparation",
               stationarity = "Stationnarisation", econometrics = "Économétrie",
               ml = "Machine Learning", forecast = "Prévision", dynamics = "Analyse dynamique",
               report = "Rapport")
  rows <- lapply(dec, function(d) c(
    .rm_chr(d$at), unname(step_fr[.rm_chr(d$step)]) %||% .rm_chr(d$step), .rm_chr(d$text_fr)))
  .rb_table("Journal des décisions", c("Horodatage", "Étape", "Décision"), rows)
}

# ==============================================================================
# Construction du modèle complet
# ==============================================================================
.RM_BUILDERS <- list(
  donnees       = .rm_sec_donnees,
  exploration   = .rm_sec_exploration,
  preparation   = .rm_sec_preparation,
  stationnarite = .rm_sec_stationnarite,
  modeles       = .rm_sec_modeles,
  evaluation    = .rm_sec_evaluation,
  prevision     = .rm_sec_prevision,
  dynamique     = .rm_sec_dynamique,
  limites       = .rm_sec_limites
)

#' Modèle complet du rapport.
#'
#' @param sid session
#' @param opts list(title, author, sections = <ids à inclure>, with_plots,
#'                  with_decisions)
#' @return list(meta, sections = list(list(id, title_fr, completeness, included,
#'         blocks)), gaps_fr)
report_model <- function(sid, opts = list()) {
  ctx <- ctx_get(sid)
  with_plots <- if (is.null(opts$with_plots)) TRUE else isTRUE(opts$with_plots)
  wanted <- opts$sections
  if (is.null(wanted) || length(wanted) == 0) wanted <- REPORT_SECTION_IDS
  wanted <- intersect(as.character(unlist(wanted)), REPORT_SECTION_IDS)
  if (length(wanted) == 0) wanted <- REPORT_SECTION_IDS

  meta <- ctx$meta %||% list()
  title <- .rm_chr(opts$title, "")
  if (!nzchar(title)) {
    title <- sprintf("Analyse de série temporelle : %s", .rm_chr(meta$dataset_name, "jeu de données"))
  }

  sections <- lapply(REPORT_SECTIONS, function(s) {
    included <- s$id %in% wanted
    # Une section exclue n'est pas construite : inutile d'en rendre les figures.
    built <- if (included) {
      tryCatch(.RM_BUILDERS[[s$id]](sid, ctx, with_plots),
               error = function(e) list(completeness = "absent", blocks = list(
                 .rb_par(sprintf("Cette section n'a pas pu être produite : %s", conditionMessage(e))))))
    } else {
      # On calcule tout de même la complétude (sans figures) pour que le plan
      # affiche un badge juste sur une section décochée.
      tryCatch(list(completeness = .RM_BUILDERS[[s$id]](sid, ctx, FALSE)$completeness, blocks = list()),
               error = function(e) list(completeness = "absent", blocks = list()))
    }
    list(id = s$id, title_fr = s$title_fr, completeness = built$completeness,
         included = included, blocks = built$blocks)
  })

  covered <- Filter(function(s) s$included && !identical(s$completeness, "absent"), sections)
  # Une section « sans objet » n'est PAS une lacune : elle ne peut pas être
  # couverte (ex. analyse dynamique sur une série unique). L'annoncer comme un
  # manque serait un faux signalement.
  gaps <- Filter(function(s) s$included && identical(s$completeness, "absent"), sections)

  decisions <- if (isTRUE(opts$with_decisions %||% TRUE)) .rm_decisions_block(ctx) else NULL

  list(
    meta = list(
      title_fr = title,
      author_fr = .rm_chr(opts$author, ""),
      generated_at = format(Sys.time(), "%Y-%m-%d %H:%M"),
      dataset_fr = .rm_chr(meta$dataset_name, "n.d."),
      frequency_fr = .rm_chr(meta$frequency_fr, "n.d."),
      period_fr = sprintf("%s → %s", .rm_chr(meta$start), .rm_chr(meta$end)),
      n_obs = .rm_int(meta$n_obs),
      n_sections_covered = length(covered),
      n_sections_included = length(Filter(function(s) s$included, sections))),
    sections = sections,
    decisions_block = decisions,
    gaps_fr = if (length(gaps) == 0) character(0)
      else sprintf("Le parcours n'a pas couvert : %s. Le rapport le signale plutôt que de combler ces sections.",
                   paste(vapply(gaps, function(s) tolower(s$title_fr), character(1)), collapse = ", "))
  )
}

#' Sommaire + complétude, SANS rendre les figures (rapide : pilote l'UI).
report_preview <- function(sid) {
  m <- report_model(sid, list(with_plots = FALSE))
  list(
    title_fr = m$meta$title_fr,
    dataset_fr = m$meta$dataset_fr,
    sections = lapply(m$sections, function(s) list(
      id = s$id, title_fr = s$title_fr, completeness = s$completeness,
      completeness_fr = switch(s$completeness,
        "done" = "Couverte", "partial" = "Partielle",
        "na" = "Sans objet", "Non couverte"))),
    gaps_fr = as.list(m$gaps_fr)
  )
}
