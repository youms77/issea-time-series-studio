# ==============================================================================
# ISSEA Time Series Studio — Aides Modélisation (P5 / TS-060 · Phase 2)
# ------------------------------------------------------------------------------
# ESTIMATION sur le TRAIN (version préparée figée / série stationnarisée /
# rendements selon le modèle) et DIAGNOSTICS des résidus. Aucune métrique de test
# ici : l'évaluation honnête sur le jeu de test est réservée à l'étape 7.
#
# Principe : un DISPATCHER `econ_fit()` renvoie une structure STANDARDISÉE quel
# que soit le moteur (forecast, vars, urca, rugarch, MSwM, KFAS, dynlm, stats) :
#   { model_id, module, scale_fr, dates, observed, fitted, coefs[], criteria,
#     extras, xreg, n_obs, spec_fr, note_fr }
# L'objet R lourd (le modèle estimé) est gardé À PART dans le store (runs::<id>),
# jamais sérialisé. Les paquets sont importés PARESSEUSEMENT : un moteur absent
# renvoie une erreur FR actionnable, jamais un plantage.
#
# Dépendances sourcées avant : stationarity_helpers.R (.stat_guard, sp_vector,
# sp_label, sp_ts, adf_default_lags, fill_internal_na), explore_helpers.R
# (make_ts, cycle_positions), recommend.R (econ_indicators), model_registry.R,
# context.R, serialization.R, session_store.R, import_helpers.R (%||%).
# ==============================================================================

# ---- Garde commune : session + version préparée figée -------------------------

.econ_guard <- function(body, res, need_series = TRUE, multi_ok = TRUE) {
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
      message_fr = "Aucune série préparée : terminez d'abord la Préparation puis la Stationnarisation avant de modéliser.")))
  }
  series <- NULL
  if (need_series) {
    series <- as.character(body$series %||% character(0))
    bad <- setdiff(series, names(sp$values))
    if (length(series) == 0 || length(bad) > 0) {
      res$status <- 400
      return(list(err = list(error = TRUE,
        message_fr = if (length(series) == 0) "Aucune série sélectionnée."
                     else sprintf("Série(s) invalide(s) : %s.", paste(bad, collapse = ", ")))))
    }
  }
  list(sid = sid, sp = sp, series = series)
}

# ---- Magasin des runs (objets R lourds, hors JSON) ---------------------------

runs_key <- function(run_id) paste0("run::", run_id)
runs_set <- function(sid, run_id, rec) store_set(sid, runs_key(run_id), rec)
runs_get <- function(sid, run_id) store_get(sid, runs_key(run_id))

# ---- Échelle d'estimation selon le modèle ------------------------------------

#' Rendements (log-différences si série strictement positive, sinon différences
#' simples). Base des modèles de volatilité.
econ_returns <- function(v, dates) {
  v <- fill_internal_na(as.numeric(v))
  if (all(is.finite(v)) && all(v > 0)) {
    r <- diff(log(v)); lab <- "rendements = Δlog(série préparée)"
  } else {
    r <- diff(v); lab <- "rendements = Δ(série préparée) [série non strictement positive : log impossible]"
  }
  list(values = as.numeric(r), dates = dates[-1L], scale_fr = lab)
}

#' Détermine la série d'estimation (valeurs + dates + libellé d'échelle) pour un
#' modèle UNIVARIÉ. Les modèles ARMA purs (ar/ma/arma) et Markov travaillent sur
#' la série STATIONNARISÉE ; les modèles de volatilité sur les rendements ; les
#' autres (ARIMA/SARIMA/lissage/…) sur la série préparée de niveau (ils gèrent
#' eux-mêmes tendance/différenciation).
econ_scale <- function(sid, sp, model_id, series1, res) {
  level <- list(values = fill_internal_na(sp_vector(sp, series1)), dates = sp$dates,
                scale_fr = "série préparée de niveau")
  if (model_id %in% c("ar", "ma", "arma", "markov_switching")) {
    stat <- stationary_get(sid, series1)
    if (is.null(stat)) {
      res$status <- 400
      return(list(err = list(error = TRUE, message_fr = sprintf(
        "La série stationnarisée de « %s » est introuvable : repassez par la Stationnarisation (volet ④) avant d'estimer ce modèle, qui exige une série stationnaire.",
        sp_label(sp, series1)))))
    }
    return(list(values = as.numeric(stat$values), dates = stat$dates,
                scale_fr = "série stationnarisée (étape 4)"))
  }
  if (model_id %in% c("arch", "garch", "egarch", "tgarch", "igarch")) {
    r <- econ_returns(sp_vector(sp, series1), sp$dates)
    return(list(values = r$values, dates = r$dates, scale_fr = r$scale_fr))
  }
  level
}

# ---- Construction des xreg (indicatrices de rupture / atypiques du contexte) --

#' Colonnes de conception (xreg) à partir des identifiants d'indicatrices cochés,
#' ALIGNÉES sur les dates d'estimation `dates`. Une indicatrice dont la date est
#' absente de la fenêtre d'estimation (ex. perdue par différenciation) est écartée
#' proprement (signalée). break→DU/DT ; atypique AO/IO→impulsion, LS→échelon,
#' TC→choc transitoire amorti.
econ_build_xreg <- function(sid, series1, dates, include_ids) {
  include_ids <- as.character(include_ids %||% character(0))
  if (length(include_ids) == 0)
    return(list(matrix = NULL, ids = character(0), labels = character(0), dropped = character(0)))
  all_inds <- econ_indicators(sid, series1)
  sel <- Filter(function(i) i$id %in% include_ids, all_inds)
  tt <- seq_along(dates); dts <- as.Date(dates)
  cols <- list(); ids <- character(0); labels <- character(0); dropped <- character(0)
  for (i in sel) {
    k <- match(as.Date(i$date), dts)
    if (is.na(k)) { dropped <- c(dropped, i$id); next }
    col <- if (identical(i$type, "break")) {
      if (identical(i$kind, "trend")) pmax(0, tt - k) else as.numeric(tt >= k)
    } else {
      switch(i$kind %||% "AO",
             LS = as.numeric(tt >= k),
             TC = 0.7^pmax(0, tt - k) * as.numeric(tt >= k),
             as.numeric(tt == k))                    # AO / IO / défaut : impulsion
    }
    cols[[length(cols) + 1L]] <- col; ids <- c(ids, i$id); labels <- c(labels, i$label_fr)
  }
  if (length(cols) == 0)
    return(list(matrix = NULL, ids = character(0), labels = character(0), dropped = dropped))
  M <- do.call(cbind, cols)
  colnames(M) <- make.names(ids, unique = TRUE)
  list(matrix = M, ids = ids, labels = labels, dropped = dropped)
}

# ---- Tables de coefficients standardisées ------------------------------------

.coef_row <- function(term, estimate, se = NA_real_, term_fr = NULL) {
  t <- if (is.finite(se) && se > 0) estimate / se else NA_real_
  p <- if (is.finite(t)) 2 * stats::pnorm(-abs(t)) else NA_real_
  list(term = term, term_fr = term_fr %||% term,
       estimate = unname(estimate), std_error = unname(se),
       statistic = t, p_value = p)
}

#' Coefficients d'un objet forecast::Arima (estimation, écart-type, t, p).
coef_table_arima <- function(fit) {
  co <- fit$coef
  vc <- tryCatch(sqrt(diag(fit$var.coef)), error = function(e) NULL)
  lapply(names(co), function(nm) {
    se <- if (!is.null(vc) && nm %in% names(vc)) vc[[nm]] else NA_real_
    .coef_row(nm, co[[nm]], se)
  })
}

#' Coefficients d'un lm (summary → estimate/se/t/p déjà fournis).
coef_table_lm <- function(fit) {
  co <- summary(fit)$coefficients
  fr <- c("(Intercept)" = "constante")
  lapply(seq_len(nrow(co)), function(i) {
    nm <- rownames(co)[i]
    list(term = nm, term_fr = unname(fr[nm]) %||% nm,
         estimate = unname(co[i, 1]), std_error = unname(co[i, 2]),
         statistic = unname(co[i, 3]), p_value = unname(co[i, 4]))
  })
}

# ---- Racines inverses (cercle unité) & demi-vie ------------------------------

#' Racines INVERSES d'un polynôme AR/MA à partir des coefficients (1 - a1 z - …).
#' La stationnarité/inversibilité exige toutes les racines inverses DANS le disque
#' unité. Renvoie une liste de points {re, im, modulus, type}.
inverse_roots <- function(ar = numeric(0), ma = numeric(0)) {
  pts <- list()
  add <- function(coefs, type) {
    coefs <- coefs[is.finite(coefs)]
    if (length(coefs) == 0 || all(coefs == 0)) return()
    roots <- tryCatch(polyroot(c(1, -coefs)), error = function(e) complex(0))
    inv <- 1 / roots
    for (z in inv) pts[[length(pts) + 1L]] <<- list(
      re = Re(z), im = Im(z), modulus = Mod(z), type = type)
  }
  add(ar, "AR"); add(ma, "MA")
  pts
}

#' Demi-vie d'un choc (à partir de la persistance = plus grand module de racine
#' inverse AR). half_life = log(0.5)/log(ρ) ; NA si ρ hors ]0,1[.
half_life_from_roots <- function(ar) {
  if (length(ar) == 0 || all(ar == 0)) return(NA_real_)
  roots <- tryCatch(polyroot(c(1, -ar)), error = function(e) complex(0))
  if (length(roots) == 0) return(NA_real_)
  rho <- max(Mod(1 / roots))
  if (!is.finite(rho) || rho <= 0 || rho >= 1) return(NA_real_)
  log(0.5) / log(rho)
}

# ==============================================================================
# DISPATCHER D'ESTIMATION
# ==============================================================================

#' Estime `model_id` pour `series` (vecteur ; univarié = 1 élément) avec `params`
#' et les indicatrices `include_ids`. Renvoie soit list(err=<réponse d'erreur>),
#' soit la structure standardisée + $object (modèle R à garder dans le store).
econ_fit <- function(sid, sp, model_id, series, params, include_ids, res) {
  m <- registry_find(model_id)
  if (is.null(m)) { res$status <- 400
    return(list(err = list(error = TRUE, message_fr = "Modèle inconnu."))) }
  av <- model_availability(m)
  if (!isTRUE(av$available)) { res$status <- 400
    return(list(err = list(error = TRUE, message_fr = av$unavailable_reason_fr))) }

  fam <- m$module
  # Aiguillage par famille, puis par modèle.
  out <- tryCatch({
    if (fam == "multivarie")      econ_fit_multivar(sid, sp, model_id, series, params, res)
    else if (fam == "volatilite") econ_fit_garch(sid, sp, model_id, series, params, res)
    else if (model_id == "markov_switching") econ_fit_markov(sid, sp, series, params, res)
    else if (model_id == "espace_etat")      econ_fit_statespace(sid, sp, series, params, res)
    else if (model_id == "moyenne_mobile")   econ_fit_ma_smooth(sid, sp, series, params, res)
    else if (model_id %in% c("ses","holt","holt_winters","ets")) econ_fit_ets(sid, sp, model_id, series, params, res)
    else if (model_id == "prophet")          econ_fit_prophet(sid, sp, series, params, res)
    else if (model_id == "reg_tendance_dummies") econ_fit_regdummies(sid, sp, series, params, include_ids, res)
    # `reg_dynamique` (régression dynamique à erreurs ARIMA) est estimé par la
    # même procédure : forecast::Arima avec xreg.
    else if (model_id %in% c("ar","ma","arma","arima","sarima","auto_arima","reg_dynamique"))
                                             econ_fit_arima_family(sid, sp, model_id, series, params, include_ids, res)
    # Filet de sécurité : un modèle présent au registre mais sans branche
    # d'estimation tombait auparavant dans la famille ARIMA, et sortait un
    # ARIMA(0,0,0) portant le nom du modèle demandé. Un refus explicite vaut
    # infiniment mieux qu'un résultat faux qui a l'air juste.
    else list(err = list(error = TRUE, message_fr = sprintf(
      "« %s » figure au registre mais aucune procédure d'estimation ne lui est encore associée sur ce serveur. Choisissez un autre modèle.", m$label_fr)))
  }, error = function(e) list(err = list(error = TRUE, message_fr = sprintf(
    "L'estimation de « %s » a échoué : %s", m$label_fr, conditionMessage(e)))))

  if (!is.null(out$err)) { if (is.null(res$status) || res$status < 400) res$status <- 400; return(out) }
  out$model_id <- model_id; out$label_fr <- m$label_fr; out$module <- fam
  out
}

# ---- Famille ARIMA (ar/ma/arma/arima/sarima/auto_arima) ----------------------
econ_fit_arima_family <- function(sid, sp, model_id, series, params, include_ids, res) {
  s <- series[1]
  sc <- econ_scale(sid, sp, model_id, s, res); if (!is.null(sc$err)) return(sc)
  y <- sc$values; dates <- sc$dates
  period <- sp$period %||% 1L
  xr <- econ_build_xreg(sid, s, dates, include_ids)
  xreg <- xr$matrix

  gi <- function(nm, d) { v <- suppressWarnings(as.integer(params[[nm]] %||% d)); if (is.na(v)) d else v }

  if (model_id == "auto_arima") {
    seasonal <- isTRUE(params$seasonal %||% TRUE) && period >= 2L
    y_ts <- if (seasonal) stats::ts(y, frequency = period) else stats::ts(y)
    fit <- forecast::auto.arima(y_ts, seasonal = seasonal,
             stepwise = isTRUE(params$stepwise %||% TRUE),
             approximation = isTRUE(params$stepwise %||% TRUE),
             xreg = xreg)
    spec_fr <- sprintf("Auto-ARIMA → %s", forecast_arma_label(fit))
  } else {
    p <- gi("p", 0L); d <- gi("d", 0L); q <- gi("q", 0L)
    P <- gi("P", 0L); D <- gi("D", 0L); Q <- gi("Q", 0L)
    if (model_id == "ar") { p <- gi("p", 1L); d <- 0L; q <- 0L }
    if (model_id == "ma") { p <- 0L; d <- 0L; q <- gi("q", 1L) }
    if (model_id == "arma") { d <- 0L }
    seasonal <- if (model_id == "sarima") list(order = c(P, D, Q), period = period) else list(order = c(0,0,0), period = period)
    incl_mean <- isTRUE(params$include_mean %||% FALSE)
    y_ts <- if (model_id == "sarima") stats::ts(y, frequency = period) else stats::ts(y)
    fit <- forecast::Arima(y_ts, order = c(p, d, q), seasonal = seasonal,
                           xreg = xreg, include.mean = incl_mean)
    spec_fr <- if (model_id == "sarima")
      sprintf("SARIMA(%d,%d,%d)(%d,%d,%d)[%d]", p, d, q, P, D, Q, period)
      else sprintf("ARIMA(%d,%d,%d)", p, d, q)
  }

  # Coefficients AR/MA ordinaires → racines inverses + demi-vie.
  co <- fit$coef
  ar <- unname(co[grep("^ar[0-9]+$", names(co))]); ma <- unname(co[grep("^ma[0-9]+$", names(co))])
  roots <- inverse_roots(ar, ma)
  hl <- half_life_from_roots(ar)

  fitted_vals <- as.numeric(fitted(fit))
  extras <- list(inverse_roots = roots,
                 half_life = hl,
                 arma = list(p = fit$arma[1], q = fit$arma[2], P = fit$arma[3], Q = fit$arma[4], period = fit$arma[5], d = fit$arma[6], D = fit$arma[7]))
  list(object = fit, is_var = FALSE, is_garch = FALSE, residual_kind = "arima",
       scale_fr = sc$scale_fr, dates = dates, observed = y, fitted = fitted_vals,
       coefs = coef_table_arima(fit),
       criteria = list(aic = fit$aic %||% NA_real_, aicc = fit$aicc %||% NA_real_,
                       bic = fit$bic %||% NA_real_, loglik = as.numeric(stats::logLik(fit)),
                       sigma2 = fit$sigma2 %||% NA_real_),
       extras = extras, xreg = list(ids = xr$ids, labels = xr$labels, dropped = xr$dropped),
       # La matrice de conception elle-même est gardée dans le `meta` du run (elle
       # ne part JAMAIS en JSON : la réponse de /train énumère ses champs) pour que
       # le test de confirmation de Breusch-Godfrey puisse conditionner sur les
       # régresseurs du modèle, comme il est censé le faire.
       xreg_matrix = xr$matrix,
       n_obs = length(y), spec_fr = spec_fr,
       note_fr = sprintf("Estimé sur la %s (%d points).%s", sc$scale_fr, length(y),
                         if (length(xr$dropped) > 0) sprintf(" %d indicatrice(s) hors fenêtre écartée(s).", length(xr$dropped)) else ""))
}

