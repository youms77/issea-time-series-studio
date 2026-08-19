# ==============================================================================
# ISSEA Time Series Studio — Endpoints Préparation (P3 / TS-040 · VERSION 2)
# ------------------------------------------------------------------------------
# La Préparation CORRIGE les problèmes repérés, dans un ordre méthodologique
# contraint. Elle travaille sur une COPIE DE TRAVAIL (prepare_work) issue du
# train — jamais sur les données d'import. Le test réservé reste invisible.
#
# Phase 1 (ce fichier, à compléter aux phases suivantes) :
#   VOLET ① Qualité des données  : calendar-check, calendar-fix,
#                                  missing-detect, missing-impute
#
# Le calendrier est COMMUN à toutes les séries (une seule grille de dates) :
# corriger doublons/trous/fréquence agit sur toutes les colonnes à la fois ; le
# paramètre `series` sert alors à visualiser et à journaliser. L'imputation, elle,
# est propre à chaque série.
#
# Aides sourcées avant (globalement) : prepare_helpers.R (.prep_guard, copie de
# travail, diagnostics/corrections), prepare_plots.R, explore_helpers.R
# (.exp_mode, .exp_dim, make_ts), gg_theme.R, context.R.
# ==============================================================================

# ==============================================================================
# État de résolution (pour le sous-parcours frontend)
# ==============================================================================

#* Statut de résolution des volets ①→⑤ par série active (point gris/ambré/vert du
#* sous-parcours) + libellés des séries. Le volet ⑥ est optionnel (non exigé).
#* @post /api/prepare/status
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .prep_guard(body, res, need_series = FALSE); if (!is.null(g$err)) return(g$err)
  pw <- g$pw
  reso <- prepare_resolution(pw)
  clean_for_json(list(
    all_resolved = reso$all_resolved, per_series = reso$per_series,
    calendar_status = pw$status$calendar,
    raw_status = pw$status %||% list(),
    # Récit des actions effectivement menées, pour le résumé de fin d'étape.
    step_summary = prepare_step_summary(g$sid, pw),
    series = lapply(names(pw$values), function(s) list(name = s, label = pw_label(pw, s)))))
}

# ==============================================================================
# VOLET ①a — Calendrier (doublons, trous, irrégularité)
# ==============================================================================

#* Diagnostic du calendrier : doublons (+ valeurs en conflit), trous (plages),
#* dates hors grille. Frise du calendrier en SVG. N'APPLIQUE aucune correction.
#* @post /api/prepare/calendar-check
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .prep_guard(body, res); if (!is.null(g$err)) return(g$err)
  pw <- g$pw; sid <- g$sid; s <- g$series
  mode <- .exp_mode(body$theme)

  diag <- calendar_diagnose(pw, s)

  # Statut du volet (global au calendrier) : ne rétrograde pas une résolution.
  cur <- pw$status$calendar
  if (is.null(cur) || cur == "issues") {
    pw$status$calendar <- if (diag$clean) "clean" else "issues"
    prepare_work_set(sid, pw)
  }

  fr <- calendar_frieze_frame(pw, s)
  w <- .exp_dim(body$width_in, 8); h <- .exp_dim(body$height_in, 2.4)
  svg <- gg_render(plot_calendar_frieze(fr, mode), w, h, mode = mode)

  verdict_fr <- if (diag$clean)
    "Calendrier régulier : aucun doublon, aucun trou, aucune date hors grille. Rien à corriger."
  else {
    parts <- character(0)
    if (diag$duplicates$n > 0)
      parts <- c(parts, sprintf("%d date(s) en double", diag$duplicates$n))
    if (diag$gaps$n_dates > 0)
      parts <- c(parts, sprintf("%d période(s) manquante(s) sur %d plage(s)",
                                diag$gaps$n_dates, diag$gaps$n_ranges))
    if (isTRUE(diag$irregular$is_irregular))
      parts <- c(parts, sprintf("%d date(s) hors du pas régulier", diag$irregular$n))
    paste0("Anomalies de calendrier détectées : ", paste(parts, collapse = " · "), ".")
  }

  clean_for_json(list(
    series = s, label = pw_label(pw, s),
    freq_fr = diag$freq_fr, start = diag$start, end = diag$end, n = diag$n,
    clean = diag$clean, verdict_fr = verdict_fr,
    duplicates = diag$duplicates, gaps = diag$gaps, irregular = diag$irregular,
    status = pw$status$calendar,
    svg = svg, width = w, height = h))
}

