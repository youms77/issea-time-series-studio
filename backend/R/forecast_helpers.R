# ==============================================================================
# ISSEA Time Series Studio — Aides Prévision & Comparaison (P7 / TS-080)
# ------------------------------------------------------------------------------
# « Puis-je faire confiance à ces modèles, et que va-t-il se passer ? » — deux
# actions : évaluation sur le jeu de TEST réservé à l'import (figeante,
# irréversible) et prévision AU-DELÀ de l'échantillon disponible.
#
# Le cœur technique est l'INVERSION DES TRANSFORMATIONS : chaque famille de
# modèle est estimée sur une échelle différente (economietrics_helpers.R::
# econ_scale()) :
#   - stationnarisée (étape 4)      : ar, ma, arma, markov_switching
#   - préparée de niveau (étape 3)  : arima, sarima, auto_arima, reg_dynamique,
#                                     reg_tendance_dummies, ets/ses/holt/hw,
#                                     moyenne_mobile, espace_etat, VAR/VECM/ARDL,
#                                     Machine Learning (P6)
#   - rendements de la préparée     : arch/garch/egarch/tgarch/igarch
# Il faut donc, pour comparer sur l'échelle D'ORIGINE : (1) dé-stationnariser
# (annuler d/D ou re-ajouter la tendance, ou re-centrer) si la famille est sur
# l'échelle stationnarisée, (2) toujours annuler la transformation log/Box-Cox/
# racine de l'étape 3 (sp$transform[[série]]).
#
# Pour les modèles où la dé-stationnarisation externe (hors du modèle) ampute
# la propagation naturelle de l'incertitude (ar/ma/arma, markov_switching), on
# SIMULE (forecast::simulate.Arima / simulation markovienne maison) N
# trajectoires sur l'échelle stationnarisée, on les dé-stationnarise +
# dé-transforme UNE PAR UNE (opérations déterministes), puis on prend moyenne +
# quantiles empiriques — plus rigoureux qu'une simple somme des bornes.
#
# Dépendances sourcées avant (globalement) : session_store.R, context.R,
# serialization.R, gg_theme.R, import_helpers.R (%||%, FREQ_SEQ_BY),
# explore_helpers.R (fill_internal_na, cycle_positions), stationarity_helpers.R
# (stationarity_prepared, sp_vector, sp_label, stationary_get, detrend_series),
# econometrics_helpers.R (runs_get, econ_build_xreg, .tc), ml_helpers.R
# (ml_build_matrix, ml_forecast_row, ml_predict).
# ==============================================================================

# ==============================================================================
# GARDE COMMUNE & ACCÈS AU TEST RÉSERVÉ
# ==============================================================================

.fc_guard <- function(body, res) {
  sid <- body$sid
  if (is.null(sid) || !session_exists(sid)) {
    res$status <- 404
    return(list(err = list(error = TRUE,
      message_fr = "Session introuvable ou expirée. Importez de nouveau vos données.")))
  }
  sp <- stationarity_prepared(sid)
  if (is.null(sp)) {
    res$status <- 400
    return(list(err = list(error = TRUE,
      message_fr = "Aucune série préparée : terminez d'abord la Préparation puis la Stationnarisation avant la prévision.")))
  }
  list(sid = sid, sp = sp)
}

#' Horizon du test réservé à l'import (0 si aucun).
forecast_test_reserved <- function(sid) {
  split <- store_get(sid, "test_split")
  h <- suppressWarnings(as.integer(split$h %||% 0L))
  if (is.na(h) || h < 0L) 0L else h
}

#' Jeu de test à l'échelle D'ORIGINE (avant tout traitement P3/P4). NULL si
#' aucun test réservé ; `misaligned:TRUE` si la Préparation a changé le nombre
#' d'observations/la fréquence (ex. agrégation de calendrier) — comparaison
#' refusée proprement plutôt que silencieusement fausse.
forecast_test_set <- function(sid, sp) {
  h <- forecast_test_reserved(sid)
  if (h <= 0L) return(NULL)
  dates <- store_get(sid, "series_dates"); values <- store_get(sid, "series_values")
  freq0 <- store_get(sid, "series_freq")
  if (is.null(dates) || is.null(values)) return(NULL)
  n_total <- length(dates); n_train <- n_total - h
  if (n_train != length(sp$dates) || !identical(freq0, sp$freq)) {
    return(list(misaligned = TRUE, h = h))
  }
  list(misaligned = FALSE, h = h,
       test_dates = dates[(n_train + 1L):n_total],
       test_values = values[(n_train + 1L):n_total, , drop = FALSE])
}

#' Suite de dates futures (même fréquence) après `last_date`.
forecast_future_dates <- function(last_date, freq_code, h) {
  by <- FREQ_SEQ_BY[[freq_code]] %||% "month"
  as.Date(seq.Date(as.Date(last_date), by = by, length.out = h + 1L)[-1])
}

#' Plan de mise en stationnarité (étape 4) d'une série — NULL si absent.
.fc_transform_plan <- function(sid, s) {
  ctx <- ctx_get(sid)
  ctx$stationarity[[s]]$transform_plan
}

# ==============================================================================
# INVERSION DE LA TRANSFORMATION (étape 3 : log / racine / Box-Cox)
# ==============================================================================

#' Annule la transformation appliquée en tête de Préparation. `tr` = élément de
#' sp$transform[[série]] = {method, lambda, shift}. Monotone croissante dans
#' les trois cas (log/racine/Box-Cox) : appliquer directement aux bornes d'un
#' intervalle en préserve l'ordre.
invert_p3_transform <- function(x, tr) {
  method <- tr$method %||% "none"
  lambda <- suppressWarnings(as.numeric(tr$lambda %||% NA))
  shift <- suppressWarnings(as.numeric(tr$shift %||% NA)); if (!is.finite(shift)) shift <- 0
  if (identical(method, "log")) return(exp(x) - shift)
  if (identical(method, "sqrt")) return(pmax(x, 0)^2 - shift)
  if (identical(method, "boxcox")) return(as.numeric(forecast::InvBoxCox(x, lambda = lambda)) - shift)
  x
}

#' Ordonne deux bornes après une transformation (garde-fou défensif).
.fc_order_bounds <- function(a, b) list(lower = pmin(a, b), upper = pmax(a, b))

# ==============================================================================
# DÉ-STATIONNARISATION (annule l'étape 4 : différenciation OU détendage OU
# recentrage) — pour les familles estimées sur l'échelle stationnarisée.
# ==============================================================================

#' Inverse UNE couche de différenciation : `parent_series` = échelle AVANT
#' cette différenciation (vraies valeurs, in-sample) ; `future_diffed` =
#' prévision de la couche différenciée, h pas APRÈS la fin de `parent_series`.
#' parent_future[j] = parent[(n_parent+j) - lag]  + future_diffed[j], où la
#' valeur de référence est RÉELLE si elle tombe dans l'échantillon, sinon
#' RECONSTRUITE (déjà calculée dans cette même boucle).
.fc_invert_diff_layer <- function(parent_series, lag, future_diffed) {
  h <- length(future_diffed); n_parent <- length(parent_series)
  out <- numeric(h)
  get_val <- function(idx) if (idx <= n_parent) parent_series[idx] else out[idx - n_parent]
  for (j in seq_len(h)) {
    idx_future <- n_parent + j
    out[j] <- get_val(idx_future - lag) + future_diffed[j]
  }
  out
}

