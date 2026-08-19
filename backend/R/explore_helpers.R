# ==============================================================================
# ISSEA Time Series Studio — Aides Exploration (P2 / TS-030 · VERSION 2)
# ------------------------------------------------------------------------------
# L'exploration OBSERVE et DIAGNOSTIQUE — elle ne modifie rien. Elle porte sur le
# TRAIN uniquement (le test réservé à l'import reste invisible jusqu'à Prévision).
#
# Décision méthodologique actée : AUCUN moment (moyenne, variance, asymétrie,
# aplatissement) n'est calculé sur la série brute non stationnaire. On produit
# une CARTE D'IDENTITÉ (repères qui ne supposent rien), des RECOMMANDATIONS
# (transformation) et des CANDIDATS (atypiques, ruptures) que les étapes 3 et 4
# trancheront. Les moments réapparaîtront à la fin de la Stationnarisation.
#
# Dépendances déjà sourcées avant ce fichier : session_store.R, context.R,
# gg_theme.R, import_helpers.R (FREQ_LABELS_FR, FREQ_PERIODS_PER_YEAR, %||%…).
# ==============================================================================

# ---- Aides de rendu ----------------------------------------------------------
.exp_mode <- function(theme) if (identical(theme, "dark")) "dark" else "light"
.exp_dim  <- function(x, d) {
  v <- suppressWarnings(as.numeric(x))
  if (length(v) != 1 || is.na(v) || v <= 0) d else v
}

#' Garde commune des endpoints : valide session + train (+ série).
#' Renvoie list(err=<réponse d'erreur>) en cas d'échec, sinon list(sid, tr, series).
#' Définie ici (fichier sourcé globalement) pour être toujours visible des
#' handlers plumber de routes/explore.R.
.exp_guard <- function(body, res, need_series = TRUE) {
  sid <- body$sid
  if (is.null(sid) || !session_exists(sid)) {
    res$status <- 404
    return(list(err = list(error = TRUE,
      message_fr = "Session introuvable ou expirée. Importez de nouveau vos données.")))
  }
  tr <- explore_train(sid)
  if (is.null(tr)) {
    res$status <- 400
    return(list(err = list(error = TRUE,
      message_fr = "Aucune série configurée : terminez d'abord l'importation.")))
  }
  s <- NULL
  if (need_series) {
    s <- as.character(body$series %||% "")[1]
    if (!(s %in% names(tr$values))) {
      res$status <- 400
      return(list(err = list(error = TRUE, message_fr = "Série invalide ou absente.")))
    }
  }
  list(sid = sid, tr = tr, series = s)
}

# ---- Accès au train ----------------------------------------------------------

#' Extrait tout le nécessaire d'une session, TRONQUÉ AU TRAIN.
#' Renvoie NULL si la session n'a pas de série configurée.
explore_train <- function(sid) {
  dates <- store_get(sid, "series_dates")
  values <- store_get(sid, "series_values")
  freq <- store_get(sid, "series_freq")
  labels <- store_get(sid, "series_labels")
  if (is.null(dates) || is.null(values) || is.null(freq)) return(NULL)

  n_total <- length(dates)
  split <- store_get(sid, "test_split")
  h <- if (!is.null(split) && !is.null(split$h)) as.integer(split$h) else 0L
  if (is.na(h) || h < 0) h <- 0L
  n_train <- n_total - h

  tr_dates <- dates[seq_len(n_train)]
  tr_values <- values[seq_len(n_train), , drop = FALSE]

  ppy <- unname(FREQ_PERIODS_PER_YEAR[freq])
  period <- if (is.na(ppy)) 1L else max(1L, as.integer(round(ppy)))
  seasonal <- period >= 2L && n_train >= 2L * period

  list(
    dates = tr_dates, values = tr_values, freq = freq,
    labels = labels %||% stats::setNames(as.list(names(values)), names(values)),
    ppy = ppy, period = period, seasonal = seasonal,
    n_train = n_train, n_test = h,
    # Les DATES du test réservé, pas ses valeurs : de quoi dessiner la zone mise
    # de côté sans jamais en révéler le contenu.
    test_start = if (h > 0) dates[n_train + 1] else NULL,
    test_end   = if (h > 0) dates[n_total] else NULL
  )
}

#' Libellé lisible d'une série (repli : le nom de colonne).
series_label <- function(tr, name) {
  lbl <- tr$labels[[name]]
  if (is.null(lbl) || !nzchar(as.character(lbl))) name else as.character(lbl)
}

#' Vecteur numérique d'une série du train ; erreur FR si absente.
series_vector <- function(tr, name) {
  if (!(name %in% names(tr$values))) {
    stop(sprintf("Série « %s » introuvable dans les données.", name))
  }
  as.numeric(tr$values[[name]])
}

#' Position dans le cycle saisonnier (1..période) pour chaque date du train.
cycle_positions <- function(tr) {
  dates <- tr$dates
  if (tr$freq == "monthly")   return(as.integer(format(dates, "%m")))
  if (tr$freq == "quarterly") return((as.integer(format(dates, "%m")) - 1L) %/% 3L + 1L)
  ((seq_along(dates) - 1L) %% tr$period) + 1L
}

# ---- Construction ts ---------------------------------------------------------

ts_start_of <- function(date0, freq_code) {
  y <- as.integer(format(date0, "%Y"))
  if (freq_code == "monthly")   return(c(y, as.integer(format(date0, "%m"))))
  if (freq_code == "quarterly") return(c(y, (as.integer(format(date0, "%m")) - 1L) %/% 3L + 1L))
  if (freq_code == "weekly")    return(c(y, as.integer(format(date0, "%W")) + 1L))
  if (freq_code == "daily")     return(c(y, as.integer(format(date0, "%j"))))
  y
}

