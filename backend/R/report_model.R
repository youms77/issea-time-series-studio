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
# Le catalogue ne porte QUE les identifiants : une constante évaluée au
# source() du fichier figerait la langue au démarrage du serveur (même piège
# que MODEL_REGISTRY). Le titre est résolu par report_section_title() à chaque
# requête.
REPORT_SECTION_IDS <- c("donnees", "exploration", "preparation", "stationnarite",
                        "modeles", "evaluation", "prevision", "dynamique", "limites")

#' Titre d'une section, dans la langue de la requête en cours.
report_section_title <- function(id) tr_(paste0("rp_sec_", id))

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
  .rb_table(caption_fr, c(tr_("rp_kv_element"), tr_("rp_kv_valeur")),
            lapply(names(pairs), function(k) c(k, as.character(pairs[[k]]))))
}

#' Test statistique rendu avec H0/H1 et verdict (TS-001 §9).
.rb_test <- function(name_fr, h0_fr, h1_fr, stat_fr, p_fr, verdict_fr) {
  list(type = "test", name_fr = name_fr, h0_fr = h0_fr, h1_fr = h1_fr,
       stat_fr = stat_fr, p_fr = p_fr, verdict_fr = verdict_fr)
}

# ---- Aides de formatage ------------------------------------------------------
# Alias historique : la logique vit désormais dans lang_marks() (i18n.R),
# partagée avec gg_theme.R et explore_*.R. Conservé pour ne pas casser les
# appelants existants (ai_question_bank.R notamment).
.rm_marks <- lang_marks

.rm_num <- function(x, digits = 4) {
  if (is.null(x) || length(x) == 0) return(tr_("rp_nd"))
  v <- suppressWarnings(as.numeric(x[1]))
  if (is.na(v) || !is.finite(v)) return(tr_("rp_nd"))
  mk <- .rm_marks()
  formatC(v, digits = digits, format = "g", big.mark = mk$big, decimal.mark = mk$dec)
}

.rm_int <- function(x) {
  if (is.null(x) || length(x) == 0) return(tr_("rp_nd"))
  v <- suppressWarnings(as.integer(x[1]))
  if (is.na(v)) return(tr_("rp_nd"))
  formatC(v, format = "d", big.mark = .rm_marks()$big)
}

