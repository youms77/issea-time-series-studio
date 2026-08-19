# ==============================================================================
# ISSEA Time Series Studio — Endpoints Exploration (P2 / TS-030 · VERSION 2)
# ------------------------------------------------------------------------------
# L'exploration OBSERVE et DIAGNOSTIQUE, elle ne modifie rien. Sous-parcours de
# 6 volets : ① Lecture graphique → ② Variance & transformation → ③ Décomposition
# → ④ Saisonnalité → ⑤ Autocorrélations → ⑥ Synthèse & anomalies.
#
# Tout porte sur le TRAIN uniquement. Les endpoints de graphique prennent
# {sid, series, theme, width_in, height_in} et renvoient du SVG (gg_render).
# Aides sourcées avant (globalement) : explore_helpers.R (dont .exp_guard),
# explore_plots.R, gg_theme.R, context.R.
# ==============================================================================

# ==============================================================================
# VOLET ① — Lecture graphique
# ==============================================================================

#* Courbe de la série (train seul). Options conservées : couleur, log, points,
#* moyenne mobile centrée, zoom de plage.
#* @post /api/explore/series-plot
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .exp_guard(body, res, need_series = FALSE); if (!is.null(g$err)) return(g$err)
  tr <- g$tr; sid <- g$sid

  series <- as.character(body$series %||% character(0))
  series <- series[series %in% names(tr$values)]
  if (length(series) == 0) {
    res$status <- 400
    return(list(error = TRUE, message_fr = "Sélectionnez au moins une série à afficher."))
  }

  mode <- .exp_mode(body$theme)
  keep <- rep(TRUE, length(tr$dates))
  rng <- body$range
  if (!is.null(rng)) {
    if (!is.null(rng$start)) keep <- keep & (tr$dates >= as.Date(rng$start))
    if (!is.null(rng$end))   keep <- keep & (tr$dates <= as.Date(rng$end))
  }
  if (!any(keep)) {
    res$status <- 400
    return(list(error = TRUE, message_fr = "La plage choisie ne contient aucune observation."))
  }

  df_long <- do.call(rbind, lapply(series, function(s) {
    data.frame(date = tr$dates[keep], series = s, label = series_label(tr, s),
               value = as.numeric(tr$values[[s]])[keep], stringsAsFactors = FALSE)
  }))

  colors <- list()
  if (!is.null(body$colors)) {
    for (s in series) {
      hx <- issea_pick_color(body$colors[[s]], mode)
      if (!is.null(hx)) colors[[s]] <- hx
    }
  }

  log_y <- isTRUE(body$log_y)
  log_applied <- log_y && all(df_long$value[is.finite(df_long$value)] > 0)

  opts <- list(colors = colors, log_y = log_applied,
               show_points = isTRUE(body$show_points),
               ma_order = suppressWarnings(as.integer(body$ma_order %||% 0)))

  p <- plot_series(df_long, tr, opts, mode)
  w <- .exp_dim(body$width_in, 8); h <- .exp_dim(body$height_in, 4)
  clean_for_json(list(
    svg = gg_render(p, w, h, mode = mode), width = w, height = h,
    n_train = tr$n_train, n_test = tr$n_test,
    log_applied = log_applied, log_refused = log_y && !log_applied))
}

#* Carte d'identité (AUCUN moment) : n, dates, fréquence, min/max + dates, manquants.
#* @post /api/explore/identity-card
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .exp_guard(body, res, need_series = FALSE); if (!is.null(g$err)) return(g$err)
  tr <- g$tr
  series <- as.character(body$series %||% names(tr$values))
  series <- series[series %in% names(tr$values)]
  cards <- lapply(series, function(s) identity_of_series(tr, s))
  clean_for_json(list(series = cards, n_train = tr$n_train,
                      freq_fr = unname(FREQ_LABELS_FR[tr$freq]) %||% tr$freq))
}

# ==============================================================================
# VOLET ② — Variance & transformation
# ==============================================================================