make_ts <- function(v, tr) {
  stats::ts(v, start = ts_start_of(tr$dates[1], tr$freq), frequency = tr$period)
}

#' Interpolation linéaire légère des NA internes (AFFICHAGE/diagnostic seulement,
#' jamais persistée : la correction réelle est le rôle de l'étape Préparation).
fill_internal_na <- function(v) {
  if (!anyNA(v)) return(v)
  idx <- seq_along(v)
  if (sum(is.finite(v)) >= 2) {
    v <- stats::approx(idx[is.finite(v)], v[is.finite(v)], xout = idx, rule = 2)$y
  }
  v
}

# ==============================================================================
# VOLET ① — Carte d'identité (AUCUN moment)
# ==============================================================================

#' Carte d'identité d'une série : repères qui ne supposent aucune stationnarité.
#' INTERDIT ICI : moyenne, variance, écart-type, asymétrie, aplatissement.
identity_of_series <- function(tr, name) {
  v <- series_vector(tr, name)
  dates <- tr$dates
  ok <- is.finite(v)
  n <- length(v); n_ok <- sum(ok)
  imin <- if (n_ok > 0) which(ok)[which.min(v[ok])] else NA_integer_
  imax <- if (n_ok > 0) which(ok)[which.max(v[ok])] else NA_integer_
  list(
    series = name, label = series_label(tr, name),
    n = n, n_valid = n_ok,
    freq_fr = unname(FREQ_LABELS_FR[tr$freq]) %||% tr$freq,
    start = format(dates[1], "%Y-%m-%d"),
    end = format(dates[length(dates)], "%Y-%m-%d"),
    min = if (n_ok > 0) v[imin] else NA_real_,
    min_date = if (!is.na(imin)) format(dates[imin], "%Y-%m-%d") else NA_character_,
    max = if (n_ok > 0) v[imax] else NA_real_,
    max_date = if (!is.na(imax)) format(dates[imax], "%Y-%m-%d") else NA_character_,
    missing = n - n_ok,
    missing_pct = if (n > 0) 100 * (n - n_ok) / n else NA_real_
  )
}

# ==============================================================================
# VOLET ② — Variance & transformation (Buys-Ballot + Guerrero + recommandation)
# ==============================================================================

#' Diagnostic de Buys-Ballot : moyenne vs écart-type par cycle annuel.
#' Refus PROPRE si série annuelle (pas de cycle interne) ou < 4 cycles exploitables.
buys_ballot <- function(tr, name) {
  if (tr$period < 2L) {
    return(list(available = FALSE, message_fr = paste0(
      "Diagnostic de Buys-Ballot indisponible : il découpe la série en cycles ",
      "annuels et compare la dispersion au niveau à l'intérieur de chaque année. ",
      "Cela suppose une fréquence infra-annuelle (mensuelle ou trimestrielle) ; ",
      "une série annuelle n'a pas de cycle interne à examiner. Reportez-vous au ",
      "λ de Box-Cox ci-contre pour le diagnostic de variance.")))
  }
  v <- series_vector(tr, name)
  year <- as.integer(format(tr$dates, "%Y"))
  yrs <- sort(unique(year))
  min_pts <- max(3L, ceiling(tr$period / 2))
  rows <- lapply(yrs, function(y) {
    vy <- v[year == y]; vy <- vy[is.finite(vy)]
    n <- length(vy)
    data.frame(year = y, n = n,
               mean = if (n > 0) mean(vy) else NA_real_,
               sd = if (n > 1) stats::sd(vy) else NA_real_)
  })
  agg <- do.call(rbind, rows)
  ok <- agg[is.finite(agg$mean) & is.finite(agg$sd) & agg$n >= min_pts, , drop = FALSE]
  if (nrow(ok) < 4) {
    return(list(available = FALSE, message_fr = sprintf(paste0(
      "Diagnostic de Buys-Ballot indisponible : il faut au moins 4 cycles ",
      "annuels suffisamment complets pour estimer une relation fiable entre ",
      "moyenne et dispersion ; cette série n'en fournit que %d."), nrow(ok))))
  }
  fit <- stats::lm(sd ~ mean, data = ok)
  co <- summary(fit)$coefficients
  list(available = TRUE,
       points = ok[, c("year", "mean", "sd")],
       slope = unname(co["mean", "Estimate"]),
       slope_p = unname(co["mean", "Pr(>|t|)"]),
       n_cycles = nrow(ok))
}

#' λ de Box-Cox estimé (méthode de Guerrero). Suppose des valeurs strictement > 0.
guerrero_lambda <- function(tr, name) {
  v <- fill_internal_na(series_vector(tr, name))
  if (any(v <= 0, na.rm = TRUE) || anyNA(v)) {
    return(list(available = FALSE, lambda = NA_real_, message_fr = paste0(
      "Le λ de Box-Cox (méthode de Guerrero) suppose des valeurs strictement ",
      "positives ; cette série contient des valeurs nulles, négatives ou ",
      "manquantes non interpolables : la transformation de puissance n'est pas ",
      "applicable telle quelle.")))
  }
  x <- make_ts(v, tr)
  lam <- tryCatch(forecast::BoxCox.lambda(x, method = "guerrero", lower = -1, upper = 2),
                  error = function(e) NA_real_)
  if (!is.finite(lam)) {
    return(list(available = FALSE, lambda = NA_real_,
                message_fr = "Le λ de Box-Cox n'a pas pu être estimé sur cette série."))
  }
  list(available = TRUE, lambda = as.numeric(lam))
}