#' Ré-intègre une prévision faite sur la série D fois différenciée
#' (saisonnière, retard = période) PUIS d fois différenciée (retard = 1) —
#' même ordre que difference_series() de stationarity_helpers.R, inversé.
#' Reconstruit la CHAÎNE complète des niveaux intermédiaires à partir de `v`
#' (déterministe, reproductible) puis inverse couche par couche, de la plus
#' différenciée vers `v`.
forecast_undiff <- function(v, period, d, D, forecast_stat) {
  chain <- list(list(series = v, lag = NA_integer_))
  cur <- v
  if (D > 0L && period >= 2L) for (i in seq_len(D)) {
    cur <- diff(cur, lag = period); chain[[length(chain) + 1L]] <- list(series = cur, lag = period)
  }
  if (d > 0L) for (i in seq_len(d)) {
    cur <- diff(cur); chain[[length(chain) + 1L]] <- list(series = cur, lag = 1L)
  }
  future <- forecast_stat
  if (length(chain) > 1L) {
    for (li in rev(seq(2L, length(chain)))) {
      future <- .fc_invert_diff_layer(chain[[li - 1L]]$series, chain[[li]]$lag, future)
    }
  }
  future
}

#' Reconstruit le `newdata` du détendage MCO (mêmes colonnes que
#' detrend_series(), même dénominateur de normalisation `n-1`) pour `h` pas
#' après la fin de la série préparée.
.fc_detrend_newdata <- function(sp, s, dt, h) {
  n <- length(fill_internal_na(sp_vector(sp, s)))
  s_norm <- (n + seq_len(h) - 1) / max(1L, n - 1L)
  nd <- data.frame(.row = seq_len(h))
  degree <- dt$degree
  for (p in seq_len(max(1L, degree))) nd[[paste0("s", p)]] <- s_norm^p
  for (b in dt$included_breaks) {
    k <- b$k
    if (is.null(k) || is.na(k)) next
    if (identical(b$kind, "trend")) nd[[paste0("brk_tr_", k)]] <- pmax(0, (n + seq_len(h)) - k)
    else nd[[paste0("brk_lv_", k)]] <- as.numeric((n + seq_len(h)) >= k)
  }
  if (isTRUE(dt$seasonal_dummies) && "season" %in% names(dt$fit$model)) {
    future_dates <- forecast_future_dates(utils::tail(sp$dates, 1), sp$freq, h)
    cyc_full <- cycle_positions(list(dates = c(sp$dates, future_dates), freq = sp$freq, period = sp$period))
    nd$season <- factor(utils::tail(cyc_full, h), levels = levels(dt$fit$model$season))
  }
  nd
}

#' Dé-stationnarise UNE trajectoire (`path_stat`, h pas sur l'échelle
#' stationnarisée) vers l'échelle PRÉPARÉE (étape 3), selon la méthode retenue
#' à l'étape 4 (diff / détendage / aucune = recentrage seul).
forecast_destationarize <- function(sid, sp, s, plan, path_stat) {
  method <- plan$method %||% "none"
  if (identical(method, "diff")) {
    v <- fill_internal_na(sp_vector(sp, s))
    return(forecast_undiff(v, sp$period %||% 1L, as.integer(plan$d %||% 0L), as.integer(plan$D %||% 0L), path_stat))
  }
  if (identical(method, "detrend")) {
    dt <- detrend_series(sp, s, degree = plan$degree %||% 1L, breaks = plan$included_breaks %||% list(),
                          seasonal_dummies = isTRUE(plan$seasonal_dummies))
    nd <- .fc_detrend_newdata(sp, s, dt, length(path_stat))
    trend_fc <- as.numeric(stats::predict(dt$fit, newdata = nd))
    return(trend_fc + path_stat)
  }
  v <- fill_internal_na(sp_vector(sp, s))
  mean(v, na.rm = TRUE) + path_stat
}

#' Dé-stationnarise PUIS annule la transformation de l'étape 3 — pipeline
#' complet pour UNE trajectoire (échelle stationnarisée -> échelle d'origine).
forecast_destationarize_then_transform <- function(sid, sp, s, plan, path_stat, tr) {
  invert_p3_transform(forecast_destationarize(sid, sp, s, plan, path_stat), tr)
}

# ==============================================================================
# FAMILLE ARIMA (ar, ma, arma, arima, sarima, auto_arima, reg_dynamique)
# ==============================================================================

#' ar/ma/arma : simulés (échelle stationnarisée, dé-stationnarisation externe à
#' propager). arima/sarima/auto_arima/reg_dynamique : forecast() directe (d/D
#' internes au modèle) — seule reste la transformation de l'étape 3.
forecast_arima_family <- function(sid, sp, rec, dates) {
  model_id <- rec$model_id; s <- rec$series[1]; fit <- rec$object; h <- length(dates)
  needs_destat <- model_id %in% c("ar", "ma", "arma")
  tr <- sp$transform[[s]] %||% list(method = "none")

  dates_base <- if (needs_destat) (stationary_get(sid, s)$dates %||% sp$dates) else sp$dates
  xr <- econ_build_xreg(sid, s, c(dates_base, dates), rec$meta$xreg$ids %||% character(0))
  future_xreg <- if (!is.null(xr$matrix)) utils::tail(xr$matrix, h) else NULL

  if (needs_destat) {
    plan <- .fc_transform_plan(sid, s)
    if (is.null(plan)) return(list(available = FALSE, message_fr = sprintf(
      "Le plan de mise en stationnarité de « %s » est introuvable : repassez par la Stationnarisation.", sp_label(sp, s))))
    n_sims <- 400L
    orig_mat <- matrix(NA_real_, nrow = h, ncol = n_sims)
    for (i in seq_len(n_sims)) {
      sim <- tryCatch(as.numeric(stats::simulate(fit, nsim = h, future = TRUE, xreg = future_xreg)),
                       error = function(e) rep(NA_real_, h))
      orig_mat[, i] <- forecast_destationarize_then_transform(sid, sp, s, plan, sim, tr)
    }
    mean_fc <- rowMeans(orig_mat, na.rm = TRUE)
    qrow <- function(pr) apply(orig_mat, 1, stats::quantile, probs = pr, na.rm = TRUE, names = FALSE)
    b80 <- .fc_order_bounds(qrow(0.10), qrow(0.90)); b95 <- .fc_order_bounds(qrow(0.025), qrow(0.975))
    detail <- sprintf(
      "Simulation (%d trajectoires) sur la série stationnarisée (étape 4, méthode « %s »), ré-intégration/dé-tendance déterministe par trajectoire, puis inversion de la transformation « %s » (étape 3).",
      n_sims, plan$method %||% "none", tr$method %||% "none")
  } else {
    fc <- forecast::forecast(fit, h = h, xreg = future_xreg, level = c(80, 95))
    to_orig <- function(x) invert_p3_transform(x, tr)
    mean_fc <- to_orig(as.numeric(fc$mean))
    b80 <- .fc_order_bounds(to_orig(as.numeric(fc$lower[, "80%"])), to_orig(as.numeric(fc$upper[, "80%"])))
    b95 <- .fc_order_bounds(to_orig(as.numeric(fc$lower[, "95%"])), to_orig(as.numeric(fc$upper[, "95%"])))
    detail <- sprintf(
      "Prévision directe (forecast::forecast) : la différenciation d/D est interne au modèle ; inversion de la transformation « %s » (étape 3) pour revenir à l'échelle d'origine.",
      tr$method %||% "none")
  }
  list(available = TRUE, series = s, dates = dates,
    per_series = stats::setNames(list(list(mean = mean_fc,
      lower = list(`80` = b80$lower, `95` = b95$lower),
      upper = list(`80` = b80$upper, `95` = b95$upper))), s),
    detail_fr = detail,
    warnings_fr = if (length(xr$dropped) > 0)
      sprintf("%d indicatrice(s) hors fenêtre écartée(s) pour la prévision.", length(xr$dropped)) else character(0),
    note_fr = rec$meta$note_fr %||% "")
}