#* Diagnostic de variance : Buys-Ballot + λ de Guerrero + recommandation combinée.
#* Écrit context.exploration[series].transform_recommendation. N'APPLIQUE RIEN.
#* @post /api/explore/variance-diagnosis
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .exp_guard(body, res); if (!is.null(g$err)) return(g$err)
  tr <- g$tr; sid <- g$sid; s <- g$series
  mode <- .exp_mode(body$theme)

  rec <- transform_recommendation(tr, s)
  bb <- rec$buys_ballot; gu <- rec$guerrero

  bb_out <- list(available = isTRUE(bb$available))
  if (isTRUE(bb$available)) {
    w <- .exp_dim(body$width_in, 5); h <- .exp_dim(body$height_in, 3.4)
    bb_out$svg <- gg_render(plot_buys_ballot(bb$points, mode), w, h, mode = mode)
    bb_out$slope <- bb$slope; bb_out$slope_p <- bb$slope_p; bb_out$n_cycles <- bb$n_cycles
  } else bb_out$message_fr <- bb$message_fr

  gu_out <- list(available = isTRUE(gu$available), lambda = gu$lambda)
  if (!isTRUE(gu$available)) gu_out$message_fr <- gu$message_fr

  # Persistance dans le contexte (lue par ③ pour on_log, par ⑥ pour la reprise,
  # par l'étape Préparation pour pré-remplir la Transformation).
  ctx_set(sid, c("exploration", s, "transform_recommendation"),
          list(method = rec$method, lambda = rec$lambda,
               justification_fr = rec$justification_fr))

  clean_for_json(list(
    series = s, label = series_label(tr, s),
    buys_ballot = bb_out, guerrero = gu_out,
    recommendation = list(method = rec$method, lambda = rec$lambda,
                          justification_fr = rec$justification_fr)))
}

# ==============================================================================
# VOLET ③ — Décomposition
# ==============================================================================

#* Décomposition STL (ou tendance loess si non saisonnier). `on_log` par défaut =
#* true si la recommandation du volet ② est log/boxcox (affichage seulement).
#* Le remainder est stocké (cache) pour les volets ④ et ⑥.
#* @post /api/explore/decomposition
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .exp_guard(body, res); if (!is.null(g$err)) return(g$err)
  tr <- g$tr; sid <- g$sid; s <- g$series
  mode <- .exp_mode(body$theme)

  # La décomposition vient désormais AVANT le diagnostic de variance dans le
  # sous-parcours : au premier passage, aucune recommandation de transformation
  # n'existe encore. Le défaut est donc l'échelle d'origine, et non plus une
  # valeur dérivée d'un volet qui n'a pas encore été visité.
  rec_method <- ctx_get(sid)$exploration[[s]]$transform_recommendation$method
  default_log <- isTRUE(rec_method %in% c("log", "boxcox"))
  on_log <- if (is.null(body$on_log)) default_log else isTRUE(body$on_log)

  scheme <- body$scheme %||% "additive"
  if (!(scheme %in% c("additive", "multiplicative"))) scheme <- "additive"

  # λ du filtre de Hodrick-Prescott (cas sans saisonnalité). Réglable, borné pour
  # rester interprétable : au-delà, la « tendance » devient une droite et le cycle
  # absorbe tout.
  lambda <- suppressWarnings(as.numeric(body$lambda %||% NA))
  if (!is.finite(lambda) || lambda <= 0) lambda <- NULL
  else lambda <- min(max(lambda, 0.1), 1e7)

  dec <- get_decomp_cached(sid, tr, s, on_log, scheme = scheme, lambda = lambda)
  if (!is.null(dec$error)) {
    return(list(available = FALSE, message_fr = dec$error, seasonal = tr$seasonal))
  }

  w <- .exp_dim(body$width_in, 8); h <- .exp_dim(body$height_in, if (dec$seasonal) 6 else 4.5)
  msg <- if (!dec$seasonal) paste0(
    "Aucune composante saisonnière à extraire : la série est séparée en TENDANCE ",
    "et CYCLE (écart à la tendance). ", dec$method_fr %||% "") else NULL

  # Lecture comparative des deux schémas, AU CONDITIONNEL, journalisée pour que
  # la synthèse (volet ⑥) puisse la reprendre sans la recalculer.
  cmp <- tryCatch(decomp_scheme_compare(tr, s), error = function(e) list(available = FALSE))
  if (isTRUE(cmp$available)) {
    ctx_set(sid, c("exploration", s, "decomposition_scheme"),
            list(suggested = cmp$suggested, decisive = cmp$decisive,
                 var_rel_additive = cmp$var_rel_additive,
                 var_rel_multiplicative = cmp$var_rel_multiplicative,
                 message_fr = cmp$message_fr))
  }

  # Les clés absentes sont OMISES, jamais mises à NULL : le sérialiseur rend un
  # NULL R en objet vide `{}`, qui est « truthy » côté JavaScript. Un
  # `{message && <Alert>{message}</Alert>}` affichait alors un objet comme
  # enfant React et faisait tomber la page. Voir la même leçon en P3.
  out <- list(
    available = TRUE, svg = gg_render(plot_decomposition(dec, mode), w, h, mode = mode),
    width = w, height = h, seasonal = dec$seasonal, Ft = dec$Ft,
    on_log = dec$on_log, default_on_log = default_log,
    scheme = dec$scheme)
  # `Fs` est OMISE quand elle n'a pas d'objet, jamais envoyée à NA : le
  # sérialiseur rendrait `NA_real_` par la CHAÎNE "NA", et une jauge afficherait
  # « NA » comme si c'était une valeur. Même règle que pour message_fr plus bas.
  if (is.finite(dec$Fs)) out$Fs <- dec$Fs
  # Mode tendance & cycle : on remonte λ (et son défaut) pour que l'interface
  # puisse le régler en connaissant le point de départ.
  if (isTRUE(dec$trend_cycle)) {
    out$trend_cycle <- TRUE
    out$lambda <- dec$lambda
    out$lambda_default <- dec$lambda_default
    out$method_fr <- dec$method_fr
  }
  if (!is.null(msg)) out$message_fr <- msg
  if (!is.null(dec$scheme_refused_fr)) out$scheme_refused_fr <- dec$scheme_refused_fr
  if (isTRUE(cmp$available)) {
    out$comparison <- list(suggested = cmp$suggested, decisive = cmp$decisive,
                           message_fr = cmp$message_fr)
  }
  clean_for_json(out)
}

