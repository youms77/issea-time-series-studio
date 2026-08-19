# ==============================================================================
# ISSEA Time Series Studio — Aides Préparation (P3 / TS-040 · VERSION 2)
# ------------------------------------------------------------------------------
# Contrairement à l'exploration (lecture seule), la Préparation MODIFIE les
# séries. Elle le fait sur une COPIE DE TRAVAIL (« prepare_work ») initialisée
# depuis le train, jamais sur les données d'import : la version finale sera figée
# au volet ⑥ (endpoint finish, Phase 5) et servira dès la Stationnarisation.
#
# Ordre méthodologique contraint des volets :
#   ① Structure temporelle → ② Valeurs manquantes → ③ Transformation
#   → ④ Atypiques (Chen-Liu) → ⑤ Ruptures (candidates) → ⑥ Effets de calendrier
# Ce fichier couvre les volets ① et ② (Phase 1) ; les suivants s'y ajoutent.
#
# Dépendances déjà sourcées avant : session_store.R, context.R, gg_theme.R,
# import_helpers.R (%||%, FREQ_*), explore_helpers.R (explore_train, make_ts,
# runs_of_true, series_label). Packages : imputeTS, zoo, lubridate (import
# paresseux — repli honnête si absents).
# ==============================================================================

# ---- Garde commune des endpoints de préparation ------------------------------

#' Valide session + copie de travail (+ série). Miroir de .exp_guard, mais sur la
#' copie de travail modifiable au lieu du train en lecture seule.
.prep_guard <- function(body, res, need_series = TRUE) {
  sid <- body$sid
  if (is.null(sid) || !session_exists(sid)) {
    res$status <- 404
    return(list(err = list(error = TRUE,
      message_fr = "Session introuvable ou expirée. Importez de nouveau vos données.")))
  }
  pw <- prepare_work_get(sid)
  if (is.null(pw)) {
    res$status <- 400
    return(list(err = list(error = TRUE,
      message_fr = "Aucune série configurée : terminez d'abord l'importation.")))
  }
  s <- NULL
  if (need_series) {
    s <- as.character(body$series %||% "")[1]
    if (!(s %in% names(pw$values))) {
      res$status <- 400
      return(list(err = list(error = TRUE, message_fr = "Série invalide ou absente.")))
    }
  }
  list(sid = sid, pw = pw, series = s)
}

# ---- Copie de travail --------------------------------------------------------

#' Signature du train source : sert à détecter un ré-import (invalidation) et à
#' repartir alors d'une copie de travail fraîche.
prepare_base_sig <- function(tr) {
  list(n = tr$n_train, cols = names(tr$values), freq = tr$freq,
       start = as.character(tr$dates[1]),
       end = as.character(tr$dates[tr$n_train]))
}

#' Lit (ou initialise) la copie de travail de préparation. Repart du train si la
#' copie n'existe pas encore ou si le train source a changé (ré-import).
#' Renvoie NULL si aucune série n'est configurée.
prepare_work_get <- function(sid) {
  tr <- explore_train(sid)
  if (is.null(tr)) return(NULL)
  sig <- prepare_base_sig(tr)
  pw <- store_get(sid, "prepare_work")
  if (!is.null(pw) && identical(pw$base_sig, sig)) return(pw)

  values <- as.data.frame(tr$values, stringsAsFactors = FALSE, check.names = FALSE)
  values[] <- lapply(values, function(col) suppressWarnings(as.numeric(col)))
  pw <- list(
    base_sig = sig,
    dates = tr$dates, values = values,
    freq = tr$freq, period = tr$period, ppy = tr$ppy,
    seasonal = tr$seasonal, labels = tr$labels,
    status = list()   # status[[volet]] : chaîne (calendrier) ou liste par série
  )
  store_set(sid, "prepare_work", pw)
  pw
}

prepare_work_set <- function(sid, pw) store_set(sid, "prepare_work", pw)

#' Vecteur numérique d'une série de la copie de travail.
pw_vector <- function(pw, name) as.numeric(pw$values[[name]])

#' Libellé lisible d'une série depuis la copie de travail.
pw_label <- function(pw, name) {
  lbl <- pw$labels[[name]]
  if (is.null(lbl) || !nzchar(as.character(lbl))) name else as.character(lbl)
}

# ==============================================================================
# VOLET ①a — Calendrier : doublons, trous, irrégularité
# ==============================================================================

#' Regroupe des dates manquantes en plages consécutives SUR LA GRILLE `full`.
#' Renvoie une liste de {from, to, n}.
runs_of_dates <- function(missing_dates, full) {
  if (length(missing_dates) == 0) return(list())
  pos <- sort(match(missing_dates, full))
  runs <- list(); i <- 1L; m <- length(pos)
  while (i <= m) {
    j <- i
    while (j < m && pos[j + 1L] == pos[j] + 1L) j <- j + 1L
    runs[[length(runs) + 1L]] <- list(
      from = format(full[pos[i]], "%Y-%m-%d"),
      to   = format(full[pos[j]], "%Y-%m-%d"),
      n    = as.integer(pos[j] - pos[i] + 1L))
    i <- j + 1L
  }
  runs
}

#' Diagnostic du calendrier (commun à toutes les séries) : doublons de dates avec
#' valeurs en conflit pour la série choisie, trous (plages), dates hors grille.
calendar_diagnose <- function(pw, series) {
  dates <- pw$dates; freq <- pw$freq; n <- length(dates)
  v <- as.numeric(pw$values[[series]])

  dup_dates <- sort(unique(dates[duplicated(dates)]))
  conflicts <- lapply(dup_dates, function(d) {
    idx <- which(dates == d); vals <- v[idx]
    finite_vals <- vals[is.finite(vals)]
    list(date = format(d, "%Y-%m-%d"), n = length(idx),
         values = as.list(vals),
         conflict = length(unique(finite_vals)) > 1)
  })

  gap_ranges <- list(); n_gap_dates <- 0L; off_grid <- character(0)
  full <- NULL
  if (!is.na(freq) && freq %in% names(FREQ_SEQ_BY) && n >= 2) {
    u <- sort(unique(dates))
    full <- seq.Date(u[1], u[length(u)], by = FREQ_SEQ_BY[[freq]])
    missing_dates <- full[!(full %in% u)]
    n_gap_dates <- length(missing_dates)
    gap_ranges <- runs_of_dates(missing_dates, full)
    off_grid <- as.character(u[!(u %in% full)])   # dates hors du pas régulier
  }

  irregular <- length(off_grid) > 0
  clean <- length(dup_dates) == 0 && n_gap_dates == 0 && !irregular
  list(
    clean = clean, n = n,
    freq = freq, freq_fr = unname(FREQ_LABELS_FR[freq]) %||% freq,
    start = format(dates[1], "%Y-%m-%d"), end = format(dates[n], "%Y-%m-%d"),
    duplicates = list(n = length(dup_dates),
                      dates = as.list(format(dup_dates, "%Y-%m-%d")),
                      conflicts = conflicts),
    gaps = list(n_dates = n_gap_dates, n_ranges = length(gap_ranges),
                ranges = gap_ranges),
    irregular = list(is_irregular = irregular, n = length(off_grid),
                     dates = as.list(utils::head(off_grid, 20)))
  )
}

#' Frame « frise » : une ligne par pas de la grille complète, statut ∈
#' present|gap ; + repérage des doublons (aux dates existantes). `series` sert à
#' tracer la valeur au-dessus de la frise.
calendar_frieze_frame <- function(pw, series) {
  dates <- pw$dates; freq <- pw$freq
  v <- as.numeric(pw$values[[series]])
  u <- sort(unique(dates))
  if (!is.na(freq) && freq %in% names(FREQ_SEQ_BY) && length(u) >= 2) {
    full <- seq.Date(u[1], u[length(u)], by = FREQ_SEQ_BY[[freq]])
  } else full <- u
  status <- ifelse(full %in% u, "present", "gap")
  dup_dates <- unique(dates[duplicated(dates)])
  status[full %in% dup_dates] <- "duplicate"
  # valeur (première occurrence) pour la courbe de contexte
  val <- v[match(full, dates)]
  data.frame(date = full, status = status, value = val, stringsAsFactors = FALSE)
}