# ==============================================================================
# RÉGRESSION TENDANCE + DUMMIES (reg_tendance_dummies)
# ==============================================================================

forecast_regdummies <- function(sid, sp, rec, dates) {
  s <- rec$series[1]; fit <- rec$object; h <- length(dates)
  n <- length(fill_internal_na(sp_vector(sp, s)))
  tnorm_future <- (n + seq_len(h) - 1) / max(1L, n - 1L)
  deg <- rec$meta$extras$degree %||% 1L
  nd <- data.frame(.row = seq_len(h))
  for (k in seq_len(deg)) nd[[paste0("t", k)]] <- tnorm_future^k
  if ("saison" %in% names(fit$model)) {
    cyc_full <- cycle_positions(list(dates = c(sp$dates, dates), freq = sp$freq, period = sp$period))
    nd$saison <- factor(utils::tail(cyc_full, h), levels = levels(fit$model$saison))
  }
  xr <- econ_build_xreg(sid, s, c(sp$dates, dates), rec$meta$xreg$ids %||% character(0))
  if (!is.null(xr$matrix)) {
    fut_xr <- utils::tail(xr$matrix, h)
    for (j in seq_len(ncol(fut_xr))) nd[[colnames(fut_xr)[j]]] <- fut_xr[, j]
  }
  pr80 <- as.data.frame(stats::predict(fit, newdata = nd, interval = "prediction", level = 0.80))
  pr95 <- as.data.frame(stats::predict(fit, newdata = nd, interval = "prediction", level = 0.95))
  tr <- sp$transform[[s]] %||% list(method = "none")
  to_orig <- function(x) invert_p3_transform(x, tr)
  list(available = TRUE, series = s, dates = dates,
    per_series = stats::setNames(list(list(
      mean = to_orig(pr80$fit),
      lower = list(`80` = to_orig(pr80$lwr), `95` = to_orig(pr95$lwr)),
      upper = list(`80` = to_orig(pr80$upr), `95` = to_orig(pr95$upr)))), s),
    detail_fr = sprintf(
      "Prévision de la régression MCO (tendance degré %d%s) ; intervalles de PRÉVISION ; inversion de la transformation « %s ».",
      deg, if ("saison" %in% names(fit$model)) " + saisonnier" else "", tr$method %||% "none"),
    warnings_fr = character(0), note_fr = rec$meta$note_fr %||% "")
}

# ==============================================================================
# LISSAGE EXPONENTIEL (ses, holt, holt_winters, ets)
# ==============================================================================

forecast_ets_family <- function(sid, sp, rec, dates) {
  s <- rec$series[1]; fit <- rec$object; h <- length(dates)
  fc <- forecast::forecast(fit, h = h, level = c(80, 95))
  tr <- sp$transform[[s]] %||% list(method = "none")
  to_orig <- function(x) invert_p3_transform(x, tr)
  list(available = TRUE, series = s, dates = dates,
    per_series = stats::setNames(list(list(
      mean = to_orig(as.numeric(fc$mean)),
      lower = list(`80` = to_orig(as.numeric(fc$lower[, "80%"])), `95` = to_orig(as.numeric(fc$lower[, "95%"]))),
      upper = list(`80` = to_orig(as.numeric(fc$upper[, "80%"])), `95` = to_orig(as.numeric(fc$upper[, "95%"]))))), s),
    detail_fr = sprintf("Prévision native du lissage exponentiel (forecast::forecast) ; inversion de la transformation « %s ».", tr$method %||% "none"),
    warnings_fr = character(0), note_fr = rec$meta$note_fr %||% "")
}

# ==============================================================================
# PROPHET
# ==============================================================================

#' Prophet prévoit sur des DATES, pas sur un horizon : on lui donne donc
#' directement le calendrier demandé plutôt que de passer par
#' `make_future_dataframe()`, qui suppose un pas régulier déduit de l'historique.
#' Les dates du test viennent du découpage figé à l'import : elles font foi.
#'
#' L'objet a été estimé avec `interval.width = 0.95` ; `yhat_lower`/`yhat_upper`
#' donnent donc le 95 %. Prophet ne rend qu'UN niveau à la fois, et le ré-estimer
#' pour obtenir le 80 % coûterait une seconde optimisation complète : le 80 % est
#' donc déduit par mise à l'échelle gaussienne de la demi-largeur du 95 %, ce que
#' la note de prévision dit explicitement.
forecast_prophet <- function(sid, sp, rec, dates) {
  s <- rec$series[1]; fit <- rec$object
  future <- data.frame(ds = as.Date(dates))
  fc <- prophet::predict.prophet(fit, future)
  mean_v <- as.numeric(fc$yhat)
  lo95 <- as.numeric(fc$yhat_lower); up95 <- as.numeric(fc$yhat_upper)
  ratio <- stats::qnorm(0.90) / stats::qnorm(0.975)
  lo80 <- mean_v - ratio * (mean_v - lo95)
  up80 <- mean_v + ratio * (up95 - mean_v)
  tr <- sp$transform[[s]] %||% list(method = "none")
  to_orig <- function(x) invert_p3_transform(x, tr)
  list(available = TRUE, series = s, dates = dates,
    per_series = stats::setNames(list(list(
      mean = to_orig(mean_v),
      lower = list(`80` = to_orig(lo80), `95` = to_orig(lo95)),
      upper = list(`80` = to_orig(up80), `95` = to_orig(up95)))), s),
    detail_fr = sprintf("Prévision Prophet sur les dates du test ; intervalle à 95 %% natif (simulation a posteriori), 80 %% déduit par mise à l'échelle gaussienne ; inversion de la transformation « %s ».",
                        tr$method %||% "none"),
    warnings_fr = character(0), note_fr = rec$meta$note_fr %||% "")
}

# ==============================================================================
# VOLATILITÉ (arch, garch, egarch, tgarch, igarch)
# ==============================================================================