forecast_arma_label <- function(fit) {
  a <- fit$arma
  base <- sprintf("ARIMA(%d,%d,%d)", a[1], a[6], a[2])
  if (a[3] > 0 || a[4] > 0 || a[7] > 0) base <- sprintf("%s(%d,%d,%d)[%d]", base, a[3], a[7], a[4], a[5])
  base
}

# ---- Régression tendance + dummies saisonniers (MCO) -------------------------
econ_fit_regdummies <- function(sid, sp, series, params, include_ids, res) {
  s <- series[1]
  v <- fill_internal_na(sp_vector(sp, s)); n <- length(v)
  tnorm <- (seq_len(n) - 1) / max(1L, n - 1L)
  deg <- suppressWarnings(as.integer(params$trend_degree %||% 1L)); if (is.na(deg)) deg <- 1L
  df <- data.frame(y = v)
  terms <- character(0)
  if (deg >= 1) for (k in seq_len(deg)) { df[[paste0("t", k)]] <- tnorm^k; terms <- c(terms, paste0("t", k)) }
  if (isTRUE(params$seasonal_dummies %||% TRUE) && (sp$period %||% 1L) >= 2L) {
    cyc <- factor(cycle_positions(list(dates = sp$dates, freq = sp$freq, period = sp$period)))
    if (nlevels(cyc) >= 2) { df$saison <- cyc; terms <- c(terms, "saison") }
  }
  xr <- econ_build_xreg(sid, s, sp$dates, include_ids)
  if (!is.null(xr$matrix)) { for (j in seq_len(ncol(xr$matrix))) { cn <- colnames(xr$matrix)[j]; df[[cn]] <- xr$matrix[, j]; terms <- c(terms, cn) } }
  fml <- stats::as.formula(paste("y ~", if (length(terms)) paste(terms, collapse = " + ") else "1"))
  fit <- stats::lm(fml, data = df)
  list(object = fit, is_var = FALSE, is_garch = FALSE, residual_kind = "lm",
       scale_fr = "série préparée de niveau", dates = sp$dates, observed = v,
       fitted = as.numeric(stats::fitted(fit)), coefs = coef_table_lm(fit),
       criteria = list(aic = stats::AIC(fit), aicc = NA_real_, bic = stats::BIC(fit),
                       loglik = as.numeric(stats::logLik(fit)),
                       sigma2 = summary(fit)$sigma^2),
       extras = list(adj_r2 = summary(fit)$adj.r.squared, degree = deg),
       xreg = list(ids = xr$ids, labels = xr$labels, dropped = xr$dropped),
       n_obs = n, spec_fr = sprintf("MCO : tendance degré %d%s", deg,
         if ("saison" %in% terms) " + indicatrices saisonnières" else ""),
       note_fr = "Modèle déterministe estimé par moindres carrés ordinaires.")
}

# ---- Moyenne mobile (lissage descriptif) -------------------------------------
econ_fit_ma_smooth <- function(sid, sp, series, params, res) {
  s <- series[1]; v <- fill_internal_na(sp_vector(sp, s)); n <- length(v)
  ord <- suppressWarnings(as.integer(params$order %||% (sp$period %||% 12L))); if (is.na(ord) || ord < 2) ord <- 2L
  sm <- as.numeric(stats::filter(v, rep(1/ord, ord), sides = 2))
  resid <- v - sm
  list(object = list(order = ord, smoothed = sm), is_var = FALSE, is_garch = FALSE,
       residual_kind = "smooth",
       scale_fr = "série préparée de niveau", dates = sp$dates, observed = v, fitted = sm,
       coefs = list(), criteria = list(aic = NA_real_, aicc = NA_real_, bic = NA_real_,
         loglik = NA_real_, sigma2 = stats::var(resid, na.rm = TRUE)),
       extras = list(order = ord), xreg = list(ids = character(0), labels = character(0), dropped = character(0)),
       n_obs = n, spec_fr = sprintf("Moyenne mobile centrée d'ordre %d", ord),
       note_fr = "Lissage descriptif (pas un modèle prédictif) : sert de repère de tendance-cycle.")
}

# ---- Lissage exponentiel : SES / Holt / Holt-Winters / ETS -------------------
econ_fit_ets <- function(sid, sp, model_id, series, params, res) {
  s <- series[1]; v <- fill_internal_na(sp_vector(sp, s))
  period <- sp$period %||% 1L
  y_ts <- if (period >= 2L) stats::ts(v, frequency = period) else stats::ts(v)
  if (model_id == "ses") {
    fit <- forecast::ses(y_ts, alpha = num_or_null(params$alpha))$model; spec_fr <- "SES (ETS(A,N,N))"
  } else if (model_id == "holt") {
    fit <- forecast::holt(y_ts, damped = isTRUE(params$damped %||% FALSE),
                          alpha = num_or_null(params$alpha), beta = num_or_null(params$beta))$model
    spec_fr <- if (isTRUE(params$damped)) "Holt à tendance amortie" else "Holt (tendance linéaire)"
  } else if (model_id == "holt_winters") {
    if (period < 2L) { res$status <- 400
      return(list(err = list(error = TRUE, message_fr = "Holt-Winters exige une série saisonnière (période ≥ 2)."))) }
    seas <- if (identical(params$seasonal, "multiplicative")) "multiplicative" else "additive"
    fit <- forecast::hw(y_ts, seasonal = seas, damped = isTRUE(params$damped %||% FALSE))$model
    spec_fr <- sprintf("Holt-Winters %s", seas)
  } else {
    mspec <- as.character(params$model %||% "ZZZ")[1]
    if (!grepl("^[ZAMN]{3}$", mspec)) mspec <- "ZZZ"
    fit <- forecast::ets(y_ts, model = mspec)
    spec_fr <- sprintf("ETS(%s)", fit$method %||% mspec)
  }
  fitted_vals <- as.numeric(fitted(fit))
  par <- fit$par
  coefs <- lapply(names(par), function(nm) .coef_row(nm, par[[nm]], NA_real_))
  list(object = fit, is_var = FALSE, is_garch = FALSE, residual_kind = "ets",
       scale_fr = "série préparée de niveau", dates = sp$dates, observed = as.numeric(v),
       fitted = fitted_vals, coefs = coefs,
       criteria = list(aic = fit$aic %||% NA_real_, aicc = fit$aicc %||% NA_real_,
                       bic = fit$bic %||% NA_real_, loglik = fit$loglik %||% NA_real_,
                       sigma2 = fit$sigma2 %||% stats::var(as.numeric(residuals(fit)), na.rm = TRUE)),
       extras = list(method = fit$method %||% spec_fr),
       xreg = list(ids = character(0), labels = character(0), dropped = character(0)),
       n_obs = length(v), spec_fr = spec_fr,
       note_fr = "Lissage exponentiel : le modèle gère lui-même tendance et saison (série de niveau).")
}
num_or_null <- function(x) { v <- suppressWarnings(as.numeric(x %||% NA)); if (is.finite(v)) v else NULL }

# ---- Prophet (tendance par morceaux + saisonnalités de Fourier) ---------------

#' Prophet travaille sur une trame (ds, y) datée, pas sur un objet `ts` : il déduit
#' lui-même la périodicité des dates. Il n'expose NI vraisemblance NI critères
#' d'information — c'est un modèle de courbe ajustée, pas un modèle stochastique
#' au sens de Box-Jenkins. Les critères restent donc à NA, et c'est honnête :
#' inventer un AIC ici inviterait à comparer ce qui n'est pas comparable.
#'
#' `interval.width = 0.95` est imposé à l'estimation (le défaut de prophet est
#' 0,80) pour que l'intervalle rendu à l'étape 7 ait le même sens que celui de
#' toutes les autres familles.
econ_fit_prophet <- function(sid, sp, series, params, res) {
  s <- series[1]
  v <- fill_internal_na(sp_vector(sp, s))
  dts <- as.Date(sp$dates)
  if (length(dts) != length(v) || anyNA(dts)) { res$status <- 400
    return(list(err = list(error = TRUE, message_fr = "Prophet exige des dates exploitables : le calendrier de cette série n'a pas pu être lu."))) }

  yearly <- isTRUE(params$yearly %||% TRUE)
  weekly <- isTRUE(params$weekly %||% FALSE)
  cps <- suppressWarnings(as.numeric(params$changepoint_prior %||% 0.05))
  if (!is.finite(cps) || cps <= 0) cps <- 0.05

  df <- data.frame(ds = dts, y = as.numeric(v))
  fit <- prophet::prophet(df, yearly.seasonality = yearly, weekly.seasonality = weekly,
                          daily.seasonality = FALSE, changepoint.prior.scale = cps,
                          interval.width = 0.95)
  pred <- prophet::predict.prophet(fit, fit$history)
  fitted_vals <- as.numeric(pred$yhat)

  # « Coefficients » lisibles : Prophet n'a pas de table de paramètres au sens
  # classique ; on expose ce qui a un sens pour le lecteur — l'amplitude des
  # composantes et le nombre de points de rupture retenus.
  comp <- function(nm) if (!is.null(pred[[nm]])) diff(range(as.numeric(pred[[nm]]), na.rm = TRUE)) else NA_real_
  coefs <- Filter(Negate(is.null), list(
    .coef_row("changepoints", length(fit$changepoints %||% numeric(0)), NA_real_, "points de rupture de tendance"),
    if (yearly) .coef_row("yearly", comp("yearly"), NA_real_, "amplitude de la saisonnalité annuelle"),
    if (weekly) .coef_row("weekly", comp("weekly"), NA_real_, "amplitude de la saisonnalité hebdomadaire"),
    .coef_row("trend", comp("trend"), NA_real_, "amplitude de la tendance")))

  seas_fr <- paste(c(if (yearly) "annuelle", if (weekly) "hebdomadaire"), collapse = " + ")
  list(object = fit, is_var = FALSE, is_garch = FALSE, residual_kind = "prophet",
       scale_fr = "série préparée de niveau", dates = sp$dates, observed = as.numeric(v),
       fitted = fitted_vals, coefs = coefs,
       criteria = list(aic = NA_real_, aicc = NA_real_, bic = NA_real_,
                       loglik = NA_real_,
                       sigma2 = stats::var(as.numeric(v) - fitted_vals, na.rm = TRUE)),
       extras = list(n_changepoints = length(fit$changepoints %||% numeric(0))),
       xreg = list(ids = character(0), labels = character(0), dropped = character(0)),
       n_obs = length(v),
       spec_fr = sprintf("Prophet · saisonnalité %s · souplesse de tendance %s",
                         if (nzchar(seas_fr)) seas_fr else "désactivée",
                         format(cps, trim = TRUE)),
       note_fr = "Prophet n'expose ni vraisemblance ni critère d'information : AIC et BIC restent vides. Sa comparaison honnête avec les autres familles a lieu à l'étape 7, sur le jeu de test.")
}

# ---- Volatilité (rugarch) ----------------------------------------------------
econ_fit_garch <- function(sid, sp, model_id, series, params, res) {
  s <- series[1]
  r <- econ_returns(sp_vector(sp, s), sp$dates)
  y <- r$values
  gi <- function(nm, d) { v <- suppressWarnings(as.integer(params[[nm]] %||% d)); if (is.na(v)) d else v }
  p <- gi("p", 1L); q <- gi("q", 1L)
  dist <- as.character(params$dist %||% "norm")[1]
  vmodel <- switch(model_id, arch = "sGARCH", garch = "sGARCH", egarch = "eGARCH",
                   tgarch = "gjrGARCH", igarch = "iGARCH", "sGARCH")
  gorder <- if (model_id == "arch") c(q, 0L) else c(q, p)   # rugarch : c(ARCH, GARCH)
  spec <- rugarch::ugarchspec(
    variance.model = list(model = vmodel, garchOrder = gorder),
    mean.model = list(armaOrder = c(0, 0), include.mean = TRUE),
    distribution.model = dist)
  fit <- rugarch::ugarchfit(spec, y, solver = "hybrid")
  if (fit@fit$convergence != 0)
    stop("le solveur n'a pas convergé (essayez un ordre plus faible ou une autre loi d'innovations)")
  mc <- fit@fit$matcoef
  coefs <- lapply(seq_len(nrow(mc)), function(i) list(
    term = rownames(mc)[i], term_fr = garch_term_fr(rownames(mc)[i]),
    estimate = unname(mc[i, 1]), std_error = unname(mc[i, 2]),
    statistic = unname(mc[i, 3]), p_value = unname(mc[i, 4])))
  persistence <- tryCatch(rugarch::persistence(fit), error = function(e) NA_real_)
  uncvar <- tryCatch(rugarch::uncvariance(fit), error = function(e) NA_real_)
  sig <- as.numeric(rugarch::sigma(fit))
  ll <- as.numeric(rugarch::likelihood(fit))
  ic <- tryCatch(rugarch::infocriteria(fit), error = function(e) NULL)
  fitted_mean <- as.numeric(rugarch::fitted(fit))
  list(object = fit, is_var = FALSE, is_garch = TRUE, residual_kind = "garch",
       scale_fr = r$scale_fr, dates = r$dates, observed = y, fitted = fitted_mean,
       sigma_t = sig, std_resid = as.numeric(rugarch::residuals(fit, standardize = TRUE)),
       coefs = coefs,
       criteria = list(aic = if (!is.null(ic)) ic[1] * length(y) else NA_real_,
                       aicc = NA_real_, bic = if (!is.null(ic)) ic[2] * length(y) else NA_real_,
                       loglik = ll, sigma2 = NA_real_),
       extras = list(persistence = persistence, unconditional_variance = uncvar,
                     model = vmodel, order = gorder, distribution = dist),
       xreg = list(ids = character(0), labels = character(0), dropped = character(0)),
       n_obs = length(y), spec_fr = sprintf("%s(%d,%d), innovations %s", vmodel, gorder[1], gorder[2], dist),
       note_fr = sprintf("Estimé sur les %s (%d points). Persistance α+β = %s.",
                         r$scale_fr, length(y), if (is.finite(persistence)) formatC(persistence, digits = 4, format = "f") else "n.d."))
}
garch_term_fr <- function(nm) {
  fr <- c(mu = "moyenne (μ)", omega = "constante (ω)", alpha1 = "ARCH (α₁)", alpha2 = "ARCH (α₂)",
          beta1 = "GARCH (β₁)", beta2 = "GARCH (β₂)", gamma1 = "levier (γ₁)", gamma2 = "levier (γ₂)",
          shape = "degrés de liberté (ν)", skew = "asymétrie (ξ)")
  unname(fr[nm]) %||% nm
}