#* Applique une correction de calendrier (GLOBALE) : doublons (garder première/
#* dernière/moyenne), trous (insérer des NA), agrégation de fréquence, ou décision
#* explicite de ne rien faire. Journalise. Renvoie le nouveau diagnostic + frise.
#* @post /api/prepare/calendar-fix
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .prep_guard(body, res); if (!is.null(g$err)) return(g$err)
  pw <- g$pw; sid <- g$sid; s <- g$series
  mode <- .exp_mode(body$theme)

  action <- body$action
  type <- as.character(action$type %||% "")[1]
  if (!(type %in% c("duplicates", "gaps", "aggregate", "none"))) {
    res$status <- 400
    return(list(error = TRUE, message_fr = "Action de calendrier inconnue."))
  }

  detail_fr <- ""; log_detail <- list(type = type)
  if (type == "duplicates") {
    keep <- as.character(action$keep %||% "mean")[1]
    if (!(keep %in% c("first", "last", "mean"))) keep <- "mean"
    r <- calendar_apply_duplicates(pw, keep)
    pw <- r$pw
    keep_fr <- c(first = "première valeur", last = "dernière valeur", mean = "moyenne")[[keep]]
    detail_fr <- sprintf("%d groupe(s) de doublons fusionné(s) (%s) ; %d ligne(s) supprimée(s).",
                         r$n_groups, keep_fr, r$n_removed)
    log_detail <- list(type = "calendar_fix", subtype = "duplicates", keep = keep,
                       n_groups = r$n_groups, n_removed = r$n_removed)
  } else if (type == "gaps") {
    r <- calendar_apply_gaps(pw)
    if (!is.null(r$error)) {
      res$status <- 400
      return(list(error = TRUE, message_fr = r$error))
    }
    pw <- r$pw
    detail_fr <- sprintf("%d période(s) manquante(s) insérée(s) dans le calendrier (valeurs à imputer au volet suivant).",
                         r$n_inserted)
    log_detail <- list(type = "calendar_fix", subtype = "gaps", n_inserted = r$n_inserted)
  } else if (type == "aggregate") {
    target <- as.character(action$target_freq %||% "")[1]
    how <- as.character(action$how %||% "mean")[1]
    r <- calendar_apply_aggregate(pw, target, how)
    if (!is.null(r$error)) {
      res$status <- 400
      return(list(error = TRUE, message_fr = r$error))
    }
    pw <- r$pw
    how_fr <- if (r$how == "sum") "somme (série de flux)" else "moyenne (série de stock)"
    detail_fr <- sprintf("Agrégation vers la fréquence %s par %s : %d observations regroupées en %d.",
                         unname(FREQ_LABELS_FR[target]) %||% target, how_fr, r$n_before, r$n_after)
    log_detail <- list(type = "calendar_fix", subtype = "aggregate",
                       target_freq = target, how = r$how,
                       n_before = r$n_before, n_after = r$n_after)
  } else {
    detail_fr <- "Décision explicite : le calendrier est conservé tel quel (aucune correction)."
    log_detail <- list(type = "calendar_fix", subtype = "none")
  }

  pw$status$calendar <- if (type == "none") "none" else "fixed"
  prepare_work_set(sid, pw)

  ctx_append(sid, "transformations",
             c(log_detail, list(series = s, at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S"))))
  ctx_log_decision(sid, "prepare", paste0("Structure temporelle : ", detail_fr))

  diag <- calendar_diagnose(pw, s)
  fr <- calendar_frieze_frame(pw, s)
  w <- .exp_dim(body$width_in, 8); h <- .exp_dim(body$height_in, 2.4)
  svg <- gg_render(plot_calendar_frieze(fr, mode), w, h, mode = mode)

  clean_for_json(list(
    ok = TRUE, applied = type, detail_fr = detail_fr,
    series = s, label = pw_label(pw, s),
    freq_fr = diag$freq_fr, start = diag$start, end = diag$end, n = diag$n,
    clean = diag$clean, duplicates = diag$duplicates, gaps = diag$gaps,
    irregular = diag$irregular, status = pw$status$calendar,
    svg = svg, width = w, height = h))
}

# ==============================================================================
# VOLET ①b — Valeurs manquantes
# ==============================================================================

#* Détection des valeurs manquantes d'une série : nombre, %, plages (tête/queue
#* repérées), graphique avec segments manquants surlignés.
#* @post /api/prepare/missing-detect
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .prep_guard(body, res); if (!is.null(g$err)) return(g$err)
  pw <- g$pw; sid <- g$sid; s <- g$series
  mode <- .exp_mode(body$theme)

  d <- missing_diagnose(pw, s)

  st <- pw$status$missing %||% list()
  # Ne rétrograde pas un statut "imputed" déjà obtenu (série redevenue complète).
  prev <- st[[s]]
  if (d$complete && !identical(prev, "imputed")) st[[s]] <- "none_needed"
  else if (!d$complete) st[[s]] <- "pending"
  pw$status$missing <- st
  prepare_work_set(sid, pw)

  df <- data.frame(date = pw$dates, value = pw_vector(pw, s), stringsAsFactors = FALSE)
  w <- .exp_dim(body$width_in, 8); h <- .exp_dim(body$height_in, 3.4)
  svg <- gg_render(plot_missing_highlight(df, d$ranges, mode), w, h, mode = mode)

  verdict_fr <- if (d$complete)
    "Série complète : aucune valeur manquante."
  else
    sprintf("%d valeur(s) manquante(s) sur %d (%.1f %%), réparties en %d plage(s). Une imputation est nécessaire avant la transformation.",
            d$n_missing, d$n, d$pct, d$n_ranges)

  clean_for_json(list(
    series = s, label = pw_label(pw, s),
    n = d$n, n_missing = d$n_missing, pct = d$pct,
    n_ranges = d$n_ranges, ranges = d$ranges, complete = d$complete,
    status = st[[s]], verdict_fr = verdict_fr,
    svg = svg, width = w, height = h))
}

#* Impute les valeurs manquantes d'une série (interpolation, spline, Stineman,
#* Kalman, LOCF/NOCB, moyenne mobile, désaisonnalisation). Applique à la copie de
#* travail, journalise, renvoie le résultat (points imputés marqués). Cette étape
#* DOIT produire une série complète avant le volet ③ : signale les manquants
#* résiduels le cas échéant.
#* @post /api/prepare/missing-impute
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .prep_guard(body, res); if (!is.null(g$err)) return(g$err)
  pw <- g$pw; sid <- g$sid; s <- g$series
  mode <- .exp_mode(body$theme)

  method <- as.character(body$method %||% "")[1]
  params <- body$params %||% list()

  imp <- impute_series(pw, s, method, params)
  if (!isTRUE(imp$available)) {
    res$status <- 200
    return(clean_for_json(list(available = FALSE, message_fr = imp$message_fr)))
  }
  if (!isTRUE(imp$ok)) {
    res$status <- 400
    return(clean_for_json(list(available = TRUE, ok = FALSE, message_fr = imp$message_fr)))
  }

  n_before_missing <- sum(!is.finite(pw_vector(pw, s)))

  # Application à la copie de travail (sauf s'il n'y avait rien à imputer).
  if (!isTRUE(imp$no_missing)) {
    pw$values[[s]] <- imp$values
  }
  st <- pw$status$missing %||% list()
  st[[s]] <- if (imp$n_remaining == 0L) "imputed" else "pending"
  pw$status$missing <- st
  prepare_work_set(sid, pw)

  # Journalisation (transformations[] : type imputation).
  if (imp$n_imputed > 0) {
    imp_dates <- format(pw$dates[imp$imputed_idx], "%Y-%m-%d")
    ctx_append(sid, "transformations", list(
      type = "imputation", series = s, method = method,
      method_fr = imp$method_fr, n = imp$n_imputed,
      dates = as.list(utils::head(imp_dates, 50)),
      n_dates_shown = min(50L, length(imp_dates)),
      at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S")))
    ctx_log_decision(sid, "prepare",
      sprintf("Valeurs manquantes (série « %s ») : %d point(s) imputé(s) par %s.",
              pw_label(pw, s), imp$n_imputed, imp$method_fr))
  }

  df <- data.frame(date = pw$dates, value = pw_vector(pw, s),
                   imputed = seq_along(pw$dates) %in% imp$imputed_idx,
                   stringsAsFactors = FALSE)
  w <- .exp_dim(body$width_in, 8); h <- .exp_dim(body$height_in, 3.4)
  svg <- gg_render(plot_impute_result(df, mode), w, h, mode = mode)

  verdict_fr <- if (isTRUE(imp$no_missing))
    imp$message_fr
  else if (imp$n_remaining == 0L)
    sprintf("%d valeur(s) imputée(s) par %s. La série est maintenant complète : vous pouvez passer à la transformation.",
            imp$n_imputed, imp$method_fr)
  else
    sprintf("%d valeur(s) imputée(s) par %s, mais %d valeur(s) restent manquantes (souvent en début ou fin de série). Complétez-les avant de poursuivre.",
            imp$n_imputed, imp$method_fr, imp$n_remaining)

  clean_for_json(list(
    available = TRUE, ok = TRUE, series = s, label = pw_label(pw, s),
    method = method, method_fr = imp$method_fr,
    n_imputed = imp$n_imputed, n_remaining = imp$n_remaining,
    n_before_missing = n_before_missing, complete = imp$n_remaining == 0L,
    status = st[[s]], verdict_fr = verdict_fr,
    svg = svg, width = w, height = h))
}

# ==============================================================================
# VOLET ② — Transformation (stabilisation de variance)
# ==============================================================================

#* Recalcule le diagnostic de variance (Buys-Ballot + λ de Guerrero) SUR LA SÉRIE
#* COMPLÉTÉE (post-imputation) et pré-remplit la recommandation. Signale si elle
#* diverge de celle établie à l'exploration. N'APPLIQUE rien.
#* @post /api/prepare/transform-suggest
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .prep_guard(body, res); if (!is.null(g$err)) return(g$err)
  pw <- g$pw; sid <- g$sid; s <- g$series
  mode <- .exp_mode(body$theme)

  expl_ctx <- ctx_get(sid)$exploration %||% list()
  d <- transform_diagnose(pw, s, expl_ctx)
  rec <- d$recommendation
  bb <- rec$buys_ballot; gu <- rec$guerrero

  bb_out <- list(available = isTRUE(bb$available))
  if (isTRUE(bb$available)) {
    w <- .exp_dim(body$width_in, 5); h <- .exp_dim(body$height_in, 3.4)
    bb_out$svg <- gg_render(plot_buys_ballot(bb$points, mode), w, h, mode = mode)
    bb_out$width <- w; bb_out$height <- h
    bb_out$slope <- bb$slope; bb_out$slope_p <- bb$slope_p; bb_out$n_cycles <- bb$n_cycles
  } else bb_out$message_fr <- bb$message_fr

  gu_out <- list(available = isTRUE(gu$available), lambda = gu$lambda)
  if (!isTRUE(gu$available)) gu_out$message_fr <- gu$message_fr

  clean_for_json(list(
    series = s, label = pw_label(pw, s),
    recommendation = list(method = rec$method, lambda = rec$lambda,
                          method_fr = unname(TRANSFORM_METHOD_FR[rec$method]) %||% rec$method,
                          justification_fr = rec$justification_fr),
    exploration_method = d$prev_method %||% NA_character_,
    changed_since_exploration = isTRUE(d$changed), warning_fr = d$warning_fr %||% NA_character_,
    buys_ballot = bb_out, guerrero = gu_out))
}

#* Applique la transformation choisie à la série (échelle d'origine post-
#* imputation). Refus propre si l'échelle est incompatible (log/Box-Cox sur ≤ 0),
#* avec proposition de décalage. Journalise le plan (relu par tous les volets
#* suivants ; inversion appliquée aux prévisions à l'étape 7). Graphique avant/après.
#* @post /api/prepare/transform-apply
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .prep_guard(body, res); if (!is.null(g$err)) return(g$err)
  pw <- g$pw; sid <- g$sid; s <- g$series
  mode <- .exp_mode(body$theme)
  w <- .exp_dim(body$width_in, 8); h <- .exp_dim(body$height_in, 4.6)

  # REDESSIN (`replot`) : le graphique est né d'une action, mais la fenêtre a
  # changé de taille depuis. On relit l'état déjà stocké et on retrace, sans
  # rien modifier ni journaliser. Sans cette porte, un simple redimensionnement
  # inscrirait une deuxième décision dans le contexte de la session.
  if (isTRUE(body$replot)) {
    df <- transform_plot_df(pw, s)
    if (is.null(df)) return(clean_for_json(list(ok = FALSE, replot = TRUE,
      message_fr = "Rien à redessiner : aucune transformation n'a encore été appliquée.")))
    return(clean_for_json(list(ok = TRUE, replot = TRUE, series = s,
      svg_before = gg_render(plot_transform_panel(df, 1L, mode), w, h, mode = mode),
      svg_after  = gg_render(plot_transform_panel(df, 2L, mode), w, h, mode = mode),
      width = w, height = h)))
  }

  method <- as.character(body$method %||% "none")[1]
  r <- transform_apply_series(pw, s, method, lambda = body$lambda, shift = body$shift)

  if (!isTRUE(r$ok)) {
    res$status <- 200   # cas métier (échelle incompatible), pas une erreur serveur
    return(clean_for_json(list(ok = FALSE, refused = isTRUE(r$refused),
      message_fr = r$message_fr, proposed_shift = r$proposed_shift)))
  }

  base_v <- r$base_v
  pw$pretransform[[s]] <- base_v          # mémorise l'échelle d'origine (post-imputation)
  pw$values[[s]] <- r$values              # échelle courante = transformée
  pw$transform[[s]] <- list(method = r$method, lambda = r$lambda, shift = r$shift)
  st <- pw$status$transform %||% list(); st[[s]] <- "done"; pw$status$transform <- st
  prepare_work_set(sid, pw)

  label_fr <- transform_label_fr(r$method, r$lambda, r$shift)
  ctx_append(sid, "transformations", list(
    type = "transform", series = s, method = r$method,
    lambda = r$lambda, shift = r$shift, label_fr = label_fr,
    at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S")))
  ctx_log_decision(sid, "prepare",
    sprintf("Transformation (série « %s ») : %s appliquée.", pw_label(pw, s), label_fr))

  # Même constructeur que le redessin : ce qui est tracé ici et ce qui sera
  # retracé plus tard à une autre largeur ne peuvent pas diverger. Deux dessins
  # séparés (avant / après), affichés côte à côte.
  tdf <- transform_plot_df(pw, s)
  svg_before <- gg_render(plot_transform_panel(tdf, 1L, mode), w, h, mode = mode)
  svg_after  <- gg_render(plot_transform_panel(tdf, 2L, mode), w, h, mode = mode)

  verdict_fr <- if (r$method == "none")
    "Aucune transformation appliquée : la série reste à son échelle d'origine."
  else
    sprintf("%s appliquée. Les volets suivants (atypiques, ruptures) travailleront sur cette échelle ; l'inversion sera automatique au moment des prévisions.",
            paste0(toupper(substring(label_fr, 1, 1)), substring(label_fr, 2)))

  clean_for_json(list(
    ok = TRUE, series = s, label = pw_label(pw, s),
    method = r$method, lambda = r$lambda, shift = r$shift, label_fr = label_fr,
    status = "done", verdict_fr = verdict_fr,
    svg_before = svg_before, svg_after = svg_after, width = w, height = h))
}

# ==============================================================================
# VOLET ③ — Points atypiques (Chen-Liu)
# ==============================================================================

#* Détecte les atypiques (tsoutliers::tso, ARIMA + effets AO/LS/TC[/IO]) sur la
#* série transformée. Met en cache le résultat, copie chaque LS comme candidat de
#* rupture (volet ⑤), et renvoie les atypiques + l'ordre ARIMA + le graphique.
#* @post /api/prepare/outliers-detect
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .prep_guard(body, res); if (!is.null(g$err)) return(g$err)
  pw <- g$pw; sid <- g$sid; s <- g$series
  mode <- .exp_mode(body$theme)
  w <- .exp_dim(body$width_in, 8); h <- .exp_dim(body$height_in, 3.6)

  # REDESSIN : on retrace depuis le cache de détection, sans relancer tso()
  # (plusieurs secondes d'ARIMA) et sans retoucher les candidats de rupture.
  if (isTRUE(body$replot)) {
    cache <- store_get(sid, paste0("prepare_tso::", s))
    if (is.null(cache)) return(clean_for_json(list(ok = FALSE, replot = TRUE,
      message_fr = "Rien à redessiner : aucune détection en mémoire.")))
    df <- data.frame(date = pw$dates, value = pw_vector(pw, s), stringsAsFactors = FALSE)
    return(clean_for_json(list(ok = TRUE, replot = TRUE, series = s,
      svg = gg_render(plot_outliers(df, cache$outliers, mode), w, h, mode = mode),
      width = w, height = h)))
  }

  types <- body$types %||% c("AO", "LS", "TC")
  cval <- body$cval %||% 3.5
  det <- detect_outliers(pw, s, types, cval)
  if (!isTRUE(det$available))
    return(clean_for_json(list(available = FALSE, message_fr = det$message_fr)))
  if (!isTRUE(det$ok)) {
    # ÉCHEC DE LA DÉTECTION, ET NON ERREUR DE L'UTILISATEUR. Un 400 laissait le
    # volet définitivement irrésolu : sans détection, pas de cache, donc pas de
    # traitement possible, donc `finish` refusé pour toujours. Vécu sur le PIB
    # français annuel en log, où tsoutliers::tso rend « xreg is rank deficient ».
    # On répond donc 200 avec un état explicite, et le volet se résout par une
    # décision assumée (outliers-treat, action « aucune_action »).
    st <- pw$status$outliers %||% list(); st[[s]] <- "failed"
    pw$status$outliers <- st
    prepare_work_set(sid, pw)
    return(clean_for_json(list(
      available = TRUE, ok = FALSE, series = s, label = pw_label(pw, s),
      status = "failed", n = 0L, outliers = list(),
      message_fr = det$message_fr,
      recovery_fr = paste0(
        "La détection n'a pas abouti : le modèle ARIMA sur lequel elle s'appuie ",
        "n'a pas pu être estimé sur cette série. Vous pouvez poursuivre en ",
        "déclarant explicitement qu'aucun point atypique ne sera traité ; ",
        "l'analyse le mentionnera, plutôt que de laisser croire qu'il n'y en avait ",
        "aucun."))))
  }

  # Cache de détection (pour le traitement, sans recalcul de tso).
  store_set(sid, paste0("prepare_tso::", s),
            list(outliers = det$outliers, yadj = det$yadj))

  # PONT : chaque LS devient un candidat de rupture pour le volet ⑤.
  ls_list <- Filter(function(o) identical(o$type, "LS"), det$outliers)
  bc <- pw$break_candidates %||% list()
  bc[[s]] <- lapply(ls_list, function(o)
    list(date = o$date, ind = o$ind, origin = "chen_liu", magnitude = o$magnitude))
  pw$break_candidates <- bc
  st <- pw$status$outliers %||% list()
  st[[s]] <- if (det$n > 0) "detected" else "clean"
  pw$status$outliers <- st
  prepare_work_set(sid, pw)

  df <- data.frame(date = pw$dates, value = pw_vector(pw, s), stringsAsFactors = FALSE)
  svg <- gg_render(plot_outliers(df, det$outliers, mode), w, h, mode = mode)

  ls_bridge_fr <- if (length(ls_list) > 0)
    sprintf("%d changement(s) de niveau (LS) détecté(s) : proposé(s) automatiquement comme candidat(s) de rupture au volet suivant.",
            length(ls_list)) else NULL
  verdict_fr <- if (det$n == 0)
    sprintf("Aucun point atypique détecté au seuil retenu (modèle %s).", det$arima_order_fr %||% "ARIMA")
  else
    sprintf("%d point(s) atypique(s) détecté(s) par la méthode conjointe ARIMA + effets (modèle %s, seuil %.2g).",
            det$n, det$arima_order_fr %||% "ARIMA", det$cval)

  clean_for_json(list(
    series = s, label = pw_label(pw, s),
    outliers = det$outliers, n = det$n, n_ls = length(ls_list),
    arima_order_fr = det$arima_order_fr, cval = det$cval, types = as.list(det$types),
    ls_bridge_fr = ls_bridge_fr, verdict_fr = verdict_fr, status = st[[s]],
    svg = svg, width = w, height = h))
}

#* Traite les atypiques sélectionnés (remplacement par valeur ajustée/interpolée,
#* winsorisation, ou conservation + indicatrice). Journalise anomalies.outliers[].
#* @post /api/prepare/outliers-treat
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .prep_guard(body, res); if (!is.null(g$err)) return(g$err)
  pw <- g$pw; sid <- g$sid; s <- g$series
  mode <- .exp_mode(body$theme)
  w <- .exp_dim(body$width_in, 8); h <- .exp_dim(body$height_in, 3.6)

  # REDESSIN : retrace les points EFFECTIVEMENT traités, mémorisés au moment du
  # traitement — surtout pas un nouveau traitement, qui modifierait la série une
  # seconde fois et journaliserait une deuxième décision.
  if (isTRUE(body$replot)) {
    done <- store_get(sid, paste0("prepare_treated::", s))
    if (is.null(done)) return(clean_for_json(list(ok = FALSE, replot = TRUE,
      message_fr = "Rien à redessiner : aucun traitement en mémoire.")))
    df <- data.frame(date = pw$dates, value = pw_vector(pw, s), stringsAsFactors = FALSE)
    return(clean_for_json(list(ok = TRUE, replot = TRUE, series = s,
      svg = gg_render(plot_outliers(df, done$sel, mode), w, h, mode = mode),
      width = w, height = h)))
  }

  action <- as.character(body$action %||% "")[1]

  # DÉCISION EXPLICITE DE NE RIEN TRAITER. Elle n'exige ni cache ni sélection :
  # c'est la seule issue quand la détection elle-même n'a pas abouti, et c'est
  # aussi une décision légitime quand l'utilisateur juge les points détectés
  # authentiques. Même grammaire que « aucune_action » au volet des ruptures :
  # l'analyse consigne le choix plutôt que de laisser un blanc.
  if (identical(action, "aucune_action")) {
    prev <- (pw$status$outliers %||% list())[[s]]
    motif <- if (identical(prev, "failed"))
      "la détection n'ayant pas abouti sur cette série" else "décision explicite"
    st <- pw$status$outliers %||% list(); st[[s]] <- "treated"; pw$status$outliers <- st
    prepare_work_set(sid, pw)
    store_set(sid, paste0("prepare_treated::", s), list(sel = list()))
    ctx_log_decision(sid, "prepare",
      sprintf("Atypiques (série « %s ») : aucun point traité (%s).", pw_label(pw, s), motif))
    return(clean_for_json(list(
      ok = TRUE, series = s, label = pw_label(pw, s),
      action = "aucune_action", n_treated = 0L, status = "treated",
      treatment_fr = "non traité(s)",
      verdict_fr = sprintf("Aucun point atypique traité (%s).", motif))))
  }

  cache <- store_get(sid, paste0("prepare_tso::", s))
  if (is.null(cache)) {
    res$status <- 400
    return(list(error = TRUE, message_fr = "Relancez la détection des atypiques avant de les traiter."))
  }
  ids <- body$ids %||% integer(0)

  r <- outliers_treat_series(pw, s, action, ids, cache)
  if (!isTRUE(r$ok)) {
    res$status <- 400
    return(list(error = TRUE, message_fr = r$message_fr))
  }

  if (action != "keep_indicator") pw$values[[s]] <- r$values
  else {
    ind_list <- lapply(r$sel, function(o) list(date = o$date, type = o$type))
    inds <- pw$indicators %||% list()
    inds[[s]] <- c(inds[[s]] %||% list(), ind_list)
    pw$indicators <- inds
  }
  st <- pw$status$outliers %||% list(); st[[s]] <- "treated"; pw$status$outliers <- st
  prepare_work_set(sid, pw)
  # Mémorise les points traités : c'est ce que le redessin devra retracer.
  store_set(sid, paste0("prepare_treated::", s), list(sel = r$sel))

  for (o in r$sel) {
    ctx_append(sid, c("anomalies", "outliers"), list(
      date = o$date, type = o$type, series = s,
      treatment = r$action, treatment_fr = r$treatment_fr,
      at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S")))
  }
  ctx_log_decision(sid, "prepare",
    sprintf("Atypiques (série « %s ») : %d point(s) %s.",
            pw_label(pw, s), length(r$sel), r$treatment_fr))

  df <- data.frame(date = pw$dates, value = pw_vector(pw, s), stringsAsFactors = FALSE)
  svg <- gg_render(plot_outliers(df, r$sel, mode), w, h, mode = mode)

  clean_for_json(list(
    ok = TRUE, series = s, label = pw_label(pw, s),
    action = r$action, treatment_fr = r$treatment_fr, n_treated = length(r$sel),
    status = "treated",
    verdict_fr = sprintf("%d point(s) atypique(s) %s.", length(r$sel), r$treatment_fr),
    svg = svg, width = w, height = h))
}

# ==============================================================================
# VOLET ④ — Ruptures (candidates ; verdict différé)
# ==============================================================================

#* Candidats de rupture pré-remplis depuis les LS du volet ④ (pont Chen-Liu).
#* @post /api/prepare/breaks-candidates
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .prep_guard(body, res); if (!is.null(g$err)) return(g$err)
  pw <- g$pw; s <- g$series
  cand <- pw$break_candidates[[s]] %||% list()
  clean_for_json(list(series = s, label = pw_label(pw, s),
                      candidates = cand, n = length(cand),
                      note_fr = "Chaque changement de niveau (LS) détecté au volet précédent est proposé comme candidat de rupture."))
}

#* Test de Chow à une date connue (par défaut un candidat LS). H0 : pas de rupture.
#* @post /api/prepare/breaks-chow
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .prep_guard(body, res); if (!is.null(g$err)) return(g$err)
  pw <- g$pw; s <- g$series
  spec <- as.character(body$spec %||% "level")[1]
  bd <- body$break_date
  if (is.null(bd)) {
    cand <- pw$break_candidates[[s]] %||% list()
    if (length(cand) > 0) bd <- cand[[1]]$date
  }
  if (is.null(bd)) {
    res$status <- 400
    return(list(error = TRUE, message_fr = "Indiquez une date de rupture à tester (aucun candidat disponible)."))
  }
  r <- break_chow(pw, s, bd, spec)
  if (!isTRUE(r$ok)) { res$status <- 400; return(list(error = TRUE, message_fr = r$message_fr)) }
  clean_for_json(list(
    series = s, label = pw_label(pw, s), test = "chow", spec = spec,
    break_date = r$break_date, statistic = r$statistic, p_value = r$p_value,
    reject = r$reject, verdict_fr = r$verdict_fr,
    h0_fr = "Aucune rupture des coefficients à cette date.",
    h1_fr = "Les coefficients diffèrent avant et après cette date."))
}