# ==============================================================================
# VOLET ④ — Saisonnalité (existence + nature)
# ==============================================================================

#* Existence de la saisonnalité : profil saisonnier moyen (boîtes détrendées +
#* moyennes) + test de Kruskal-Wallis sur les valeurs détrendées par période.
#* Écrit context.exploration[series].seasonality_exists.
#* @post /api/explore/seasonality-existence
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .exp_guard(body, res); if (!is.null(g$err)) return(g$err)
  tr <- g$tr; sid <- g$sid; s <- g$series
  if (!tr$seasonal) {
    return(list(available = FALSE, seasonal = FALSE,
      message_fr = "Série sans fréquence saisonnière (ou trop peu de cycles) : le volet Saisonnalité ne s'applique pas."))
  }
  mode <- .exp_mode(body$theme)
  rec_method <- ctx_get(sid)$exploration[[s]]$transform_recommendation$method
  on_log <- isTRUE(rec_method %in% c("log", "boxcox"))

  se <- seasonality_existence(sid, tr, s, on_log = on_log)
  if (!isTRUE(se$available)) return(list(available = FALSE, message_fr = se$message_fr))

  labels <- cycle_labels_for(tr$freq, tr$period)
  w <- .exp_dim(body$width_in, 6); h <- .exp_dim(body$height_in, 3.6)
  svg <- gg_render(plot_seasonal_profile(se$df_profile, labels, mode), w, h, mode = mode)

  verdict_fr <- if (isTRUE(se$exists))
    sprintf("H0 rejetée (p = %.3g) : au moins une période diffère systématiquement des autres : saisonnalité présente.", se$p_value)
  else
    sprintf("H0 non rejetée (p = %.3g) : les distributions des périodes ne diffèrent pas significativement : pas de saisonnalité détectée.", se$p_value)

  ctx_set(sid, c("exploration", s, "seasonality_exists"),
          list(value = se$exists, p_value = se$p_value))

  clean_for_json(list(
    available = TRUE, svg = svg, width = w, height = h,
    H = se$H, ddl = se$ddl, p_value = se$p_value, exists = se$exists,
    on_log = se$on_log, verdict_fr = verdict_fr,
    h0_fr = "Les distributions des périodes du cycle sont identiques (pas de saisonnalité).",
    h1_fr = "Au moins une période du cycle diffère des autres."))
}