#' Corrige les doublons : garde la première / dernière / la moyenne par date.
calendar_apply_duplicates <- function(pw, keep) {
  dates <- pw$dates
  dup_dates <- unique(dates[duplicated(dates)])
  if (length(dup_dates) == 0) return(list(pw = pw, n_groups = 0L, n_removed = 0L))
  u <- sort(unique(dates)); cols <- names(pw$values)
  pick <- function(vals) {
    if (keep == "first") return(vals[1])
    if (keep == "last")  return(vals[length(vals)])
    fv <- vals[is.finite(vals)]
    if (length(fv) > 0) mean(fv) else NA_real_
  }
  new_vals <- lapply(cols, function(cn) {
    v <- as.numeric(pw$values[[cn]])
    vapply(u, function(d) {
      idx <- which(dates == d)
      if (length(idx) == 1L) v[idx] else pick(v[idx])
    }, numeric(1))
  })
  names(new_vals) <- cols
  n_removed <- length(dates) - length(u)
  pw$dates <- u
  pw$values <- as.data.frame(new_vals, stringsAsFactors = FALSE, check.names = FALSE)
  list(pw = pw, n_groups = length(dup_dates), n_removed = n_removed)
}

#' Comble les trous : réindexe sur la grille régulière complète, valeurs
#' inexistantes = NA (elles deviennent des manquants, traités au volet ②).
calendar_apply_gaps <- function(pw) {
  dates <- pw$dates; freq <- pw$freq
  if (is.na(freq) || !(freq %in% names(FREQ_SEQ_BY))) {
    return(list(pw = pw, n_inserted = 0L,
      error = "Fréquence inconnue : impossible de reconstruire un calendrier régulier."))
  }
  if (any(duplicated(dates))) {
    return(list(pw = pw, n_inserted = 0L,
      error = "Des doublons de dates subsistent : corrigez-les d'abord, sinon le calendrier ne peut être reconstruit."))
  }
  u <- sort(unique(dates))
  full <- seq.Date(u[1], u[length(u)], by = FREQ_SEQ_BY[[freq]])
  missing_dates <- full[!(full %in% u)]
  if (length(missing_dates) == 0) return(list(pw = pw, n_inserted = 0L))
  cols <- names(pw$values)
  idx_map <- match(full, dates)
  new_vals <- lapply(cols, function(cn) as.numeric(pw$values[[cn]])[idx_map])
  names(new_vals) <- cols
  pw$dates <- full
  pw$values <- as.data.frame(new_vals, stringsAsFactors = FALSE, check.names = FALSE)
  list(pw = pw, n_inserted = length(missing_dates))
}

FREQ_FLOOR_UNIT <- c(weekly = "week", monthly = "month",
                     quarterly = "quarter", annual = "year")
FREQ_ORDER <- c(daily = 1L, weekly = 2L, monthly = 3L, quarterly = 4L, annual = 5L)

#' Agrège vers une fréquence plus grossière (somme pour un flux, moyenne pour un
#' stock). Recalcule fréquence/période/saisonnalité de la copie de travail.
calendar_apply_aggregate <- function(pw, target_freq, how) {
  cur <- pw$freq
  if (is.na(cur) || !(cur %in% names(FREQ_ORDER)) || !(target_freq %in% names(FREQ_ORDER))) {
    return(list(pw = pw, error = "Fréquence source ou cible non prise en charge pour l'agrégation."))
  }
  if (FREQ_ORDER[[target_freq]] <= FREQ_ORDER[[cur]]) {
    return(list(pw = pw,
      error = "La fréquence cible doit être plus grossière que la fréquence actuelle (par exemple mensuel → trimestriel)."))
  }
  if (!(how %in% c("sum", "mean"))) how <- "mean"
  n_before <- length(pw$dates)
  unit <- FREQ_FLOOR_UNIT[[target_freq]]
  keyd <- lubridate::floor_date(pw$dates, unit = unit)
  ukey <- sort(unique(keyd))
  agg <- function(x) {
    xf <- x[is.finite(x)]
    if (length(xf) == 0) NA_real_ else if (how == "sum") sum(xf) else mean(xf)
  }
  cols <- names(pw$values)
  new_vals <- lapply(cols, function(cn) {
    v <- as.numeric(pw$values[[cn]])
    vapply(ukey, function(k) agg(v[keyd == k]), numeric(1))
  })
  names(new_vals) <- cols
  pw$dates <- ukey
  pw$values <- as.data.frame(new_vals, stringsAsFactors = FALSE, check.names = FALSE)
  pw$freq <- target_freq
  pw$ppy <- unname(FREQ_PERIODS_PER_YEAR[target_freq])
  pw$period <- max(1L, as.integer(round(pw$ppy)))
  pw$seasonal <- pw$period >= 2L && length(ukey) >= 2L * pw$period
  list(pw = pw, n_before = n_before, n_after = length(ukey), how = how)
}

# ==============================================================================
# VOLET ①b — Valeurs manquantes : diagnostic & imputation
# ==============================================================================

#' Diagnostic des manquants d'une série : nombre, %, plages (avec repérage des
#' plages de tête/queue, qui résistent à certaines méthodes).
missing_diagnose <- function(pw, series) {
  v <- as.numeric(pw$values[[series]]); dates <- pw$dates
  na_flag <- !is.finite(v)
  n <- length(v); n_missing <- sum(na_flag)
  runs <- runs_of_true(na_flag)
  ranges <- lapply(runs, function(r) {
    list(from = format(dates[r[1]], "%Y-%m-%d"),
         to   = format(dates[r[2]], "%Y-%m-%d"),
         n = as.integer(r[2] - r[1] + 1L),
         leading = r[1] == 1L, trailing = r[2] == n)
  })
  list(series = series, n = n, n_missing = n_missing,
       pct = if (n > 0) 100 * n_missing / n else 0,
       n_ranges = length(runs), ranges = ranges,
       complete = n_missing == 0L)
}

# Libellés français des méthodes d'imputation (journalisation + réponses).
IMPUTE_METHOD_FR <- c(
  linear = "interpolation linéaire",
  spline = "interpolation par spline",
  stine  = "interpolation de Stineman",
  locf   = "report de la dernière valeur connue (LOCF)",
  nocb   = "report de la valeur suivante (NOCB)",
  ma     = "moyenne mobile",
  kalman_struct = "lissage de Kalman (modèle structurel)",
  kalman_arima  = "lissage de Kalman (modèle ARIMA)",
  seadec = "imputation avec désaisonnalisation")

#' Impute les manquants d'une série selon `method`. Ne modifie PAS la copie de
#' travail : renvoie le vecteur imputé + les indices imputés, à charge de
#' l'appelant de persister. Repli honnête si imputeTS est absent.
impute_series <- function(pw, series, method, params = list()) {
  if (!requireNamespace("imputeTS", quietly = TRUE)) {
    return(list(available = FALSE, message_fr = paste0(
      "Le module d'imputation des valeurs manquantes n'est pas disponible sur ",
      "le serveur (bibliothèque non installée). Les autres volets restent ",
      "accessibles ; signalez-le à l'administrateur.")))
  }
  v <- as.numeric(pw$values[[series]])
  if (!anyNA(v) && all(is.finite(v))) {
    return(list(available = TRUE, ok = TRUE, no_missing = TRUE, values = v,
                imputed_idx = integer(0), n_imputed = 0L, n_remaining = 0L,
                message_fr = "Cette série ne contient aucune valeur manquante : aucune imputation nécessaire."))
  }
  x <- make_ts(v, pw)   # make_ts n'utilise que dates[1], freq, period
  res <- tryCatch({
    out <- switch(method,
      linear = imputeTS::na_interpolation(x, option = "linear"),
      spline = imputeTS::na_interpolation(x, option = "spline"),
      stine  = imputeTS::na_interpolation(x, option = "stine"),
      locf   = imputeTS::na_locf(x, option = "locf"),
      nocb   = imputeTS::na_locf(x, option = "nocb"),
      ma     = imputeTS::na_ma(x, k = max(1L, as.integer(params$k %||% 4)),
                               weighting = params$weighting %||% "exponential"),
      kalman_struct = imputeTS::na_kalman(x, model = "StructTS"),
      kalman_arima  = imputeTS::na_kalman(x, model = "auto.arima"),
      seadec = {
        if (isTRUE(pw$period < 2)) stop("__NOSEASON__", call. = FALSE)
        imputeTS::na_seadec(x, algorithm = params$algorithm %||% "interpolation",
                            find_frequency = FALSE)
      },
      stop("__UNKNOWN__", call. = FALSE))
    as.numeric(out)
  }, error = function(e) e)

  if (inherits(res, "error")) {
    msg <- conditionMessage(res)
    seadec_short <- identical(msg, "__NOSEASON__") ||
                    grepl("periodic|periods", msg, ignore.case = TRUE)
    message_fr <- if (seadec_short)
        paste0("L'imputation avec désaisonnalisation exige une série saisonnière ",
               "comptant assez de cycles complets (au moins trois). Cette série n'en ",
               "a pas suffisamment : choisissez une autre méthode (par exemple le ",
               "lissage de Kalman ou une interpolation).")
      else if (identical(msg, "__UNKNOWN__"))
        "Méthode d'imputation inconnue."
      else paste0("L'imputation n'a pas abouti sur cette série : ", msg)
    return(list(available = TRUE, ok = FALSE, message_fr = message_fr))
  }

  v_after <- res
  imputed_idx <- which(!is.finite(v) & is.finite(v_after))
  n_remaining <- sum(!is.finite(v_after))
  list(available = TRUE, ok = TRUE, values = v_after,
       imputed_idx = as.integer(imputed_idx),
       n_imputed = length(imputed_idx), n_remaining = as.integer(n_remaining),
       method_fr = unname(IMPUTE_METHOD_FR[method]) %||% method)
}