#* Test sup-F / Quandt-Andrews (date inconnue) : F à chaque date, seuil d'Andrews.
#* @post /api/prepare/breaks-supF
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .prep_guard(body, res); if (!is.null(g$err)) return(g$err)
  pw <- g$pw; sid <- g$sid; s <- g$series; mode <- .exp_mode(body$theme)
  spec <- as.character(body$spec %||% "level")[1]
  w <- .exp_dim(body$width_in, 8); h <- .exp_dim(body$height_in, 3.4)

  # REDESSIN (`replot`) : le graphique est né d'une action, mais la fenêtre a
  # changé de taille depuis. On retrace depuis le résultat mis en cache, sans
  # relancer strucchange::Fstats — qui réajuste une régression à CHAQUE date de
  # la période. Le test lui-même ne journalise rien (seul `breaks-decide` le
  # fait), mais le rejouer à chaque coup de souris sur le bord de la fenêtre
  # serait payé plein tarif par l'utilisateur.
  if (isTRUE(body$replot)) {
    cache <- store_get(sid, paste0("prepare_supf::", s))
    if (is.null(cache)) return(clean_for_json(list(ok = FALSE, replot = TRUE,
      message_fr = "Rien à redessiner : aucun test sup-F en mémoire.")))
    sv <- break_supf_svgs(pw, s, cache$r, cache$spec, mode, w, h)
    return(clean_for_json(list(ok = TRUE, replot = TRUE, series = s,
      svg = sv$svg, svg_segments = sv$svg_segments, width = w, height = h)))
  }

  r <- break_supf(pw, s, spec, trim = body$trim %||% 0.15)
  if (!isTRUE(r$ok)) { res$status <- 400; return(list(error = TRUE, message_fr = r$message_fr)) }
  store_set(sid, paste0("prepare_supf::", s), list(r = r, spec = spec))
  sv <- break_supf_svgs(pw, s, r, spec, mode, w, h)
  clean_for_json(list(
    series = s, label = pw_label(pw, s), test = "supF", spec = spec, trim = r$trim,
    statistic = r$statistic, p_value = r$p_value, threshold = r$threshold,
    break_date = r$break_date, reject = r$reject, verdict_fr = r$verdict_fr,
    h0_fr = "Aucune rupture sur l'ensemble de la période testée.",
    h1_fr = "Il existe une rupture à une date (inconnue) de la période.",
    svg = sv$svg, svg_segments = sv$svg_segments, width = w, height = h))
}