#' Rendements -> niveau : cumul des rendements moyens depuis la dernière valeur
#' connue (échelle préparée), intervalles par approximation gaussienne
#' cumulative (racine du temps) — la loi exacte d'une somme de rendements
#' GARCH n'a pas de forme close. sigma (volatilité) renvoyée TELLE QUELLE (pas
#' de sens à l'inverser : c'est l'objet même du panneau volatilité).
forecast_garch <- function(sid, sp, rec, dates) {
  s <- rec$series[1]; fit <- rec$object; h <- length(dates)
  fc <- rugarch::ugarchforecast(fit, n.ahead = h)
  mu <- as.numeric(rugarch::fitted(fc)); sig <- as.numeric(rugarch::sigma(fc))
  is_log <- grepl("Δlog", rec$meta$scale_fr %||% "")
  v <- fill_internal_na(sp_vector(sp, s)); last_level <- utils::tail(v, 1)
  cum_mu <- cumsum(mu); se_cum <- sqrt(cumsum(sig^2))
  z80 <- stats::qnorm(0.90); z95 <- stats::qnorm(0.975)
  if (is_log) {
    mean_level <- last_level * exp(cum_mu)
    lower80 <- last_level * exp(cum_mu - z80 * se_cum); upper80 <- last_level * exp(cum_mu + z80 * se_cum)
    lower95 <- last_level * exp(cum_mu - z95 * se_cum); upper95 <- last_level * exp(cum_mu + z95 * se_cum)
  } else {
    mean_level <- last_level + cum_mu
    lower80 <- last_level + cum_mu - z80 * se_cum; upper80 <- last_level + cum_mu + z80 * se_cum
    lower95 <- last_level + cum_mu - z95 * se_cum; upper95 <- last_level + cum_mu + z95 * se_cum
  }
  tr <- sp$transform[[s]] %||% list(method = "none")
  to_orig <- function(x) invert_p3_transform(x, tr)
  b80 <- .fc_order_bounds(to_orig(lower80), to_orig(upper80))
  b95 <- .fc_order_bounds(to_orig(lower95), to_orig(upper95))
  list(available = TRUE, series = s, dates = dates,
    per_series = stats::setNames(list(list(mean = to_orig(mean_level),
      lower = list(`80` = b80$lower, `95` = b95$lower),
      upper = list(`80` = b80$upper, `95` = b95$upper))), s),
    sigma = sig,
    detail_fr = sprintf(
      "Rendements (%s) cumulés depuis la dernière valeur connue, intervalles de NIVEAU par approximation gaussienne cumulative ; inversion de la transformation « %s » (étape 3).",
      if (is_log) "log-différences" else "différences", tr$method %||% "none"),
    warnings_fr = "Intervalles de niveau approximatifs (pas de forme close pour la somme de rendements GARCH) ; la volatilité (sigma) est en revanche le résultat natif et exact du modèle.",
    note_fr = rec$meta$note_fr %||% "")
}

# ==============================================================================
# MULTIVARIÉ : VAR, VECM, ARDL/ECM
# ==============================================================================

#' Applique un `scenario` (valeurs futures imposées, {série: [h valeurs]}) en
#' ÉCRASANT la moyenne/les bornes déjà calculées — approximation simple
#' (pont-substitution) : les AUTRES équations ne sont pas ré-estimées
#' conditionnellement à ce chemin imposé.
.fc_apply_scenario <- function(per_series, scenario, h) {
  if (is.null(scenario) || length(scenario) == 0) return(per_series)
  for (snm in names(scenario)) {
    if (!(snm %in% names(per_series))) next
    vals <- suppressWarnings(as.numeric(scenario[[snm]]))
    if (length(vals) != h || anyNA(vals)) next
    per_series[[snm]]$mean <- vals
    per_series[[snm]]$lower <- lapply(per_series[[snm]]$lower, function(x) vals)
    per_series[[snm]]$upper <- lapply(per_series[[snm]]$upper, function(x) vals)
  }
  per_series
}

forecast_var <- function(sid, sp, rec, dates, scenario = NULL) {
  fit <- rec$object; h <- length(dates); series_list <- rec$series
  diff_ord <- as.integer(rec$meta$extras$diff %||% 0L)
  cn <- make.names(series_list, unique = TRUE)
  per_series <- list()
  for (lev in c(0.80, 0.95)) {
    pr <- tryCatch(stats::predict(fit, n.ahead = h, ci = lev), error = function(e) NULL)
    if (is.null(pr)) return(list(available = FALSE, message_fr = "La prévision du VAR a échoué."))
    key <- as.character(round(lev * 100))
    for (j in seq_along(series_list)) {
      s <- series_list[j]; m <- pr$fcst[[cn[j]]]
      pt <- as.numeric(m[, "fcst"]); lo <- as.numeric(m[, "lower"]); up <- as.numeric(m[, "upper"])
      if (diff_ord > 0) {
        v <- fill_internal_na(sp_vector(sp, s))
        pt <- forecast_undiff(v, 1L, diff_ord, 0L, pt)
        lo <- forecast_undiff(v, 1L, diff_ord, 0L, lo)
        up <- forecast_undiff(v, 1L, diff_ord, 0L, up)
      }
      tr <- sp$transform[[s]] %||% list(method = "none")
      pt_o <- invert_p3_transform(pt, tr)
      b <- .fc_order_bounds(invert_p3_transform(lo, tr), invert_p3_transform(up, tr))
      if (is.null(per_series[[s]])) per_series[[s]] <- list(mean = pt_o, lower = list(), upper = list())
      per_series[[s]]$mean <- pt_o
      per_series[[s]]$lower[[key]] <- b$lower; per_series[[s]]$upper[[key]] <- b$upper
    }
  }
  per_series <- .fc_apply_scenario(per_series, scenario, h)
  list(available = TRUE, series = series_list, dates = dates, per_series = per_series,
    detail_fr = sprintf("Prévision jointe du VAR(%s)%s ; inversion par série (différenciation puis transformation de l'étape 3).",
      rec$meta$extras$p %||% "?", if (diff_ord > 0) sprintf(", ré-intégration (d=%d)", diff_ord) else ""),
    warnings_fr = c(
      if (!isTRUE(rec$meta$extras$stable)) "Le VAR estimé est instable (racine ≥ 1) : les prévisions à cet horizon peuvent diverger et sont peu fiables." else NULL,
      if (!is.null(scenario) && length(scenario) > 0) "Scénario appliqué par substitution simple (les autres équations ne sont pas ré-estimées conditionnellement)." else NULL),
    note_fr = rec$meta$note_fr %||% "")
}

forecast_vecm <- function(sid, sp, rec, dates, scenario = NULL) {
  jo <- rec$object$ca_jo; r <- as.integer(rec$meta$extras$rank %||% 1L)
  h <- length(dates); series_list <- rec$series
  v2v <- tryCatch(vars::vec2var(jo, r = r), error = function(e) e)
  if (inherits(v2v, "error")) return(list(available = FALSE, message_fr = sprintf(
    "La reconstruction VAR du VECM a échoué : %s", conditionMessage(v2v))))
  cn <- make.names(series_list, unique = TRUE)
  per_series <- list()
  for (lev in c(0.80, 0.95)) {
    pr <- tryCatch(stats::predict(v2v, n.ahead = h, ci = lev), error = function(e) NULL)
    if (is.null(pr)) return(list(available = FALSE, message_fr = "La prévision du VECM a échoué."))
    key <- as.character(round(lev * 100))
    for (j in seq_along(series_list)) {
      s <- series_list[j]; m <- pr$fcst[[cn[j]]]
      pt <- as.numeric(m[, "fcst"]); lo <- as.numeric(m[, "lower"]); up <- as.numeric(m[, "upper"])
      tr <- sp$transform[[s]] %||% list(method = "none")
      pt_o <- invert_p3_transform(pt, tr)
      b <- .fc_order_bounds(invert_p3_transform(lo, tr), invert_p3_transform(up, tr))
      if (is.null(per_series[[s]])) per_series[[s]] <- list(mean = pt_o, lower = list(), upper = list())
      per_series[[s]]$mean <- pt_o
      per_series[[s]]$lower[[key]] <- b$lower; per_series[[s]]$upper[[key]] <- b$upper
    }
  }
  per_series <- .fc_apply_scenario(per_series, scenario, h)
  list(available = TRUE, series = series_list, dates = dates, per_series = per_series,
    detail_fr = sprintf("VAR de niveau reconstruit du VECM (vars::vec2var, rang r=%d) ; prévision jointe directement au niveau ; inversion de la transformation par série.", r),
    warnings_fr = if (!is.null(scenario) && length(scenario) > 0)
      "Scénario appliqué par substitution simple (les autres équations ne sont pas ré-estimées conditionnellement)." else character(0),
    note_fr = rec$meta$note_fr %||% "")
}