# ==============================================================================
# VOLET ② — Transformation (stabilisation de variance : log / Box-Cox / racine)
# ==============================================================================
# Contrainte méthodologique (TS-040 v2) : la transformation est appliquée ICI,
# après l'hygiène du calendrier et l'imputation, mais AVANT les atypiques et les
# ruptures. Le diagnostic (Buys-Ballot + λ de Guerrero) est recalculé sur la
# série COMPLÉTÉE (post-imputation), car l'imputation peut le modifier.
#
# La série d'origine post-imputation est conservée dans pw$pretransform[[series]]
# afin de pouvoir changer d'avis (ré-appliquer une autre transformation, ou
# revenir à « aucune ») sans perte. pw$values[[series]] porte l'échelle COURANTE
# (transformée si une transformation est active) : les volets ④ et ⑤ la lisent
# directement, sans jamais retransformer.

TRANSFORM_METHOD_FR <- c(none = "aucune transformation",
                         log = "transformation logarithmique",
                         boxcox = "transformation de Box-Cox",
                         sqrt = "transformation racine carrée")

#' Série d'origine (échelle brute, post-imputation) d'une série de travail :
#' la sauvegarde pré-transformation si elle existe, sinon la valeur courante
#' (aucune transformation encore appliquée).
pw_base_vector <- function(pw, series) {
  bv <- pw$pretransform[[series]]
  if (is.null(bv)) as.numeric(pw$values[[series]]) else as.numeric(bv)
}

#' Recalcule le diagnostic de variance et la recommandation SUR LA SÉRIE
#' D'ORIGINE post-imputation, et le compare à la recommandation de l'exploration.
transform_diagnose <- function(pw, series, expl_ctx = list()) {
  orig_v <- pw_base_vector(pw, series)
  # Objet minimal compatible avec transform_recommendation (utilise values, dates,
  # freq, period) — on diagnostique toujours l'échelle brute, jamais transformée.
  tr_like <- list(values = stats::setNames(list(orig_v), series),
                  dates = pw$dates, freq = pw$freq, period = pw$period)
  rec <- transform_recommendation(tr_like, series)

  prev <- expl_ctx[[series]]$transform_recommendation$method
  changed <- !is.null(prev) && !identical(prev, rec$method)
  warning_fr <- if (isTRUE(changed))
    sprintf(paste0("La recommandation a changé depuis l'exploration : « %s » y était ",
                   "conseillée, « %s » l'est désormais. L'imputation des valeurs ",
                   "manquantes a modifié le diagnostic de variance : réexaminez le ",
                   "graphique avant d'appliquer."),
            unname(TRANSFORM_METHOD_FR[prev]) %||% prev,
            unname(TRANSFORM_METHOD_FR[rec$method]) %||% rec$method)
  else NULL

  list(recommendation = rec, prev_method = prev, changed = changed,
       warning_fr = warning_fr, applied = pw$transform[[series]])
}

#' Applique une transformation à la série d'origine post-imputation. Ne persiste
#' PAS (l'appelant écrit pw). Refus PROPRE si l'échelle est incompatible, avec une
#' proposition de décalage c pour log(x+c) / Box-Cox décalée / racine décalée.
transform_apply_series <- function(pw, series, method, lambda = NULL, shift = NULL) {
  base_v <- pw_base_vector(pw, series)
  vmin <- suppressWarnings(min(base_v, na.rm = TRUE))
  method <- as.character(method %||% "none")[1]
  c_in <- suppressWarnings(as.numeric(shift))
  has_c <- length(c_in) == 1 && is.finite(c_in) && c_in != 0

  if (method == "none") {
    return(list(ok = TRUE, values = base_v, base_v = base_v,
                method = "none", lambda = NA_real_, shift = NA_real_))
  }

  if (method == "log") {
    if (has_c) {
      if (suppressWarnings(min(base_v + c_in, na.rm = TRUE)) <= 0)
        return(list(ok = FALSE, refused = TRUE,
          message_fr = "Le décalage fourni ne rend pas toutes les valeurs strictement positives : le logarithme reste indéfini."))
      return(list(ok = TRUE, values = log(base_v + c_in), base_v = base_v,
                  method = "log", lambda = NA_real_, shift = c_in))
    }
    if (is.finite(vmin) && vmin <= 0) {
      c_prop <- round(-vmin + 1, 6)
      return(list(ok = FALSE, refused = TRUE, proposed_shift = c_prop,
        message_fr = sprintf(paste0("Le logarithme n'est pas défini pour des valeurs ",
          "négatives ou nulles (minimum de la série = %.4g). Vous pouvez appliquer un ",
          "logarithme décalé log(x + c) avec c = %.4g, ou choisir une autre transformation."),
          vmin, c_prop)))
    }
    return(list(ok = TRUE, values = log(base_v), base_v = base_v,
                method = "log", lambda = NA_real_, shift = NA_real_))
  }

  if (method == "sqrt") {
    shifted <- if (has_c) base_v + c_in else base_v
    if (suppressWarnings(min(shifted, na.rm = TRUE)) < 0) {
      c_prop <- round(-vmin, 6)
      return(list(ok = FALSE, refused = TRUE, proposed_shift = c_prop,
        message_fr = sprintf(paste0("La racine carrée n'est pas définie pour des valeurs ",
          "négatives (minimum = %.4g). Décalez la série (c = %.4g) ou choisissez une autre ",
          "transformation."), vmin, c_prop)))
    }
    return(list(ok = TRUE, values = sqrt(shifted), base_v = base_v,
                method = "sqrt", lambda = NA_real_, shift = if (has_c) c_in else NA_real_))
  }

  if (method == "boxcox") {
    lam <- suppressWarnings(as.numeric(lambda))
    if (length(lam) != 1 || !is.finite(lam))
      return(list(ok = FALSE, refused = TRUE,
        message_fr = "Le paramètre λ de la transformation de Box-Cox est manquant ou invalide."))
    shifted <- if (has_c) base_v + c_in else base_v
    if (suppressWarnings(min(shifted, na.rm = TRUE)) <= 0) {
      c_prop <- round(-vmin + 1, 6)
      return(list(ok = FALSE, refused = TRUE, proposed_shift = c_prop,
        message_fr = sprintf(paste0("La transformation de Box-Cox exige des valeurs ",
          "strictement positives (minimum = %.4g). Utilisez la forme décalée (c = %.4g) ",
          "ou une autre transformation."), vmin, c_prop)))
    }
    tv <- tryCatch(as.numeric(forecast::BoxCox(shifted, lambda = lam)),
                   error = function(e) e)
    if (inherits(tv, "error"))
      return(list(ok = FALSE, refused = FALSE,
        message_fr = paste0("La transformation de Box-Cox a échoué : ", conditionMessage(tv))))
    return(list(ok = TRUE, values = tv, base_v = base_v,
                method = "boxcox", lambda = lam, shift = if (has_c) c_in else NA_real_))
  }

  list(ok = FALSE, refused = FALSE, message_fr = "Transformation inconnue.")
}