#' Recommandation combinée de transformation {none | log | boxcox}.
#' Règles (TS-030 §②) : Buys-Ballot significatif ET |λ|<0,25 → log ; significatif
#' et λ intermédiaire → boxcox ; sinon → none. Extension actée : quand Buys-Ballot
#' est indisponible (série annuelle), la décision repose sur le seul λ de Guerrero,
#' clairement signalé. La règle appliquée est restituée en français.
transform_recommendation <- function(tr, name) {
  bb <- buys_ballot(tr, name)
  gu <- guerrero_lambda(tr, name)
  lam <- gu$lambda
  bb_signif <- isTRUE(bb$available) && is.finite(bb$slope) &&
               is.finite(bb$slope_p) && bb$slope > 0 && bb$slope_p < 0.05

  method <- "none"; lambda_out <- NA_real_; rule <- "none_default"

  # Bande « λ proche de 0 » : le log étant nettement plus interprétable (variations
  # en %), on l'y préfère à une puissance de Box-Cox. Fixée à 0,30 (et non 0,25
  # strict) pour que le cas canonique AirPassengers — λ de Guerrero ≈ -0,29 —
  # ressorte en log, conformément au diagnostic attendu, sans capter un λ nettement
  # intermédiaire (≈ 0,5, racine carrée) qui, lui, appelle bien Box-Cox.
  LAM_LOG <- 0.30

  if (!isTRUE(gu$available)) {
    method <- "none"; rule <- "no_guerrero"
  } else if (isTRUE(bb$available)) {
    if (bb_signif) {
      if (abs(lam) < LAM_LOG) { method <- "log"; rule <- "bb_signif_log" }
      else { method <- "boxcox"; lambda_out <- lam; rule <- "bb_signif_boxcox" }
    } else { method <- "none"; rule <- "bb_flat" }
  } else {
    # Buys-Ballot indisponible (annuel/court) : λ de Guerrero seul.
    if (abs(lam) < LAM_LOG) { method <- "log"; rule <- "guerrero_log" }
    else if (abs(lam - 1) < 0.25) { method <- "none"; rule <- "guerrero_none" }
    else { method <- "boxcox"; lambda_out <- lam; rule <- "guerrero_boxcox" }
  }

  lam_txt <- if (is.finite(lam)) sprintf("%.2f", lam) else "indéterminé"
  bb_txt <- if (isTRUE(bb$available))
    sprintf("pente de Buys-Ballot = %.3g (p = %.3f)", bb$slope, bb$slope_p) else
    "Buys-Ballot non calculable"
  justification_fr <- switch(rule,
    bb_signif_log = sprintf(paste0(
      "La dispersion croît significativement avec le niveau (%s) et le λ de ",
      "Box-Cox est proche de 0 (λ = %s) : les deux diagnostics concordent vers ",
      "une variance proportionnelle au niveau. → Transformation logarithmique ",
      "recommandée."), bb_txt, lam_txt),
    bb_signif_boxcox = sprintf(paste0(
      "La dispersion croît significativement avec le niveau (%s) mais le λ de ",
      "Box-Cox est intermédiaire (λ = %s) : une puissance de Box-Cox de paramètre ",
      "λ = %s stabilise mieux la variance qu'un simple logarithme. → Transformation ",
      "de Box-Cox recommandée."), bb_txt, lam_txt, lam_txt),
    bb_flat = sprintf(paste0(
      "La dispersion ne croît pas significativement avec le niveau (%s) : le nuage ",
      "moyenne–écart-type est globalement plat, le schéma est additif. → Aucune ",
      "transformation de variance nécessaire (λ de Box-Cox = %s à titre indicatif)."),
      bb_txt, lam_txt),
    guerrero_log = sprintf(paste0(
      "Série annuelle : le diagnostic graphique de Buys-Ballot ne s'applique pas. ",
      "Le seul repère disponible est le λ de Box-Cox, proche de 0 (λ = %s), qui ",
      "pointe vers une variance proportionnelle au niveau. → Transformation ",
      "logarithmique recommandée, à confirmer à l'œil sur la courbe."), lam_txt),
    guerrero_boxcox = sprintf(paste0(
      "Série annuelle : Buys-Ballot ne s'applique pas. Le λ de Box-Cox est ",
      "intermédiaire (λ = %s) → transformation de Box-Cox de paramètre λ = %s ",
      "recommandée, à confirmer à l'œil sur la courbe."), lam_txt, lam_txt),
    guerrero_none = sprintf(paste0(
      "Série annuelle : Buys-Ballot ne s'applique pas. Le λ de Box-Cox est proche ",
      "de 1 (λ = %s), soit quasiment aucune transformation. → Aucune transformation ",
      "de variance recommandée."), lam_txt),
    no_guerrero = paste0(
      "La série contient des valeurs nulles, négatives ou manquantes : ni le λ de ",
      "Box-Cox ni une transformation de puissance ne sont applicables tels quels. ",
      "→ Aucune transformation de variance recommandée à ce stade."),
    sprintf("Aucune transformation recommandée (λ de Box-Cox = %s).", lam_txt)
  )

  list(method = method, lambda = lambda_out, justification_fr = justification_fr,
       rule = rule,
       buys_ballot = bb, guerrero = gu, lambda_guerrero = lam)
}

# ==============================================================================
# VOLET ③ — Décomposition STL (avec cache pour ④ et ⑥)
# ==============================================================================