#* Procédure de Bai-Perron : nombre de ruptures retenu par le LWZ (surchargeable).
#* @post /api/prepare/breaks-bairperron
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .prep_guard(body, res); if (!is.null(g$err)) return(g$err)
  pw <- g$pw; sid <- g$sid; s <- g$series; mode <- .exp_mode(body$theme)
  spec <- as.character(body$spec %||% "level")[1]
  w <- .exp_dim(body$width_in, 7); h <- .exp_dim(body$height_in, 4.4)
  h2 <- .exp_dim(body$height_in2, 3.2)

  # REDESSIN : même porte qu'au sup-F, et plus nécessaire encore — Bai-Perron
  # cherche le découpage optimal par programmation dynamique jusqu'à 5 ruptures.
  if (isTRUE(body$replot)) {
    cache <- store_get(sid, paste0("prepare_bp::", s))
    if (is.null(cache)) return(clean_for_json(list(ok = FALSE, replot = TRUE,
      message_fr = "Rien à redessiner : aucune procédure de Bai-Perron en mémoire.")))
    sv <- break_bp_svgs(pw, s, cache$r, cache$spec, mode, w, h, h2)
    return(clean_for_json(list(ok = TRUE, replot = TRUE, series = s,
      svg_bic = sv$svg_bic, svg_segments = sv$svg_segments, width = w, height = h)))
  }

  # `max_breaks`, `trim` et `n_breaks` sont désormais EXPOSÉS : leurs défauts se
  # calculent dans le helper (trimming plus large en petit échantillon, plafond
  # borné par la longueur minimale de segment). Les passer à NULL, et non à une
  # constante, est ce qui permet au helper d'appliquer sa règle.
  r <- break_bairperron(pw, s, spec,
                        max_breaks = body$max_breaks, trim = body$trim,
                        n_breaks = body$n_breaks)
  if (!isTRUE(r$ok)) { res$status <- 400; return(list(error = TRUE, message_fr = r$message_fr)) }
  store_set(sid, paste0("prepare_bp::", s), list(r = r, spec = spec))
  sv <- break_bp_svgs(pw, s, r, spec, mode, w, h, h2)

  clean_for_json(list(
    series = s, label = pw_label(pw, s), test = "bai_perron", spec = spec,
    n_optimal = r$n_optimal, criterion = r$criterion,
    n_bic = r$n_bic, n_lwz = r$n_lwz, n_elbow = r$n_elbow,
    trim = r$trim, max_breaks = r$max_breaks, min_segment = r$min_segment,
    at_cap = r$at_cap, n = r$n,
    table = r$table, breaks = r$breaks, verdict_fr = r$verdict_fr,
    svg_bic = sv$svg_bic, svg_segments = sv$svg_segments, width = w, height = h))
}