#' Phrase FR décrivant une transformation appliquée (journalisation + verdict).
transform_label_fr <- function(method, lambda = NA, shift = NA) {
  base <- unname(TRANSFORM_METHOD_FR[method]) %||% method
  sh <- if (is.finite(suppressWarnings(as.numeric(shift))) && as.numeric(shift) != 0)
    sprintf(" décalée (c = %.4g)", as.numeric(shift)) else ""
  lm <- if (identical(method, "boxcox") && is.finite(suppressWarnings(as.numeric(lambda))))
    sprintf(" (λ = %.3f)", as.numeric(lambda)) else ""
  paste0(base, lm, sh)
}

#' Données du graphique avant/après de la transformation, RELUES depuis l'état
#' stocké : échelle d'origine mémorisée, échelle courante, plan appliqué.
#'
#' Appelée par l'action ET par le redessin à une autre largeur. Une seule
#' définition de ce qui est tracé : le graphique redessiné ne peut pas dériver
#' de celui produit au moment de l'application. NULL si rien n'a été appliqué.
transform_plot_df <- function(pw, series) {
  before <- pw$pretransform[[series]]
  after  <- pw$values[[series]]
  if (is.null(before) || is.null(after)) return(NULL)
  tr <- pw$transform[[series]] %||% list(method = "none")
  label_fr <- transform_label_fr(tr$method, tr$lambda, tr$shift)
  rbind(
    data.frame(date = pw$dates, value = as.numeric(before),
               panel = "Avant (échelle d'origine)", stringsAsFactors = FALSE),
    data.frame(date = pw$dates, value = as.numeric(after),
               panel = sprintf("Après (%s)", label_fr), stringsAsFactors = FALSE))
}

# ==============================================================================
# VOLET ③ — Points atypiques (procédure de Chen & Liu 1993, tsoutliers::tso)
# ==============================================================================
# tso() estime CONJOINTEMENT un modèle ARIMA (auto.arima interne — il gère
# lui-même la non-stationnarité par son filtre de différenciation) et les effets
# atypiques, sur la SÉRIE TRANSFORMÉE du volet ③. Un changement de niveau (LS)
# est littéralement une rupture : il est copié comme candidat vers le volet ⑤.

OUTLIER_TYPE_FR <- c(
  AO = "choc ponctuel (AO)", LS = "changement de niveau (LS)",
  TC = "choc transitoire (TC)", IO = "choc innovationnel (IO)")

OUTLIER_TREATMENT_FR <- c(
  replace_adjusted = "remplacé par la valeur ajustée du modèle",
  replace_interpolated = "remplacé par interpolation linéaire",
  winsorize = "winsorisé (ramené aux 5e/95e centiles)",
  keep_indicator = "conservé, avec création d'une indicatrice")

#' Ordre ARIMA lisible depuis forecast::arimaorder().
arima_order_fr <- function(ord) {
  if (is.null(ord) || length(ord) < 3 || any(is.na(ord[1:3]))) return(NULL)
  base <- sprintf("ARIMA(%d,%d,%d)", ord[1], ord[2], ord[3])
  if (length(ord) >= 7 && !any(is.na(ord[4:6])) && sum(ord[4:6]) > 0)
    base <- sprintf("%s(%d,%d,%d)[%d]", base, ord[4], ord[5], ord[6], ord[7])
  base
}

#' Détecte les atypiques par Chen-Liu sur la série transformée. Repli honnête si
#' tsoutliers absent ; refus propre si la série n'est pas complète. Renvoie les
#' atypiques {id/ind, date, type, magnitude, t_stat}, la série ajustée (yadj) et
#' l'ordre ARIMA retenu. NE modifie PAS la copie de travail.
detect_outliers <- function(pw, series, types = c("AO", "LS", "TC"), cval = 3.5) {
  if (!requireNamespace("tsoutliers", quietly = TRUE)) {
    return(list(available = FALSE, message_fr = paste0(
      "Le module de détection des points atypiques n'est pas disponible sur le ",
      "serveur (bibliothèque non installée). Signalez-le à l'administrateur.")))
  }
  v <- as.numeric(pw$values[[series]])
  if (anyNA(v) || any(!is.finite(v))) {
    return(list(available = TRUE, ok = FALSE, message_fr = paste0(
      "La série contient encore des valeurs manquantes : complétez l'imputation ",
      "(volet ②) avant de détecter les points atypiques.")))
  }
  types <- intersect(as.character(types), c("AO", "LS", "TC", "IO"))
  if (length(types) == 0) types <- c("AO", "LS", "TC")
  cval <- suppressWarnings(as.numeric(cval))
  if (!is.finite(cval) || cval <= 0) cval <- 3.5

  y <- make_ts(v, pw)
  res <- tryCatch(
    tsoutliers::tso(y, types = types, cval = cval, tsmethod = "auto.arima",
                    args.tsmethod = list(allowdrift = TRUE, ic = "aic")),
    error = function(e) e)
  if (inherits(res, "error")) {
    return(list(available = TRUE, ok = FALSE, message_fr = paste0(
      "La détection des points atypiques n'a pas abouti sur cette série : ",
      conditionMessage(res))))
  }

  od <- res$outliers
  outliers <- list()
  if (!is.null(od) && nrow(od) > 0) {
    outliers <- lapply(seq_len(nrow(od)), function(i) {
      ind <- as.integer(od$ind[i]); ty <- as.character(od$type[i])
      list(id = ind, ind = ind, date = format(pw$dates[ind], "%Y-%m-%d"),
           type = ty, type_fr = unname(OUTLIER_TYPE_FR[ty]) %||% ty,
           magnitude = as.numeric(od$coefhat[i]), t_stat = as.numeric(od$tstat[i]))
    })
  }
  ord <- tryCatch(forecast::arimaorder(res$fit), error = function(e) NULL)
  list(available = TRUE, ok = TRUE, outliers = outliers, n = length(outliers),
       yadj = as.numeric(res$yadj), arima_order = ord,
       arima_order_fr = arima_order_fr(ord), cval = cval, types = types)
}

#' Applique un traitement aux atypiques sélectionnés (par indices `ids`), à partir
#' du cache de détection. Ne persiste pas. Renvoie le vecteur modifié + le détail.
outliers_treat_series <- function(pw, series, action, ids, cache) {
  v <- as.numeric(pw$values[[series]])
  outliers <- cache$outliers %||% list()
  ids <- as.integer(ids)
  sel <- Filter(function(o) o$ind %in% ids, outliers)
  if (length(sel) == 0) {
    return(list(ok = FALSE, message_fr = "Aucun point atypique sélectionné à traiter."))
  }
  inds <- vapply(sel, function(o) o$ind, integer(1))
  action <- as.character(action %||% "")[1]

  if (action == "replace_adjusted") {
    yadj <- cache$yadj
    if (is.null(yadj) || length(yadj) != length(v))
      return(list(ok = FALSE, message_fr = "La série ajustée n'est plus disponible : relancez la détection."))
    v[inds] <- yadj[inds]
  } else if (action == "replace_interpolated") {
    v[inds] <- NA_real_
    v <- fill_internal_na(v)
  } else if (action == "winsorize") {
    q <- stats::quantile(v, c(0.05, 0.95), na.rm = TRUE)
    v[inds] <- pmin(pmax(v[inds], q[[1]]), q[[2]])
  } else if (action == "keep_indicator") {
    # valeurs inchangées ; l'indicatrice est enregistrée par l'appelant
  } else {
    return(list(ok = FALSE, message_fr = "Action de traitement des atypiques inconnue."))
  }

  list(ok = TRUE, values = v, inds = inds, sel = sel,
       action = action, treatment_fr = unname(OUTLIER_TREATMENT_FR[action]) %||% action)
}

# ==============================================================================
# VOLET ④ — Ruptures (CANDIDATES ; verdict différé à la Stationnarisation)
# ==============================================================================
# Trois tests sur la SÉRIE TRANSFORMÉE : Chow (date connue), sup-F/Quandt-Andrews
# (date inconnue), Bai-Perron (plusieurs ruptures). Aucun verdict rendu ici : les
# dates restent candidates, tranchées conjointement avec la racine unitaire à
# l'étape 4 (Zivot-Andrews/Perron) — voir texte ⓘ breaks_verdict_deferred.
# spec = "level" → modèle y ~ 1 (rupture de moyenne) ; "trend" → y ~ t (niveau
# et/ou pente).