#* Nature de la saisonnalité : graphique saisonnier superposé (une courbe/année)
#* + lecture additive/multiplicative + cohérence avec le volet ②.
#* Écrit context.exploration[series].seasonality_nature.
#* @post /api/explore/seasonality-nature
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .exp_guard(body, res); if (!is.null(g$err)) return(g$err)
  tr <- g$tr; sid <- g$sid; s <- g$series
  if (!tr$seasonal) {
    return(list(available = FALSE, seasonal = FALSE,
      message_fr = "Série sans fréquence saisonnière : la nature de la saisonnalité ne s'applique pas."))
  }
  mode <- .exp_mode(body$theme)

  v <- series_vector(tr, s)
  cyc <- cycle_positions(tr)
  year <- as.integer(format(tr$dates, "%Y"))
  df <- data.frame(cycle = cyc, value = v, year = year, stringsAsFactors = FALSE)
  labels <- cycle_labels_for(tr$freq, tr$period)
  w <- .exp_dim(body$width_in, 6); h <- .exp_dim(body$height_in, 3.6)
  svg <- gg_render(plot_seasonal_spaghetti(df, labels, mode), w, h, mode = mode)

  nat <- seasonality_nature(tr, s)
  if (!isTRUE(nat$available)) {
    return(clean_for_json(list(available = TRUE, svg = svg, width = w, height = h,
                               nature_available = FALSE, nature_message_fr = nat$message_fr)))
  }

  # Cohérence avec la recommandation du volet ②.
  rec_method <- ctx_get(sid)$exploration[[s]]$transform_recommendation$method
  coherent <- TRUE; coherence_fr <- NULL
  if (!is.null(rec_method)) {
    mult <- identical(nat$nature, "multiplicative")
    reco_transform <- rec_method %in% c("log", "boxcox")
    if (mult && !reco_transform) {
      coherent <- FALSE
      coherence_fr <- paste0("Incohérence apparente : le graphique saisonnier suggère une saisonnalité ",
        "MULTIPLICATIVE (l'amplitude grandit avec le niveau), alors que le diagnostic de variance ne ",
        "recommande AUCUNE transformation. Ces deux lectures devraient se confirmer : réexaminez les ",
        "deux graphiques avant de conclure.")
    } else if (!mult && reco_transform) {
      coherent <- FALSE
      coherence_fr <- paste0("Incohérence apparente : le graphique saisonnier suggère une saisonnalité ",
        "ADDITIVE (amplitude stable), alors que le diagnostic de variance recommande une transformation ",
        "(log/Box-Cox). Ces deux lectures devraient se confirmer : réexaminez les deux graphiques.")
    }
  }

  nature_fr <- if (identical(nat$nature, "multiplicative"))
    sprintf("Saisonnalité MULTIPLICATIVE : l'amplitude du motif grandit avec le niveau (pente amplitude~niveau = %.3g, p = %.3f). Un passage en logarithme la rendrait additive.",
            nat$slope, nat$slope_p)
  else
    sprintf("Saisonnalité ADDITIVE : l'amplitude du motif reste stable quel que soit le niveau (pente amplitude~niveau = %.3g, p = %.3f).",
            nat$slope, nat$slope_p)

  ctx_set(sid, c("exploration", s, "seasonality_nature"),
          list(nature = nat$nature, slope = nat$slope, slope_p = nat$slope_p))

  clean_for_json(list(
    available = TRUE, svg = svg, width = w, height = h,
    nature_available = TRUE, nature = nat$nature, nature_fr = nature_fr,
    slope = nat$slope, slope_p = nat$slope_p, low_confidence = nat$low_confidence,
    coherent = coherent, coherence_fr = coherence_fr))
}

# ==============================================================================
# VOLET ⑤ — Autocorrélations descriptives
# ==============================================================================

#* ACF et PACF côte à côte + annotations automatiques + readings_fr.
#* @post /api/explore/acf-pacf
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .exp_guard(body, res); if (!is.null(g$err)) return(g$err)
  tr <- g$tr; sid <- g$sid; s <- g$series
  mode <- .exp_mode(body$theme)

  v <- fill_internal_na(series_vector(tr, s))
  v <- v[is.finite(v)]
  n <- length(v)
  if (n < 4) return(list(available = FALSE, message_fr = "Trop peu d'observations pour estimer l'autocorrélation."))

  default_lag <- min(floor(10 * log10(n)), 3 * tr$period)
  lag_max <- suppressWarnings(as.integer(body$lag_max %||% default_lag))
  if (is.na(lag_max) || lag_max < 1) lag_max <- default_lag
  lag_max <- min(lag_max, n - 1)

  a <- stats::acf(v, lag.max = lag_max, plot = FALSE)
  pa <- stats::pacf(v, lag.max = lag_max, plot = FALSE)
  acf_lags <- as.integer(a$lag[-1]); acf_vals <- as.numeric(a$acf[-1])
  df <- rbind(
    data.frame(lag = acf_lags, value = acf_vals, type = "ACF"),
    data.frame(lag = as.integer(pa$lag), value = as.numeric(pa$acf), type = "PACF")
  )
  ci <- stats::qnorm(0.975) / sqrt(n)

  acf_by_lag <- as.list(stats::setNames(acf_vals, as.character(acf_lags)))
  readings <- acf_readings(acf_by_lag, lag_max, ci, tr)

  # DEUX graphiques distincts, et plus aucune annotation dessinée dedans : les
  # constats sont rendus sous les graphiques, dans le flux de la page
  # (readings_fr, déjà consommé par le frontend).
  w <- .exp_dim(body$width_in, 8); h <- .exp_dim(body$height_in, 3.4)
  d_acf <- df[df$type == "ACF", c("lag", "value")]
  d_pacf <- df[df$type == "PACF", c("lag", "value")]
  per <- if (isTRUE(tr$seasonal)) tr$period else NULL

  ctx_set(sid, c("exploration", s, "acf_readings"), as.list(readings))

  clean_for_json(list(
    available = TRUE,
    svg_acf = gg_render(plot_correlogram(d_acf, ci, mode, "ACF", per), w, h, mode = mode),
    svg_pacf = gg_render(plot_correlogram(d_pacf, ci, mode, "PACF", per), w, h, mode = mode),
    width = w, height = h, lag_max = lag_max, ci = ci, period = per,
    readings_fr = as.list(readings)))
}