# ---- Multivarié : VAR / VECM / ARDL ------------------------------------------
econ_multivar_matrix <- function(sp, series) {
  M <- as.matrix(sp$values[, series, drop = FALSE])
  M <- apply(M, 2, fill_internal_na)
  ok <- stats::complete.cases(M)
  list(matrix = M[ok, , drop = FALSE], dates = sp$dates[ok])
}

econ_fit_multivar <- function(sid, sp, model_id, series, params, res) {
  if (length(series) < 2) { res$status <- 400
    return(list(err = list(error = TRUE, message_fr = "Ce modèle multivarié exige au moins 2 séries."))) }
  mm <- econ_multivar_matrix(sp, series); M <- mm$matrix
  labels <- vapply(series, function(s) sp_label(sp, s), character(1))
  gi <- function(nm, d) { v <- suppressWarnings(as.integer(params[[nm]] %||% d)); if (is.na(v)) d else v }

  if (model_id == "var") {
    p <- gi("p", 1L); type <- as.character(params$type %||% "const")[1]
    diff_ord <- suppressWarnings(as.integer(params$diff %||% 0L)); if (is.na(diff_ord)) diff_ord <- 0L
    data <- M; dates <- mm$dates
    if (diff_ord > 0) { for (i in seq_len(diff_ord)) { data <- diff(data); dates <- dates[-1L] } }
    colnames(data) <- make.names(series, unique = TRUE)
    fit <- vars::VAR(data, p = p, type = type)
    # Racines COMPLEXES conservées, et non seulement leurs modules : le cercle
    # unité (plot_inverse_roots) a besoin de la partie imaginaire, et `meta$extras`
    # est la seule source du redessin — réduire ici interdisait le graphique pour
    # toujours. `modulus = FALSE` renvoie les valeurs propres de la compagne.
    roots_c <- vars::roots(fit, modulus = FALSE)
    roots <- Mod(roots_c)                           # modules (stabilité si < 1)
    eqs <- lapply(seq_along(series), function(j) {
      cf <- stats::coef(fit)[[j]]
      list(series = series[j], label = labels[j],
           coefs = lapply(rownames(cf), function(nm) list(term = nm,
             estimate = unname(cf[nm, 1]), std_error = unname(cf[nm, 2]),
             statistic = unname(cf[nm, 3]), p_value = unname(cf[nm, 4]))))
    })
    fitted_m <- stats::fitted(fit)
    obs_used <- data[(p + 1L):nrow(data), , drop = FALSE]
    ll <- as.numeric(stats::logLik(fit))
    list(object = fit, is_var = TRUE, is_garch = FALSE, residual_kind = "var",
         scale_fr = if (diff_ord > 0) sprintf("séries préparées, différenciées %d fois", diff_ord) else "séries préparées de niveau",
         multivariate = TRUE, series = series, labels = labels,
         dates = dates[(p + 1L):length(dates)],
         observed_matrix = obs_used, fitted_matrix = fitted_m,
         coefs = list(), equations = eqs,
         criteria = list(aic = stats::AIC(fit), aicc = NA_real_, bic = stats::BIC(fit),
                         loglik = ll, sigma2 = NA_real_),
         extras = list(stability_roots = as.numeric(roots), stable = all(roots < 1),
                       roots_re = as.numeric(Re(roots_c)), roots_im = as.numeric(Im(roots_c)),
                       p = p, type = type, diff = diff_ord),
         xreg = list(ids = character(0), labels = character(0), dropped = character(0)),
         n_obs = nrow(obs_used), spec_fr = sprintf("VAR(%d), termes : %s%s", p, type,
           if (diff_ord > 0) sprintf(", séries différenciées d=%d", diff_ord) else ""),
         note_fr = sprintf("VAR à %d variables. Racines de stabilité toutes %s 1.",
                           length(series), if (all(roots < 1)) "<" else "≥ (INSTABLE)"))
  } else if (model_id == "vecm") {
    K <- gi("K", 2L); ecdet <- as.character(params$ecdet %||% "const")[1]; r <- gi("r", 1L)
    colnames(M) <- make.names(series, unique = TRUE)
    jo <- urca::ca.jo(M, type = "trace", ecdet = ecdet, K = max(2L, K), spec = "transitory")
    r <- max(1L, min(r, length(series) - 1L))
    vr <- urca::cajorls(jo, r = r)
    beta <- jo@V[, seq_len(r), drop = FALSE]
    beta_norm <- apply(beta, 2, function(b) b / b[1])   # normalisation (1re variable = 1)
    trace_tbl <- data.frame(
      hypothese = rownames(jo@cval),
      statistique = as.numeric(jo@teststat),
      cv10 = jo@cval[, 1], cv5 = jo@cval[, 2], cv1 = jo@cval[, 3])
    coefs_ecm <- coef_table_lm_like(vr$rlm)
    list(object = list(ca_jo = jo, cajorls = vr), is_var = TRUE, is_garch = FALSE,
         residual_kind = "vecm", multivariate = TRUE, series = series, labels = labels,
         scale_fr = "séries préparées de niveau I(1)", dates = mm$dates,
         coefs = list(), criteria = list(aic = NA_real_, aicc = NA_real_, bic = NA_real_,
           loglik = NA_real_, sigma2 = NA_real_),
         extras = list(rank = r, ecdet = ecdet, K = max(2L, K),
                       cointegration = lapply(seq_len(ncol(beta_norm)), function(j) list(
                         relation = j, coefs = as.numeric(beta_norm[, j]),
                         names = c(rownames(jo@V)))),
                       trace = clean_for_json(trace_tbl)),
         xreg = list(ids = character(0), labels = character(0), dropped = character(0)),
         n_obs = nrow(M), spec_fr = sprintf("VECM (Johansen), K=%d, rang r=%d, %s", max(2L, K), r, ecdet),
         note_fr = sprintf("VECM à %d variables, %d relation(s) de cointégration normalisée(s).", length(series), r),
         observed_matrix = NULL, fitted_matrix = NULL)
  } else {  # ardl_ecm
    p <- gi("p", 1L); q <- gi("q", 1L)
    dep <- series[1]; regs <- series[-1]
    z <- stats::ts(M)
    colnames(z) <- make.names(series, unique = TRUE)
    dep_c <- colnames(z)[1]; reg_c <- colnames(z)[-1]
    rhs <- c(sprintf("L(d(%s), 1:%d)", dep_c, p),
             unlist(lapply(reg_c, function(rc) sprintf("L(d(%s), 0:%d)", rc, q))),
             sprintf("L(%s, 1)", dep_c),
             vapply(reg_c, function(rc) sprintf("L(%s, 1)", rc), character(1)))
    fml <- stats::as.formula(sprintf("d(%s) ~ %s", dep_c, paste(rhs, collapse = " + ")))
    fit <- dynlm::dynlm(fml, data = z)
    sm <- summary(fit)
    coefs <- coef_table_lm_like(fit)
    list(object = fit, is_var = FALSE, is_garch = FALSE, residual_kind = "lm",
         multivariate = TRUE, series = series, labels = labels,
         scale_fr = "séries préparées de niveau (retards distribués)",
         dates = mm$dates[-(seq_len(max(p, q) + 1L))],
         observed = as.numeric(fit$model[[1]]), fitted = as.numeric(stats::fitted(fit)),
         coefs = coefs,
         criteria = list(aic = stats::AIC(fit), aicc = NA_real_, bic = stats::BIC(fit),
           loglik = as.numeric(stats::logLik(fit)), sigma2 = sm$sigma^2),
         extras = list(adj_r2 = sm$adj.r.squared, p = p, q = q,
                       dependent = dep, regressors = as.list(regs)),
         xreg = list(ids = character(0), labels = character(0), dropped = character(0)),
         n_obs = length(stats::fitted(fit)),
         spec_fr = sprintf("ARDL(%d,%d) sous forme ECM, variable dépendante « %s »", p, q, sp_label(sp, dep)),
         note_fr = "Forme à correction d'erreur (ECM). Test aux bornes de Pesaran à consulter dans les pré-tests.")
  }
}

#' Coefficients d'un lm/dynlm générique (estimate/se/t/p depuis summary).
coef_table_lm_like <- function(fit) {
  co <- tryCatch(summary(fit)$coefficients, error = function(e) NULL)
  if (is.null(co)) return(list())
  lapply(seq_len(nrow(co)), function(i) list(
    term = rownames(co)[i], term_fr = rownames(co)[i],
    estimate = unname(co[i, 1]), std_error = unname(co[i, 2]),
    statistic = unname(co[i, 3]), p_value = unname(co[i, 4])))
}

# ---- Markov-Switching (MSwM) -------------------------------------------------
econ_fit_markov <- function(sid, sp, series, params, res) {
  s <- series[1]
  sc <- econ_scale(sid, sp, "markov_switching", s, res); if (!is.null(sc$err)) return(sc)
  y <- sc$values
  k <- suppressWarnings(as.integer(params$k %||% 2L)); if (is.na(k) || k < 2) k <- 2L
  p <- suppressWarnings(as.integer(params$p %||% 1L)); if (is.na(p) || p < 0) p <- 1L
  sw_var <- isTRUE(params$sw_var %||% TRUE)
  base <- stats::lm(y ~ 1)
  nsw <- 1L + p + 1L                                # intercept + p AR + variance
  sw <- rep(TRUE, nsw); if (!sw_var) sw[nsw] <- FALSE
  mod <- MSwM::msmFit(base, k = k, sw = sw, p = p,
                      control = list(parallel = FALSE, maxiter = 200))
  trans <- mod@transMat
  smo <- mod@Fit@smoProb
  if (nrow(smo) == length(y) + 1L) smo <- smo[-1, , drop = FALSE]
  coef_mat <- mod@Coef
  coefs <- list()
  for (rg in seq_len(nrow(coef_mat))) for (cc in seq_len(ncol(coef_mat)))
    coefs[[length(coefs) + 1L]] <- .coef_row(sprintf("régime %d : %s", rg, colnames(coef_mat)[cc]),
                                             coef_mat[rg, cc], NA_real_)
  fitted_vals <- as.numeric(rowSums(smo * matrix(mod@model$fitted.values, nrow = nrow(smo), ncol = k, byrow = FALSE)))
  list(object = mod, is_var = FALSE, is_garch = FALSE, residual_kind = "markov",
       scale_fr = sc$scale_fr, dates = utils::tail(sc$dates, nrow(smo)),
       observed = utils::tail(y, nrow(smo)),
       fitted = if (length(fitted_vals) == nrow(smo)) fitted_vals else rep(NA_real_, nrow(smo)),
       coefs = coefs,
       criteria = list(aic = tryCatch(AIC(mod), error = function(e) NA_real_), aicc = NA_real_,
                       bic = tryCatch(BIC(mod), error = function(e) NA_real_),
                       loglik = mod@Fit@logLikel %||% NA_real_, sigma2 = NA_real_),
       extras = list(k = k, p = p,
                     transition_matrix = lapply(seq_len(nrow(trans)), function(i) as.numeric(trans[i, ])),
                     regime_sd = as.numeric(mod@std),
                     smoothed_prob = lapply(seq_len(ncol(smo)), function(j) as.numeric(smo[, j]))),
       xreg = list(ids = character(0), labels = character(0), dropped = character(0)),
       n_obs = nrow(smo), spec_fr = sprintf("MS-AR : %d régimes, AR(%d)%s", k, p,
         if (sw_var) ", variance changeante" else ""),
       note_fr = sprintf("Modèle à %d régimes markoviens estimé sur la %s.", k, sc$scale_fr))
}

# ---- Espace-état structurel (KFAS) -------------------------------------------
econ_fit_statespace <- function(sid, sp, series, params, res) {
  s <- series[1]; v <- fill_internal_na(sp_vector(sp, s))
  period <- sp$period %||% 1L
  level <- as.character(params$level %||% "trend")[1]
  use_seas <- isTRUE(params$seasonal %||% TRUE) && period >= 2L
  y_ts <- if (period >= 2L) stats::ts(v, frequency = period) else stats::ts(v)
  # NOTE : KFAS::SSModel() analyse la formule pour y retrouver des APPELS
  # SSM*() par NOM. Deux écueils : (1) passer un composant déjà construit via
  # une variable intermédiaire ("comp <- SSMtrend(...); y ~ comp") échoue
  # ("invalid type (list) for variable") ; (2) qualifier par namespace
  # (KFAS::SSMtrend(...) dans la formule) n'est pas reconnu par le parseur. La
  # solution robuste : écrire les composantes EN LIGNE avec des NOMS NUS, en
  # liant SSMtrend/SSMseasonal comme variables locales (résolution lexicale via
  # l'environnement de la formule = ce cadre d'exécution) — pas besoin
  # d'attacher tout le paquet KFAS.
  SSMtrend <- KFAS::SSMtrend; SSMseasonal <- KFAS::SSMseasonal
  deg_trend <- if (identical(level, "local")) 1L else 2L
  q_trend <- if (deg_trend == 1L) list(matrix(NA)) else list(matrix(NA), matrix(NA))
  mod <- if (use_seas)
    KFAS::SSModel(y_ts ~ -1 + SSMtrend(degree = deg_trend, Q = q_trend) +
                    SSMseasonal(period = period, Q = NA), H = NA)
  else KFAS::SSModel(y_ts ~ -1 + SSMtrend(degree = deg_trend, Q = q_trend), H = NA)
  ninit <- length(mod$Q[is.na(mod$Q)]) + length(mod$H[is.na(mod$H)])
  fit <- KFAS::fitSSM(mod, inits = rep(log(stats::var(v) / 10), ninit), method = "BFGS")
  kfs <- KFAS::KFS(fit$model, smoothing = c("state", "mean"))
  ll <- as.numeric(stats::logLik(fit$model))
  smoothed_level <- as.numeric(kfs$alphahat[, "level"])
  fitted_vals <- as.numeric(fitted(kfs))
  Hval <- as.numeric(fit$model$H)
  Qdiag <- as.numeric(diag(matrix(fit$model$Q[,,1], nrow = dim(fit$model$Q)[1])))
  coefs <- c(list(.coef_row("var. irrégulière (H)", Hval, NA_real_)),
             lapply(seq_along(Qdiag), function(i) .coef_row(sprintf("var. état %d (Q)", i), Qdiag[i], NA_real_)))
  list(object = list(fit = fit, kfs = kfs), is_var = FALSE, is_garch = FALSE, residual_kind = "statespace",
       scale_fr = "série préparée de niveau", dates = sp$dates, observed = as.numeric(v),
       fitted = fitted_vals, coefs = coefs,
       criteria = list(aic = -2 * ll + 2 * ninit, aicc = NA_real_,
                       bic = -2 * ll + log(length(v)) * ninit, loglik = ll, sigma2 = Hval),
       extras = list(level_type = level, seasonal = use_seas,
                     smoothed_level = smoothed_level),
       xreg = list(ids = character(0), labels = character(0), dropped = character(0)),
       n_obs = length(v), spec_fr = sprintf("Modèle structurel : %s%s",
         if (identical(level, "local")) "niveau local" else "tendance locale linéaire",
         if (use_seas) " + saison" else ""),
       note_fr = "Composantes inobservées estimées par filtre de Kalman (maximum de vraisemblance).")
}

# ==============================================================================
# RÉSIDUS & DIAGNOSTICS
# ==============================================================================