#' Construit le data.frame (y, tt) et la formule selon la spécification.
breaks_build <- function(pw, series, spec) {
  v <- as.numeric(pw$values[[series]])
  df <- data.frame(y = v, tt = seq_along(v))
  form <- if (identical(spec, "trend")) stats::as.formula(y ~ tt) else stats::as.formula(y ~ 1)
  list(df = df, form = form, n = length(v))
}

#' Test de Chow à une date CONNUE. H0 : pas de rupture des coefficients à la date.
break_chow <- function(pw, series, break_date, spec = "level") {
  b <- breaks_build(pw, series, spec); n <- b$n
  k <- match(as.Date(break_date), pw$dates)
  if (is.na(k)) return(list(ok = FALSE, message_fr = "Date de rupture absente du calendrier de la série."))
  if (k < 3 || k > n - 2)
    return(list(ok = FALSE, message_fr = "Date de rupture trop proche d'une extrémité pour un test de Chow fiable."))
  test <- tryCatch(strucchange::sctest(b$form, type = "Chow", point = k, data = b$df),
                   error = function(e) e)
  if (inherits(test, "error"))
    return(list(ok = FALSE, message_fr = paste0("Le test de Chow n'a pas abouti : ", conditionMessage(test))))
  p <- unname(test$p.value); stat <- unname(test$statistic)
  reject <- is.finite(p) && p < 0.05
  list(ok = TRUE, statistic = stat, p_value = p, k = k,
       break_date = format(pw$dates[k], "%Y-%m-%d"), spec = spec, reject = reject,
       verdict_fr = if (reject)
         sprintf("H0 rejetée (F = %.3g, p = %.3g) : une rupture est plausible à cette date. Elle reste CANDIDATE : verdict à la Stationnarisation.", stat, p)
       else
         sprintf("H0 non rejetée (F = %.3g, p = %.3g) : pas de rupture décelée à cette date précise.", stat, p))
}

#' Test sup-F / Quandt-Andrews : F à chaque date candidate, supremum vs valeurs
#' critiques d'Andrews (1993). Renvoie la trajectoire du F (mappée aux dates).
break_supf <- function(pw, series, spec = "level", trim = 0.15) {
  b <- breaks_build(pw, series, spec)
  trim <- suppressWarnings(as.numeric(trim)); if (!is.finite(trim) || trim < 0.05 || trim > 0.3) trim <- 0.15
  fs <- tryCatch(strucchange::Fstats(b$form, from = trim, data = b$df), error = function(e) e)
  if (inherits(fs, "error"))
    return(list(ok = FALSE, message_fr = paste0("Le test sup-F n'a pas abouti : ", conditionMessage(fs))))
  fvals <- as.numeric(fs$Fstats)
  test <- strucchange::sctest(fs, type = "supF")
  bound <- suppressWarnings(as.numeric(strucchange::boundary(fs, alpha = 0.05))[1])
  bpk <- as.integer(fs$breakpoint)
  from_idx <- bpk - which.max(fvals) + 1L
  idx <- from_idx:(from_idx + length(fvals) - 1L)
  idx[idx < 1] <- NA; idx[idx > b$n] <- NA
  traj <- data.frame(date = pw$dates[idx], F = fvals, stringsAsFactors = FALSE)
  p <- unname(test$p.value); stat <- unname(test$statistic)
  reject <- is.finite(p) && p < 0.05
  list(ok = TRUE, statistic = stat, p_value = p, threshold = bound,
       break_k = bpk, break_date = format(pw$dates[bpk], "%Y-%m-%d"),
       spec = spec, trim = trim, reject = reject, trajectory = traj,
       verdict_fr = if (reject)
         sprintf("Rupture significative (sup-F = %.3g, p = %.3g) : date la plus probable %s. Elle reste CANDIDATE : verdict à la Stationnarisation.",
                 stat, p, format(pw$dates[bpk], "%Y-%m-%d"))
       else
         sprintf("Pas de rupture significative (sup-F = %.3g, p = %.3g) au seuil d'Andrews.", stat, p))
}

#' Critère LWZ (Liu, Wu et Zidek, 1997) : Schwarz MODIFIÉ, à pénalité plus lourde.
#'
#' Pourquoi ne pas s'en tenir au BIC. Deux raisons se cumulent.
#'   1. Le BIC de `strucchange` SOUS-PÉNALISE : `logLik.breakpoints` compte
#'      `df = (nreg + 1) * (m + 1)` et OMET les m dates de rupture, alors que
#'      Bai-Perron comptent `(m+1)q + m + 1`. Chaque rupture supplémentaire coûte
#'      donc moins qu'elle ne devrait.
#'   2. La littérature (Bai & Perron, 2003, 2006) montre que le BIC surestime le
#'      nombre de ruptures dès que les erreurs sont autocorrélées, ce qui est la
#'      règle sur des séries macroéconomiques.
#' Mesuré sur trois séries annuelles simulées de 65 points : le BIC retient 4
#' ruptures sur un AR(0,92) qui n'en a AUCUNE, 4 sur une marche aléatoire, et 3
#' là où il y en a exactement 2 ; le LWZ retient 2, 2 et 2.
#'
#' LWZ(m) = log(RSS(m) / (n - p_m)) + p_m * c0 * (log n)^(2 + d0) / n
#' avec p_m = (m+1) * nreg + m, c0 = 0,299 et d0 = 0,1.
break_lwz <- function(rss, m, n, nreg, c0 = 0.299, d0 = 0.1) {
  p_m <- (m + 1) * nreg + m
  df <- n - p_m
  out <- rep(NA_real_, length(rss))
  ok <- is.finite(rss) & rss > 0 & df > 0
  out[ok] <- log(rss[ok] / df[ok]) + p_m[ok] * c0 * (log(n))^(2 + d0) / n
  out
}