#' ARDL/ECM : dynlm ne fournit pas de prévision multi-pas native (son
#' predict() échoue sur newdata étendu avec des termes L(d(.),1:p)) —
#' reconstruction récursive MANUELLE à partir des coefficients estimés,
#' régresseur(s) gelé(s) à la dernière valeur connue (ou scénario). Pas
#' d'intervalle (propagation d'incertitude non implémentée pour cette forme).
forecast_ardl <- function(sid, sp, rec, dates, scenario = NULL) {
  fit <- rec$object; h <- length(dates)
  series_list <- rec$series; dep <- series_list[1]; regs <- series_list[-1]
  p <- as.integer(rec$meta$extras$p %||% 1L); q <- as.integer(rec$meta$extras$q %||% 1L)
  cf <- stats::coef(fit)
  get_coef <- function(nm) if (nm %in% names(cf)) unname(cf[[nm]]) else 0

  y_lvl_ext <- fill_internal_na(sp_vector(sp, dep))
  y_diff_ext <- diff(y_lvl_ext)
  reg_lvl_ext <- stats::setNames(lapply(regs, function(r) fill_internal_na(sp_vector(sp, r))), regs)
  reg_diff_ext <- stats::setNames(lapply(reg_lvl_ext, diff), regs)
  reg_future <- stats::setNames(lapply(regs, function(r) {
    if (!is.null(scenario) && !is.null(scenario[[r]]) && length(scenario[[r]]) == h) as.numeric(scenario[[r]])
    else rep(utils::tail(reg_lvl_ext[[r]], 1), h)
  }), regs)

  preds_lvl <- numeric(h)
  for (j in seq_len(h)) {
    reg_lvl_prev <- stats::setNames(lapply(regs, function(r) utils::tail(reg_lvl_ext[[r]], 1)), regs)
    for (r in regs) {
      new_r <- reg_future[[r]][j]
      reg_diff_ext[[r]] <- c(reg_diff_ext[[r]], new_r - reg_lvl_prev[[r]])
      reg_lvl_ext[[r]] <- c(reg_lvl_ext[[r]], new_r)
    }
    lin <- get_coef("(Intercept)")
    for (lag in seq_len(p)) lin <- lin + get_coef(sprintf("L(d(%s), 1:%d)%d", dep, p, lag)) * utils::tail(y_diff_ext, lag)[1]
    for (r in regs) for (lag in 0:q) {
      val <- if (lag == 0) utils::tail(reg_diff_ext[[r]], 1) else utils::tail(reg_diff_ext[[r]], lag + 1)[1]
      lin <- lin + get_coef(sprintf("L(d(%s), 0:%d)%d", r, q, lag)) * val
    }
    lin <- lin + get_coef(sprintf("L(%s, 1)", dep)) * utils::tail(y_lvl_ext, 1)
    for (r in regs) lin <- lin + get_coef(sprintf("L(%s, 1)", r)) * reg_lvl_prev[[r]]

    new_y <- utils::tail(y_lvl_ext, 1) + lin
    preds_lvl[j] <- new_y
    y_diff_ext <- c(y_diff_ext, lin); y_lvl_ext <- c(y_lvl_ext, new_y)
  }
  tr <- sp$transform[[dep]] %||% list(method = "none")
  list(available = TRUE, series = dep, dates = dates,
    per_series = stats::setNames(list(list(mean = invert_p3_transform(preds_lvl, tr), lower = list(), upper = list())), dep),
    detail_fr = sprintf("Reconstruction récursive manuelle à partir des coefficients ECM ; régresseur(s) %s ; inversion de la transformation « %s ».",
      if (!is.null(scenario) && length(scenario) > 0) "fixé(s) par le scénario" else "gelé(s) à la dernière valeur connue",
      tr$method %||% "none"),
    warnings_fr = "Pas d'intervalle de prévision pour ce modèle (forme ECM à retards distribués) : lecture du point central uniquement.",
    note_fr = rec$meta$note_fr %||% "")
}

# ==============================================================================
# MARKOV-SWITCHING (simulation : régimes tirés dans la matrice de transition)
# ==============================================================================

forecast_markov <- function(sid, sp, rec, dates) {
  s <- rec$series[1]; mod <- rec$object; h <- length(dates)
  k <- as.integer(rec$meta$extras$k %||% 2L)
  coef_mat <- mod@Coef
  trans <- mod@transMat
  sds <- as.numeric(mod@std); if (length(sds) < k) sds <- rep(sds[1], k)
  smo <- mod@Fit@smoProb
  p0 <- as.numeric(smo[nrow(smo), ]); p0 <- p0 / sum(p0)
  p1 <- as.numeric(trans %*% matrix(p0, ncol = 1))

  plan <- .fc_transform_plan(sid, s)
  if (is.null(plan)) return(list(available = FALSE, message_fr = sprintf(
    "Le plan de mise en stationnarité de « %s » est introuvable : repassez par la Stationnarisation.", sp_label(sp, s))))
  tr <- sp$transform[[s]] %||% list(method = "none")

  y_seed <- as.numeric(rec$meta$observed)
  ar_cols <- grep("^y_[0-9]+$", colnames(coef_mat), value = TRUE)
  if (length(ar_cols) > 0) ar_cols <- ar_cols[order(as.integer(sub("^y_", "", ar_cols)))]

  n_sims <- 400L
  orig_mat <- matrix(NA_real_, nrow = h, ncol = n_sims)
  for (i in seq_len(n_sims)) {
    y_hist <- y_seed
    regime <- sample.int(k, 1, prob = p1)
    path <- numeric(h)
    for (j in seq_len(h)) {
      if (j > 1) regime <- sample.int(k, 1, prob = trans[, regime])
      mu <- coef_mat[regime, "(Intercept)"]
      for (lag in seq_along(ar_cols)) mu <- mu + coef_mat[regime, ar_cols[lag]] * utils::tail(y_hist, lag)[1]
      val <- mu + stats::rnorm(1, sd = sds[min(regime, length(sds))])
      path[j] <- val; y_hist <- c(y_hist, val)
    }
    orig_mat[, i] <- forecast_destationarize_then_transform(sid, sp, s, plan, path, tr)
  }
  mean_fc <- rowMeans(orig_mat, na.rm = TRUE)
  qrow <- function(pr) apply(orig_mat, 1, stats::quantile, probs = pr, na.rm = TRUE, names = FALSE)
  b80 <- .fc_order_bounds(qrow(0.10), qrow(0.90)); b95 <- .fc_order_bounds(qrow(0.025), qrow(0.975))
  list(available = TRUE, series = s, dates = dates,
    per_series = stats::setNames(list(list(mean = mean_fc,
      lower = list(`80` = b80$lower, `95` = b95$lower),
      upper = list(`80` = b80$upper, `95` = b95$upper))), s),
    detail_fr = sprintf("Simulation markovienne (%d trajectoires, %d régimes, matrice de transition estimée), ré-intégration/dé-tendance et inversion de la transformation « %s ».", n_sims, k, tr$method %||% "none"),
    warnings_fr = character(0), note_fr = rec$meta$note_fr %||% "")
}