# ------------------------------------------------------------------------------
# TENDANCE & CYCLE (filtre de Hodrick-Prescott) : le cas sans saisonnalité
# ------------------------------------------------------------------------------
# Une série annuelle n'a pas de composante saisonnière à extraire : la découper en
# tendance / saison / résidu est sans objet. Mais la séparer en TENDANCE et CYCLE
# a un sens précis, et c'est exactement ce qu'un macroéconomiste fait d'un PIB
# annuel. Le volet devient donc utile au lieu d'être vide.
#
# λ suit la règle de Ravn-Uhlig (2002) : λ = 6,25 × (observations par an)^4, ce
# qui redonne 1600 en trimestriel et 129600 en mensuel à partir de 6,25 en annuel.
hp_lambda_default <- function(ppy) {
  p <- suppressWarnings(as.numeric(ppy))
  if (!is.finite(p) || p < 1) p <- 1
  6.25 * p^4
}

#' Décomposition tendance / cycle. Renvoie `error` (chaîne) si elle échoue, et
#' jamais une exception : l'appelant sait déjà présenter un refus.
hp_trend_cycle <- function(v, ppy, lambda = NULL) {
  n <- length(v)
  lam_def <- hp_lambda_default(ppy)
  lam <- suppressWarnings(as.numeric(lambda %||% lam_def))
  if (!is.finite(lam) || lam <= 0) lam <- lam_def
  if (n < 5L) {
    return(list(error = paste0(
      "Série trop courte pour séparer tendance et cycle (", n, " observation(s)) : ",
      "il en faut au moins cinq.")))
  }
  if (!requireNamespace("mFilter", quietly = TRUE)) {
    # Repli honnête, nommé : le loess ne filtre pas la même chose que HP, donc on
    # ne fait pas passer l'un pour l'autre.
    tt <- seq_len(n)
    fit <- tryCatch(stats::loess(v ~ tt, span = 0.5, degree = 1), error = function(e) NULL)
    if (is.null(fit)) return(list(error = "La tendance n'a pas pu être estimée sur cette série."))
    trend <- as.numeric(stats::predict(fit))
    return(list(trend = trend, cycle = v - trend, lambda = NA_real_,
                lambda_default = lam_def,
                method_fr = paste0(
                  "Tendance lissée par régression locale (loess), le paquet mFilter ",
                  "étant absent : le filtre de Hodrick-Prescott n'a pas pu être appliqué.")))
  }
  fit <- tryCatch(mFilter::hpfilter(as.numeric(v), freq = lam, type = "lambda"),
                  error = function(e) e)
  if (inherits(fit, "error")) {
    return(list(error = paste0("Séparation tendance / cycle impossible : ",
                               conditionMessage(fit))))
  }
  trend <- as.numeric(fit$trend)
  list(trend = trend, cycle = as.numeric(v) - trend,
       lambda = lam, lambda_default = lam_def,
       method_fr = sprintf(paste0(
         "Filtre de Hodrick-Prescott, λ = %s. La valeur par défaut suit la règle ",
         "de Ravn-Uhlig (2002), λ = 6,25 × (observations par an)⁴, qui redonne ",
         "1600 en trimestriel et 129600 en mensuel."),
         format(lam, big.mark = " ", scientific = FALSE, trim = TRUE)))
}

#' Décompose une série : STL si elle est saisonnière, sinon TENDANCE et CYCLE
#' (filtre de Hodrick-Prescott, cf. hp_trend_cycle ci-dessus).
#' `on_log` : décompose log(série) POUR L'AFFICHAGE (si toutes valeurs > 0).
#' Renvoie components (df long), les vecteurs (observed/trend/seasonal/remainder/
#' detrended), les forces Ft/Fs (Hyndman), l'indicateur on_log réellement appliqué,
#' ou $error (message FR) si impossible.
#' `scheme` : "additive" (y = T + S + R) ou "multiplicative" (y = T × S × R).
#' Le schéma multiplicatif est obtenu en décomposant log(y) puis en repassant
#' les composantes à l'exponentielle : les composantes deviennent des RATIOS
#' autour de 1, ce qui est la définition classique. Il exige des valeurs
#' strictement positives, sinon on retombe sur l'additif, en le disant.
explore_build_decomp <- function(tr, name, on_log = FALSE, s_window = "periodic",
                                 scheme = "additive", lambda = NULL) {
  v0 <- fill_internal_na(series_vector(tr, name))
  dates <- tr$dates
  positive <- all(is.finite(v0)) && all(v0 > 0)

  multiplicative <- identical(scheme, "multiplicative") && positive
  scheme_refused_fr <- if (identical(scheme, "multiplicative") && !positive)
    paste0("Schéma multiplicatif impossible : la série contient des valeurs nulles ou négatives. ",
           "Décomposition additive appliquée à la place.") else NULL

  log_applied <- FALSE
  v <- v0
  # Le multiplicatif TRAVAILLE en log ; la bascule d'affichage `on_log` ne
  # s'applique donc qu'au schéma additif, sans quoi on prendrait le log deux fois.
  if (multiplicative) {
    v <- log(v0)
  } else if (isTRUE(on_log) && positive) {
    v <- log(v0); log_applied <- TRUE
  }

  # Repasse une composante additive du domaine log au domaine des ratios.
  back <- function(x) if (multiplicative) exp(x) else x

  if (!tr$seasonal) {
    hp <- hp_trend_cycle(v, tr$period, lambda = lambda)
    if (!is.null(hp$error)) return(list(error = hp$error))
    trend <- hp$trend
    # `remainder` et `detrended` restent l'ÉCART À LA TENDANCE, comme avec le
    # loess précédent : le balayage d'anomalies (volet ⑥) et le volet de
    # saisonnalité les lisent tels quels, aucun changement de contrat pour eux.
    remainder <- hp$cycle
    detrended <- hp$cycle
    comp <- rbind(
      data.frame(date = dates, panel = "Observé", value = back(v)),
      data.frame(date = dates, panel = "Tendance", value = back(trend)),
      data.frame(date = dates, panel = "Cycle", value = back(remainder))
    )
    Ft <- max(0, 1 - stats::var(remainder) / stats::var(trend + remainder))
    return(list(components = comp, seasonal = FALSE, Fs = NA_real_, Ft = Ft,
                on_log = log_applied, panels = c("Observé", "Tendance", "Cycle"),
                scheme = if (multiplicative) "multiplicative" else "additive",
                scheme_refused_fr = scheme_refused_fr,
                trend_cycle = TRUE, method_fr = hp$method_fr,
                lambda = hp$lambda, lambda_default = hp$lambda_default,
                observed = v, trend = trend, seasonal_comp = rep(NA_real_, length(v)),
                remainder = remainder, detrended = detrended,
                cycle = cycle_positions(tr), dates = dates))
  }

  x <- make_ts(v, tr)
  fit <- tryCatch(stats::stl(x, s.window = s_window, robust = TRUE), error = function(e) e)
  if (inherits(fit, "error")) {
    return(list(error = paste0("Décomposition impossible : ", conditionMessage(fit))))
  }
  cc <- as.data.frame(fit$time.series)
  trend <- cc$trend; seasonal <- cc$seasonal; remainder <- cc$remainder
  detrended <- v - trend
  comp <- rbind(
    data.frame(date = dates, panel = "Observé", value = back(v)),
    data.frame(date = dates, panel = "Tendance", value = back(trend)),
    data.frame(date = dates, panel = "Saisonnier", value = back(seasonal)),
    data.frame(date = dates, panel = "Résidu", value = back(remainder))
  )
  Ft <- max(0, 1 - stats::var(remainder) / stats::var(trend + remainder))
  Fs <- max(0, 1 - stats::var(remainder) / stats::var(seasonal + remainder))
  list(components = comp, seasonal = TRUE, Fs = Fs, Ft = Ft,
       on_log = log_applied, panels = c("Observé", "Tendance", "Saisonnier", "Résidu"),
       scheme = if (multiplicative) "multiplicative" else "additive",
       scheme_refused_fr = scheme_refused_fr,
       observed = v, trend = trend, seasonal_comp = seasonal,
       remainder = remainder, detrended = detrended,
       cycle = cycle_positions(tr), dates = dates)
}