#' Résidus d'un run (adaptés au type de modèle).
econ_residuals <- function(rec) {
  fit <- rec$object; kind <- rec$meta$residual_kind
  if (kind == "garch") return(as.numeric(rec$meta$std_resid))
  if (kind == "var") {
    r <- tryCatch(stats::residuals(fit), error = function(e) NULL)
    return(r)  # matrice (multivarié)
  }
  if (kind == "vecm") return(NULL)
  if (kind == "smooth") return(rec$meta$observed - rec$meta$fitted)
  if (kind %in% c("arima", "ets")) return(as.numeric(stats::residuals(fit)))
  if (kind == "lm") return(as.numeric(stats::residuals(fit)))
  if (kind == "markov") return(as.numeric(rec$meta$observed - rec$meta$fitted))
  if (kind == "statespace") return(as.numeric(rec$meta$observed - rec$meta$fitted))
  # Prophet n'a pas de `residuals()` : ses résidus sont l'écart à la courbe ajustée.
  if (kind == "prophet") return(as.numeric(rec$meta$observed - rec$meta$fitted))
  tryCatch(as.numeric(stats::residuals(fit)), error = function(e) rec$meta$observed - rec$meta$fitted)
}

#' Nombre de paramètres estimés (pour ajuster les ddl du Ljung-Box).
#'
#' Les régresseurs exogènes (indicatrices de rupture / d'atypique) consomment eux
#' aussi des degrés de liberté. Les omettre rendait le test trop sévère dès qu'une
#' indicatrice était cochée : on rejetait un peu plus souvent qu'il ne fallait, et
#' précisément sur les séries à événements, celles où l'on coche des indicatrices.
econ_n_params <- function(rec) {
  kind <- rec$meta$residual_kind
  if (kind == "arima") {
    arma <- sum(unlist(rec$meta$extras$arma[c("p", "q", "P", "Q")]))
    nx <- length(rec$meta$xreg$ids %||% character(0))
    return(as.integer(arma) + as.integer(nx))
  }
  length(rec$meta$coefs)
}

# ---- Constructeur de TestCard (structure homogène H0/H1/verdict) -------------
#' `role` : "primary" (test de référence de l'hypothèse) ou "confirmation" (second
#' test, calculé seulement quand le primaire rejette). `parent_id` rattache une
#' confirmation à son primaire, pour que le frontend l'affiche EN DESSOUS et non
#' comme un test indépendant de plus. `why_fr` justifie le choix de ce second test.
.tc <- function(id, label_fr, h0_fr, h1_fr, stat = NA_real_, pvalue = NA_real_,
                reject = NA, status = NULL, message_fr = "", stat_label = "statistique",
                extra_stats = NULL, role = "primary", parent_id = NULL, why_fr = NULL) {
  if (is.null(status)) status <- if (isTRUE(reject)) "warning" else "ok"
  stats_list <- list()
  if (is.finite(stat)) stats_list[[length(stats_list) + 1L]] <- list(label = stat_label, value = round(stat, 4))
  # Idem pour les statistiques annexes : une valeur non finie n'est pas affichable.
  if (!is.null(extra_stats)) for (es in extra_stats) {
    v <- suppressWarnings(as.numeric(es$value))
    if (length(v) == 1L && is.finite(v)) stats_list[[length(stats_list) + 1L]] <- es
  }
  # Une p-value NON FINIE est OMISE, jamais envoyee telle quelle : le serialiseur
  # rend NA_real_ par la CHAINE "NA", et `isFinite("NA")` est faux mais
  # `isFinite("0.05")` est VRAI par coercition. Un jour ou l'autre, une valeur
  # numerique en chaine atteint `toFixed` et fait tomber la carte. On coupe a la
  # source ; le frontend se protege aussi de son cote.
  out <- list(id = id, label_fr = label_fr, h0_fr = h0_fr, h1_fr = h1_fr,
              stats = stats_list, reject = isTRUE(reject),
              status = status, message_fr = message_fr, role = role)
  if (is.finite(pvalue)) out$p_value <- pvalue
  if (!is.null(parent_id)) out$parent_id <- parent_id
  if (!is.null(why_fr)) out$why_fr <- why_fr
  out
}

# ==============================================================================
# DIAGNOSTICS DES RÉSIDUS (adaptés au modèle) — renvoie tests[] + svgs.
# ==============================================================================

#' Ljung-Box à plusieurs horizons, ddl ajustés du nombre de paramètres ARMA.
ljung_box_multi <- function(resid, fitdf = 0L, period = 1L) {
  resid <- as.numeric(resid); resid <- resid[is.finite(resid)]
  n <- length(resid)
  lags <- unique(pmax(fitdf + 1L, c(10L, 20L, if (period >= 2L) 2L * period else NULL)))
  lags <- lags[lags < n]
  lapply(lags, function(L) {
    t <- tryCatch(stats::Box.test(resid, lag = L, type = "Ljung-Box", fitdf = min(fitdf, L - 1L)),
                  error = function(e) NULL)
    if (is.null(t)) return(NULL)
    list(lag = L, stat = unname(t$statistic), p_value = unname(t$p.value))
  })
}

# ------------------------------------------------------------------------------
# CASCADE DE CONFIRMATION
# ------------------------------------------------------------------------------
# Principe, appliqué aux trois hypothèses testables sur des résidus univariés :
# chacune garde son test PRIMAIRE, et un SECOND test n'est calculé que si le
# primaire rejette. Le second ne sert pas à annuler le rejet ; il dit s'il tient.
#   - les deux rejettent  -> rejet CONFIRMÉ, avec une action concrète ;
#   - ils divergent       -> rejet NON CONFIRMÉ, donc une réserve et non un verdict ;
#   - le primaire ne rejette pas -> rien de plus n'est calculé.
# Le second test n'est jamais choisi par habitude : il l'est pour le contexte
# (taille d'échantillon, présence de régresseurs, nature du modèle).
# ------------------------------------------------------------------------------

#' Retard DÉCISIF du Ljung-Box : min(2m, n/5) en saisonnier, min(10, n/5) sinon.
#'
#' Le code retenait auparavant le minimum des p-values sur trois retards (10, 20,
#' 2m). Trois tests à 5 % dont on garde le plus favorable ne testent plus à 5 % :
#' mesuré par Monte-Carlo sur des modèles CORRECTEMENT spécifiés, le taux de rejet
#' montait à 11 % au lieu des 5 % annoncés. Un seul retard décide donc désormais ;
#' les autres restent affichés comme repères, sans voix au chapitre.
lb_decisive_lag <- function(n, fitdf = 0L, period = 1L) {
  base <- if (period >= 2L) 2L * as.integer(period) else 10L
  L <- min(base, max(1L, floor(n / 5)))
  L <- max(L, as.integer(fitdf) + 1L)
  if (L >= n) L <- n - 1L
  as.integer(L)
}

#' Test de Breusch-Godfrey (multiplicateur de Lagrange) sur un vecteur de résidus.
#'
#' Régression MCO de e_t sur une constante, les régresseurs du modèle et
#' e_{t-1} … e_{t-p} ; la statistique n·R² suit un chi2(p) sous H0 d'absence
#' d'autocorrélation jusqu'à l'ordre p.
#'
#' Pourquoi celui-là comme confirmation du Ljung-Box : il est d'une AUTRE nature.
#' Ljung-Box est un portmanteau qui somme des autocorrélations empiriques ;
#' Breusch-Godfrey est un test LM conditionnel, construit pour les modèles qui
#' portent des régresseurs — le cas dès qu'une indicatrice de rupture est incluse.
#' Box-Pierce serait le même test en moins précis sur petit échantillon, et
#' Durbin-Watson ne voit que l'ordre 1 tout en se biaisant en présence d'un retard
#' de la variable dépendante : ni l'un ni l'autre n'apporterait de contre-épreuve.
#'
#' `lmtest::bgtest` exige un objet `lm` ; nos ajustements sont des `Arima`, d'où
#' cette implémentation directe.
breusch_godfrey <- function(resid, p = 1L, xreg = NULL) {
  e <- as.numeric(resid)
  n <- length(e); p <- as.integer(p)
  if (!is.finite(p) || p < 1L || n < p + 6L) return(NULL)
  lagm <- matrix(vapply(seq_len(p), function(k) c(rep(NA_real_, k), e[seq_len(n - k)]),
                        numeric(n)), nrow = n)
  X <- cbind(1, lagm)
  if (!is.null(xreg) && NROW(xreg) == n) X <- cbind(X, as.matrix(xreg))
  keep <- stats::complete.cases(X) & is.finite(e)
  if (sum(keep) <= ncol(X) + 1L) return(NULL)
  y <- e[keep]; Xk <- X[keep, , drop = FALSE]
  fit <- tryCatch(stats::lm.fit(Xk, y), error = function(err) NULL)
  if (is.null(fit)) return(NULL)
  sst <- sum((y - mean(y))^2)
  if (!is.finite(sst) || sst <= 0) return(NULL)
  r2 <- 1 - sum(fit$residuals^2) / sst
  if (!is.finite(r2)) return(NULL)
  stat <- sum(keep) * max(0, r2)
  list(stat = stat, p_value = stats::pchisq(stat, df = p, lower.tail = FALSE), order = p)
}

#' Asymétrie et excès d'aplatissement des résidus. Ce sont eux qui décident de
#' l'action à proposer quand la non-normalité est confirmée : une p-value dit
#' qu'il y a un écart, ces deux nombres disent lequel.
resid_moments <- function(x) {
  m <- mean(x); s <- sqrt(mean((x - m)^2))
  if (!is.finite(s) || s == 0) return(list(skew = NA_real_, exkurt = NA_real_))
  list(skew = mean((x - m)^3) / s^3, exkurt = mean((x - m)^4) / s^4 - 3)
}

#' Test de confirmation de la NORMALITÉ, choisi selon la taille d'échantillon.
#'
#' Jarque-Bera ne regarde que les moments d'ordre 3 et 4 : sur des résidus réels
#' il rejette vite. La contre-épreuve vient donc d'une autre famille, celle des
#' tests de fonction de répartition empirique :
#'   n <= 50          Shapiro-Wilk     — le plus puissant sur petits échantillons
#'   50 < n <= 5000   Anderson-Darling — pondère les queues, la zone qui décide
#'                                       en économétrie et en finance
#'   n > 5000         Lilliefors       — Kolmogorov-Smirnov corrigé pour une
#'                                       moyenne et une variance ESTIMÉES, ce
#'                                       qu'est toujours un résidu
#' Renvoie NULL quand aucun test approprié n'est disponible : l'application le dit
#' alors franchement plutôt que d'en substituer un inadapté.
normality_confirm <- function(x) {
  n <- length(x)
  sw <- function() {
    t <- tryCatch(stats::shapiro.test(x), error = function(e) NULL)
    if (is.null(t)) return(NULL)
    list(id = "shapiro_wilk", label_fr = "Shapiro-Wilk (confirmation de la normalité)",
         stat = unname(t$statistic), stat_label = "W", p_value = unname(t$p.value),
         h0_fr = "Les résidus proviennent d'une loi normale.",
         h1_fr = "Ils n'en proviennent pas (forme de la distribution).",
         why_fr = "Shapiro-Wilk compare les statistiques d'ordre des résidus à celles d'une loi normale : il regarde la FORME de la distribution, là où Jarque-Bera ne regarde que l'asymétrie et l'aplatissement.")
  }
  if (n <= 50L) return(sw())
  if (n <= 5000L) {
    if (pkg_available("nortest")) {
      t <- tryCatch(nortest::ad.test(x), error = function(e) NULL)
      if (!is.null(t)) return(list(
        id = "anderson_darling", label_fr = "Anderson-Darling (confirmation de la normalité)",
        stat = unname(t$statistic), stat_label = "A²", p_value = unname(t$p.value),
        h0_fr = "Les résidus proviennent d'une loi normale.",
        h1_fr = "Ils n'en proviennent pas (écart concentré dans les queues).",
        why_fr = "Anderson-Darling pondère les QUEUES de la distribution, la zone qui décide en économétrie : c'est là que se logent les événements rares dont dépendent les intervalles de prévision."))
    }
    return(sw())   # repli base R, valable jusqu'à n = 5000
  }
  if (pkg_available("nortest")) {
    t <- tryCatch(nortest::lillie.test(x), error = function(e) NULL)
    if (!is.null(t)) return(list(
      id = "lilliefors", label_fr = "Lilliefors (confirmation de la normalité)",
      stat = unname(t$statistic), stat_label = "D", p_value = unname(t$p.value),
      h0_fr = "Les résidus proviennent d'une loi normale.",
      h1_fr = "Ils n'en proviennent pas.",
      why_fr = "Lilliefors est le Kolmogorov-Smirnov corrigé pour une moyenne et une variance estimées sur les données mêmes : la seule variante licite sur des résidus."))
  }
  NULL
}

#' Test de confirmation de l'HOMOSCÉDASTICITÉ.
#'
#' Deux cas, parce que le bon test dépend de ce qu'est le modèle :
#'   - modèle de RÉGRESSION (`lm`) : Breusch-Pagan dans sa version studentisée de
#'     Koenker, qui régresse les résidus au carré sur la matrice de conception.
#'     C'est le seul cas où le test a un objet : il faut des régresseurs à
#'     interroger. (Le test de White ajouterait carrés et produits croisés ; sur
#'     une centaine de points avec indicatrices, il consomme trop de degrés de
#'     liberté pour être fiable — il n'est donc pas retenu.)
#'   - tout autre modèle : McLeod-Li, c'est-à-dire Ljung-Box appliqué aux résidus
#'     AU CARRÉ. Contrepartie multi-retards naturelle de l'ARCH-LM, qui teste la
#'     même chose par un autre chemin.
homoscedasticity_confirm <- function(rec, resid_f, lag) {
  if (identical(rec$meta$residual_kind, "lm")) {
    bp <- tryCatch({
      fit <- rec$object
      e <- as.numeric(stats::residuals(fit)); X <- stats::model.matrix(fit)
      u <- e^2 / mean(e^2)
      aux <- stats::lm.fit(X, u)
      sst <- sum((u - mean(u))^2)
      r2 <- 1 - sum(aux$residuals^2) / sst
      k <- ncol(X) - 1L
      stat <- length(u) * max(0, r2)
      list(stat = stat, df = k, p_value = stats::pchisq(stat, df = k, lower.tail = FALSE))
    }, error = function(e) NULL)
    if (is.null(bp) || !is.finite(bp$p_value) || bp$df < 1L) return(NULL)
    return(list(id = "breusch_pagan", label_fr = "Breusch-Pagan (confirmation de l'homoscédasticité)",
      stat = bp$stat, stat_label = "n·R²", p_value = bp$p_value,
      h0_fr = "La variance des résidus ne dépend pas des variables du modèle.",
      h1_fr = "Elle en dépend : hétéroscédasticité.",
      why_fr = "Ce modèle EST une régression : on peut donc demander directement si sa variance résiduelle dépend de ses propres régresseurs (version studentisée de Koenker, robuste à la non-normalité)."))
  }
  t <- tryCatch(stats::Box.test(resid_f^2, lag = lag, type = "Ljung-Box"), error = function(e) NULL)
  if (is.null(t)) return(NULL)
  list(id = "mcleod_li", label_fr = "McLeod-Li (confirmation de l'homoscédasticité)",
    stat = unname(t$statistic), stat_label = sprintf("Q²(%d)", lag), p_value = unname(t$p.value),
    h0_fr = "Les résidus AU CARRÉ ne sont pas autocorrélés : variance stable.",
    h1_fr = "Ils le sont : la volatilité se regroupe dans le temps.",
    why_fr = "McLeod-Li applique le Ljung-Box aux résidus au carré : il cherche le même phénomène que l'ARCH-LM, mais sur plusieurs retards à la fois plutôt qu'en une régression auxiliaire.")
}