#* Décision sur des dates de rupture : conserver comme candidat (crée les
#* indicatrices, verdict EN ATTENTE jusqu'à la Stationnarisation), écarter, ou
#* aucune action. Journalise anomalies.breaks[].
#* @post /api/prepare/breaks-decide
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .prep_guard(body, res); if (!is.null(g$err)) return(g$err)
  pw <- g$pw; sid <- g$sid; s <- g$series
  action <- as.character(body$action %||% "")[1]
  if (!(action %in% c("conserver_candidat", "ecarter", "aucune_action"))) {
    res$status <- 400
    return(list(error = TRUE, message_fr = "Décision de rupture inconnue."))
  }
  kind <- as.character(body$kind %||% "level")[1]
  dates <- as.character(body$break_dates %||% character(0))
  if (action != "aucune_action" && length(dates) == 0) {
    res$status <- 400
    return(list(error = TRUE, message_fr = "Sélectionnez au moins une date de rupture."))
  }

  cand <- pw$break_candidates[[s]] %||% list()
  cand_dates <- vapply(cand, function(x) x$date, character(1))

  # ORIGINE de la date, sur liste blanche. Elle était déduite (candidat de
  # Chen-Liu, sinon « manuel »), si bien qu'une date lue sur le test de Bai-Perron
  # ou de sup-F était journalisée comme saisie à la main : la traçabilité
  # méthodologique se perdait entre l'étape 3 et le rapport final.
  origin_in <- as.character(body$origin %||% "")[1]
  if (!(origin_in %in% c("bai_perron", "supF", "chow", "chen_liu", "manual"))) origin_in <- ""

  if (action == "conserver_candidat") {
    bi <- pw$break_indicators %||% list()
    for (bd in dates) {
      k <- match(as.Date(bd), pw$dates)
      bi[[s]] <- c(bi[[s]] %||% list(),
                   list(list(date = bd, kind = kind, k = if (is.na(k)) NA_integer_ else as.integer(k))))
    }
    pw$break_indicators <- bi
  }
  st <- pw$status$breaks %||% list(); st[[s]] <- if (action == "aucune_action") "none" else action
  pw$status$breaks <- st
  prepare_work_set(sid, pw)

  decided <- if (action == "aucune_action") (if (length(dates) == 0) NA_character_ else dates) else dates
  for (bd in decided) {
    origin <- if (!is.na(bd) && bd %in% cand_dates) "chen_liu"
              else if (nzchar(origin_in)) origin_in else "manual"
    ctx_append(sid, c("anomalies", "breaks"), list(
      date = bd, kind = kind, status = "candidate", origin = origin,
      decision = action, verdict = "en_attente", series = s,
      at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S")))
  }
  decision_fr <- switch(action,
    conserver_candidat = sprintf("%d rupture(s) conservée(s) comme candidate(s) (indicatrices de %s créées) ; verdict en attente de la Stationnarisation.",
                                 length(dates), if (kind == "trend") "tendance" else "niveau"),
    ecarter = sprintf("%d rupture(s) écartée(s).", length(dates)),
    aucune_action = "Aucune action sur les ruptures (décision explicite).")
  ctx_log_decision(sid, "prepare", paste0("Ruptures : ", decision_fr))

  clean_for_json(list(ok = TRUE, series = s, action = action, kind = kind,
                      status = st[[s]], decision_fr = decision_fr,
                      reminder_fr = "Ces ruptures restent des candidates : leur verdict sera tranché à la Stationnarisation, avec les tests de racine unitaire."))
}

# ==============================================================================
# VOLET ⑤ — Effets de calendrier (optionnel) + finalisation
# ==============================================================================

#* Détecte les effets de calendrier (jours ouvrables, année bissextile). Renvoie
#* available:false pour une fréquence non pertinente (annuelle, etc.).
#* @post /api/prepare/calendar-effects-detect
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .prep_guard(body, res); if (!is.null(g$err)) return(g$err)
  pw <- g$pw; sid <- g$sid; s <- g$series

  det <- calendar_effects_detect(pw, s)
  if (!isTRUE(det$available)) {
    st <- pw$status$calendar_effects %||% list(); st[[s]] <- "na"
    pw$status$calendar_effects <- st; prepare_work_set(sid, pw)
    return(clean_for_json(list(available = FALSE, reason = det$reason,
                               message_fr = det$message_fr, status = "na")))
  }
  if (identical(det$ok, FALSE))
    return(clean_for_json(list(available = TRUE, ok = FALSE, message_fr = det$message_fr)))

  effects <- lapply(det$effects, function(e) list(
    name = e$name, name_fr = e$name_fr, coef = e$coef,
    p_value = e$p_value, significant = e$significant))
  any_signif <- any(vapply(det$effects, function(e) isTRUE(e$significant), logical(1)))
  verdict_fr <- if (any_signif)
    "Au moins un effet de calendrier est significatif : vous pouvez le retirer de la série."
  else
    "Aucun effet de calendrier significatif : rien à retirer."

  clean_for_json(list(available = TRUE, ok = TRUE, series = s, label = pw_label(pw, s),
    method_fr = det$method_fr, effects = unname(effects), any_significant = any_signif,
    verdict_fr = verdict_fr))
}