# ==============================================================================
# VOLET ⑥ — Synthèse & anomalies (candidats)
# ==============================================================================

#* Balayage LÉGER par série : manquants + atypiques candidats (résidu STL) +
#* ruptures candidates (supF) + reprise des verdicts ②→⑤. Aucun traitement.
#* Écrit context.anomalies.scan. Marque l'exploration visitée.
#* @post /api/explore/scan-anomalies
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .exp_guard(body, res, need_series = FALSE); if (!is.null(g$err)) return(g$err)
  tr <- g$tr; sid <- g$sid

  series <- as.character(body$series %||% names(tr$values))
  series <- series[series %in% names(tr$values)]
  if (length(series) == 0) series <- names(tr$values)

  expl_ctx <- ctx_get(sid)$exploration %||% list()
  results <- lapply(series, function(s) scan_one_series(sid, tr, s, expl_ctx))
  total <- sum(vapply(results, function(r) r$n_findings, integer(1)))

  scan_record <- list(
    at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S"),
    n_series = length(series), n_findings = total,
    per_series = lapply(results, function(r) {
      list(series = r$series, label = r$label, n_findings = r$n_findings,
           types = unique(vapply(r$findings, function(f) f$type, character(1))))
    })
  )
  ctx_set(sid, c("anomalies", "scan"), scan_record)
  ctx_mark_visited(sid, "explore")

  clean_for_json(list(results = results, n_findings_total = total,
                      n_series = length(series), journey = journey_states(sid)))
}

#* Synthèse des diagnostics des volets ②→⑤, série par série, AU CONDITIONNEL.
#* Ne recalcule rien : reprend ce que chaque volet a écrit dans le contexte.
#* Un volet non visité n'invente pas de conclusion, il est listé comme manquant.
#* @post /api/explore/synthesis
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .exp_guard(body, res, need_series = FALSE); if (!is.null(g$err)) return(g$err)
  tr <- g$tr; sid <- g$sid

  series <- as.character(body$series %||% names(tr$values))
  series <- series[series %in% names(tr$values)]
  if (length(series) == 0) series <- names(tr$values)

  out <- lapply(series, function(s) explore_synthesis(sid, tr, s))
  clean_for_json(list(series = out, n_series = length(out)))
}

#* Marque l'exploration comme réalisée (déverrouille la Préparation).
#* @post /api/explore/complete
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .exp_guard(body, res, need_series = FALSE); if (!is.null(g$err)) return(g$err)
  sid <- g$sid
  ctx_mark_visited(sid, "explore")
  ctx_log_decision(sid, "explore", "Exploration terminée : passage à la préparation.")
  clean_for_json(list(ok = TRUE, journey = journey_states(sid)))
}

#* Co-mouvement de plusieurs séries (base 100 commune) + couverture
#* @post /api/explore/co-movement
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .exp_guard(body, res, need_series = FALSE); if (!is.null(g$err)) return(g$err)
  tr <- g$tr
  mode <- .exp_mode(body$theme)
  w <- .exp_dim(body$width_in, 8); h <- .exp_dim(body$height_in, 3.8)

  sel <- as.character(body$series %||% names(tr$values))
  sel <- sel[sel %in% names(tr$values)]
  r <- mv_comovement(tr, sel)
  if (!isTRUE(r$available)) return(clean_for_json(r))

  clean_for_json(list(
    available = TRUE, base_date = r$base_date, coverage = r$coverage,
    n_common = r$n_common, n_total = r$n_total, series = r$series,
    message_fr = r$message_fr,
    svg = gg_render(plot_comovement(r$df, mode, freq = tr$freq), w, h, mode = mode),
    width = w, height = h))
}