#' Conseil concret déduit des retards où l'ACF des résidus sort de sa bande.
#' Le retard fautif dit CE QU'IL FAUT AJOUTER — c'est l'information utile, bien
#' plus qu'un « augmentez p ou q » qui laisse le lecteur devant un choix aveugle.
acf_advice_fr <- function(ac, ci, period) {
  idx <- which(abs(ac) > ci)
  if (length(idx) == 0) return("Aucun retard ne sort nettement de sa bande : l'autocorrélation détectée est diffuse. Regardez l'amplitude des pics plutôt que la seule p-value.")
  p <- as.integer(period)
  # Un pic saisonnier tombe rarement pile sur le multiple de la période : une
  # partie SARMA mal spécifiée laisse typiquement des pics de part et d'autre
  # (11 et 13 autour de 12, 23 autour de 24). Les traiter comme « ni courts ni
  # saisonniers » enverrait chercher une rupture là où il manque un P ou un Q.
  near_seasonal <- if (p >= 2L) idx[abs(idx - round(idx / p) * p) <= 1L & idx >= p - 1L] else integer(0)
  short <- idx[idx <= 3L]
  parts <- sprintf("L'ACF des résidus sort de sa bande %s.",
                   if (length(idx) > 1) sprintf("aux retards %s", paste(idx, collapse = ", "))
                   else sprintf("au retard %d", idx[1]))
  if (length(near_seasonal) > 0) {
    exact <- near_seasonal[near_seasonal %% p == 0L]
    plural <- length(near_seasonal) > 1
    sujet <- if (plural) sprintf("Les retards %s", paste(near_seasonal, collapse = ", "))
             else sprintf("Le retard %d", near_seasonal[1])
    verbe <- if (length(exact) == length(near_seasonal)) {
      sprintf(if (plural) "sont des multiples de la période (%d)" else "est un multiple de la période (%d)", p)
    } else {
      sprintf(if (plural) "se situent au voisinage de la période (%d)" else "se situe au voisinage de la période (%d)", p)
    }
    parts <- c(parts, sprintf(
      "%s %s : c'est une signature SAISONNIÈRE. Augmentez P ou Q, ou passez à un SARIMA si le modèle n'en a pas.",
      sujet, verbe))
    if (length(exact) == 0)
      parts <- c(parts, sprintf("Les pics encadrent le retard %d sans l'atteindre : c'est le motif typique d'une composante saisonnière MA insuffisante.", p))
  }
  if (length(short) > 0)
    parts <- c(parts, sprintf("Un pic au retard %s appelle un ordre ORDINAIRE de plus : augmentez p (si la PACF tronque) ou q (si l'ACF tronque).",
                              paste(short, collapse = " et ")))
  if (length(near_seasonal) == 0 && length(short) == 0)
    parts <- c(parts, "Aucun de ces retards n'est court ni voisin de la période : une rupture ou un point atypique non traité est une cause plus probable qu'un ordre manquant. Repassez par les étapes 3 et 4 avant d'ajouter des paramètres.")
  paste(parts, collapse = " ")
}

#' Graphiques d'un modèle estimé, construits en UN SEUL endroit.
#'
#' `train` les produit au moment de l'estimation ; le redessin à une autre
#' largeur les reconstruit depuis le `meta` du run stocké — SANS ré-estimer, donc
#' sans créer un second run_id ni inscrire une seconde ligne dans
#' `context.models`. Les deux chemins passant par ici, ils ne peuvent pas
#' diverger. `meta` est le `out` de econ_fit() privé de son objet R.
econ_run_svgs <- function(meta, model_id, mode = "light", w = 8, h = 3.6) {
  svgs <- list()
  obs <- meta$observed; fit <- meta$fitted
  if (!is.null(obs) && is.numeric(obs) && !is.null(fit) &&
      length(fit) == length(obs) && length(obs) > 1) {
    df <- rbind(
      data.frame(date = meta$dates, value = as.numeric(obs), serie = "Observé", stringsAsFactors = FALSE),
      data.frame(date = meta$dates, value = as.numeric(fit), serie = "Ajusté", stringsAsFactors = FALSE))
    df <- df[is.finite(df$value), , drop = FALSE]
    svgs$fitted_observed <- gg_render(plot_fitted_observed(df, mode), w, h, mode = mode)
  }
  if (!is.null(meta$extras$inverse_roots) && length(meta$extras$inverse_roots) > 0) {
    svgs$inverse_roots <- gg_render(plot_inverse_roots(meta$extras$inverse_roots, mode), w, h, mode = mode)
  }
  if (isTRUE(meta$is_garch) && !is.null(meta$sigma_t)) {
    dfv <- data.frame(date = meta$dates, value = as.numeric(meta$sigma_t), serie = "Ajusté", stringsAsFactors = FALSE)
    svgs$volatility <- gg_render(plot_fitted_observed(
      rbind(data.frame(date = meta$dates, value = abs(as.numeric(obs)), serie = "Observé", stringsAsFactors = FALSE),
            dfv), mode), w, h, mode = mode)
  }
  if (identical(model_id, "markov_switching") && !is.null(meta$extras$smoothed_prob)) {
    svgs$regime_probs <- gg_render(plot_regime_probs(meta$dates, meta$extras$smoothed_prob, mode), w, h, mode = mode)
  }
  if (identical(model_id, "var") && !is.null(meta$extras$stability_roots)) {
    svgs$stability <- gg_render(plot_var_stability(meta$extras$stability_roots, mode), w, h, mode = mode)
  }
  svgs
}

#' Diagnostics complets d'un run (tests + graphiques SVG). `rec` = enregistrement
#' du store (object + meta). Un warning n'empêche jamais de continuer.
#'
#' `with_confirmation` : les tests de confirmation ne sont calculés que sur
#' DEMANDE. En premier rendu, l'utilisateur voit les QUATRE tests principaux, de
#' même format, plus les graphiques. Les lancer d'office cassait la grille (une
#' confirmation isolée laissait une demi-ligne vide à côté d'elle) et noyait les
#' quatre tests connus sous des tests que personne n'avait demandés. Une hypothèse
#' dont le test primaire rejette est alors marquée « à confirmer » : c'est exact,
#' et cela dit à quoi sert le bouton.
# ==============================================================================
# DIAGNOSTICS MULTIVARIÉS (VAR et VECM) — batterie complète, avec cascade
# ------------------------------------------------------------------------------
# Un VAR recevait 4 tests et UN seul graphique ; un VECM n'en recevait AUCUN, et
# son message renvoyait à l'étape 8, où aucun test d'hypothèses n'existe. Les
# quatre hypothèses sont donc traitées ici, sur le même principe de CASCADE DE
# CONFIRMATION que l'univarié : un second test seulement si le primaire rejette,
# choisi pour le contexte, et jamais pour annuler le rejet mais pour en mesurer
# la solidité.
#
#   autocorrélation  : Portmanteau ajusté        → LM d'Edgerton-Shukur (petit n)
#   normalité        : Jarque-Bera de Lütkepohl  → asymétrie et aplatissement
#   homoscédasticité : ARCH-LM multivarié        → ARCH-LM par équation
#   stabilité        : OLS-CUSUM par équation (test de trajectoire, sans cascade)
#
# La CONDITION de stabilité (racines dans le cercle unité) n'est pas un test : ni
# statistique, ni p-value. Elle est présentée comme telle.
# ==============================================================================

#' Retards adaptatifs des tests multivariés.
#'
#' `lags.pt = 16` et `lags.multi = 5` étaient figés. Sur 57 points annuels et
#' 4 variables, 16 retards de Portmanteau réclament plus de degrés de liberté que
#' l'échantillon n'en offre : le test devient ininterprétable. On borne donc par
#' la taille de l'échantillon, tout en gardant h > p (sans quoi le test n'a rien
#' à détecter).
.mv_lags <- function(n, p, k, kind = c("pt", "arch", "bg")) {
  kind <- match.arg(kind)
  n <- max(10L, as.integer(n)); p <- max(1L, as.integer(p)); k <- max(1L, as.integer(k))
  if (kind == "pt") {
    # Au plus un quart de l'échantillon, et de quoi rester estimable en k².
    cap <- max(p + 1L, as.integer(floor(n / 4)))
    as.integer(min(16L, max(p + 1L, min(cap, as.integer(floor(n / (2 * k)))))))
  } else if (kind == "arch") {
    as.integer(min(5L, max(1L, as.integer(floor(n / (4 * k))))))
  } else {
    as.integer(min(5L, max(1L, min(p, as.integer(floor(n / (4 * k)))))))
  }
}

#' Matrice compagne d'un objet `vec2var`, puis ses valeurs propres.
#'
#' `vars::roots()` et `vars::stability()` REFUSENT un `vec2var` (« Please provide
#' an object of class varest »), vérifié. On construit donc la compagne à la main
#' depuis les matrices A du VAR équivalent. Résultat attendu, et c'est le point
#' pédagogique : un VECM de rang r sur k variables porte exactement k - r racines
#' unitaires PAR CONSTRUCTION. Appliquer « toutes les racines à l'intérieur du
#' cercle » y serait faux.
.vecm_roots <- function(vv) {
  A <- vv$A
  if (is.null(A) || length(A) == 0) return(NULL)
  K <- vv$K; p <- length(A)
  Amat <- do.call(cbind, A)
  comp <- matrix(0, K * p, K * p)
  comp[1:K, ] <- Amat
  if (p > 1) comp[(K + 1):(K * p), 1:(K * (p - 1))] <- diag(K * (p - 1))
  ev <- tryCatch(eigen(comp)$values, error = function(e) NULL)
  if (is.null(ev)) return(NULL)
  list(re = as.numeric(Re(ev)), im = as.numeric(Im(ev)), mod = as.numeric(Mod(ev)))
}