# ==============================================================================
# ESPACE-ÉTAT STRUCTUREL (KFAS)
# ==============================================================================

forecast_statespace <- function(sid, sp, rec, dates) {
  s <- rec$series[1]; obj <- rec$object; h <- length(dates)
  tr <- sp$transform[[s]] %||% list(method = "none")
  to_orig <- function(x) invert_p3_transform(x, tr)
  pr80 <- tryCatch(as.data.frame(stats::predict(obj$fit$model, n.ahead = h, interval = "prediction", level = 0.80)), error = function(e) e)
  pr95 <- tryCatch(as.data.frame(stats::predict(obj$fit$model, n.ahead = h, interval = "prediction", level = 0.95)), error = function(e) e)
  if (inherits(pr80, "error") || inherits(pr95, "error"))
    return(list(available = FALSE, message_fr = "La prévision du modèle espace-état a échoué (KFAS)."))
  list(available = TRUE, series = s, dates = dates,
    per_series = stats::setNames(list(list(
      mean = to_orig(pr80$fit),
      lower = list(`80` = to_orig(pr80$lwr), `95` = to_orig(pr95$lwr)),
      upper = list(`80` = to_orig(pr80$upr), `95` = to_orig(pr95$upr)))), s),
    detail_fr = sprintf("Prévision par filtre de Kalman (KFAS::predict, les composantes niveau/tendance/saison sont prolongées nativement) ; inversion de la transformation « %s ».", tr$method %||% "none"),
    warnings_fr = character(0), note_fr = rec$meta$note_fr %||% "")
}

# ==============================================================================
# MACHINE LEARNING (P6) — réutilise la ligne de features récursive
# ==============================================================================

#' Étend `full$det` (colonnes déterministes : calendrier/tendance/xreg) de `h`
#' lignes pour couvrir les dates futures — ml_forecast_row() lit `det` par
#' `target_idx`, qui dépasse la longueur du train à la prévision.
forecast_ml_extend_det <- function(sid, series1, full, h, future_dates) {
  n <- full$n_total; n_ext <- n + h
  dates_ext <- c(full$dates, future_dates)
  det <- data.frame(.idx = seq_len(n_ext))
  if (isTRUE(full$use_calendar)) {
    cyc <- cycle_positions(list(dates = dates_ext, freq = full$freq, period = full$period))
    ang <- 2 * pi * (cyc - 1) / full$period
    det$cal_sin <- sin(ang); det$cal_cos <- cos(ang)
  }
  if (isTRUE(full$use_trend)) det$trend <- seq_len(n_ext)
  xr <- econ_build_xreg(sid, series1, dates_ext, full$include_dummies)
  if (!is.null(xr$matrix)) for (j in seq_len(ncol(xr$matrix))) det[[colnames(xr$matrix)[j]]] <- xr$matrix[, j]
  for (j in seq_along(full$other_series)) {
    cn <- full$other_cols[j]
    raw <- full$other_raw[[full$other_series[j]]]
    det[[cn]] <- c(NA_real_, raw[-n], rep(utils::tail(raw, 1), h))
  }
  full2 <- full; full2$det <- det
  full2
}

#' Prévision récursive pas à pas depuis la fin du train (mêmes primitives que
#' la validation glissante de P6 : ml_forecast_row/ml_predict, jamais
#' réécrites). y_hist ne contient jamais de vraie valeur future.
forecast_ml_point_path <- function(full2, orig_idx, h, model_id, fitobj, feature_cols) {
  y_hist <- full2$y[seq_len(orig_idx)]
  preds <- numeric(h)
  for (j in seq_len(h)) {
    target_idx <- orig_idx + j
    row <- ml_forecast_row(full2, orig_idx, target_idx, y_hist)
    p <- suppressWarnings(ml_predict(model_id, fitobj, row, feature_cols))
    if (length(p) != 1L || !is.finite(p)) p <- utils::tail(y_hist, 1)
    preds[j] <- p
    y_hist <- c(y_hist, p)
  }
  preds
}

#' Intervalles ML : pas de formule analytique — écart-type EMPIRIQUE des
#' erreurs de la validation glissante (P6), par horizon, extrapolé (racine du
#' pas) au-delà de l'horizon couvert par la validation.
forecast_ml <- function(sid, sp, rec, dates) {
  s <- rec$series[1]; h <- length(dates)
  config <- rec$object$config
  full <- ml_build_matrix(sid, sp, s, config)
  if (!is.null(full$error_fr)) return(list(available = FALSE, message_fr = full$error_fr))
  full2 <- forecast_ml_extend_det(sid, s, full, h, dates)
  orig_idx <- full$n_total
  preds <- forecast_ml_point_path(full2, orig_idx, h, rec$model_id, rec$object$fit, rec$object$feature_cols)

  folds <- rec$meta$cv_folds %||% list()
  h_cv <- as.integer(rec$meta$cv_info$h %||% (if (length(folds) > 0) length(folds[[1]]$truth) else 0L))
  sd_step <- if (h_cv > 0) vapply(seq_len(h_cv), function(j)
    stats::sd(vapply(folds, function(f) f$truth[j] - f$pred[j], numeric(1)), na.rm = TRUE), numeric(1)) else numeric(0)
  sd_h <- vapply(seq_len(h), function(j) {
    if (h_cv > 0 && j <= h_cv) sd_step[j]
    else if (h_cv > 0) sd_step[h_cv] * sqrt(j / h_cv)
    else NA_real_
  }, numeric(1))
  z80 <- stats::qnorm(0.90); z95 <- stats::qnorm(0.975)
  tr <- sp$transform[[s]] %||% list(method = "none")
  to_orig <- function(x) invert_p3_transform(x, tr)
  list(available = TRUE, series = s, dates = dates,
    per_series = stats::setNames(list(list(
      mean = to_orig(preds),
      lower = list(`80` = to_orig(preds - z80 * sd_h), `95` = to_orig(preds - z95 * sd_h)),
      upper = list(`80` = to_orig(preds + z80 * sd_h), `95` = to_orig(preds + z95 * sd_h)))), s),
    detail_fr = sprintf(
      "Prévision récursive (ré-utilise la ligne de features de l'étape 6) sur %d pas ; intervalles empiriques (écart-type des erreurs de la validation glissante par horizon%s) ; inversion de la transformation « %s ».",
      h, if (h_cv > 0 && h > h_cv) sprintf(", extrapolés au-delà de h=%d", h_cv) else "", tr$method %||% "none"),
    warnings_fr = if (h_cv == 0) "Aucune validation glissante disponible pour ce run : intervalles non calculables." else character(0),
    note_fr = "Prévision Machine Learning : intervalles empiriques (pas de formule analytique native), à interpréter avec prudence.")
}