#' Procédure de Bai-Perron : découpage optimal par programmation dynamique.
#'
#' Le nombre de ruptures RETENU est l'argmin du LWZ (voir break_lwz), et non plus
#' celui du BIC. Le BIC et le gain relatif de RSS restent calculés et renvoyés :
#' l'utilisateur voit les trois lectures côte à côte, et peut imposer son propre
#' nombre via `n_breaks`. Le plafond `max_breaks` est signalé quand il est atteint,
#' car « le critère retient 5 ruptures » et « le critère a buté sur la limite de 5 »
#' se lisaient jusqu'ici de la même façon.
break_bairperron <- function(pw, series, spec = "level", max_breaks = NULL,
                             trim = NULL, n_breaks = NULL) {
  b <- breaks_build(pw, series, spec)
  n <- b$n
  nreg <- if (identical(spec, "trend")) 2L else 1L

  # Trimming h. Défaut 0,15 (usage courant), porté à 0,20 en petit échantillon :
  # les tests de rupture ne retrouvent une taille correcte en échantillon fini
  # qu avec un trimming plus large, d autant plus en présence d hétérogénéité
  # entre segments ou d autocorrélation (Bai & Perron, 2003).
  trim_default <- if (n < 100L) 0.20 else 0.15
  trim <- suppressWarnings(as.numeric(trim %||% trim_default))
  if (!is.finite(trim) || trim < 0.05 || trim > 0.35) trim <- trim_default

  # Un plafond incohérent avec h ne peut pas être atteint : `breakpoints()` en
  # autorise au plus floor(1/h) - 1. On le borne, au lieu de laisser demander un
  # nombre que la contrainte de longueur minimale interdit.
  cap_by_h <- max(1L, as.integer(floor(1 / trim)) - 1L)
  max_breaks <- suppressWarnings(as.integer(max_breaks %||% min(5L, cap_by_h)))
  if (is.na(max_breaks) || max_breaks < 1L) max_breaks <- min(5L, cap_by_h)
  max_breaks <- min(max_breaks, cap_by_h)

  # `breakpoints()` rabote lui-meme le nombre demande quand la longueur minimale
  # de segment ne le permet pas, en emettant un avertissement. On l'absorbe : ce
  # qui fait foi ensuite est le plafond REELLEMENT atteint, relu de la table.
  bp <- tryCatch(suppressWarnings(
                   strucchange::breakpoints(b$form, h = trim, breaks = max_breaks, data = b$df)),
                 error = function(e) e)
  if (inherits(bp, "error"))
    return(list(ok = FALSE, message_fr = paste0("La procédure de Bai-Perron n'a pas abouti : ", conditionMessage(bp))))

  sm <- summary(bp)
  rss_bic <- sm$RSS   # matrice lignes RSS/BIC, colonnes 0..max_breaks
  ms <- as.integer(colnames(rss_bic))
  # LE plafond, celui qui compte : `cap_by_h` n'est qu'une borne demandee, et
  # elle depasse d'une unite ce que strucchange accepte des qu'il y a un
  # regresseur de tendance. Annoncer 4 quand la table s'arrete a 3 aurait rendu
  # `at_cap` faux, donc l'avertissement « le critere a bute sur la limite » muet
  # exactement quand il est utile.
  max_breaks <- max(ms)
  rss <- as.numeric(rss_bic["RSS", ]); bic <- as.numeric(rss_bic["BIC", ])
  lwz <- break_lwz(rss, ms, n, nreg)
  # Gain relatif de RSS en passant de m-1 à m ruptures : c'est la lecture « du
  # coude », celle que l'on fait à l'oeil sur la courbe.
  gain <- c(NA_real_, -diff(rss) / head(rss, -1))

  n_bic <- ms[which.min(bic)]
  n_lwz <- if (all(is.na(lwz))) n_bic else ms[which.min(lwz)]
  # Coude : dernier m avant que le gain ne tombe sous 10 %.
  n_elbow <- {
    small <- which(is.finite(gain) & gain < 0.10)
    if (length(small) == 0) max(ms) else max(0L, ms[small[1]] - 1L)
  }

  forced <- suppressWarnings(as.integer(n_breaks %||% NA))
  user_choice <- is.finite(forced) && forced >= 0L && forced <= max_breaks
  n_opt <- if (user_choice) forced else n_lwz
  criterion <- if (user_choice) "utilisateur" else "LWZ"
  at_cap <- n_opt == max_breaks && max_breaks > 0L

  table_bic <- lapply(seq_along(ms), function(i)
    list(n_breaks = ms[i], RSS = rss[i], BIC = bic[i], LWZ = lwz[i],
         rss_gain = gain[i], optimal = ms[i] == n_opt,
         best_bic = ms[i] == n_bic, best_lwz = ms[i] == n_lwz))

  breaks_out <- list()
  if (n_opt > 0) {
    bpi <- strucchange::breakpoints(bp, breaks = n_opt)$breakpoints
    bpi <- bpi[!is.na(bpi)]
    # `confint` n'est PAS exporté par strucchange : c'est une méthode S3 du
    # générique de `stats`. `strucchange::confint(...)` lève donc toujours
    # « n'est pas un objet exporté », erreur qu'un tryCatch silencieux avalait :
    # les intervalles de confiance des dates étaient calculés puis perdus.
    ci <- tryCatch(stats::confint(bp, breaks = n_opt)$confint, error = function(e) NULL)
    breaks_out <- lapply(seq_along(bpi), function(i) {
      lo <- if (!is.null(ci)) ci[i, 1] else NA; hi <- if (!is.null(ci)) ci[i, 3] else NA
      lo <- if (is.finite(lo) && lo >= 1 && lo <= b$n) format(pw$dates[lo], "%Y-%m-%d") else NA_character_
      hi <- if (is.finite(hi) && hi >= 1 && hi <= b$n) format(pw$dates[hi], "%Y-%m-%d") else NA_character_
      list(date = format(pw$dates[bpi[i]], "%Y-%m-%d"), k = as.integer(bpi[i]),
           ci_low = lo, ci_high = hi)
    })
  }

  min_seg <- as.integer(floor(trim * n))
  list(ok = TRUE, n_optimal = n_opt, criterion = criterion,
       n_bic = n_bic, n_lwz = n_lwz, n_elbow = n_elbow,
       spec = spec, trim = trim, max_breaks = max_breaks, min_segment = min_seg,
       at_cap = at_cap, n = n, nreg = nreg,
       table = table_bic, breaks = breaks_out,
       verdict_fr = break_bp_verdict_fr(n_opt, criterion, n_bic, n_lwz, breaks_out,
                                        at_cap, max_breaks, min_seg))
}

#' La phrase de verdict. Elle NOMME les dates (le sup-F le faisait déjà, pas
#' Bai-Perron), dit quel critère a tranché, signale un désaccord entre critères,
#' et avertit quand le nombre retenu est le plafond autorisé : dans ce cas il
#' n'est pas identifié, seulement contraint.
break_bp_verdict_fr <- function(n_opt, criterion, n_bic, n_lwz, breaks_out,
                                at_cap, max_breaks, min_seg) {
  if (n_opt == 0) {
    return(sprintf(paste0(
      "Aucune rupture retenue : le modèle sans rupture est préféré (critère %s ; ",
      "le BIC en aurait retenu %d). Chaque segment doit compter au moins %d observations."),
      criterion, n_bic, min_seg))
  }
  dates_fr <- vapply(breaks_out, function(b) {
    if (!is.na(b$ci_low) && !is.na(b$ci_high))
      sprintf("%s (intervalle %s à %s)", b$date, b$ci_low, b$ci_high)
    else b$date
  }, character(1))
  parts <- c(sprintf("%d rupture(s) retenue(s) par le critère %s : %s.",
                     n_opt, criterion, paste(dates_fr, collapse = " ; ")))
  if (!identical(criterion, "utilisateur") && n_bic != n_lwz) {
    parts <- c(parts, sprintf(paste0(
      "Le BIC en retiendrait %d. Le LWZ fait foi ici : il pénalise plus lourdement ",
      "chaque rupture ajoutée, là où le BIC en surestime le nombre dès que les ",
      "erreurs sont autocorrélées."), n_bic))
  }
  if (at_cap) {
    parts <- c(parts, sprintf(paste0(
      "ATTENTION : ce nombre est le MAXIMUM autorisé (%d, imposé par une longueur ",
      "minimale de %d observations par segment). Le critère n'a donc pas choisi, il ",
      "a buté sur la limite : le nombre de ruptures n'est pas identifié."),
      max_breaks, min_seg))
  }
  parts <- c(parts, paste0(
    "Ces ruptures restent CANDIDATES : leur verdict est rendu conjointement avec ",
    "la racine unitaire, à l'étape Stationnarisation."))
  paste(parts, collapse = " ")
}

#' Les deux SVG du test sup-F, construits en UN SEUL endroit.
#'
#' Le test naît d'une action (« Lancer le test ») mais doit être retracé quand la
#' fenêtre change de taille. L'action et le redessin appellent tous deux cette
#' fonction : ce qui est dessiné à 8 pouces et ce qui le sera à 5,8 ne peuvent
#' donc pas diverger. `r` est le retour de break_supf().
break_supf_svgs <- function(pw, series, r, spec, mode, w, h) {
  df_s <- data.frame(date = pw$dates, value = pw_vector(pw, series), stringsAsFactors = FALSE)
  list(
    svg = gg_render(plot_break_fstats(r$trajectory, r$threshold, r$break_date, r$reject, mode),
                    w, h, mode = mode),
    # La trajectoire du F dit OÙ la rupture est la plus probable ; seule la série
    # montre CE QUI change (niveau, pente) et permet de juger si elle est franche.
    svg_segments = gg_render(
      plot_break_segments(df_s, if (isTRUE(r$reject)) r$break_date else character(0),
                          mode, spec = spec),
      w, h, mode = mode))
}

#' Idem pour Bai-Perron : panneau RSS/BIC (hauteur `h`) + série segmentée (`h2`).
break_bp_svgs <- function(pw, series, r, spec, mode, w, h, h2) {
  df_bic <- do.call(rbind, lapply(r$table, function(t) rbind(
    data.frame(n_breaks = t$n_breaks, value = t$RSS, critere = "RSS",
               optimal = t$optimal, best_bic = FALSE),
    data.frame(n_breaks = t$n_breaks, value = t$BIC, critere = "BIC",
               optimal = t$optimal, best_bic = isTRUE(t$best_bic)),
    data.frame(n_breaks = t$n_breaks, value = t$LWZ, critere = "LWZ",
               optimal = t$optimal, best_bic = FALSE))))
  # Le LWZ peut etre NA quand il ne reste plus de degres de liberte : on retire
  # ces points plutot que de laisser ggplot dessiner un trou silencieux.
  df_bic <- df_bic[is.finite(df_bic$value), , drop = FALSE]
  seg_dates <- vapply(r$breaks, function(x) x$date, character(1))
  # Bai-Perron fournit un intervalle de confiance par rupture (strucchange::confint).
  # Il était calculé et jeté ; il sert maintenant à dessiner l'incertitude de date.
  seg_ci <- if (length(r$breaks) > 0) data.frame(
    low  = vapply(r$breaks, function(x) x$ci_low  %||% NA_character_, character(1)),
    high = vapply(r$breaks, function(x) x$ci_high %||% NA_character_, character(1)),
    stringsAsFactors = FALSE) else NULL
  df_s <- data.frame(date = pw$dates, value = pw_vector(pw, series), stringsAsFactors = FALSE)
  list(
    svg_bic = gg_render(plot_break_bic(df_bic, mode, at_cap = isTRUE(r$at_cap),
                                       max_breaks = r$max_breaks), w, h, mode = mode),
    svg_segments = gg_render(plot_break_segments(df_s, seg_dates, mode, spec = spec, ci = seg_ci),
                             w, h2, mode = mode))
}