#' Batterie commune au VAR et au VECM. `obj` doit être accepté par les tests de
#' `vars` (un `varest`, ou un `vec2var` issu de `vars::vec2var`).
#' Renvoie tests[], svgs, by_hypothesis, global_status.
.mv_diagnostics <- function(obj, resid_m, n, p, k, mode, w, h, with_confirmation,
                            labels = NULL, roots = NULL, unit_roots_expected = 0L) {
  tests <- list()
  add <- function(t) tests[[length(tests) + 1L]] <<- t
  svgs <- list()
  lp <- .mv_lags(n, p, k, "pt")

  # ---- 1. Autocorrélation : Portmanteau AJUSTÉ (petit échantillon) ----------
  pt <- tryCatch(vars::serial.test(obj, lags.pt = lp, type = "PT.adjusted"), error = function(e) NULL)
  pt_reject <- FALSE
  if (!is.null(pt)) {
    pv <- unname(pt$serial$p.value); pt_reject <- is.finite(pv) && pv < 0.05
    add(.tc("portmanteau", sprintf("Portmanteau multivarié ajusté, %d retards", lp),
      "Les résidus du système ne sont pas autocorrélés.",
      "Il reste de l'autocorrélation dans les résidus du système.",
      stat = unname(pt$serial$statistic), pvalue = pv, reject = pt_reject,
      message_fr = if (pt_reject)
        "Autocorrélation résiduelle : l'ordre de retard retenu ne suffit pas à épuiser la dynamique. Augmentez p." else
        "Aucune autocorrélation résiduelle notable : l'ordre de retard retenu épuise la dynamique."))
  }
  # Cascade : le second test n'est lancé QUE si le primaire rejette.
  if (with_confirmation && pt_reject) {
    lb <- .mv_lags(n, p, k, "bg")
    # Version F d'Edgerton-Shukur : conçue pour les petits échantillons, là où la
    # version chi-deux du LM rejette trop souvent.
    es <- tryCatch(vars::serial.test(obj, lags.bg = lb, type = "ES"), error = function(e) NULL)
    if (!is.null(es)) {
      pv2 <- unname(es$serial$p.value)
      add(.tc("serial_es", sprintf("LM de Breusch-Godfrey multivarié, version F d'Edgerton-Shukur (%d retards)", lb),
        "Les résidus du système ne sont pas autocorrélés.",
        "Il reste de l'autocorrélation dans les résidus du système.",
        stat = unname(es$serial$statistic), pvalue = pv2,
        reject = is.finite(pv2) && pv2 < 0.05,
        role = "confirmation", parent_id = "portmanteau",
        why_fr = paste0(
          "Le Portmanteau rejette. La version F d'Edgerton-Shukur corrige la taille ",
          "du test en petit échantillon, là où la version usuelle rejette trop souvent : ",
          "elle mesure donc la SOLIDITÉ du rejet, elle ne l'annule pas."),
        message_fr = if (is.finite(pv2) && pv2 < 0.05)
          "Rejet CONFIRMÉ : l'autocorrélation résiduelle est réelle. Augmentez l'ordre de retard." else
          "Les deux tests divergent : le rejet du Portmanteau tient peut-être à la taille de l'échantillon. À prendre comme une réserve."))
    } else {
      add(.tc("serial_es", "Confirmation de l'autocorrélation", "—", "—", status = "ok",
        role = "confirmation", parent_id = "portmanteau",
        message_fr = "Aucun test de confirmation n'a pu être calculé sur ce système ; le rejet du Portmanteau reste seul."))
    }
  }

  # ---- 2. Normalité : Jarque-Bera multivarié de Lütkepohl -------------------
  norm <- tryCatch(vars::normality.test(obj, multivariate.only = TRUE), error = function(e) NULL)
  jb_reject <- FALSE
  if (!is.null(norm)) {
    pv <- unname(norm$jb.mul$JB$p.value); jb_reject <- is.finite(pv) && pv < 0.05
    add(.tc("jb_var", "Jarque-Bera multivarié (normalité)",
      "Les résidus du système sont gaussiens.", "Les résidus ne sont pas gaussiens.",
      stat = unname(norm$jb.mul$JB$statistic), pvalue = pv, reject = jb_reject,
      status = if (jb_reject) "warning" else "ok",
      message_fr = if (jb_reject)
        "Non-normalité : les coefficients restent valides, ce sont les intervalles de prévision qui deviennent approximatifs." else
        "Rien ne contredit la normalité des résidus."))
    if (with_confirmation && jb_reject) {
      # Le second regard ne cherche pas un autre verdict : il dit QUEL moment
      # échoue, ce qui est la seule information exploitable ici.
      sk <- norm$jb.mul$Skewness; ku <- norm$jb.mul$Kurtosis
      p_sk <- unname(sk$p.value); p_ku <- unname(ku$p.value)
      quoi <- if (is.finite(p_sk) && p_sk < 0.05 && is.finite(p_ku) && p_ku < 0.05)
          "l'asymétrie ET l'aplatissement"
        else if (is.finite(p_sk) && p_sk < 0.05) "l'asymétrie"
        else if (is.finite(p_ku) && p_ku < 0.05) "l'aplatissement"
        else "ni l'asymétrie ni l'aplatissement pris séparément"
      add(.tc("jb_decomp", "Décomposition : asymétrie et aplatissement",
        "Asymétrie et aplatissement conformes à une loi normale.",
        "L'un des deux moments s'en écarte.",
        stat = unname(sk$statistic), pvalue = p_sk,
        reject = (is.finite(p_sk) && p_sk < 0.05) || (is.finite(p_ku) && p_ku < 0.05),
        status = "warning", stat_label = "asymétrie",
        extra_stats = list(list(label = "aplatissement", value = round(unname(ku$statistic), 4)),
                           list(label = "p (aplatissement)", value = round(p_ku, 4))),
        role = "confirmation", parent_id = "jb_var",
        why_fr = paste0(
          "Jarque-Bera rejette la normalité, mais ne dit pas pourquoi. Sa décomposition ",
          "sépare les deux causes possibles : une distribution asymétrique, ou des ",
          "queues trop épaisses. Le remède n'est pas le même."),
        message_fr = sprintf("Ce qui s'écarte de la normale : %s.", quoi)))
    }
  }

  # ---- 3. Homoscédasticité : ARCH-LM multivarié ----------------------------
  la <- .mv_lags(n, p, k, "arch")
  archt <- tryCatch(vars::arch.test(obj, lags.multi = la, multivariate.only = !with_confirmation),
                    error = function(e) NULL)
  arch_reject <- FALSE
  if (!is.null(archt)) {
    pv <- unname(archt$arch.mul$p.value); arch_reject <- is.finite(pv) && pv < 0.05
    add(.tc("arch_var", sprintf("ARCH multivarié, %d retards (hétéroscédasticité)", la),
      "La variance des résidus du système est constante.",
      "La variance des résidus change dans le temps.",
      stat = unname(archt$arch.mul$statistic), pvalue = pv, reject = arch_reject,
      status = if (arch_reject) "warning" else "ok",
      message_fr = if (arch_reject)
        "Effets ARCH : la volatilité varie dans le temps. Les coefficients restent valides, les intervalles sont à prendre avec prudence." else
        "Rien ne contredit une variance constante."))
    if (with_confirmation && arch_reject && !is.null(archt$arch.uni)) {
      # Localiser : quelle(s) équation(s) portent l'hétéroscédasticité.
      uni <- archt$arch.uni
      pvs <- vapply(uni, function(u) unname(u$p.value), numeric(1))
      touche <- which(is.finite(pvs) & pvs < 0.05)
      noms <- if (!is.null(labels) && length(labels) == length(pvs)) labels else names(pvs)
      quels <- if (length(touche) == 0) "aucune équation prise isolément"
               else paste(noms[touche], collapse = ", ")
      add(.tc("arch_uni", "ARCH-LM par équation",
        "Variance constante dans chaque équation.", "Au moins une équation est hétéroscédastique.",
        stat = if (length(touche) > 0) unname(uni[[touche[1]]]$statistic) else NA_real_,
        pvalue = if (length(touche) > 0) pvs[touche[1]] else min(pvs, na.rm = TRUE),
        reject = length(touche) > 0, status = "warning",
        role = "confirmation", parent_id = "arch_var",
        why_fr = paste0(
          "Le test multivarié rejette pour le système entier. Le décliner équation ",
          "par équation LOCALISE le problème : une seule variable turbulente ne se ",
          "traite pas comme une turbulence générale."),
        message_fr = sprintf("Hétéroscédasticité localisée sur : %s.", quels)))
    }
  }

  # ---- 4. Stabilité : OLS-CUSUM par équation -------------------------------
  # `vars::stability()` renvoie un objet `efp` par équation, donc `sctest()` en
  # donne une statistique ET une p-value : c'est un vrai test, pas une lecture.
  stab <- tryCatch(vars::stability(obj, type = "OLS-CUSUM"), error = function(e) NULL)
  cusum_reject <- FALSE
  if (!is.null(stab) && length(stab$stability %||% list()) > 0) {
    pieces <- lapply(seq_along(stab$stability), function(i) {
      st <- tryCatch(strucchange::sctest(stab$stability[[i]]), error = function(e) NULL)
      if (is.null(st)) return(NULL)
      list(i = i, stat = unname(st$statistic), p = unname(st$p.value))
    })
    pieces <- Filter(Negate(is.null), pieces)
    if (length(pieces) > 0) {
      pvs <- vapply(pieces, function(x) x$p, numeric(1))
      worst <- which.min(pvs)
      cusum_reject <- is.finite(pvs[worst]) && pvs[worst] < 0.05
      noms <- if (!is.null(labels) && length(labels) >= length(pieces)) labels else
        vapply(pieces, function(x) paste("équation", x$i), character(1))
      instables <- noms[which(is.finite(pvs) & pvs < 0.05)]
      add(.tc("cusum_mv", "OLS-CUSUM par équation (stabilité des coefficients)",
        "Les coefficients de chaque équation restent stables sur la période.",
        "Au moins une équation voit ses coefficients changer.",
        stat = pieces[[worst]]$stat, pvalue = pvs[worst], reject = cusum_reject,
        stat_label = "statistique (équation la plus instable)",
        message_fr = if (cusum_reject)
          sprintf("Instabilité détectée sur : %s. Une rupture non traitée en amont est la cause la plus fréquente.",
                  paste(instables, collapse = ", ")) else
          "Aucune dérive détectée : les coefficients tiennent sur toute la période."))
    }
  }

  # ---- 5. Condition de stabilité : racines inverses ------------------------
  # Ce n'est PAS un test : ni statistique de test, ni p-value. C'est une condition
  # algébrique sur le polynôme caractéristique, et on le dit.
  if (!is.null(roots)) {
    tol <- 1e-6
    mods <- roots$mod
    n_unit <- sum(abs(mods - 1) < 1e-3)
    inside <- sum(mods < 1 - tol)
    outside <- sum(mods > 1 + 1e-3)
    if (unit_roots_expected > 0L) {
      okstab <- outside == 0L && n_unit <= unit_roots_expected
      msg <- sprintf(paste0(
        "%d racine(s) sur le cercle unité, pour %d attendue(s) par construction ",
        "(k - r) ; %d à l'intérieur. %s"),
        n_unit, unit_roots_expected, inside,
        if (okstab) "Le système se comporte comme un VECM de ce rang doit se comporter." else
        "Une racine est HORS du cercle : le système diverge, ce qu'un VECM ne devrait pas faire.")
      h0 <- sprintf("Un VECM de rang r sur k variables porte exactement k - r = %d racine(s) unitaire(s) ; les autres sont à l'intérieur du cercle.", unit_roots_expected)
    } else {
      okstab <- outside == 0L && n_unit == 0L
      msg <- if (okstab)
        sprintf("Les %d racines sont à l'intérieur du cercle unité : le système est stable, donc stationnaire.", length(mods)) else
        sprintf("%d racine(s) hors du cercle unité (module maximal %.3f) : le système est instable et ses prévisions divergeront.",
                outside + n_unit, max(mods))
      h0 <- "Toutes les racines inverses sont à l'intérieur du cercle unité."
    }
    add(.tc("stability", "Condition de stabilité (racines inverses)",
      h0, "Au moins une racine atteint ou dépasse le cercle unité.",
      stat = max(mods), pvalue = NA_real_, reject = !okstab,
      status = if (okstab) "ok" else "error", stat_label = "module maximal",
      message_fr = paste(msg, "Ce n'est pas un test statistique : c'est une condition algébrique, sans p-value.")))
    # Une racine SUR le cercle se distingue des autres : dans un VECM elle est
    # attendue (k - r par construction), dans un VAR elle signale l'instabilite.
    pts <- lapply(seq_along(roots$re), function(i)
      list(re = roots$re[i], im = roots$im[i],
           type = if (abs(mods[i] - 1) < 1e-3) "racine unitaire" else "racine"))
    svgs$inverse_roots <- tryCatch(
      gg_render(plot_inverse_roots(pts, mode), w, h, mode = mode), error = function(e) NULL)
    cusum_reject <- cusum_reject || FALSE
  } else {
    okstab <- TRUE
  }

  # ---- Graphiques de résidus, par équation ---------------------------------
  if (!is.null(resid_m) && is.matrix(resid_m) && ncol(resid_m) >= 1) {
    e1 <- as.numeric(resid_m[, 1])
    lbl1 <- if (!is.null(labels) && length(labels) >= 1) labels[1] else "1re équation"
    acf_df <- tryCatch({
      a <- stats::acf(e1, plot = FALSE, lag.max = min(24L, max(4L, floor(length(e1) / 4))))
      # La colonne s'appelle `value` : c'est le contrat de plot_resid_acf, et la
      # nommer `acf` faisait echouer le trace en silence (svg absent, sans erreur).
      data.frame(lag = as.numeric(a$lag)[-1], value = as.numeric(a$acf)[-1])
    }, error = function(e) NULL)
    if (!is.null(acf_df)) svgs$resid_acf <- tryCatch(
      gg_render(plot_resid_acf(acf_df, 1.96 / sqrt(length(e1)), mode), w, h, mode = mode),
      error = function(e) NULL)
    svgs$qq <- tryCatch(gg_render(plot_qq(e1, mode), w, h, mode = mode), error = function(e) NULL)
    cu <- tryCatch(cusum_data(NULL, e1), error = function(e) NULL)
    if (!is.null(cu)) svgs$cusum <- tryCatch(
      gg_render(plot_cusum(cu, mode), w, h, mode = mode), error = function(e) NULL)
    eq_label <- lbl1
  }
  svgs <- Filter(Negate(is.null), svgs)

  hypv <- list(
    autocorrelation = if (pt_reject) "violée" else "ok",
    normalite = if (jb_reject) "réserve" else "ok",
    homoscedasticite = if (arch_reject) "réserve" else "ok",
    stabilite = if (!okstab) "violée" else if (cusum_reject) "réserve" else "ok")
  global <- if (!okstab) "violées"
            else if (pt_reject) "violées"
            else if (cusum_reject || jb_reject || arch_reject) "réserves"
            else "satisfaites"
  n_pending <- sum(c(pt_reject, jb_reject, arch_reject))
  # `eq_label` voyage en CHAMP et non en attribut : jsonlite ne serialise pas les
  # attributs, et l'interface n'aurait jamais su de quelle equation il s'agit.
  list(tests = tests, svgs = svgs, by_hypothesis = hypv, global_status = global,
       eq_label = if (exists("eq_label", inherits = FALSE)) eq_label else NULL,
       n_pending_confirmations = as.integer(n_pending))
}