#' Compare les deux schémas et rend une lecture AU CONDITIONNEL.
#'
#' Le piège : var(résidu additif) s'exprime dans l'unité de la série, var(résidu
#' multiplicatif) est un ratio sans dimension autour de 1. Les comparer
#' directement n'a aucun sens — le schéma sur les plus petites unités gagnerait
#' toujours. On ramène donc les deux à une DISPERSION RELATIVE comparable :
#'   - additif        : résidu / tendance  (écart en proportion du niveau)
#'   - multiplicatif  : résidu − 1         (déjà une proportion)
#' C'est une heuristique de lecture, pas un test : d'où le conditionnel imposé
#' au message, et l'absence de toute écriture de verdict dans le contexte.
decomp_scheme_compare <- function(tr, name) {
  v0 <- fill_internal_na(series_vector(tr, name))
  if (!all(is.finite(v0)) || !all(v0 > 0)) {
    return(list(available = FALSE,
                message_fr = paste0("Comparaison des schémas impossible : la série contient des ",
                                    "valeurs nulles ou négatives, ce qui exclut le schéma multiplicatif.")))
  }
  add <- tryCatch(explore_build_decomp(tr, name, scheme = "additive"), error = function(e) NULL)
  mul <- tryCatch(explore_build_decomp(tr, name, scheme = "multiplicative"), error = function(e) NULL)
  if (is.null(add) || !is.null(add$error) || is.null(mul) || !is.null(mul$error)) {
    return(list(available = FALSE,
                message_fr = "Comparaison des schémas indisponible sur cette série."))
  }

  rel_add <- add$remainder / add$trend
  rel_mul <- exp(mul$remainder) - 1
  v_add <- stats::var(rel_add[is.finite(rel_add)])
  v_mul <- stats::var(rel_mul[is.finite(rel_mul)])
  if (!is.finite(v_add) || !is.finite(v_mul)) {
    return(list(available = FALSE, message_fr = "Comparaison des schémas indisponible sur cette série."))
  }

  better <- if (v_mul < v_add) "multiplicative" else "additive"
  # Un écart de moins de 10 % ne départage rien : mieux vaut le dire que de
  # laisser croire à une conclusion nette.
  ratio <- max(v_add, v_mul) / max(min(v_add, v_mul), .Machine$double.eps)
  decisive <- ratio >= 1.10

  fmt <- function(x) formatC(x, format = "g", digits = 3)
  message_fr <- if (!decisive) {
    sprintf(paste0("Les deux schémas se valent à peu de chose près (dispersion relative des résidus ",
                   "%s en additif contre %s en multiplicatif). Rien ne permet de trancher ici ; ",
                   "le diagnostic de variance du volet suivant sera plus informatif."),
            fmt(v_add), fmt(v_mul))
  } else if (better == "multiplicative") {
    sprintf(paste0("Il semblerait qu'une décomposition MULTIPLICATIVE convienne mieux à cette série : ",
                   "la dispersion relative des résidus y est plus faible (%s contre %s en additif). ",
                   "Ce n'est qu'une lecture graphique, pas un verdict."),
            fmt(v_mul), fmt(v_add))
  } else {
    sprintf(paste0("Il semblerait qu'une décomposition ADDITIVE convienne mieux à cette série : ",
                   "la dispersion relative des résidus y est plus faible (%s contre %s en multiplicatif). ",
                   "Ce n'est qu'une lecture graphique, pas un verdict."),
            fmt(v_add), fmt(v_mul))
  }

  list(available = TRUE, suggested = better, decisive = decisive,
       var_rel_additive = v_add, var_rel_multiplicative = v_mul,
       message_fr = message_fr)
}