# ==============================================================================
# DISPATCHER PRINCIPAL
# ==============================================================================

#' Prévoit `rec` (enregistrement de runs_get()) sur `dates` (test réservé OU
#' futur). Chaque famille gère sa propre échelle et son inversion ; toute
#' erreur est capturée proprement (n'interrompt jamais un lot d'évaluation).
forecast_dispatch <- function(sid, sp, rec, dates, scenario = NULL) {
  model_id <- rec$model_id
  tryCatch({
    if (identical(model_id, "moyenne_mobile")) {
      list(available = FALSE, message_fr = "La moyenne mobile est un lissage descriptif (repère de tendance-cycle) : elle n'a pas de mécanisme prédictif. Choisissez un autre modèle pour la prévision.")
    } else if (identical(rec$meta$module, "ml")) {
      forecast_ml(sid, sp, rec, dates)
    } else if (identical(model_id, "var")) {
      forecast_var(sid, sp, rec, dates, scenario)
    } else if (identical(model_id, "vecm")) {
      forecast_vecm(sid, sp, rec, dates, scenario)
    } else if (identical(model_id, "ardl_ecm")) {
      forecast_ardl(sid, sp, rec, dates, scenario)
    } else if (identical(rec$meta$module, "volatilite")) {
      forecast_garch(sid, sp, rec, dates)
    } else if (identical(model_id, "markov_switching")) {
      forecast_markov(sid, sp, rec, dates)
    } else if (identical(model_id, "espace_etat")) {
      forecast_statespace(sid, sp, rec, dates)
    } else if (identical(model_id, "reg_tendance_dummies")) {
      forecast_regdummies(sid, sp, rec, dates)
    } else if (model_id %in% c("ses", "holt", "holt_winters", "ets")) {
      forecast_ets_family(sid, sp, rec, dates)
    } else if (identical(model_id, "prophet")) {
      forecast_prophet(sid, sp, rec, dates)
    } else if (model_id %in% c("ar", "ma", "arma", "arima", "sarima", "auto_arima", "reg_dynamique")) {
      forecast_arima_family(sid, sp, rec, dates)
    } else {
      # Même principe qu'à l'estimation : un modèle sans procédure de prévision
      # dédiée ne doit PAS être prévu par la famille ARIMA « au cas où ». Le
      # classement de l'étape 7 s'en trouverait faussé sans que rien ne le signale.
      list(available = FALSE, message_fr = sprintf(
        "Aucune procédure de prévision n'est associée à « %s » sur ce serveur : ce modèle ne peut pas entrer dans la comparaison.",
        rec$meta$label_fr %||% model_id))
    }
  }, error = function(e) list(available = FALSE, message_fr = sprintf(
    "La prévision a échoué pour ce modèle : %s", conditionMessage(e))))
}

# ==============================================================================
# BASELINES NAÏVES (échelle d'origine directement — rien à inverser)
# ==============================================================================

forecast_baseline <- function(sid, series1, dates, period, kind = c("naive", "snaive")) {
  kind <- match.arg(kind)
  h <- length(dates)
  full_v <- as.numeric(store_get(sid, "series_values")[[series1]])
  n_train <- length(full_v) - h
  train_tail <- full_v[seq_len(n_train)]
  if (kind == "naive") {
    mean_fc <- rep(utils::tail(train_tail, 1), h)
    label <- "Naïve (dernière valeur observée)"
  } else {
    p <- max(1L, as.integer(period))
    season_tail <- utils::tail(train_tail, p)
    mean_fc <- vapply(seq_len(h), function(j) season_tail[((j - 1) %% p) + 1], numeric(1))
    label <- "Naïve saisonnière"
  }
  list(available = TRUE, series = series1, dates = dates, label_fr = label,
    per_series = stats::setNames(list(list(mean = mean_fc, lower = list(), upper = list())), series1),
    detail_fr = "Repère : calculé directement sur l'échelle d'origine (rien à inverser).",
    warnings_fr = character(0), note_fr = "")
}

# ==============================================================================
# MÉTRIQUES DE TEST, THEIL U, DIEBOLD-MARIANO, CLASSEMENT
# ==============================================================================

fc_metrics <- function(truth, pred) {
  truth <- as.numeric(truth); pred <- as.numeric(pred)
  e <- truth - pred
  rmse <- sqrt(mean(e^2, na.rm = TRUE))
  mae <- mean(abs(e), na.rm = TRUE)
  mape_terms <- abs(e / truth) * 100; mape_terms[!is.finite(mape_terms)] <- NA
  smape_terms <- 200 * abs(e) / (abs(truth) + abs(pred)); smape_terms[!is.finite(smape_terms)] <- NA
  list(rmse = rmse, mae = mae, mape = mean(mape_terms, na.rm = TRUE), smape = mean(smape_terms, na.rm = TRUE))
}

#' U de Theil (U2) : ratio RMSE (en variations relatives) du modèle sur celui
#' de la marche aléatoire (naïve). U<1 : le modèle bat la naïve ; U=1 :
#' équivalent ; U>1 : moins bon que ne rien prévoir de mieux que la veille.
fc_theil_u <- function(truth, pred, last_train_value) {
  truth <- as.numeric(truth); pred <- as.numeric(pred); n <- length(truth)
  if (n < 1 || !is.finite(last_train_value)) return(NA_real_)
  prev <- c(last_train_value, truth[-n])
  num <- sqrt(mean(((pred - truth) / prev)^2, na.rm = TRUE))
  den <- sqrt(mean(((truth - prev) / prev)^2, na.rm = TRUE))
  if (!is.finite(den) || den == 0) return(NA_real_)
  num / den
}

#' TestCard de Diebold-Mariano entre deux modèles (sur leurs ERREURS de
#' prévision test, mêmes dates). Réutilise le constructeur `.tc()`
#' d'econometrics_helpers.R (même forme H0/H1/verdict que tout l'app).
fc_dm_testcard <- function(label_a, label_b, err_a, err_b, h_ahead = 1L) {
  n <- min(length(err_a), length(err_b))
  if (n < 2) return(NULL)
  dm <- tryCatch(forecast::dm.test(err_a[seq_len(n)], err_b[seq_len(n)],
                                   alternative = "two.sided", h = h_ahead, power = 2),
                 error = function(e) NULL)
  if (is.null(dm) || !is.finite(dm$p.value)) return(NULL)
  reject <- dm$p.value < 0.05
  verdict <- if (reject)
    sprintf("Les précisions de « %s » et « %s » diffèrent significativement (p = %s).", label_a, label_b, formatC(dm$p.value, digits = 3, format = "g"))
  else sprintf("Aucune différence significative de précision entre « %s » et « %s » (p = %s) : l'écart de RMSE observé peut être du bruit d'échantillonnage.", label_a, label_b, formatC(dm$p.value, digits = 3, format = "g"))
  .tc("diebold_mariano", sprintf("Diebold-Mariano : %s vs %s", label_a, label_b),
      "Les deux modèles ont la même précision de prévision espérée (perte quadratique égale).",
      "Les précisions diffèrent.",
      stat = unname(dm$statistic), pvalue = unname(dm$p.value), reject = reject,
      stat_label = "DM", message_fr = verdict)
}