# ==============================================================================
# VOLET ⑤ — Effets de calendrier (optionnel : mensuel/trimestriel)
# ==============================================================================
# X-13ARIMA-SEATS (package seasonal) est utilisé s'il est disponible ; sinon on
# retombe sur une régression maison sur le nombre de jours ouvrables et l'année
# bissextile, avec mention honnête de la méthode réellement employée.

cycle_positions_of <- function(dates, freq) {
  if (identical(freq, "monthly")) as.integer(format(dates, "%m"))
  else if (identical(freq, "quarterly")) (as.integer(format(dates, "%m")) - 1L) %/% 3L + 1L
  else rep(1L, length(dates))
}

#' Nombre de jours ouvrables (lundi-vendredi) de la période (mois ou trimestre).
trading_days_period <- function(date, freq) {
  unit <- if (identical(freq, "quarterly")) "quarter" else "month"
  first <- lubridate::floor_date(date, unit)
  last <- lubridate::ceiling_date(date, unit) - 1
  days <- seq(first, last, by = "day")
  sum(!(lubridate::wday(days) %in% c(1, 7)))
}

#' Détecte les effets de calendrier par régression (maison, contrôlée pour
#' tendance et saisonnalité). available:false si fréquence non pertinente.
calendar_effects_detect <- function(pw, series) {
  if (!(pw$freq %in% c("monthly", "quarterly"))) {
    return(list(available = FALSE, reason = "frequency", message_fr = paste0(
      "Les effets de calendrier (jours ouvrables, année bissextile) ne concernent ",
      "que les séries mensuelles ou trimestrielles : ce volet ne s'applique pas ici.")))
  }
  v <- as.numeric(pw$values[[series]]); dates <- pw$dates; n <- length(v)
  if (anyNA(v)) return(list(available = TRUE, ok = FALSE,
    message_fr = "La série doit être complète (imputée) avant l'analyse des effets de calendrier."))

  # NB : indexer avec `[` (et non vapply direct sur le vecteur Date, dont `[[`
  # perdrait la classe Date et casserait lubridate::floor_date).
  td <- vapply(seq_len(n), function(i) trading_days_period(dates[i], pw$freq), numeric(1))
  leap <- as.integer(lubridate::leap_year(dates))
  cyc <- cycle_positions_of(dates, pw$freq)
  df <- data.frame(y = v, tt = seq_len(n), cyc = factor(cyc), td = td, leap = leap)

  x13 <- requireNamespace("seasonal", quietly = TRUE) &&
         nzchar(Sys.getenv("X13_PATH"))
  method_fr <- if (x13)
    "régression X-13ARIMA-SEATS"
  else
    "régression sur le nombre de jours ouvrables et l'année bissextile (le moteur X-13ARIMA-SEATS n'est pas installé sur le serveur)"

  # Régression maison, en contrôlant tendance (tt) et saisonnalité (cyc).
  drop_leap <- length(unique(leap)) < 2
  form <- if (drop_leap) y ~ tt + cyc + td else y ~ tt + cyc + td + leap
  fit <- tryCatch(stats::lm(form, data = df), error = function(e) e)
  if (inherits(fit, "error"))
    return(list(available = TRUE, ok = FALSE,
                message_fr = paste0("La régression des effets de calendrier a échoué : ", conditionMessage(fit))))
  co <- summary(fit)$coefficients
  eff <- list()
  reg_fr <- c(td = "jours ouvrables", leap = "année bissextile")
  for (nm in c("td", "leap")) {
    if (nm %in% rownames(co)) {
      p <- co[nm, 4]
      eff[[nm]] <- list(name = nm, name_fr = unname(reg_fr[nm]),
                        coef = co[nm, 1], p_value = p,
                        significant = is.finite(p) && p < 0.05)
    }
  }
  list(available = TRUE, ok = TRUE, method_fr = method_fr, x13 = x13,
       effects = eff, df = df, fit = fit)
}

#' Retire de la série les effets de calendrier significatifs (centrés, pour ne pas
#' déplacer le niveau). Renvoie la série ajustée + les effets retirés.
calendar_effects_apply <- function(pw, series) {
  det <- calendar_effects_detect(pw, series)
  if (!isTRUE(det$available) || isTRUE(det$available) && identical(det$ok, FALSE)) return(det)
  co <- stats::coef(det$fit); adj <- as.numeric(det$df$y); removed <- character(0)
  for (nm in c("td", "leap")) {
    e <- det$effects[[nm]]
    if (!is.null(e) && isTRUE(e$significant) && nm %in% names(co)) {
      reg <- det$df[[nm]]
      adj <- adj - co[[nm]] * (reg - mean(reg))
      removed <- c(removed, e$name_fr)
    }
  }
  list(available = TRUE, ok = TRUE, values = adj, removed = removed,
       effects = det$effects, method_fr = det$method_fr)
}

#' Données du graphique avant/après du retrait des effets de calendrier, relues
#' depuis l'état stocké — même discipline que `transform_plot_df`.
#'
#' La série « avant » n'était pas mémorisée jusqu'ici : elle ne vivait que dans
#' une variable locale de la route, le temps de tracer. `pw$precalendar` la
#' garde désormais. Une session ouverte AVANT ce changement ne l'a pas : le
#' redessin est alors refusé proprement et le graphique déjà affiché reste tel
#' quel — jamais un dessin faux.
calendar_plot_df <- function(pw, series) {
  before <- pw$precalendar[[series]]
  after  <- pw$values[[series]]
  if (is.null(before) || is.null(after)) return(NULL)
  rbind(
    data.frame(date = pw$dates, value = as.numeric(before),
               panel = "Avant", stringsAsFactors = FALSE),
    data.frame(date = pw$dates, value = as.numeric(after),
               panel = "Après (effets retirés)", stringsAsFactors = FALSE))
}

# ==============================================================================
# Résolution des volets & finalisation
# ==============================================================================

# Le calendrier et les valeurs manquantes traitent le même problème — la série
# est-elle exploitable telle quelle ? — et se corrigent l'un par l'autre : combler
# un trou de calendrier CRÉE une valeur manquante. Ils forment donc un seul volet,
# « Qualité des données ». Les deux statuts sous-jacents restent distincts dans
# `pw$status` ; seul leur regroupement change ici.
PREP_VOLET_FR <- c(quality = "Qualité des données",
                   transform = "Transformation", outliers = "Points atypiques",
                   breaks = "Ruptures")

#' Ce qu'il reste précisément à faire sur une série pour un volet donné. Un
#' « Continuer » grisé sans raison est ce qui a perdu l'utilisateur au test :
#' l'interface doit nommer la série ET l'action manquante, pas dire « toutes les
#' séries doivent être résolues ».
prepare_missing_action_fr <- function(pw, series, volet, cal_ok) {
  s <- series
  if (identical(volet, "quality")) {
    if (!isTRUE(cal_ok)) {
      dg <- tryCatch(calendar_diagnose(pw, s), error = function(e) NULL)
      nd <- (dg$duplicates$n %||% 0L); ng <- (dg$gaps$n_dates %||% 0L)
      what <- character(0)
      if (nd > 0) what <- c(what, sprintf("%d date(s) en double", nd))
      if (ng > 0) what <- c(what, sprintf("%d période(s) manquante(s)", ng))
      return(if (length(what))
        sprintf("corriger le calendrier (%s), ou décider de ne rien corriger",
                paste(what, collapse = " et "))
        else "valider le calendrier, ou décider de ne rien corriger")
    }
    md <- tryCatch(missing_diagnose(pw, s), error = function(e) NULL)
    nm <- md$n_missing %||% 0L
    return(if (nm > 0) sprintf("imputer %d valeur(s) manquante(s)", nm)
           else "lancer la détection des valeurs manquantes")
  }
  switch(volet,
    transform = "appliquer une transformation, ou choisir « aucune »",
    outliers  = "traiter les points atypiques détectés, ou décider de n'en traiter aucun",
    breaks    = "trancher le sort des ruptures candidates (conserver, écarter, ou aucune action)",
    "résoudre ce volet")
}