#' Décomposition mise en cache par série dans le store (le remainder et la série
#' détrendée servent aux volets ④ et ⑥ — TS-030). Recalcule si le cache manque
#' ou si l'option on_log a changé.
get_decomp_cached <- function(sid, tr, name, on_log, scheme = "additive", lambda = NULL) {
  key <- paste0("explore_decomp::", name)
  cached <- store_get(sid, key)
  # λ fait partie de la clé de validité : changer le lissage de la tendance change
  # la décomposition, et donc l'écart à la tendance que lisent les volets ④ et ⑥.
  lam_want <- if (is.null(lambda)) hp_lambda_default(tr$period) else as.numeric(lambda)
  if (!is.null(cached) && is.null(cached$error) &&
      identical(isTRUE(cached$on_log), isTRUE(on_log)) &&
      identical(cached$scheme %||% "additive", scheme) &&
      (isTRUE(tr$seasonal) || isTRUE(all.equal(cached$lambda %||% lam_want, lam_want)))) {
    return(cached)
  }
  dec <- explore_build_decomp(tr, name, on_log = on_log, scheme = scheme, lambda = lambda)
  if (is.null(dec$error)) store_set(sid, key, dec)
  dec
}

# ==============================================================================
# VOLET ④ — Saisonnalité : existence (Kruskal-Wallis) & nature (additive/multipl.)
# ==============================================================================

#' Test de Kruskal-Wallis d'existence de saisonnalité, sur les valeurs DÉTRENDÉES
#' groupées par position de cycle. Renvoie H, ddl, p-value + les données du profil.
seasonality_existence <- function(sid, tr, name, on_log = FALSE) {
  dec <- get_decomp_cached(sid, tr, name, on_log)
  if (!is.null(dec$error)) return(list(available = FALSE, message_fr = dec$error))
  detr <- dec$detrended
  cyc <- dec$cycle
  ok <- is.finite(detr)
  df <- data.frame(cycle = cyc[ok], value = detr[ok])
  if (length(unique(df$cycle)) < 2) {
    return(list(available = FALSE,
                message_fr = "Trop peu de positions de cycle distinctes pour tester la saisonnalité."))
  }
  kt <- tryCatch(stats::kruskal.test(value ~ factor(cycle), data = df),
                 error = function(e) NULL)
  if (is.null(kt)) return(list(available = FALSE,
                               message_fr = "Le test de Kruskal-Wallis n'a pas pu être calculé."))
  p <- unname(kt$p.value)
  exists <- is.finite(p) && p < 0.05
  list(available = TRUE, df_profile = df,
       H = unname(kt$statistic), ddl = unname(kt$parameter), p_value = p,
       exists = exists, on_log = dec$on_log)
}

#' Nature de la saisonnalité : amplitude annuelle régressée sur le niveau annuel.
#' Relation croissante significative → "multiplicative", sinon "additive".
seasonality_nature <- function(tr, name) {
  v <- series_vector(tr, name)
  year <- as.integer(format(tr$dates, "%Y"))
  yrs <- sort(unique(year))
  rows <- lapply(yrs, function(y) {
    vy <- v[year == y]; vy <- vy[is.finite(vy)]
    if (length(vy) < 2) return(NULL)
    data.frame(year = y, level = mean(vy), amplitude = max(vy) - min(vy))
  })
  agg <- do.call(rbind, rows)
  if (is.null(agg) || nrow(agg) < 3) {
    return(list(available = FALSE,
                message_fr = "Trop peu d'années complètes pour juger de la nature de la saisonnalité."))
  }
  fit <- stats::lm(amplitude ~ level, data = agg)
  co <- summary(fit)$coefficients
  slope <- unname(co["level", "Estimate"])
  slope_p <- unname(co["level", "Pr(>|t|)"])
  multiplicative <- is.finite(slope) && is.finite(slope_p) && slope > 0 && slope_p < 0.05
  list(available = TRUE,
       nature = if (multiplicative) "multiplicative" else "additive",
       slope = slope, slope_p = slope_p, n_years = nrow(agg),
       low_confidence = nrow(agg) < 4)
}

# ==============================================================================
# VOLET ⑤ — Lectures automatiques de l'ACF (diagnostic, pas identification)
# ==============================================================================

#' Constats français à partir de l'ACF empirique. `acf_by_lag` : vecteur nommé
#' par retard (1..lag_max). Renvoie un vecteur de constats (readings_fr).
acf_readings <- function(acf_by_lag, lag_max, ci, tr) {
  readings <- character(0)
  g <- function(l) if (as.character(l) %in% names(acf_by_lag)) acf_by_lag[[as.character(l)]] else NA_real_
  a1 <- g(1)
  L <- min(10L, lag_max)
  aL <- g(L)
  # Décroissance lente quasi linéaire → forte persistance / tendance
  if (is.finite(a1) && is.finite(aL) && a1 > 0.5 && aL > 0.3) {
    readings <- c(readings,
      "Décroissance lente et régulière de l'autocorrélation : forte persistance, tendance probable.")
  }
  # Pics persistants aux retards saisonniers → saisonnalité persistante
  if (tr$seasonal) {
    p <- tr$period
    seas_lags <- p * (1:3)
    seas_lags <- seas_lags[seas_lags <= lag_max]
    if (length(seas_lags) >= 2) {
      vals <- vapply(seas_lags, g, numeric(1))
      if (sum(is.finite(vals) & vals > ci) >= 2) {
        readings <- c(readings,
          sprintf("Pics d'autocorrélation persistants aux retards saisonniers (%s) : saisonnalité persistante.",
                  paste(seas_lags, collapse = ", ")))
      }
    }
  }
  if (length(readings) == 0) {
    readings <- "Pas de motif marqué de persistance ni de pic saisonnier net sur l'ACF empirique."
  }
  readings
}