#* Retire les effets de calendrier significatifs (avant/après + journalisation).
#* @post /api/prepare/calendar-effects-apply
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .prep_guard(body, res); if (!is.null(g$err)) return(g$err)
  pw <- g$pw; sid <- g$sid; s <- g$series; mode <- .exp_mode(body$theme)
  w <- .exp_dim(body$width_in, 8); h <- .exp_dim(body$height_in, 4.6)

  # REDESSIN : relit la série « avant » mémorisée au retrait. Aucun nouveau
  # retrait — appliqué deux fois, il retrancherait l'effet d'une série qui en a
  # déjà été purgée.
  if (isTRUE(body$replot)) {
    df <- calendar_plot_df(pw, s)
    if (is.null(df)) return(clean_for_json(list(ok = FALSE, replot = TRUE,
      message_fr = "Rien à redessiner : aucun retrait d'effet en mémoire.")))
    return(clean_for_json(list(available = TRUE, ok = TRUE, replot = TRUE, series = s,
      svg = gg_render(plot_transform_before_after(df, mode), w, h, mode = mode),
      width = w, height = h)))
  }

  ap <- calendar_effects_apply(pw, s)
  if (!isTRUE(ap$available))
    return(clean_for_json(list(available = FALSE, message_fr = ap$message_fr)))
  if (identical(ap$ok, FALSE))
    return(clean_for_json(list(available = TRUE, ok = FALSE, message_fr = ap$message_fr)))
  if (length(ap$removed) == 0) {
    st <- pw$status$calendar_effects %||% list(); st[[s]] <- "none"
    pw$status$calendar_effects <- st; prepare_work_set(sid, pw)
    return(clean_for_json(list(available = TRUE, ok = TRUE, removed = list(),
      status = "none", verdict_fr = "Aucun effet significatif à retirer : la série est inchangée.")))
  }

  before <- pw_vector(pw, s)
  pw$values[[s]] <- ap$values
  # Mémorise l'échelle d'avant retrait : sans elle, le redessin n'aurait plus
  # de panneau « Avant » à tracer (cf. calendar_plot_df).
  pre <- pw$precalendar %||% list(); pre[[s]] <- before; pw$precalendar <- pre
  st <- pw$status$calendar_effects %||% list(); st[[s]] <- "applied"
  pw$status$calendar_effects <- st
  prepare_work_set(sid, pw)

  ctx_append(sid, "transformations", list(
    type = "calendar_effects", series = s, removed_fr = as.list(ap$removed),
    method_fr = ap$method_fr, at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S")))
  ctx_log_decision(sid, "prepare",
    sprintf("Effets de calendrier (série « %s ») : %s retiré(s).",
            pw_label(pw, s), paste(ap$removed, collapse = ", ")))

  # Même constructeur que le redessin (cf. transform-apply).
  svg <- gg_render(plot_transform_before_after(calendar_plot_df(pw, s), mode), w, h, mode = mode)

  clean_for_json(list(available = TRUE, ok = TRUE, series = s, label = pw_label(pw, s),
    removed = as.list(ap$removed), status = "applied",
    verdict_fr = sprintf("Effet(s) de calendrier retiré(s) : %s.", paste(ap$removed, collapse = ", ")),
    svg = svg, width = w, height = h))
}

#* Finalise la préparation : exige une décision aux volets ①→⑤ pour chaque série,
#* fige la version « préparée », écrit le résumé, déverrouille la Stationnarisation.
#* @post /api/prepare/finish
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .prep_guard(body, res, need_series = FALSE); if (!is.null(g$err)) return(g$err)
  pw <- g$pw; sid <- g$sid

  reso <- prepare_resolution(pw)
  if (!isTRUE(reso$all_resolved)) {
    blockers <- Filter(function(x) !x$resolved, reso$per_series)
    # On nomme l'ACTION qui manque, pas seulement le volet : « Ventes : Qualité
    # des données (imputer 3 valeurs manquantes) » se corrige sans deviner.
    msg <- paste(vapply(blockers, function(b) {
      det <- vapply(names(b$actions_fr), function(v)
        sprintf("%s (%s)", unname(PREP_VOLET_FR[v]), b$actions_fr[[v]]), character(1))
      sprintf("%s : %s", b$label, paste(unname(det), collapse = ", "))
    }, character(1)), collapse = " · ")
    res$status <- 400
    return(clean_for_json(list(error = TRUE, all_resolved = FALSE,
      per_series = reso$per_series,
      message_fr = paste0("Certaines séries ont des volets non résolus (traiter ou décider explicitement de ne rien faire) : ", msg, "."))))
  }

  # Fige la version « préparée » (copie de travail utilisée dès la Stationnarisation).
  store_set(sid, "prepared", list(
    dates = pw$dates, values = pw$values, freq = pw$freq, period = pw$period,
    ppy = pw$ppy, seasonal = pw$seasonal, labels = pw$labels,
    transform = pw$transform %||% list(),
    break_indicators = pw$break_indicators %||% list(),
    outlier_indicators = pw$indicators %||% list()))

  summ <- prepare_summary(sid, pw)
  ctx_set(sid, c("prepare", "summary"), summ)
  ctx_set(sid, c("prepare", "done"), TRUE)
  ctx_mark_visited(sid, "prepare")
  ctx_log_decision(sid, "prepare",
    sprintf("Préparation terminée : %d série(s), %d imputation(s), %d transformation(s), %d atypique(s) traité(s), %d rupture(s) candidate(s).",
            summ$n_series, summ$n_imputations, summ$n_transforms, summ$n_outliers, summ$n_breaks_candidates))

  clean_for_json(list(ok = TRUE, all_resolved = TRUE, summary = summ,
    verdict_fr = "Préparation figée. La série préparée servira de base à la Stationnarisation, désormais déverrouillée.",
    journey = journey_states(sid)))
}

#* Ruptures candidates communes à plusieurs séries (lecture transversale)
#* @post /api/prepare/common-breaks
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .prep_guard(body, res, need_series = FALSE); if (!is.null(g$err)) return(g$err)
  tol <- suppressWarnings(as.integer(body$tolerance %||% 1L))
  if (is.na(tol) || tol < 0L || tol > 4L) tol <- 1L
  clean_for_json(mv_common_breaks(g$sid, g$pw, tolerance = tol))
}