.rm_chr <- function(x, fallback = NULL) {
  if (is.null(fallback)) fallback <- tr_("rp_nd")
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

#' Guillemets typographiques selon la langue : « … » en français, “ … ” en
#' anglais. Ils entourent des libellés de série ou de modèle dans plusieurs
#' phrases de la section « Limites ».
.rm_quote <- function(x) {
  if (identical(lang_get(), "en")) sprintf("\u201c%s\u201d", x)
  else sprintf("\u00ab %s \u00bb", x)
}

#' Libellé de fréquence relu du CODE plutôt que du champ `frequency_fr` : ce
#' dernier a été stocké dans la langue de la requête d'importation (règle T4 :
#' tout champ traduit STOCKÉ doit être relocalisé à la lecture).
.rm_freq <- function(meta) {
  code <- .rm_chr(meta$frequency, "")
  if (nzchar(code)) {
    lbl <- tryCatch(freq_label(code), error = function(e) "")
    if (nzchar(lbl)) return(lbl)
  }
  .rm_chr(meta$frequency_fr)
}

#' Nom d'un modèle relocalisé : `label_fr` a été figé à l'estimation, donc dans
#' la langue d'alors. Le registre, lui, répond dans la langue courante.
.rm_model_label <- function(m) {
  id <- .rm_chr(m$model_id %||% m$id, "")
  if (nzchar(id)) {
    lbl <- tryCatch({
      entry <- if (identical(.rm_chr(m$module, ""), "ml")) ml_registry_find(id) else registry_find(id)
      if (is.null(entry)) NULL else {
        e <- if (identical(.rm_chr(m$module, ""), "ml")) ml_model_localize(entry) else model_localize(entry)
        .rm_chr(e$label_fr %||% e$name_fr, "")
      }
    }, error = function(e) NULL)
    if (!is.null(lbl) && nzchar(lbl)) return(lbl)
  }
  .rm_chr(m$label_fr)
}

#' Idem pour une ligne de classement et pour la prévision retenue : les deux
#' portent un `run_id`, et fc_run_label() sait relire le registre du bon module.
.rm_run_label <- function(sid, r) {
  rid <- .rm_chr(r$run_id, "")
  if (nzchar(rid)) {
    lbl <- tryCatch({
      rec <- runs_get(sid, rid)
      if (is.null(rec)) NULL else fc_run_label(rec)
    }, error = function(e) NULL)
    if (!is.null(lbl) && nzchar(lbl)) return(lbl)
  }
  .rm_chr(r$label_fr)
}

#' Meilleur modèle : `ev$best_model` est un libellé figé à l'évaluation. La
#' première ligne non naïve du classement porte un run_id, donc de quoi relire
#' le registre dans la langue courante.
.rm_best_model <- function(sid, ev) {
  rk <- Filter(function(r) !isTRUE(r$is_baseline), ev$ranking %||% list())
  if (length(rk) > 0) {
    lbl <- .rm_run_label(sid, rk[[1]])
    if (nzchar(lbl) && !identical(lbl, tr_("rp_nd"))) return(lbl)
  }
  .rm_chr(ev$best_model)
}

.rm_fc_label <- function(sid, fc) {
  lbl <- .rm_run_label(sid, list(run_id = fc$run_id, label_fr = fc$model_fr))
  if (identical(lbl, tr_("rp_nd"))) .rm_chr(fc$model_fr) else lbl
}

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
      .rb_par(tr_("rp_data_absent")))))
  }

  test_fr <- if (isTRUE(meta$test_reserved) && (meta$test_h %||% 0) > 0) {
    tr_("rp_data_test_reserved", .rm_int(meta$test_h))
  } else tr_("rp_data_test_none")

  blocks <- list(
    # La fréquence s'insère ici dans une phrase (« à fréquence mensuelle » /
    # « at monthly frequency ») : le libellé du registre est capitalisé, il faut
    # le rabaisser, alors que la carte d'identité le garde tel quel.
    .rb_par(tr_("rp_data_intro",
      .rm_chr(meta$dataset_name), tolower(.rm_freq(meta)),
      .rm_chr(meta$start), .rm_chr(meta$end),
      .rm_int(meta$n_obs), .rm_int(meta$n_series))),
    .rb_kv(tr_("rp_data_card"), setNames(list(
      .rm_chr(meta$dataset_name),
      .rm_freq(meta),
      .rm_chr(meta$start),
      .rm_chr(meta$end),
      .rm_int(meta$n_obs),
      .rm_int(meta$n_series),
      .rm_int(meta$n_missing %||% 0),
      test_fr),
      c(tr_("rp_data_k_dataset"), tr_("rp_data_k_freq"), tr_("rp_data_k_start"),
        tr_("rp_data_k_end"), tr_("rp_data_k_obs"), tr_("rp_data_k_series"),
        tr_("rp_data_k_missing"), tr_("rp_data_k_test"))))
  )

  series <- ctx$series %||% list()
  if (length(series) > 0) {
    rows <- lapply(names(series), function(s)
      c(.rm_chr(series[[s]]$label, s), s))
    blocks <- c(blocks, list(.rb_table(tr_("rp_data_series_tbl"),
                                       c(tr_("rp_data_col_label"), tr_("rp_data_col_id")), rows)))
  }

  if (isTRUE(meta$test_reserved) && (meta$test_h %||% 0) > 0) {
    blocks <- c(blocks, list(.rb_callout("info", tr_("rp_data_co_test_title"),
      tr_("rp_data_co_test_text", .rm_int(meta$test_h)))))
  } else {
    blocks <- c(blocks, list(.rb_callout("warning", tr_("rp_data_co_notest_title"),
      tr_("rp_data_co_notest_text"))))
  }

  if (with_plots) {
    tr <- tryCatch(explore_train(sid), error = function(e) NULL)
    if (!is.null(tr) && length(tr$dates) > 0) {
      snames <- names(tr$values)
      df_long <- do.call(rbind, lapply(snames, function(s)
        data.frame(date = tr$dates, series = s, label = series_label(tr, s),
                   value = as.numeric(tr$values[[s]]), stringsAsFactors = FALSE)))
      note <- if (tr$n_test > 0) tr_("rp_data_note_train", tr$n_test)
        else tr_("rp_data_note_full")
      fig <- .rm_fig(tr_("rp_data_fig"),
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
      .rb_par(tr_("rp_expl_absent")))))
  }

  blocks <- list(.rb_par(tr_("rp_expl_intro")))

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
      seas_fr <- if (seas_na) tr_("rp_expl_seas_na")
        else if (length(se) == 0) tr_("rp_expl_seas_untested")
        else if (isTRUE(se$value)) tr_("rp_expl_seas_present") else tr_("rp_expl_seas_absent")
      c(.rm_chr((ctx$series[[s]] %||% list())$label, s),
        .rm_chr((e$transform_recommendation %||% list())$method, tr_("rp_expl_transform_none")),
        seas_fr,
        if (seas_na) tr_("rp_expl_na_short")
        else .rm_chr((e$seasonality_nature %||% list())$nature, tr_("rp_dash")))
    })
    blocks <- c(blocks, list(.rb_table(
      tr_("rp_expl_tbl"),
      c(tr_("rp_expl_col_series"), tr_("rp_expl_col_transform"),
        tr_("rp_expl_col_seas"), tr_("rp_expl_col_nature")), rows)))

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
          .rb_head(tr_("rp_expl_acf_head",
                       .rm_chr((ctx$series[[s]] %||% list())$label, s)), 4L),
          .rb_list(readings)))
      }
    }
  }

  if (!is.null(scan)) {
    n_out <- length(scan$outliers %||% list())
    n_brk <- length(scan$breaks %||% list())
    blocks <- c(blocks, list(
      .rb_head(tr_("rp_expl_anom_head"), 4L),
      .rb_par(tr_("rp_expl_anom_text", .rm_int(n_out), .rm_int(n_brk)))))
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
      .rb_par(tr_("rp_prep_absent")))))
  }

  blocks <- list(.rb_par(tr_("rp_prep_intro")))

  summ <- prep$summary %||% NULL
  if (!is.null(summ)) {
    blocks <- c(blocks, list(.rb_kv(tr_("rp_prep_kv"), setNames(list(
      .rm_int(summ$n_series),
      .rm_int(summ$n_imputations),
      .rm_int(summ$n_transforms),
      .rm_int(summ$n_outliers),
      .rm_int(summ$n_breaks_candidates)),
      c(tr_("rp_prep_k_series"), tr_("rp_prep_k_imput"), tr_("rp_prep_k_transf"),
        tr_("rp_prep_k_out"), tr_("rp_prep_k_breaks"))))))
  }

  if (length(trs) > 0) {
    rows <- lapply(trs, function(t) c(
      .rm_chr((ctx$series[[.rm_chr(t$series)]] %||% list())$label, .rm_chr(t$series)),
      .rm_chr(t$type), .rm_chr(t$params_fr %||% t$params, tr_("rp_dash"))))
    blocks <- c(blocks, list(.rb_table(
      tr_("rp_prep_tbl_transf"),
      c(tr_("rp_expl_col_series"), tr_("rp_prep_col_transform"), tr_("rp_prep_col_params")), rows)))
  }

  outs <- anom$outliers %||% list()
  if (length(outs) > 0) {
    rows <- lapply(outs, function(o) c(
      .rm_chr((ctx$series[[.rm_chr(o$series)]] %||% list())$label, .rm_chr(o$series)),
      .rm_chr(o$date), .rm_chr(o$type), .rm_chr(o$treatment_fr %||% o$treatment, tr_("rp_dash"))))
    blocks <- c(blocks, list(.rb_table(
      tr_("rp_prep_tbl_out"),
      c(tr_("rp_expl_col_series"), tr_("rp_prep_col_date"), tr_("rp_prep_col_type"),
        tr_("rp_prep_col_treatment")), rows)))
  }

  brks <- anom$breaks %||% list()
  if (length(brks) > 0) {
    rows <- lapply(brks, function(b) c(
      .rm_chr((ctx$series[[.rm_chr(b$series)]] %||% list())$label, .rm_chr(b$series)),
      .rm_chr(b$date),
      # `verdict` est un ENUM porteur de logique : c'est sa TRADUCTION AFFICHÉE
      # qui change, jamais sa valeur (cf. src/lib/verdicts.js et §D du plan).
      if (nzchar(.rm_chr(b$verdict, ""))) stat_break_verdict_fr(.rm_chr(b$verdict))
        else tr_("rp_prep_verdict_pending"),
      .rm_chr(b$justification_fr, tr_("rp_dash"))))
    blocks <- c(blocks, list(
      .rb_table(tr_("rp_prep_tbl_breaks"),
                c(tr_("rp_expl_col_series"), tr_("rp_prep_col_date"),
                  tr_("rp_prep_col_verdict"), tr_("rp_prep_col_just")), rows),
      .rb_par(tr_("rp_prep_breaks_note"))))
  }

  list(completeness = if (isTRUE(prep$done)) "done" else "partial", blocks = .rm_compact(blocks))
}