econ_diagnostics_payload <- function(rec, mode = "light", w = 8, h = 3.4,
                                     with_confirmation = FALSE) {
  kind <- rec$meta$residual_kind
  tests <- list(); svgs <- list()
  add <- function(t) if (!is.null(t)) tests[[length(tests) + 1L]] <<- t

  # ---------------- VAR (multivarié) ----------------
  if (kind == "var") {
    fit <- rec$object
    ex <- rec$meta$extras %||% rec$extras %||% list()
    k <- length(rec$meta$series %||% rec$series %||% character(0))
    if (k == 0L) k <- 1L
    n_used <- as.integer(rec$meta$n_obs %||% rec$n_obs %||% 50L)
    p_lag <- as.integer(ex$p %||% 1L)
    resid_m <- tryCatch(stats::residuals(fit), error = function(e) NULL)
    roots <- if (!is.null(ex$roots_re)) {
      list(re = as.numeric(ex$roots_re), im = as.numeric(ex$roots_im),
           mod = as.numeric(ex$stability_roots))
    } else if (!is.null(ex$stability_roots)) {
      # Ajustements d'avant ce lot : seuls les modules avaient été conservés. On
      # les réutilise pour la CONDITION de stabilité ; le cercle unité, lui, sera
      # simplement moins précis, faute de partie imaginaire.
      list(re = as.numeric(ex$stability_roots), im = rep(0, length(ex$stability_roots)),
           mod = as.numeric(ex$stability_roots))
    } else NULL
    d <- .mv_diagnostics(fit, resid_m, n_used, p_lag, k, mode, w, h, with_confirmation,
                         labels = rec$meta$labels %||% rec$labels, roots = roots,
                         unit_roots_expected = 0L)
    return(list(tests = d$tests, svgs = d$svgs, by_hypothesis = d$by_hypothesis,
      global_status = d$global_status,
      confirmation_available = d$n_pending_confirmations > 0L,
      confirmation_done = isTRUE(with_confirmation),
      n_pending_confirmations = if (isTRUE(with_confirmation)) 0L else d$n_pending_confirmations,
      eq_label = d$eq_label,
      global_fr = var_global_fr(d$global_status)))
  }

  # ---------------- VECM ----------------
  if (kind == "vecm") {
    # `vars::vec2var()` convertit la représentation à correction d'erreur en son
    # VAR équivalent, et CET objet est accepté par serial.test, normality.test et
    # arch.test (vérifié en R). Le VECM n'avait AUCUN test, et son message
    # renvoyait à l'étape 8, où il n'existe aucun test d'hypothèses : la promesse
    # n'était tenue nulle part.
    obj <- rec$object
    jo <- obj$ca_jo
    ex <- rec$meta$extras %||% rec$extras %||% list()
    r_rank <- as.integer(ex$rank %||% 1L)
    K_lag <- as.integer(ex$K %||% 2L)
    vv <- tryCatch(vars::vec2var(jo, r = r_rank), error = function(e) NULL)
    if (is.null(vv)) {
      add(.tc("vecm_info", "Validation du VECM", "Sans objet", "Sans objet", status = "warning",
        message_fr = paste0(
          "La représentation VAR équivalente n'a pas pu être construite : les tests ",
          "d'hypothèses du système ne sont pas calculables sur ce modèle.")))
      return(list(tests = tests, svgs = svgs, global_status = "réserves",
        confirmation_available = FALSE, confirmation_done = FALSE,
        n_pending_confirmations = 0L,
        global_fr = "Diagnostics du système indisponibles sur ce VECM."))
    }
    k <- as.integer(vv$K %||% length(rec$meta$series %||% rec$series))
    n_used <- as.integer(rec$meta$n_obs %||% rec$n_obs %||% 50L)
    # `stats::residuals()` ne rend pas toujours une matrice sur un `vec2var` : on
    # retombe sur le champ `resid` de l'objet, qui la porte toujours.
    resid_m <- tryCatch(stats::residuals(vv), error = function(e) NULL)
    if (!is.matrix(resid_m)) resid_m <- tryCatch(as.matrix(vv$resid), error = function(e) NULL)
    rt <- .vecm_roots(vv)
    d <- .mv_diagnostics(vv, resid_m, n_used, K_lag, k, mode, w, h, with_confirmation,
                         labels = rec$meta$labels %||% rec$labels, roots = rt,
                         unit_roots_expected = max(0L, k - r_rank))
    # La carte « Rang de cointégration retenu » a été RETIRÉE de la vérification
    # des hypothèses. Ce n'était pas un test : elle affichait « Sans objet » en H0
    # comme en H1, dans une section où toutes les autres cartes portent une
    # hypothèse nulle et un verdict. Le rang est une décision déjà prise, et déjà
    # affichée à l'estimation ; la rappeler en tête de liste occupait la première
    # place sans rien vérifier. Le nombre de racines unitaires attendues PAR
    # CONSTRUCTION reste transmis à `.mv_diagnostics()` par `unit_roots_expected`,
    # qui en tient compte pour juger la stabilité : l'information utile n'est pas
    # perdue, elle est simplement là où elle sert.
    return(list(tests = d$tests, svgs = d$svgs, by_hypothesis = d$by_hypothesis,
      global_status = d$global_status,
      confirmation_available = d$n_pending_confirmations > 0L,
      confirmation_done = isTRUE(with_confirmation),
      n_pending_confirmations = if (isTRUE(with_confirmation)) 0L else d$n_pending_confirmations,
      eq_label = d$eq_label,
      global_fr = var_global_fr(d$global_status)))
  }

  # ---------------- Univarié (résidu vecteur) ----------------
  resid <- econ_residuals(rec)
  if (is.null(resid) || length(resid) < 8 || all(!is.finite(resid))) {
    return(list(tests = list(.tc("na", "Diagnostics indisponibles", "—", "—", status = "warning",
      message_fr = "Résidus insuffisants pour les tests de diagnostic sur ce modèle.")),
      svgs = list(), global_status = "réserves",
      confirmation_available = FALSE, confirmation_done = FALSE, n_pending_confirmations = 0L,
      global_fr = "Diagnostics non concluants (résidus insuffisants)."))
  }
  resid <- as.numeric(resid); resid_f <- resid[is.finite(resid)]
  fitdf <- econ_n_params(rec); period <- rec$meta$period %||% 1L
  nres <- length(resid_f)

  # ACF des résidus : calculée ici plutôt qu'au moment du dessin, parce qu'elle
  # sert AUSSI à formuler le conseil quand l'autocorrélation est confirmée.
  ci <- stats::qnorm(0.975) / sqrt(nres)
  lag_max <- as.integer(min(max(10L, 2L * period), max(1L, floor(nres / 3))))
  ac <- stats::acf(resid_f, lag.max = lag_max, plot = FALSE, na.action = stats::na.pass)$acf[-1]

  # Statut par hypothèse : "ok" | "à confirmer" | "réserve" | "violée" | "non testée".
  # « à confirmer » est l'état d'un rejet dont la contre-épreuve n'a pas encore été
  # demandée : il ne préjuge de rien, et il nomme ce qu'il reste à faire.
  hyp <- list(autocorrelation = "non testée", normalite = "non testée",
              homoscedasticite = "non testée", stabilite = "non testée")

  # ---- 1) AUTOCORRÉLATION — Ljung-Box, puis Breusch-Godfrey en confirmation ----
  L_dec <- lb_decisive_lag(nres, fitdf, period)
  lb_dec <- tryCatch(stats::Box.test(resid_f, lag = L_dec, type = "Ljung-Box",
                                     fitdf = min(fitdf, L_dec - 1L)), error = function(e) NULL)
  lb_all <- Filter(Negate(is.null), ljung_box_multi(resid_f, fitdf = fitdf, period = period))
  lb_reject <- FALSE
  if (!is.null(lb_dec)) {
    lb_p <- unname(lb_dec$p.value)
    lb_reject <- is.finite(lb_p) && lb_p < 0.05
    # Les autres retards restent affichés comme repères, sans voix au chapitre.
    lb_stats <- lapply(Filter(function(x) x$lag != L_dec, lb_all),
                       function(x) list(label = sprintf("Q(%d) repère", x$lag), value = round(x$stat, 2)))
    add(.tc("ljung_box", "Ljung-Box (autocorrélation des résidus)",
      "Résidus non autocorrélés (bruit blanc).", "Autocorrélation résiduelle présente.",
      stat = unname(lb_dec$statistic), pvalue = lb_p, reject = lb_reject,
      status = if (lb_reject) "error" else "ok", stat_label = sprintf("Q(%d)", L_dec),
      extra_stats = lb_stats,
      message_fr = if (lb_reject)
        sprintf("Autocorrélation résiduelle au retard décisif %d : le modèle laisse de la structure. %s",
                L_dec, acf_advice_fr(ac, ci, period)) else
        sprintf("Les résidus se comportent comme un bruit blanc jusqu'au retard %d : la structure temporelle est captée.", L_dec)))
    hyp$autocorrelation <- if (lb_reject) "à confirmer" else "ok"
  }

  if (lb_reject && with_confirmation) {
    # Ordre du LM : le retard décisif, plafonné pour garder de la puissance —
    # au-delà de n/8 régresseurs auxiliaires, le test ne distingue plus rien.
    bg_order <- max(1L, min(L_dec, as.integer(floor(nres / 8))))
    xr <- if (identical(rec$meta$residual_kind, "arima")) rec$meta$xreg_matrix else NULL
    bg <- breusch_godfrey(resid_f, p = bg_order, xreg = xr)
    if (is.null(bg)) {
      hyp$autocorrelation <- "violée"
      add(.tc("bg_unavailable", "Breusch-Godfrey (confirmation indisponible)",
        "—", "—", status = "warning", role = "confirmation", parent_id = "ljung_box",
        message_fr = "Le test de confirmation n'a pas pu être calculé (trop peu de résidus exploitables pour l'ordre demandé). Le verdict repose donc sur le seul Ljung-Box."))
    } else {
      bg_reject <- is.finite(bg$p_value) && bg$p_value < 0.05
      hyp$autocorrelation <- if (bg_reject) "violée" else "réserve"
      add(.tc("breusch_godfrey", "Breusch-Godfrey (confirmation de l'autocorrélation)",
        sprintf("Pas d'autocorrélation des résidus jusqu'à l'ordre %d.", bg$order),
        "Autocorrélation présente (test du multiplicateur de Lagrange).",
        stat = bg$stat, pvalue = bg$p_value, reject = bg_reject,
        status = if (bg_reject) "error" else "warning",
        stat_label = sprintf("n·R² (ordre %d)", bg$order),
        role = "confirmation", parent_id = "ljung_box",
        why_fr = "Ljung-Box somme des autocorrélations empiriques ; Breusch-Godfrey est un test LM conditionnel, qui régresse les résidus sur leurs propres retards ET sur les régresseurs du modèle. Deux chemins différents vers la même question.",
        message_fr = if (bg_reject)
          sprintf("Les deux tests rejettent : l'autocorrélation résiduelle est CONFIRMÉE, il faut y remédier. %s",
                  acf_advice_fr(ac, ci, period)) else
          "Les deux tests divergent : Ljung-Box rejette, Breusch-Godfrey non. Le rejet n'est donc pas confirmé : il tient sans doute à un ou deux retards isolés plutôt qu'à une structure manquée. Regardez l'amplitude des pics de l'ACF avant d'ajouter un paramètre."))
    }
  }
  # Modèles de moyenne conditionnelle GARCH : Ljung-Box AUSSI sur les carrés.
  if (kind == "garch") {
    lb2 <- Filter(Negate(is.null), ljung_box_multi(resid_f^2, fitdf = 0L, period = period))
    lb2_reject <- any(vapply(lb2, function(x) is.finite(x$p_value) && x$p_value < 0.05, logical(1)))
    if (length(lb2) > 0) { worst2 <- lb2[[which.min(vapply(lb2, function(x) x$p_value, numeric(1)))]]
      add(.tc("ljung_box_sq", "Ljung-Box sur résidus standardisés AU CARRÉ",
        "Plus d'effet ARCH résiduel (variance bien captée).", "Effet ARCH résiduel subsistant.",
        stat = worst2$stat, pvalue = worst2$p_value, reject = lb2_reject,
        status = if (lb2_reject) "warning" else "ok", stat_label = sprintf("Q²(%d)", worst2$lag),
        message_fr = if (lb2_reject)
          "Il reste de l'hétéroscédasticité : augmentez l'ordre GARCH." else
          "La dynamique de variance est bien captée (pas d'ARCH résiduel).")) }
    sb <- tryCatch(rugarch::signbias(rec$object), error = function(e) NULL)
    if (!is.null(sb)) { jp <- sb["Joint Effect", "prob"]
      add(.tc("signbias", "Biais de signe (Engle-Ng)",
        "Pas d'asymétrie : chocs + et − ont le même effet sur la variance.",
        "Asymétrie (effet de levier) : justifie EGARCH/TGARCH.",
        stat = sb["Joint Effect", "t-value"], pvalue = jp, reject = is.finite(jp) && jp < 0.05,
        status = if (is.finite(jp) && jp < 0.05) "warning" else "ok",
        message_fr = if (is.finite(jp) && jp < 0.05)
          "Asymétrie significative : un modèle à levier (EGARCH/TGARCH) est justifié." else
          "Pas d'asymétrie marquée : un GARCH symétrique suffit.")) }
  }

  # ---- 2) NORMALITÉ — Jarque-Bera, puis un test de forme en confirmation ----
  mo <- resid_moments(resid_f)
  mo_stats <- list(
    list(label = "asymétrie", value = round(mo$skew, 3)),
    list(label = "excès d'aplatissement", value = round(mo$exkurt, 3)))
  # L'effet ARCH sert à orienter l'action quand la non-normalité est confirmée :
  # des queues épaisses AVEC regroupement de volatilité, ce n'est pas un défaut à
  # corriger, c'est une structure à modéliser.
  arch <- if (kind != "garch")
    tryCatch(FinTS::ArchTest(resid_f, lags = min(12L, max(1L, floor(nres / 5)))), error = function(e) NULL)
    else NULL
  arch_p <- if (is.null(arch)) NA_real_ else unname(arch$p.value)
  arch_reject <- is.finite(arch_p) && arch_p < 0.05

  jb <- tryCatch(tseries::jarque.bera.test(resid_f), error = function(e) NULL)
  if (!is.null(jb)) {
    jb_p <- unname(jb$p.value); jb_reject <- is.finite(jb_p) && jb_p < 0.05
    add(.tc("jarque_bera", "Jarque-Bera (normalité des résidus)",
      "Résidus gaussiens.", "Résidus non gaussiens (asymétrie / aplatissement).",
      stat = unname(jb$statistic), pvalue = jb_p, reject = jb_reject,
      status = if (jb_reject) "warning" else "ok", extra_stats = mo_stats,
      message_fr = if (jb_reject)
        "Jarque-Bera rejette la normalité. Ce test ne regarde que l'asymétrie et l'aplatissement, et rejette vite sur des résidus réels : un second test va dire si le rejet tient." else
        "Normalité plausible : l'inférence gaussienne est justifiée."))
    hyp$normalite <- if (jb_reject) "à confirmer" else "ok"

    if (jb_reject && with_confirmation) {
      nc <- normality_confirm(resid_f)
      if (is.null(nc)) {
        add(.tc("normality_unavailable", "Confirmation de la normalité indisponible",
          "—", "—", status = "warning", role = "confirmation", parent_id = "jarque_bera",
          message_fr = sprintf("Aucun test de confirmation approprié n'est disponible sur ce serveur pour %d résidus (le paquet R « nortest » est absent). Le verdict repose donc sur le seul Jarque-Bera.", nres)))
      } else {
        nc_reject <- is.finite(nc$p_value) && nc$p_value < 0.05
        hyp$normalite <- if (nc_reject) "violée" else "réserve"
        add(.tc(nc$id, nc$label_fr, nc$h0_fr, nc$h1_fr,
          stat = nc$stat, pvalue = nc$p_value, reject = nc_reject,
          status = if (nc_reject) "warning" else "ok", stat_label = nc$stat_label,
          role = "confirmation", parent_id = "jarque_bera", why_fr = nc$why_fr,
          message_fr = if (nc_reject)
            normality_action_fr(mo, arch_reject, rec, resid_f) else
            "Les deux tests divergent : Jarque-Bera rejette, celui-ci non. L'écart à la normalité est donc limite, et vraisemblablement dû à quelques valeurs extrêmes plutôt qu'à une forme de distribution franchement différente. Les prévisions ponctuelles ne sont pas concernées ; gardez seulement à l'esprit que les intervalles sont un peu optimistes."))
      }
    }
  }

  # ---- 3) HOMOSCÉDASTICITÉ — ARCH-LM, puis McLeod-Li ou Breusch-Pagan ----
  if (!is.null(arch)) {
    add(.tc("arch_lm", "ARCH-LM (hétéroscédasticité conditionnelle)",
      "Variance conditionnelle constante (homoscédasticité).", "Effet ARCH : regroupements de volatilité.",
      stat = unname(arch$statistic), pvalue = arch_p, reject = arch_reject,
      status = if (arch_reject) "warning" else "ok",
      message_fr = if (arch_reject)
        "Effet ARCH détecté dans les résidus : la variance ne serait pas constante. Un second test va dire si le constat tient." else
        "Pas d'effet ARCH : variance résiduelle stable."))
    hyp$homoscedasticite <- if (arch_reject) "à confirmer" else "ok"

    if (arch_reject && with_confirmation) {
      hc <- homoscedasticity_confirm(rec, resid_f, L_dec)
      if (is.null(hc)) {
        add(.tc("homosced_unavailable", "Confirmation de l'homoscédasticité indisponible",
          "—", "—", status = "warning", role = "confirmation", parent_id = "arch_lm",
          message_fr = "Le test de confirmation n'a pas pu être calculé sur ce modèle. Le verdict repose donc sur le seul ARCH-LM."))
      } else {
        hc_reject <- is.finite(hc$p_value) && hc$p_value < 0.05
        hyp$homoscedasticite <- if (hc_reject) "violée" else "réserve"
        add(.tc(hc$id, hc$label_fr, hc$h0_fr, hc$h1_fr,
          stat = hc$stat, pvalue = hc$p_value, reject = hc_reject,
          status = if (hc_reject) "warning" else "ok", stat_label = hc$stat_label,
          role = "confirmation", parent_id = "arch_lm", why_fr = hc$why_fr,
          message_fr = if (hc_reject)
            "Les deux tests rejettent : l'hétéroscédasticité est CONFIRMÉE. Les prévisions ponctuelles restent valides, mais les intervalles sont trop étroits dans les périodes agitées et trop larges dans les périodes calmes. Le module Volatilité (GARCH) modélise cette variance conditionnelle plutôt que de la subir." else
            "Les deux tests divergent : ARCH-LM rejette, celui-ci non. Le constat n'est pas confirmé : passer à un modèle de volatilité serait prématuré sur cette seule base."))
      }
    }
  }

  # Modèles GARCH : l'hypothèse de variance est jugée par le Ljung-Box sur les
  # carrés, calculé plus haut — le test primaire est déjà celui de la confirmation
  # des autres familles, il n'y a rien à ajouter derrière.
  if (kind == "garch") {
    lb2_t <- Filter(function(t) identical(t$id, "ljung_box_sq"), tests)
    if (length(lb2_t) > 0) hyp$homoscedasticite <- if (isTRUE(lb2_t[[1]]$reject)) "violée" else "ok"
  }

  # ---- 4) STABILITÉ — CUSUM (test de trajectoire : pas de second test) ----
  cusum <- tryCatch(cusum_data(rec, resid_f), error = function(e) NULL)
  if (!is.null(cusum)) {
    add(.tc("cusum", "Stabilité des paramètres (CUSUM)",
      "Paramètres stables sur la période.", "Instabilité / rupture des paramètres.",
      stat = cusum$max_excursion, pvalue = NA_real_, reject = cusum$crossed,
      status = if (cusum$crossed) "warning" else "ok", stat_label = "excursion max",
      message_fr = if (cusum$crossed)
        "Le CUSUM franchit sa bande de confiance : les paramètres ne sont pas stables sur toute la période. Le CUSUM est déjà un test de TRAJECTOIRE, qu'un second test ponctuel ne confirmerait pas utilement : pour aller plus loin, ce sont les tests de rupture des étapes 3 et 4 (sup-F, Bai-Perron, Zivot-Andrews) qui datent la rupture et permettent de poser une indicatrice." else
        "Le CUSUM reste dans sa bande : paramètres stables sur la période."))
    hyp$stabilite <- if (cusum$crossed) "réserve" else "ok"
    svgs$cusum <- gg_render(plot_cusum(cusum, mode), w, h, mode = mode)
  }

  # ---- Graphiques : ACF des résidus, QQ-plot, histogramme/densité ----
  df_acf <- data.frame(lag = seq_along(ac), value = as.numeric(ac))
  svgs$resid_acf <- gg_render(plot_resid_acf(df_acf, ci, mode), w, h, mode = mode)
  svgs$qq <- gg_render(plot_qq(resid_f, mode), w, h, mode = mode)
  svgs$hist <- gg_render(plot_resid_hist(resid_f, mode), w, h, mode = mode)

  # ---- Statut global ----
  # Seule l'autocorrélation invalide un modèle de prévision : elle dit qu'il reste
  # du prévisible dans les erreurs. La non-normalité et l'hétéroscédasticité
  # portent sur les INTERVALLES, pas sur la moyenne prévue : elles appellent une
  # réserve, jamais un rejet.
  #
  # Tant que la contre-épreuve n'a pas été demandée, le test PRIMAIRE fait foi :
  # « à confirmer » compte donc comme un rejet. Lancer la confirmation ne peut
  # qu'adoucir le verdict (rejet non confirmé -> réserve), jamais l'aggraver. Le
  # statut reste ainsi prudent par défaut.
  ac_bad <- hyp$autocorrelation %in% c("violée", "à confirmer")
  global <- if (ac_bad) "violées"
            else if (any(unlist(hyp) %in% c("réserve", "violée", "à confirmer"))) "réserves"
            else "satisfaites"

  # Une confirmation est PROPOSABLE dès qu'un test primaire rejette et qu'elle n'a
  # pas encore été lancée. Le frontend en fait son bouton.
  pending <- sum(unlist(hyp) == "à confirmer")

  list(tests = tests, svgs = svgs, by_hypothesis = hyp,
       confirmation_available = pending > 0, confirmation_done = isTRUE(with_confirmation),
       n_pending_confirmations = pending,
       global_status = global,
       global_fr = univ_global_fr(global, lb_reject, pending))
}