#' Classe des lignes {..., metrics:{rmse,...}} par métrique (défaut RMSE),
#' ordre croissant (plus petit = meilleur pour les 5 métriques de test).
fc_rank_rows <- function(rows, metric = "rmse") {
  vals <- vapply(rows, function(r) {
    m <- r$metrics[[metric]]
    if (is.null(m) || !is.finite(m)) Inf else m
  }, numeric(1))
  ord <- order(vals)
  ranked <- rows[ord]
  for (i in seq_along(ranked)) ranked[[i]]$rank <- i
  ranked
}

# ==============================================================================
# REDESSIN — rendre les mêmes chiffres à une autre largeur
# ==============================================================================
# Les graphiques de cette étape naissent de deux ACTIONS : l'évaluation sur le
# test (irréversible) et la prévision du futur. Ni l'une ni l'autre ne peut être
# rejouée pour la seule raison qu'on a élargi la fenêtre : l'évaluation fige les
# runs, réécrit `context.evaluation` et INSÈRE UNE LIGNE D'HISTORIQUE EN BASE ;
# la prévision remplace `context.forecast`. On mémorise donc, au moment de
# l'action, les quelques dizaines de lignes qui SUFFISENT à retracer — et le
# redessin ne fait que les re-rendre. Les données tracées venant du même endroit,
# le dessin élargi ne peut pas raconter autre chose que celui d'origine.

#' Rend le graphique de la zone de test à partir des données mémorisées.
#'
#' `show_runs` : identifiants des runs à tracer (NULL ou vide = tous). Filtrer au
#' RENDU et non à l'évaluation est essentiel : les métriques, le classement et le
#' test de Diebold-Mariano restent calculés sur TOUS les modèles évalués. Le
#' filtre ne change que ce que l'œil doit démêler, jamais les chiffres.
#'
#' `hist_full` : historique entier plutôt que la fenêtre courte précédant le test.
#'
#' Le ruban d'intervalle suit la sélection : un seul modèle affiché, c'est LE SIEN
#' qui est dessiné (on veut voir si la vérité tombe dedans) ; plusieurs modèles,
#' c'est celui du meilleur, sans quoi les rubans se recouvriraient en bouillie.
fc_test_chart_svg <- function(cd, mode = "light", w = 9, h = 4,
                              show_runs = NULL, hist_full = FALSE) {
  if (is.null(cd)) return(NULL)
  tryCatch({
    fc_df <- cd$fc_df
    sel <- as.character(show_runs %||% character(0))
    sel <- sel[nzchar(sel)]
    if (length(sel) > 0 && !is.null(fc_df$run_id)) {
      keep <- fc_df$run_id %in% sel
      # Une sélection qui ne retiendrait rien (runs d'une autre série, par
      # exemple) laisserait un graphique sans aucune prévision : on la tient
      # alors pour non exprimée plutôt que de rendre une page blanche.
      if (any(keep)) fc_df <- fc_df[keep, , drop = FALSE] else sel <- character(0)
    }

    hist_df <- if (isTRUE(hist_full) && !is.null(cd$hist_all_df)) cd$hist_all_df else cd$hist_df

    ribbon <- cd$best_ribbon
    if (length(sel) == 1L && !is.null(cd$ribbons)) {
      one <- cd$ribbons[[sel[1]]]
      if (!is.null(one)) ribbon <- one
    } else if (length(sel) > 1L && !is.null(cd$ribbons)) {
      # Le meilleur modèle n'est pas forcément affiché : dans ce cas, pas de ruban.
      best_id <- cd$best_run_id %||% NA_character_
      if (!is.na(best_id) && !(best_id %in% sel)) ribbon <- NULL
    }

    gg_render(plot_test_comparison(hist_df, cd$obs_test_df, fc_df, ribbon,
                                   test_start = cd$test_start, mode = mode), w, h, mode = mode)
  }, error = function(e) NULL)
}

#' Rend l'éventail de prévision (un par série) et le panneau de volatilité, à
#' partir des données mémorisées au moment de la prévision.
fc_future_svgs <- function(cd, mode = "light", w = 9, h = 4) {
  svgs <- list()
  if (is.null(cd)) return(svgs)
  for (s in names(cd$panels %||% list())) {
    p <- cd$panels[[s]]
    svgs[[paste0("fan_", s)]] <- tryCatch(gg_render(plot_future_fan(p$hist_df, p$fc_df, mode), w, h, mode = mode),
                                          error = function(e) NULL)
  }
  if (!is.null(cd$sigma) && !is.null(cd$sigma_dates)) {
    svgs$volatility <- tryCatch(gg_render(plot_volatility_forecast(cd$sigma_dates, cd$sigma, mode), w, h, mode = mode),
                                error = function(e) NULL)
  }
  svgs
}

# ==============================================================================
# RECOMMANDATIONS (improve-hints) — règles FR une fois le classement disponible
# ==============================================================================

forecast_improve_hints <- function(ranking_rows, metric = "rmse") {
  if (length(ranking_rows) == 0) return(list(headline_fr = "Aucun modèle évalué à comparer.", hints_fr = list()))
  non_baseline <- Filter(function(r) !isTRUE(r$is_baseline), ranking_rows)
  baselines <- Filter(function(r) isTRUE(r$is_baseline), ranking_rows)
  if (length(non_baseline) == 0) return(list(headline_fr = "Seules les références naïves sont disponibles.", hints_fr = list()))
  best <- non_baseline[[1]]
  best_val <- best$metrics[[metric]] %||% NA_real_
  best_baseline_val <- if (length(baselines) > 0)
    min(vapply(baselines, function(r) r$metrics[[metric]] %||% Inf, numeric(1))) else Inf

  hints <- character(0)
  if (is.finite(best_val) && best_val >= best_baseline_val) {
    hints <- c(hints, "Aucun modèle ne bat la meilleure référence naïve : la série est proche d'une marche aléatoire à cet horizon : sa prévisibilité est intrinsèquement faible. Ce n'est pas un échec de modélisation, mais une information honnête sur la série elle-même.")
  } else {
    econ_rows <- Filter(function(r) !identical(r$module, "ml") && !isTRUE(r$is_baseline), ranking_rows)
    ml_rows <- Filter(function(r) identical(r$module, "ml"), ranking_rows)
    if (identical(best$module, "ml") && length(econ_rows) > 0) {
      hints <- c(hints, "Le Machine Learning devance l'économétrie ici : vérifiez la spécification de la saisonnalité (ordres P/Q), envisagez davantage de retards, des non-linéarités (Markov-Switching) ou des variables explicatives (xreg) côté économétrique avant de conclure trop vite à sa supériorité.")
    } else if (!identical(best$module, "ml") && length(ml_rows) > 0) {
      hints <- c(hints, "L'économétrie devance le Machine Learning ici : cohérent avec un échantillon court, car les modèles ML ont besoin de plus de données pour exploiter leur flexibilité sans sur-ajuster.")
    }
  }
  list(headline_fr = sprintf("Meilleur modèle : %s (%s = %s).",
      best$label_fr %||% best$model_id, toupper(metric), formatC(best_val, digits = 4, format = "g")),
    hints_fr = as.list(if (length(hints) == 0)
      "Le classement ne suggère pas d'ajustement particulier : les résultats sont cohérents avec les hypothèses des modèles en tête." else hints))
}