# ---- 4. Stationnarisation ----------------------------------------------------
.rm_sec_stationnarite <- function(sid, ctx, with_plots) {
  st <- ctx$stationarity %||% list()
  summ <- st$summary %||% NULL

  if (!isTRUE(st$done) && is.null(summ)) {
    return(list(completeness = "absent", blocks = list(
      .rb_par(tr_("rp_stat_absent")))))
  }

  blocks <- list(.rb_par(tr_("rp_stat_intro")))

  if (!is.null(summ)) {
    # Cf. section Exploration : « sans objet » plutôt qu'un tiret muet, quand la
    # fréquence interdit toute saisonnalité.
    seas_na_st <- !isTRUE(journey_applicability(sid)$seasonal_possible)
    rows <- lapply(summ, function(r) c(
      .rm_chr(r$label, .rm_chr(r$series)),
      # Enum de verdict : traduit à l'affichage seulement (cf. §D du plan).
      stat_verdict_fr(.rm_chr(r$verdict, "")),
      .rm_chr(r$trend_form, tr_("rp_dash")),
      if (seas_na_st) tr_("rp_expl_na_short") else .rm_chr(r$seasonality, tr_("rp_dash")),
      sprintf("d = %s, D = %s", .rm_int(r$d), .rm_int(r$D)),
      sprintf("p = %s, q = %s", .rm_int(r$p), .rm_int(r$q))))
    blocks <- c(blocks, list(.rb_table(
      tr_("rp_stat_tbl"),
      c(tr_("rp_expl_col_series"), tr_("rp_prep_col_verdict"), tr_("rp_stat_col_trend"),
        tr_("rp_expl_col_seas"), tr_("rp_stat_col_diff"), tr_("rp_stat_col_orders")),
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
      sub <- c(sub, list(.rb_par(tr_("rp_stat_unitroot", .rm_chr(ur$conclusion_fr)))))
    }
    sn <- row$seasonality_nature_temporal %||% NULL
    if (!is.null(sn) && nzchar(.rm_chr(sn$justification_fr, ""))) {
      sub <- c(sub, list(.rb_par(tr_("rp_stat_seasonality", .rm_chr(sn$justification_fr)))))
    }
    if (isTRUE(row$assumed)) {
      sub <- c(sub, list(.rb_callout("warning", tr_("rp_stat_assumed_title"),
        tr_("rp_stat_assumed_text", lbl))))
    }
    if (length(sub) > 0) {
      blocks <- c(blocks, list(.rb_head(tr_("rp_stat_detail", lbl), 4L)), sub)
    }
  }

  list(completeness = if (isTRUE(st$done)) "done" else "partial", blocks = .rm_compact(blocks))
}

# ---- 5. Modèles estimés ------------------------------------------------------
.rm_sec_modeles <- function(sid, ctx, with_plots) {
  models <- ctx$models %||% list()
  if (length(models) == 0) {
    return(list(completeness = "absent", blocks = list(
      .rb_par(tr_("rp_mod_absent")))))
  }

  # Les valeurs testées ici sont des ENUMS stockés par l'étape 5 : elles ne
  # changent pas de langue, seule leur traduction affichée change.
  hyp_fr <- function(x) switch(.rm_chr(x, ""),
    "satisfaites" = tr_("rp_mod_hyp_ok"),
    "reserves"    = tr_("rp_mod_hyp_warn"),
    "réserves"    = tr_("rp_mod_hyp_warn"),
    "violees"     = tr_("rp_mod_hyp_bad"),
    "violées"     = tr_("rp_mod_hyp_bad"),
    tr_("rp_mod_hyp_none"))

  rows <- lapply(models, function(m) c(
    .rm_model_label(m),
    .rm_chr(m$spec_fr, tr_("rp_dash")),
    paste(.rm_as_chr_vec(m$series), collapse = ", "),
    .rm_chr(m$module, tr_("rp_dash")),
    .rm_num(m$aic, 6), .rm_num(m$bic, 6),
    hyp_fr(m$hypotheses_status)))

  blocks <- list(
    .rb_par(tr_("rp_mod_intro", .rm_int(length(models)))),
    .rb_table(tr_("rp_mod_tbl"),
              c(tr_("rp_mod_col_model"), tr_("rp_mod_col_spec"), tr_("rp_mod_col_series"),
                tr_("rp_mod_col_module"), "AIC", "BIC", tr_("rp_mod_col_diag")),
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
        data.frame(date = meta$dates, value = as.numeric(meta$observed),
                   serie = tr_("rp_mod_obs"), stringsAsFactors = FALSE),
        data.frame(date = meta$dates, value = as.numeric(meta$fitted),
                   serie = tr_("rp_mod_fitted"), stringsAsFactors = FALSE))
      df <- df[is.finite(df$value), , drop = FALSE]
      if (nrow(df) < 4) next
      fig <- .rm_fig(tr_("rp_mod_fig", .rm_model_label(m)),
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
      .rb_par(tr_("rp_eval_absent")))))
  }

  blocks <- list(
    .rb_par(tr_("rp_eval_intro", toupper(.rm_chr(ev$metric_used)))),
    .rb_kv(tr_("rp_eval_kv"), setNames(list(
      .rm_chr(ev$primary_series),
      toupper(.rm_chr(ev$metric_used)),
      .rm_best_model(sid, ev),
      .rm_num(ev$best_metric_value),
      .rm_int(length(ev$run_ids %||% list()))),
      c(tr_("rp_eval_k_series"), tr_("rp_eval_k_metric"), tr_("rp_eval_k_best"),
        tr_("rp_eval_k_value"), tr_("rp_eval_k_count")))))

  # Classement complet : journalisé par P7 (context.evaluation$ranking).
  rk <- ev$ranking %||% list()
  if (length(rk) > 0) {
    rows <- lapply(rk, function(r) c(
      .rm_int(r$rank), .rm_run_label(sid, r),
      .rm_num(r$rmse), .rm_num(r$mae), .rm_num(r$mape), .rm_num(r$theil_u),
      if (isTRUE(r$is_baseline)) tr_("rp_eval_baseline") else tr_("rp_eval_model")))
    blocks <- c(blocks, list(.rb_table(
      tr_("rp_eval_tbl"),
      c(tr_("rp_eval_col_rank"), tr_("rp_mod_col_model"), "RMSE", "MAE", "MAPE",
        tr_("rp_eval_col_theil"), tr_("rp_eval_col_kind")), rows)))
    blocks <- c(blocks, list(.rb_par(tr_("rp_eval_theil_note"))))
  }

  dm <- ev$dm_tests %||% list()
  if (length(dm) > 0) {
    blocks <- c(blocks, list(.rb_head(tr_("rp_eval_dm_head"), 4L)))
    for (t in dm) {
      blocks <- c(blocks, list(.rb_test(
        .rm_chr(t$label_fr), .rm_chr(t$h0_fr), .rm_chr(t$h1_fr),
        .rm_num(t$statistic), fmt_p_fr(t$p_value %||% NA_real_),
        .rm_chr(t$message_fr))))
    }
    blocks <- c(blocks, list(.rb_par(tr_("rp_eval_dm_note"))))
  }

  list(completeness = "done", blocks = .rm_compact(blocks))
}