#' Action proposée quand la non-normalité est CONFIRMÉE par les deux tests.
#' L'orientation vient des moments, pas des p-values : la cause décide du remède.
normality_action_fr <- function(mo, arch_reject, rec, resid_f) {
  skew <- mo$skew %||% NA_real_; exk <- mo$exkurt %||% NA_real_
  head <- "Les deux tests rejettent : la non-normalité est CONFIRMÉE. Elle n'affecte pas les prévisions ponctuelles, mais fausse les intervalles. "
  if (is.finite(skew) && abs(skew) > 0.75)
    return(paste0(head, sprintf("L'asymétrie est marquée (%.2f) : c'est la signature d'une variance qui croît avec le niveau. Une transformation logarithmique ou Box-Cox à l'étape 3 la corrige le plus souvent.", skew)))
  if (is.finite(exk) && exk > 1 && isTRUE(arch_reject))
    return(paste0(head, sprintf("L'excès d'aplatissement est net (%.2f) ET l'ARCH-LM détecte un regroupement de volatilité : les queues épaisses ne sont pas un défaut à corriger, c'est une STRUCTURE à modéliser. Le module Volatilité (GARCH) est fait pour cela.", exk)))
  if (is.finite(exk) && exk > 1) {
    dts <- extreme_resid_dates(rec, resid_f, 3L)
    return(paste0(head, sprintf("L'excès d'aplatissement est net (%.2f) sans regroupement de volatilité : quelques observations extrêmes en sont responsables%s. Si elles correspondent à des événements réels, traitez-les par une indicatrice à l'étape 3 plutôt qu'en les supprimant.",
      exk, if (nzchar(dts)) sprintf(" (les plus grands résidus tombent le %s)", dts) else "")))
  }
  paste0(head, "Ni asymétrie marquée ni queues franchement épaisses : l'écart est diffus. Gardez ce modèle, mais tenez ses intervalles de prévision pour optimistes.")
}

#' Dates des `k` résidus les plus extrêmes, en français. Nommer les dates vaut
#' mieux que « quelques valeurs extrêmes » : on peut aller voir ce qui s'est passé.
extreme_resid_dates <- function(rec, resid_f, k = 3L) {
  d <- rec$meta$dates
  if (is.null(d) || length(d) != length(resid_f)) return("")
  idx <- utils::head(order(abs(resid_f), decreasing = TRUE), k)
  paste(format(as.Date(d[sort(idx)]), "%Y-%m-%d"), collapse = ", ")
}

var_global_fr <- function(g) switch(g,
  "violées" = "Hypothèses VIOLÉES : le VAR est instable ; révisez l'ordre ou la stationnarité des séries.",
  "réserves" = "Hypothèses avec RÉSERVES : autocorrélation ou effets ARCH résiduels ; augmentez l'ordre p si besoin.",
  "Hypothèses SATISFAITES : VAR stable, résidus sans autocorrélation notable.")
univ_global_fr <- function(g, lb_reject, pending = 0L) {
  suite <- if (pending > 0)
    sprintf(" %d test%s primaire%s rejette%s : lancez les tests de confirmation sous les graphiques pour savoir si le rejet tient.",
            pending, if (pending > 1) "s" else "", if (pending > 1) "s" else "",
            if (pending > 1) "nt" else "")
    else ""
  base <- switch(g,
    "violées" = "Hypothèses VIOLÉES : l'autocorrélation résiduelle rejette. Le modèle laisse du prévisible dans ses erreurs, et c'est le seul défaut qui invalide vraiment une prévision.",
    "réserves" = "Hypothèses avec RÉSERVES : la structure temporelle est captée, mais au moins une hypothèse secondaire (normalité, homoscédasticité, stabilité) montre un écart. Ces écarts portent sur les INTERVALLES de prévision, pas sur la moyenne prévue.",
    "Hypothèses SATISFAITES : résidus proches d'un bruit blanc gaussien homoscédastique et stable.")
  paste0(base, suite)
}

#' Données du CUSUM (OLS-CUSUM de Ploberger-Krämer) : processus de fluctuation
#' empirique W(t) = Σ_{i≤t} eᵢ / (σ̂·√n), comparé à la bande a·(1 + 2t/n), a=0,948
#' à 5 %. Le facteur 1/√n rend le processus O(1) : sous stabilité, W(t) reste dans
#' la bande avec 95 % de probabilité (sans lui, un modèle correct « franchirait »
#' à tort la bande). Franchir la bande = instabilité des paramètres.
cusum_data <- function(rec, resid) {
  s <- stats::sd(resid); if (!is.finite(s) || s == 0) return(NULL)
  n <- length(resid); tt <- seq_len(n)
  proc <- cumsum(resid) / (s * sqrt(n))
  bound <- 0.948 * (1 + 2 * (tt / n))
  list(t = tt, value = as.numeric(proc), upper = as.numeric(bound), lower = as.numeric(-bound),
       max_excursion = max(abs(proc)), crossed = any(abs(proc) > bound))
}

# ==============================================================================
# PRÉ-TESTS (préalables à l'estimation, selon le modèle)
# ==============================================================================

econ_pretests <- function(sid, sp, model_id, series, res) {
  m <- registry_find(model_id)
  if (is.null(m)) { res$status <- 400; return(list(err = list(error = TRUE, message_fr = "Modèle inconnu."))) }
  fam <- m$module
  tests <- list(); info <- list()
  add <- function(t) tests[[length(tests) + 1L]] <<- t

  # --- Volatilité : effet ARCH sur les rendements ---
  if (fam == "volatilite") {
    s <- series[1]; r <- econ_returns(sp_vector(sp, s), sp$dates)
    at <- tryCatch(FinTS::ArchTest(r$values, lags = min(12L, max(1L, floor(length(r$values)/5)))), error = function(e) NULL)
    if (is.null(at)) return(list(err = list(error = TRUE, message_fr = "Le test ARCH-LM n'a pas pu être calculé sur les rendements.")))
    ap <- unname(at$p.value); plausible <- is.finite(ap) && ap < 0.05
    add(.tc("arch_lm_pre", "ARCH-LM sur les rendements",
      "Pas d'effet ARCH (variance conditionnelle constante).", "Effet ARCH : la volatilité se regroupe.",
      stat = unname(at$statistic), pvalue = ap, reject = plausible,
      status = if (plausible) "ok" else "warning",
      message_fr = if (plausible)
        "Effet ARCH significatif : un modèle de volatilité (GARCH…) est justifié." else
        "Pas d'effet ARCH net : un modèle de volatilité n'est pas nécessairement justifié (vous pouvez tout de même estimer, à titre exploratoire)."))
    info$arch_plausible <- plausible
    return(list(tests = tests, info = info, arch_plausible = plausible,
      headline_fr = if (plausible) "L'effet ARCH est plausible : les modèles de volatilité sont activés." else
        "Effet ARCH peu marqué : les modèles restent accessibles, mais leur intérêt est limité ici."))
  }

  # --- Multivarié : sélection de retard, Johansen, bornes ---
  if (fam == "multivarie") {
    if (length(series) < 2) return(list(err = list(error = TRUE, message_fr = "Sélectionnez au moins 2 séries.")))
    mm <- econ_multivar_matrix(sp, series); M <- mm$matrix
    colnames(M) <- make.names(series, unique = TRUE)
    if (model_id == "var") {
      sel <- tryCatch(vars::VARselect(M, lag.max = min(12L, floor(nrow(M)/4)), type = "const"), error = function(e) NULL)
      if (!is.null(sel)) {
        crit <- sel$criteria
        rows <- lapply(seq_len(ncol(crit)), function(j) list(
          p = j, AIC = crit["AIC(n)", j], HQ = crit["HQ(n)", j],
          SC = crit["SC(n)", j], FPE = crit["FPE(n)", j]))
        info$lag_selection <- list(table = rows, selected = as.list(sel$selection))
        info$suggested_p <- unname(sel$selection["AIC(n)"])
      }
      return(list(tests = tests, info = info, headline_fr = sprintf(
        "Retard suggéré : p = %s (AIC). Comparez AIC/HQ/SC/FPE dans le tableau avant d'estimer le VAR.",
        info$suggested_p %||% "?")))
    }
    if (model_id == "vecm") {
      jo <- tryCatch(urca::ca.jo(M, type = "trace", ecdet = "const", K = 2, spec = "transitory"), error = function(e) NULL)
      if (is.null(jo)) return(list(err = list(error = TRUE, message_fr = "Le test de Johansen n'a pas pu être calculé.")))
      stt <- as.numeric(jo@teststat); cv <- jo@cval
      hyp <- rownames(cv)
      # rang = nb d'hypothèses r≤i rejetées (stat > cv5), en partant du haut.
      rank <- 0L
      for (i in rev(seq_along(stt))) { if (stt[i] > cv[i, 2]) { rank <- length(stt) - i + 1L; break } }
      for (i in seq_along(stt)) add(.tc(paste0("johansen_", i),
        sprintf("Johansen (trace) : %s", hyp[i]),
        "Au plus i relations de cointégration.", "Davantage de relations de cointégration.",
        stat = stt[i], pvalue = NA_real_, reject = stt[i] > cv[i, 2], status = if (stt[i] > cv[i, 2]) "ok" else "warning",
        stat_label = "trace", extra_stats = list(list(label = "cv 5%", value = round(cv[i, 2], 2))),
        message_fr = if (stt[i] > cv[i, 2]) "La statistique de trace dépasse la valeur critique à 5 % : on rejette cette borne." else
          "La trace ne dépasse pas la valeur critique : on ne rejette pas."))
      info$rank <- rank
      return(list(tests = tests, info = info, suggested_r = rank, headline_fr = sprintf(
        "Test de Johansen : rang de cointégration estimé r = %d. %s", rank,
        if (rank >= 1) "Une relation d'équilibre de long terme existe → VECM justifié." else
          "Aucune cointégration détectée → préférez un VAR en différences.")))
    }
    if (model_id == "ardl_ecm") {
      bt <- tryCatch(ardl_bounds_test(sp, series), error = function(e) NULL)
      if (is.null(bt)) return(list(err = list(error = TRUE, message_fr = "Le test aux bornes n'a pas pu être calculé.")))
      add(.tc("pss_bounds", "Test aux bornes de Pesaran-Shin-Smith",
        "Pas de relation de niveau (coefficients de long terme nuls).", "Relation de niveau (cointégration) existante.",
        stat = bt$F, pvalue = NA_real_, reject = bt$decision == "cointegration",
        status = if (bt$decision == "cointegration") "ok" else "warning",
        stat_label = "F", extra_stats = list(
          list(label = sprintf("borne I(0) 5%%"), value = bt$lower),
          list(label = sprintf("borne I(1) 5%%"), value = bt$upper)),
        message_fr = bt$message_fr))
      return(list(tests = tests, info = list(k = bt$k), headline_fr = bt$headline_fr))
    }
  }

  # --- Autres : avertissement taille d'échantillon vs nb de paramètres ---
  s <- series[1]; n <- length(fill_internal_na(sp_vector(sp, s)))
  add(.tc("sample_size", "Taille d'échantillon",
    "—", "—", stat = n, pvalue = NA_real_, reject = FALSE, status = if (n < 30) "warning" else "ok",
    stat_label = "n", message_fr = if (n < 30)
      "Échantillon court (< 30) : les estimations et les tests sont peu fiables ; interprétez avec prudence." else
      "Taille d'échantillon suffisante pour une estimation raisonnable."))
  list(tests = tests, info = info, headline_fr = "Aucun pré-test spécifique pour ce modèle ; l'estimation peut se lancer directement.")
}

#' Test aux bornes de Pesaran-Shin-Smith (approximation) : F-test de nullité
#' conjointe des niveaux retardés dans l'ECM, comparé aux bornes I(0)/I(1) à 5 %.
ardl_bounds_test <- function(sp, series, p = 1L, q = 1L) {
  mm <- econ_multivar_matrix(sp, series); M <- mm$matrix
  colnames(M) <- make.names(series, unique = TRUE)
  z <- stats::ts(M); dep_c <- colnames(z)[1]; reg_c <- colnames(z)[-1]
  level_terms <- c(sprintf("L(%s, 1)", dep_c), vapply(reg_c, function(rc) sprintf("L(%s, 1)", rc), character(1)))
  rhs <- c(sprintf("L(d(%s), 1:%d)", dep_c, p),
           unlist(lapply(reg_c, function(rc) sprintf("L(d(%s), 0:%d)", rc, q))), level_terms)
  fml <- stats::as.formula(sprintf("d(%s) ~ %s", dep_c, paste(rhs, collapse = " + ")))
  fit <- dynlm::dynlm(fml, data = z)
  # F-test de nullité conjointe des `level_terms`.
  cf <- names(stats::coef(fit))
  lvl_idx <- which(cf %in% gsub("\\s", "", make.names(level_terms, unique = FALSE)) | cf %in% level_terms)
  if (length(lvl_idx) == 0) lvl_idx <- which(grepl("L\\(", cf) & !grepl("d\\(", cf))
  R <- matrix(0, nrow = length(lvl_idx), ncol = length(cf)); for (i in seq_along(lvl_idx)) R[i, lvl_idx[i]] <- 1
  ft <- tryCatch(car_linearHypothesis_F(fit, R), error = function(e) NA_real_)
  k <- length(reg_c)
  bnd <- pss_bounds(k)
  decision <- if (!is.finite(ft)) "indéterminé" else if (ft > bnd$upper) "cointegration" else if (ft < bnd$lower) "no_cointegration" else "inconclusive"
  msg <- switch(decision,
    cointegration = sprintf("F = %.2f > borne I(1) (%.2f) : on rejette l'absence de relation de niveau → cointégration, ARDL/ECM justifié.", ft, bnd$upper),
    no_cointegration = sprintf("F = %.2f < borne I(0) (%.2f) : pas de relation de niveau.", ft, bnd$lower),
    inconclusive = sprintf("F = %.2f tombe ENTRE les bornes I(0)=%.2f et I(1)=%.2f : test non concluant (dépend de l'ordre d'intégration exact).", ft, bnd$lower, bnd$upper),
    "F non calculable.")
  list(F = ft, k = k, lower = bnd$lower, upper = bnd$upper, decision = decision,
       message_fr = msg, headline_fr = sprintf("Test aux bornes (k=%d régresseur(s)) : %s", k,
         if (decision == "cointegration") "relation de long terme confirmée." else
         if (decision == "no_cointegration") "pas de relation de long terme." else "résultat non concluant."))
}

#' F-test d'une contrainte linéaire R·β = 0 (sans dépendre du paquet car).
car_linearHypothesis_F <- function(fit, R) {
  b <- stats::coef(fit); V <- stats::vcov(fit)
  Rb <- R %*% b; RVR <- R %*% V %*% t(R)
  q <- nrow(R)
  as.numeric(t(Rb) %*% solve(RVR) %*% Rb / q)
}

#' Bornes critiques (5 %) du test aux bornes de Pesaran-Shin-Smith (2001), cas
#' « restricted intercept, no trend » (Table CI(iii)), pour k régresseurs.
pss_bounds <- function(k) {
  tbl <- list(
    `1` = c(4.94, 5.73), `2` = c(3.79, 4.85), `3` = c(3.23, 4.35),
    `4` = c(2.86, 4.01), `5` = c(2.62, 3.79))
  b <- tbl[[as.character(min(max(k, 1L), 5L))]]
  list(lower = b[1], upper = b[2])
}