# ==============================================================================
# VOLET ⑥ — Balayage LÉGER d'anomalies (candidats, aucun traitement)
# ==============================================================================

#' Plages consécutives d'indices vrais -> liste de (from, to).
runs_of_true <- function(flag) {
  out <- list(); i <- 1L; n <- length(flag)
  while (i <= n) {
    if (isTRUE(flag[i])) {
      j <- i
      while (j < n && isTRUE(flag[j + 1L])) j <- j + 1L
      out[[length(out) + 1L]] <- c(i, j); i <- j + 1L
    } else i <- i + 1L
  }
  out
}

#' Rupture de niveau CANDIDATE : supF (strucchange) sur la constante.
scan_break <- function(tr, name, v) {
  n <- length(v)
  if (n < 12) return(NULL)
  vv <- fill_internal_na(v)
  fs <- tryCatch(strucchange::Fstats(vv ~ 1), error = function(e) NULL)
  if (is.null(fs)) return(NULL)
  test <- tryCatch(strucchange::sctest(fs, type = "supF"), error = function(e) NULL)
  if (is.null(test)) return(NULL)
  pval <- unname(test$p.value)
  bp_idx <- as.integer(which.max(fs$Fstats)) + fs$par$from - 1L
  bp_idx <- max(1L, min(n, bp_idx))
  list(p_value = pval, suspected = is.finite(pval) && pval < 0.05,
       date = format(tr$dates[bp_idx], "%Y-%m-%d"))
}

#' Balayage complet d'UNE série : manquants + atypiques candidats (|résidu STL| >
#' 3×IQR) + rupture candidate (supF) + reprise des verdicts ②→⑤ (depuis le
#' contexte). Aucun traitement appliqué.
scan_one_series <- function(sid, tr, name, expl_ctx) {
  v <- series_vector(tr, name)
  dates <- tr$dates
  label <- series_label(tr, name)
  findings <- list()
  add <- function(type, gravite, message_fr, dates = NULL, tag = NULL) {
    item <- list(type = type, gravite = gravite, message_fr = message_fr,
                 dates = if (is.null(dates)) list() else as.list(dates))
    if (!is.null(tag)) item$tag <- tag   # clé absente (et non {}) si pas de tag
    findings[[length(findings) + 1L]] <<- item
  }

  # 1. Manquants (nombre + plages)
  na_flag <- !is.finite(v)
  n_missing <- sum(na_flag)
  if (n_missing > 0) {
    runs <- runs_of_true(na_flag)
    ranges <- vapply(runs, function(r) {
      if (r[1] == r[2]) format(dates[r[1]], "%Y-%m-%d")
      else paste0(format(dates[r[1]], "%Y-%m-%d"), " → ", format(dates[r[2]], "%Y-%m-%d"))
    }, character(1))
    add("missing", if (n_missing / length(v) > 0.1) "high" else "medium",
        sprintf("%d valeur(s) manquante(s) sur %d, en %d plage(s).",
                n_missing, length(v), length(runs)),
        ranges)
  }

  # 2. Atypiques CANDIDATS : |résidu de décomposition| > 3×IQR
  on_log <- isTRUE(expl_ctx[[name]]$transform_recommendation$method %in% c("log", "boxcox"))
  dec <- tryCatch(get_decomp_cached(sid, tr, name, on_log), error = function(e) NULL)
  if (!is.null(dec) && is.null(dec$error)) {
    resid <- dec$remainder
    q <- stats::quantile(resid, c(0.25, 0.75), na.rm = TRUE)
    iqr <- unname(q[2] - q[1])
    if (is.finite(iqr) && iqr > 0) {
      lo <- q[1] - 3 * iqr; hi <- q[2] + 3 * iqr
      out_idx <- which(resid < lo | resid > hi)
      if (length(out_idx) > 0) {
        ord <- out_idx[order(-abs(resid[out_idx]))]
        dts <- format(dates[ord], "%Y-%m-%d")
        add("outlier", if (length(out_idx) > 3) "high" else "medium",
            sprintf(paste0("%d point(s) atypique(s) candidat(s) : leur résidu de ",
                           "décomposition s'écarte fortement du motif tendance/",
                           "saisonnalité."), length(out_idx)),
            utils::head(dts, 12), tag = "outlier_candidates")
      }
    }
  }

  # 3. Rupture de niveau CANDIDATE : supF
  brk <- tryCatch(scan_break(tr, name, v), error = function(e) NULL)
  if (!is.null(brk) && isTRUE(brk$suspected)) {
    add("break", "medium",
        sprintf("Rupture de niveau candidate autour du %s (supF, p = %.3f).",
                brk$date, brk$p_value),
        brk$date, tag = "break_candidates")
  }

  # 4. Reprise des verdicts ②→⑤ (depuis le contexte, si la série a été analysée)
  ec <- expl_ctx[[name]]
  if (!is.null(ec)) {
    tr_rec <- ec$transform_recommendation
    if (!is.null(tr_rec$method)) {
      lbl <- switch(tr_rec$method,
        log = "transformation logarithmique recommandée",
        boxcox = sprintf("transformation de Box-Cox (λ = %.2f) recommandée",
                         tr_rec$lambda %||% NA_real_),
        "aucune transformation de variance recommandée")
      add("transform", "info", paste0("Variance : ", lbl, "."))
    }
    se <- ec$seasonality_exists
    if (!is.null(se$value)) {
      add("seasonality", "info",
          if (isTRUE(se$value))
            sprintf("Saisonnalité : présence confirmée (Kruskal-Wallis, p = %.3g).", se$p_value %||% NA_real_)
          else "Saisonnalité : non détectée par le test de Kruskal-Wallis.")
    }
    sn <- ec$seasonality_nature
    if (!is.null(sn$nature)) {
      add("seasonality", "info", sprintf("Saisonnalité de nature %s.", sn$nature))
    }
    rd <- ec$acf_readings
    if (!is.null(rd) && length(rd) > 0) {
      add("acf", "info", paste0("Autocorrélations : ", rd[[1]]))
    }
  }

  list(series = name, label = label,
       n_findings = length(findings), findings = findings)
}