# ---- 7. Prévision ------------------------------------------------------------
.rm_sec_prevision <- function(sid, ctx, with_plots) {
  fc <- ctx$forecast %||% list()
  if (length(fc) == 0) {
    return(list(completeness = "absent", blocks = list(
      .rb_par(tr_("rp_fc_absent")))))
  }

  blocks <- list(.rb_par(tr_("rp_fc_intro",
    .rm_fc_label(sid, fc), .rm_int(fc$horizon))))

  rows <- fc$rows %||% list()
  if (length(rows) > 0) {
    trows <- lapply(rows, function(r) c(
      .rm_chr(r$date), .rm_num(r$point),
      .rm_num(r$lo80), .rm_num(r$hi80), .rm_num(r$lo95), .rm_num(r$hi95)))
    blocks <- c(blocks, list(.rb_table(
      tr_("rp_fc_tbl"),
      c(tr_("rp_prep_col_date"), tr_("rp_fc_col_point"), tr_("rp_fc_col_lo80"),
        tr_("rp_fc_col_hi80"), tr_("rp_fc_col_lo95"), tr_("rp_fc_col_hi95")),
      trows)))
  }

  blocks <- c(blocks, list(.rb_callout("warning", tr_("rp_fc_co_title"), tr_("rp_fc_co_text"))))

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
        .rb_par(tr_("rp_dyn_na")))))
    }
    return(list(completeness = "absent", blocks = list(
      .rb_par(tr_("rp_dyn_absent")))))
  }

  # Le squelette d'interprétation de P8 est DÉJÀ la forme structurée voulue :
  # on le réutilise tel quel plutôt que de relire le contexte une seconde fois
  # avec un risque de divergence.
  sc <- tryCatch(dyn_interpretation_scaffold(sid), error = function(e) NULL)
  if (is.null(sc)) {
    return(list(completeness = "partial", blocks = list(
      .rb_par(tr_("rp_dyn_unreadable")))))
  }

  blocks <- list(
    .rb_par(tr_("rp_dyn_intro",
      .rm_chr(sc$model_fr), .rm_chr(sc$representation_fr),
      .rm_chr(sc$scale_fr), .rm_chr(sc$order_fr))),
    .rb_callout("info", tr_("rp_dyn_order_title"), tr_("rp_dyn_order_text")))

  for (s in sc$sections %||% list()) {
    pts <- .rm_as_chr_vec(s$points_fr)
    blocks <- c(blocks, list(.rb_head(.rm_chr(s$title_fr), 4L)))
    if (length(pts) > 0) blocks <- c(blocks, list(.rb_list(pts)))
    note <- .rm_chr(s$note_fr, "")
    if (nzchar(note)) blocks <- c(blocks, list(.rb_par(note)))
  }

  gaps <- .rm_as_chr_vec(sc$gaps_fr)
  if (length(gaps) > 0) {
    blocks <- c(blocks, list(.rb_callout("warning", tr_("rp_dyn_partial"),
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
    add(tr_("rp_lim_noeval_title"), tr_("rp_lim_noeval_text"))
  } else if (length(ev) == 0 && length(models) > 0) {
    add(tr_("rp_lim_unopened_title"), tr_("rp_lim_unopened_text", .rm_int(meta$test_h)))
  }

  # (b) Test court : une comparaison sur trop peu de points ne départage rien.
  th <- as.integer(meta$test_h %||% 0)
  if (th > 0 && th < 8) {
    add(tr_("rp_lim_shorttest_title"), tr_("rp_lim_shorttest_text", .rm_int(th)))
  }

  # (c) Échantillon court au regard de la saisonnalité.
  n_obs <- as.integer(meta$n_obs %||% 0)
  ppy <- suppressWarnings(as.integer(unname(FREQ_PERIODS_PER_YEAR[.rm_chr(meta$frequency, "")])))
  if (!is.na(ppy) && ppy >= 2 && n_obs > 0 && n_obs < 3 * ppy) {
    add(tr_("rp_lim_seasshort_title"), tr_("rp_lim_seasshort_text", .rm_int(n_obs), .rm_int(ppy)))
  } else if (n_obs > 0 && n_obs < 30) {
    add(tr_("rp_lim_short_title"), tr_("rp_lim_short_text", .rm_int(n_obs)))
  }

  # (d) Stationnarité assumée plutôt que démontrée.
  assumed <- Filter(function(s) isTRUE((st[[s]] %||% list())$assumed),
                    setdiff(names(st), c("done", "verdict", "summary")))
  if (length(assumed) > 0) {
    labs <- vapply(assumed, function(s) .rm_chr((ctx$series[[s]] %||% list())$label, s), character(1))
    add(tr_("rp_lim_assumed_title"),
        tr_("rp_lim_assumed_text", paste(vapply(labs, .rm_quote, character(1)), collapse = ", ")))
  }

  # (e) Diagnostics de résidus : hypothèses violées ou sous réserve.
  bad <- Filter(function(m) .rm_chr(m$hypotheses_status, "") %in% c("violees", "violées"), models)
  warn <- Filter(function(m) .rm_chr(m$hypotheses_status, "") %in% c("reserves", "réserves"), models)
  if (length(bad) > 0) {
    add(tr_("rp_lim_bad_title"), tr_("rp_lim_bad_text",
        paste(vapply(bad, function(m) .rm_quote(.rm_model_label(m)), character(1)), collapse = ", ")))
  }
  if (length(warn) > 0) {
    add(tr_("rp_lim_warn_title"), tr_("rp_lim_warn_text",
        paste(vapply(warn, function(m) .rm_quote(.rm_model_label(m)), character(1)), collapse = ", ")))
  }
  n_undiag <- length(Filter(function(m) is.na(m$hypotheses_status %||% NA), models))
  if (n_undiag > 0) {
    add(tr_("rp_lim_undiag_title"), tr_("rp_lim_undiag_text", .rm_int(n_undiag)))
  }

  # (f) Modèles estimés APRÈS l'ouverture du test : le test n'est plus vierge.
  if (length(ev) > 0 && nzchar(.rm_chr(ev$at, ""))) {
    later <- Filter(function(m) nzchar(.rm_chr(m$at, "")) && .rm_chr(m$at) > .rm_chr(ev$at), models)
    if (length(later) > 0) {
      add(tr_("rp_lim_later_title"), tr_("rp_lim_later_text", .rm_int(length(later))))
    }
  }

  # (g) Ruptures confirmées : la structure a changé pendant la période.
  brk_conf <- Filter(function(b) identical(.rm_chr(b$verdict, ""), "confirmée"), anom$breaks %||% list())
  if (length(brk_conf) > 0) {
    add(tr_("rp_lim_breaks_title"), tr_("rp_lim_breaks_text", .rm_int(length(brk_conf))))
  }

  # (h) Imputations : des valeurs ont été fabriquées.
  n_imp <- as.integer((ctx$prepare$summary %||% list())$n_imputations %||% 0)
  if (n_imp > 0) {
    add(tr_("rp_lim_imput_title"), tr_("rp_lim_imput_text", .rm_int(n_imp)))
  }

  # (i) Parcours incomplet.
  visited <- ctx$steps_visited %||% character(0)
  if (!("explore" %in% visited)) {
    add(tr_("rp_lim_noexplore_title"), tr_("rp_lim_noexplore_text"))
  }

  if (length(lims) == 0) {
    return(list(completeness = "done", blocks = list(
      .rb_par(tr_("rp_lim_none_text")),
      .rb_callout("info", tr_("rp_lim_none_title"), tr_("rp_lim_none_co")))))
  }

  blocks <- list(.rb_par(tr_("rp_lim_intro")))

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
  step_label <- function(step) {
    key <- paste0("rp_step_", step)
    if (is.null(MSG[[key]])) step else tr_(key)
  }
  rows <- lapply(dec, function(d) c(
    .rm_chr(d$at), step_label(.rm_chr(d$step, "")), ctx_decision_text(d)))
  .rb_table(tr_("rp_dec_tbl"),
            c(tr_("rp_dec_col_at"), tr_("rp_dec_col_step"), tr_("rp_dec_col_text")), rows)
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
    title <- tr_("rp_default_title", .rm_chr(meta$dataset_name, tr_("rp_default_dataset")))
  }

  sections <- lapply(REPORT_SECTION_IDS, function(sid_sec) {
    s <- list(id = sid_sec)
    included <- s$id %in% wanted
    # Une section exclue n'est pas construite : inutile d'en rendre les figures.
    built <- if (included) {
      tryCatch(.RM_BUILDERS[[s$id]](sid, ctx, with_plots),
               error = function(e) list(completeness = "absent", blocks = list(
                 .rb_par(tr_("rp_section_failed", conditionMessage(e))))))
    } else {
      # On calcule tout de même la complétude (sans figures) pour que le plan
      # affiche un badge juste sur une section décochée.
      tryCatch(list(completeness = .RM_BUILDERS[[s$id]](sid, ctx, FALSE)$completeness, blocks = list()),
               error = function(e) list(completeness = "absent", blocks = list()))
    }
    list(id = s$id, title_fr = report_section_title(s$id),
         completeness = built$completeness,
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
      dataset_fr = .rm_chr(meta$dataset_name),
      frequency_fr = .rm_freq(meta),
      period_fr = sprintf("%s → %s", .rm_chr(meta$start), .rm_chr(meta$end)),
      n_obs = .rm_int(meta$n_obs),
      n_sections_covered = length(covered),
      n_sections_included = length(Filter(function(s) s$included, sections))),
    sections = sections,
    decisions_block = decisions,
    gaps_fr = if (length(gaps) == 0) character(0)
      else tr_("rp_gaps",
               paste(vapply(gaps, function(s) tolower(s$title_fr), character(1)), collapse = ", "))
  )
}

#' Libellé d'un état de complétude, dans la langue de la requête. Partagé par
#' l'aperçu (qui pilote l'UI) et par le badge du rendu HTML.
report_completeness_label <- function(completeness) {
  switch(completeness %||% "",
    "done" = tr_("rp_completeness_done"),
    "partial" = tr_("rp_completeness_partial"),
    "na" = tr_("rp_completeness_na"),
    tr_("rp_completeness_absent"))
}

#' Sommaire + complétude, SANS rendre les figures (rapide : pilote l'UI).
report_preview <- function(sid) {
  m <- report_model(sid, list(with_plots = FALSE))
  list(
    title_fr = m$meta$title_fr,
    dataset_fr = m$meta$dataset_fr,
    sections = lapply(m$sections, function(s) list(
      id = s$id, title_fr = s$title_fr, completeness = s$completeness,
      completeness_fr = report_completeness_label(s$completeness))),
    gaps_fr = as.list(m$gaps_fr)
  )
}