#' État de résolution des volets ①→④ par série (le volet ⑤, effets de calendrier,
#' est optionnel). Un volet est « résolu » quand il a été traité OU explicitement
#' laissé sans action. `actions_fr` porte, pour chaque volet NON résolu, la phrase
#' exacte à afficher à côté du bouton « Continuer ».
prepare_resolution <- function(pw) {
  series <- names(pw$values)
  cal_ok <- !is.null(pw$status$calendar) &&
            pw$status$calendar %in% c("clean", "fixed", "none")
  per_series <- lapply(series, function(s) {
    miss <- pw$status$missing[[s]]; tr <- pw$status$transform[[s]]
    outl <- pw$status$outliers[[s]]; brk <- pw$status$breaks[[s]]
    miss_ok <- !is.null(miss) && miss %in% c("none_needed", "imputed")
    res <- c(
      quality   = isTRUE(cal_ok) && miss_ok,
      transform = identical(tr, "done"),
      outliers  = !is.null(outl) && outl %in% c("clean", "treated"),
      breaks    = !is.null(brk) && brk %in% c("conserver_candidat", "ecarter", "none"))
    unresolved <- names(res)[!res]
    actions <- list()
    for (v in unresolved) actions[[v]] <- prepare_missing_action_fr(pw, s, v, cal_ok)
    list(series = s, label = pw_label(pw, s), resolved = all(res),
         unresolved_fr = unname(PREP_VOLET_FR[unresolved]), detail = as.list(res),
         # Les deux statuts d'origine restent lisibles : le volet est fusionné à
         # l'écran, pas dans les données.
         quality_detail = list(calendar = isTRUE(cal_ok), missing = miss_ok),
         actions_fr = actions)
  })
  list(all_resolved = all(vapply(per_series, function(x) x$resolved, logical(1))),
       per_series = per_series)
}

#' Résumé chiffré de la préparation, dérivé du contexte (pour le StepSummary et
#' le rapport). Compte imputations, transformations, atypiques, ruptures candidates.
prepare_summary <- function(sid, pw) {
  ctx <- ctx_get(sid)
  trans <- ctx$transformations %||% list()
  count_type <- function(ty) sum(vapply(trans, function(t) identical(t$type, ty), logical(1)))
  list(
    n_series = length(names(pw$values)),
    n_imputations = count_type("imputation"),
    n_calendar_fix = count_type("calendar_fix"),
    n_transforms = sum(vapply(trans, function(t) identical(t$type, "transform") &&
                              !identical(t$method, "none"), logical(1))),
    n_outliers = length(ctx$anomalies$outliers %||% list()),
    n_breaks_candidates = length(ctx$anomalies$breaks %||% list()),
    freq_fr = unname(FREQ_LABELS_FR[pw$freq]) %||% pw$freq,
    n_obs = length(pw$dates))
}

#' Récit de ce qui a été FAIT durant la préparation, série par série.
#'
#' Pendant du bloc « Ce que l'exploration a observé » : là-bas on récapitulait
#' des observations, ici on récapitule des ACTIONS. Trois règles :
#'   1. rien n'est inventé, tout vient de `context.transformations` et de
#'      `context.anomalies`, journalisés au moment de chaque action ;
#'   2. ce qui n'a pas eu lieu FAUTE DE PROBLÈME est dit une fois, brièvement,
#'      plutôt que passé sous silence : « aucune valeur manquante, donc aucune
#'      imputation » est une information, pas un vide ;
#'   3. les phrases sont à l'indicatif, contrairement à l'exploration : ce sont
#'      des faits accomplis, pas des hypothèses.
prepare_step_summary <- function(sid, pw) {
  ctx <- ctx_get(sid)
  trans <- ctx$transformations %||% list()
  outliers <- ctx$anomalies$outliers %||% list()
  breaks <- ctx$anomalies$breaks %||% list()

  for_series <- function(lst, s) Filter(function(t) identical(t$series, s), lst)

  lapply(names(pw$values), function(s) {
    items <- list()
    add <- function(volet, texte, tone = "info") {
      items[[length(items) + 1L]] <<- list(volet = volet, text = texte, tone = tone)
    }
    ts <- for_series(trans, s)
    pick <- function(ty) Filter(function(t) identical(t$type, ty), ts)

    # ---- Structure temporelle & valeurs manquantes
    cal <- pick("calendar_fix")
    if (length(cal) > 0) {
      add("Structure temporelle",
          sprintf("Calendrier corrigé : %s.",
                  paste(unique(vapply(cal, function(t) t$label_fr %||% "correction appliquée",
                                      character(1))), collapse = " ; ")))
    }
    imp <- pick("imputation")
    if (length(imp) > 0) {
      add("Valeurs manquantes",
          sprintf("Valeurs manquantes imputées (%s).",
                  paste(unique(vapply(imp, function(t) t$label_fr %||% t$method %||% "méthode non précisée",
                                      character(1))), collapse = " ; ")))
    } else if (length(cal) == 0) {
      add("Structure et manquants",
          "Aucune correction nécessaire : calendrier régulier et série complète.", "neutral")
    }

    # ---- Transformation
    tr <- pick("transform")
    if (length(tr) > 0) {
      last <- tr[[length(tr)]]
      if (identical(last$method, "none")) {
        add("Transformation", "Aucune transformation de variance appliquée (choix assumé).", "neutral")
      } else {
        add("Transformation", sprintf("%s appliquée.", last$label_fr %||% last$method))
      }
    }

    # ---- Points atypiques
    os <- Filter(function(o) identical(o$series, s), outliers)
    if (length(os) > 0) {
      treats <- unique(vapply(os, function(o) o$treatment_fr %||% o$decision %||% "conservé",
                              character(1)))
      add("Points atypiques",
          sprintf("%d point(s) atypique(s) détecté(s) ; traitement retenu : %s.",
                  length(os), paste(treats, collapse = ", ")))
    }

    # ---- Ruptures
    bs <- Filter(function(b) identical(b$series, s), breaks)
    kept <- Filter(function(b) identical(b$decision, "conserver_candidat"), bs)
    if (length(kept) > 0) {
      dates <- vapply(kept, function(b) as.character(b$date), character(1))
      add("Ruptures",
          sprintf("%d rupture(s) conservée(s) comme candidate(s) (%s). Leur verdict sera rendu à la Stationnarisation.",
                  length(kept), paste(dates, collapse = ", ")), "warning")
    } else if (length(bs) > 0) {
      add("Ruptures", sprintf("%d rupture(s) testée(s), toutes écartées.", length(bs)), "neutral")
    }

    # ---- Effets de calendrier
    ce <- pick("calendar_effects")
    if (length(ce) > 0) {
      add("Effets de calendrier",
          sprintf("Effets de calendrier retirés (%s).",
                  paste(unique(vapply(ce, function(t) t$label_fr %||% "effets significatifs",
                                      character(1))), collapse = " ; ")))
    } else if (isTRUE(pw$period < 2L)) {
      # SANS OBJET, et non « pas fait ». En annuel le volet est retiré de
      # l'interface : sans cette ligne, le récit d'étape (et le rapport, qui le
      # relit) laisserait un blanc là où il y a une raison. La distinction est la
      # même que celle du rapport entre « sans objet » et « non couverte ».
      add("Effets de calendrier",
          paste0("Sans objet en fréquence annuelle : les jours ouvrables et l'année ",
                 "bissextile se mesurent à l'intérieur d'une année."), "neutral")
    }

    list(series = s, label = pw_label(pw, s), items = items, n_items = length(items),
         note_fr = paste0("Cette version préparée sera figée au moment de terminer l'étape, et ",
                          "servira de base à toute la suite du parcours."))
  })
}