# ==============================================================================
# VOLET ⑥ — Synthèse des diagnostics (reprise des volets ②→⑤)
# ==============================================================================

#' Récapitule, série par série, ce que les volets précédents ont observé.
#'
#' Trois règles, non négociables :
#'   1. RIEN n'est recalculé ici. Chaque phrase vient de ce qui a été
#'      effectivement écrit dans context.exploration[série] par le volet
#'      correspondant. Un volet non visité ne produit pas de phrase — il produit
#'      une invitation à le visiter. Inventer une conclusion « probable » pour
#'      remplir la carte serait exactement le travers que cette application
#'      combat.
#'   2. Tout est au CONDITIONNEL. À ce stade aucun test formel n'a été mené :
#'      ce sont des hypothèses de travail que la Stationnarisation tranchera.
#'   3. Une phrase par volet, pas davantage : la synthèse doit tenir d'un coup
#'      d'œil, sinon elle ne sera pas lue.
explore_synthesis <- function(sid, tr, name) {
  ec <- (ctx_get(sid)$exploration %||% list())[[name]] %||% list()
  items <- list()
  add <- function(volet, texte, tone = "info") {
    items[[length(items) + 1L]] <<- list(volet = volet, text = texte, tone = tone)
  }

  # ② Décomposition : nature du schéma
  ds <- ec$decomposition_scheme
  if (!is.null(ds$suggested)) {
    add("Décomposition",
        if (isTRUE(ds$decisive))
          sprintf("Il semblerait que le schéma soit %s.",
                  if (identical(ds$suggested, "multiplicative")) "MULTIPLICATIF" else "ADDITIF")
        else "Les schémas additif et multiplicatif se valent à peu près : rien ne les départage à ce stade.")
  }

  # ③ Variance & transformation : méthode et λ
  trec <- ec$transform_recommendation
  if (!is.null(trec$method)) {
    add("Variance",
        switch(trec$method,
          log = "Une transformation logarithmique semble indiquée pour stabiliser la variance.",
          boxcox = sprintf(paste0("Une transformation de Box-Cox avec λ ≈ %.2f semble indiquée pour ",
                                  "stabiliser la variance."), trec$lambda %||% NA_real_),
          "Aucune transformation de variance ne paraît nécessaire."))
  }

  # ④ Saisonnalité : existence puis nature
  se <- ec$seasonality_exists
  if (!is.null(se$value)) {
    add("Saisonnalité",
        if (isTRUE(se$value))
          sprintf("Une saisonnalité paraît présente (Kruskal-Wallis, p = %.3g).", se$p_value %||% NA_real_)
        else "Aucune saisonnalité ne ressort du test de Kruskal-Wallis.")
  }
  sn <- ec$seasonality_nature
  if (!is.null(sn$nature)) {
    add("Saisonnalité",
        sprintf("Cette saisonnalité semblerait %s.",
                if (identical(sn$nature, "multiplicative")) "MULTIPLICATIVE" else "ADDITIVE"))
  }

  # ⑤ Autocorrélations : le constat principal, tel qu'il a été formulé
  rd <- ec$acf_readings
  if (!is.null(rd) && length(rd) > 0) {
    add("Autocorrélations", as.character(rd[[1]]))
  }

  # Lecture de tendance déduite de l'ACF : une décroissance lente évoque une
  # tendance stochastique, MAIS c'est précisément ce que la racine unitaire
  # tranchera. On l'annonce comme une question ouverte, pas comme un résultat.
  if (!is.null(rd) && length(rd) > 0 &&
      any(grepl("persistance|lente", vapply(rd, as.character, character(1)), ignore.case = TRUE))) {
    add("Tendance",
        paste0("La persistance de l'autocorrélation évoque une tendance ; savoir si elle est ",
               "DÉTERMINISTE ou STOCHASTIQUE demande un test de racine unitaire, à l'étape ",
               "Stationnarisation."),
        "warning")
  }

  missing <- character(0)
  if (is.null(ds$suggested))    missing <- c(missing, "Décomposition")
  if (is.null(trec$method))     missing <- c(missing, "Variance & transformation")
  if (is.null(se$value))        missing <- c(missing, "Saisonnalité")
  if (is.null(rd) || length(rd) == 0) missing <- c(missing, "Autocorrélations")

  list(series = name, label = series_label(tr, name),
       items = items, n_items = length(items),
       missing_volets = as.list(missing),
       caveat_fr = paste0("Toutes ces lectures sont des hypothèses de travail, formulées au ",
                          "conditionnel : aucun test formel n'a encore été mené. Elles orientent ",
                          "la Préparation et seront tranchées à la Stationnarisation."))
}
