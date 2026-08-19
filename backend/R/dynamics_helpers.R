# ==============================================================================
# ISSEA Time Series Studio — Aides Analyse dynamique (P8 / TS-090)
# ------------------------------------------------------------------------------
# « Comment les variables interagissent-elles ? » — cinq questions enchaînées :
#   ① IRF      : à un choc sur X, comment répond Y, et pendant combien de temps ?
#   ② FEVD     : quelle part de l'imprévisibilité de Y vient des chocs sur X ?
#   ③ Granger  : le passé de X aide-t-il à prévoir Y ?
#   ④ Scénario : que devient la prévision si un choc survient à telle date ?
#   ⑤ Synthèse : de quoi nourrir l'interprétation économique et le rapport.
#
# TOUT part d'un run VAR ou VECM de l'étape 5 (runs_get). Un VECM est converti en
# REPRÉSENTATION VAR de niveau (vars::vec2var) : c'est la forme sous laquelle les
# impulsions se propagent. Cette conversion est signalée dans chaque réponse
# (`representation_fr`), jamais silencieuse.
#
# TROIS PARTIS PRIS MÉTHODOLOGIQUES, tous exposés dans l'UI :
#
#   1) ORDRE DE CHOLESKY = HYPOTHÈSE, PAS UN DÉTAIL. Les IRF orthogonalisées et
#      la FEVD dépendent de l'ordre des variables. On ne se contente donc pas de
#      l'afficher : le paramètre `order[]` permet de le changer, ce qui
#      RÉ-ESTIME le modèle sur les colonnes réordonnées (l'ordre n'est pas un
#      post-traitement — il entre dans la décomposition de la matrice de
#      covariance). D'où la reconstruction systématique du modèle ici plutôt
#      qu'un simple `rec$object`.
#
#   2) GRANGER PAR PAIRE, PAS PAR BLOC. `vars::causality()` teste l'exclusion
#      d'une variable dans TOUTES les autres équations à la fois : à 3 variables
#      ou plus, ce n'est pas le test « X cause Y » que le tableau croisé promet.
#      On teste donc directement la nullité conjointe des retards de X dans la
#      SEULE équation de Y (chaque équation d'un VAR estimé par MCO est un `lm`).
#
#   3) VECM ⇒ TODA-YAMAMOTO. `vars::causality()` refuse un objet vec2var, et
#      pour cause : sur des variables I(1) cointégrées, la statistique de Wald
#      des retards en niveau n'a PAS de loi du χ² usuelle (Toda & Phillips 1993).
#      On applique donc la procédure de Toda & Yamamoto (1995) : VAR de niveau
#      estimé avec (K + dmax) retards, Wald sur les K PREMIERS retards seulement,
#      les retards excédentaires n'étant là que pour restaurer la loi asymptotique.
#
# Dépendances sourcées avant (globalement) : session_store.R, context.R,
# serialization.R, gg_theme.R, import_helpers.R (%||%, FREQ_SEQ_BY),
# explore_helpers.R (.exp_mode, .exp_dim, fill_internal_na), stationarity_helpers.R
# (stationarity_prepared, sp_label), econometrics_helpers.R (runs_get,
# econ_multivar_matrix, car_linearHypothesis_F, .tc), forecast_helpers.R
# (forecast_future_dates).
# ==============================================================================

DYN_MODELS <- c("var", "vecm")   # seules familles porteuses d'une dynamique de système

# ==============================================================================
# GARDE COMMUNE — session + run VAR/VECM
# ==============================================================================

.dyn_guard <- function(body, res) {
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
      message_fr = "Aucune série préparée : terminez la Préparation puis la Stationnarisation avant l'analyse dynamique.")))
  }
  run_id <- as.character(body$run_id %||% "")[1]
  rec <- if (nzchar(run_id)) runs_get(sid, run_id) else NULL
  if (is.null(rec)) {
    res$status <- 404
    return(list(err = list(error = TRUE,
      message_fr = "Modèle estimé introuvable : il a peut-être expiré (session de 4 h) ou l'identifiant est invalide. Réestimez un modèle multivarié à l'étape 5.")))
  }
  if (!(rec$model_id %in% DYN_MODELS)) {
    res$status <- 400
    return(list(err = list(error = TRUE,
      message_fr = sprintf("L'analyse dynamique décrit les interactions d'un SYSTÈME de variables : elle exige un VAR ou un VECM. Le modèle choisi (« %s ») est d'une autre famille. Estimez un VAR ou un VECM dans le module Multivarié de l'étape 5.",
                           rec$meta$label_fr %||% rec$model_id))))
  }
  list(sid = sid, sp = sp, rec = rec, run_id = run_id)
}

# ==============================================================================
# REPRÉSENTATION VAR (VAR direct, ou VECM → vec2var), ordre de Cholesky imposable
# ==============================================================================

#' Reconstruit le modèle de système dans l'ORDRE de variables demandé.
#'
#' `order` = identifiants de séries dans l'ordre causal souhaité (récursivité de
#' Cholesky : la 1re variable n'est contemporainement affectée par aucune autre,
#' la dernière l'est par toutes). S'il est absent ou ne correspond pas exactement
#' à l'ensemble des séries du run, on garde l'ordre d'estimation d'origine.
#'
#' Le modèle est RÉ-ESTIMÉ sur les colonnes réordonnées : l'ordre agit sur la
#' décomposition de Cholesky de la matrice de covariance des résidus, pas sur un
#' affichage. Les paramètres (p, type, différenciation / K, rang, ecdet) sont
#' repris de `rec$meta$extras`, c.-à-d. tels qu'effectivement retenus à l'étape 5
#' (après bornage), et non des paramètres bruts demandés par l'utilisateur.
dyn_var_rep <- function(sid, sp, rec, order = NULL, res) {
  series0 <- as.character(rec$series)
  ord <- as.character(order %||% character(0))
  reordered <- length(ord) == length(series0) && setequal(ord, series0) && !identical(ord, series0)
  series <- if (length(ord) == length(series0) && setequal(ord, series0)) ord else series0

  mm <- econ_multivar_matrix(sp, series)
  M <- mm$matrix
  cn <- make.names(series, unique = TRUE)
  colnames(M) <- cn
  labels <- vapply(series, function(s) sp_label(sp, s), character(1))
  ex <- rec$meta$extras %||% list()

  gi <- function(x, d) { v <- suppressWarnings(as.integer(x %||% d)); if (is.na(v)) d else v }

  base <- list(series = series, colnames = cn, labels = unname(labels),
               K = length(series), reordered = reordered,
               order_fr = paste(labels, collapse = " → "))

  if (identical(rec$model_id, "var")) {
    p <- gi(ex$p, 1L); type <- as.character(ex$type %||% "const")[1]
    d <- gi(ex$diff, 0L)
    data <- M; dates <- mm$dates
    if (d > 0) for (i in seq_len(d)) { data <- diff(data); dates <- dates[-1L] }
    fit <- tryCatch(vars::VAR(data, p = p, type = type), error = function(e) e)
    if (inherits(fit, "error")) {
      res$status <- 400
      return(list(err = list(error = TRUE, message_fr = sprintf(
        "Le VAR n'a pas pu être reconstruit pour l'analyse dynamique : %s", conditionMessage(fit)))))
    }
    return(c(base, list(
      object = fit, is_vecm = FALSE, p = p, data = data, dates = dates,
      scale_fr = if (d > 0) sprintf("séries préparées, différenciées %d fois", d)
                 else "séries préparées de niveau",
      representation_fr = sprintf("VAR(%d) estimé à l'étape 5 (termes : %s%s).", p, type,
        if (d > 0) sprintf(", séries différenciées d=%d", d) else ""))))
  }

  # ---- VECM → représentation VAR de niveau -----------------------------------
  K <- max(2L, gi(ex$K, 2L)); ecdet <- as.character(ex$ecdet %||% "const")[1]
  r <- gi(ex$rank, 1L); r <- max(1L, min(r, length(series) - 1L))
  jo <- tryCatch(urca::ca.jo(M, type = "trace", ecdet = ecdet, K = K, spec = "transitory"),
                 error = function(e) e)
  if (inherits(jo, "error")) {
    res$status <- 400
    return(list(err = list(error = TRUE, message_fr = sprintf(
      "Le VECM n'a pas pu être reconstruit pour l'analyse dynamique : %s", conditionMessage(jo)))))
  }
  fit <- tryCatch(vars::vec2var(jo, r = r), error = function(e) e)
  if (inherits(fit, "error")) {
    res$status <- 400
    return(list(err = list(error = TRUE, message_fr = sprintf(
      "La conversion du VECM en représentation VAR a échoué : %s", conditionMessage(fit)))))
  }
  c(base, list(
    object = fit, is_vecm = TRUE, p = K, rank = r, ca_jo = jo,
    data = M, dates = mm$dates,
    scale_fr = "séries préparées de niveau I(1), liées par la relation de cointégration",
    representation_fr = sprintf(
      "VECM (K=%d, rang r=%d) converti en REPRÉSENTATION VAR de niveau : c'est sous cette forme que les impulsions se propagent. La relation de cointégration continue d'agir : elle ramène les variables vers leur équilibre de long terme, ce qui rend les réponses convergentes.",
      K, r)))
}

#' Index (1..K) d'une série dans la représentation ; NA si absente.
dyn_idx <- function(vr, s) match(as.character(s), vr$series)

#' Libellé d'une série de la représentation.
dyn_label <- function(vr, s) {
  i <- dyn_idx(vr, s)
  if (is.na(i)) as.character(s) else vr$labels[i]
}

#' Valide un sous-ensemble de séries demandé (impulsion / réponse). NULL ou vide
#' ⇒ toutes les séries du système.
dyn_pick <- function(vr, x) {
  v <- as.character(x %||% character(0))
  v <- v[nzchar(v) & v != "all"]
  if (length(v) == 0) return(vr$series)
  keep <- intersect(v, vr$series)
  if (length(keep) == 0) vr$series else keep
}

# ==============================================================================
# ① FONCTIONS DE RÉPONSE AUX IMPULSIONS (IRF)
# ==============================================================================

#' IRF avec intervalles de confiance bootstrap.
#'
#' `ortho=TRUE` (Cholesky) : réponse à un choc STRUCTUREL d'UN ÉCART-TYPE, les
#' chocs étant rendus non corrélés par la récursivité de l'ordre choisi.
#' `ortho=FALSE` : réponse à un choc d'UNE UNITÉ sur l'innovation de forme
#' réduite, en ignorant sa corrélation avec les autres — plus neutre (aucune
#' hypothèse d'ordre) mais moins interprétable comme « choc isolé ».
dyn_irf <- function(vr, impulse, response, n_ahead = 12L, ortho = TRUE,
                    cumulative = FALSE, runs = 100L, ci = 0.95) {
  imp <- dyn_pick(vr, impulse); rsp <- dyn_pick(vr, response)
  cn_imp <- vr$colnames[match(imp, vr$series)]
  cn_rsp <- vr$colnames[match(rsp, vr$series)]

  ir <- vars::irf(vr$object, impulse = cn_imp, response = cn_rsp, n.ahead = n_ahead,
                  ortho = isTRUE(ortho), cumulative = isTRUE(cumulative),
                  boot = TRUE, runs = runs, ci = ci)

  id_of <- stats::setNames(vr$series, vr$colnames)
  lbl_of <- stats::setNames(vr$labels, vr$series)

  rows <- list(); pairs <- list()
  for (k in seq_along(ir$irf)) {
    imp_cn <- names(ir$irf)[k]
    Mv <- as.matrix(ir$irf[[k]]); Ml <- as.matrix(ir$Lower[[k]]); Mu <- as.matrix(ir$Upper[[k]])
    resp_cn <- colnames(Mv) %||% cn_rsp
    for (j in seq_len(ncol(Mv))) {
      v <- as.numeric(Mv[, j]); lo <- as.numeric(Ml[, j]); up <- as.numeric(Mu[, j])
      # Significatif à un horizon = l'intervalle bootstrap ne contient pas zéro
      # (bornes de même signe) : c'est la lecture visuelle « le ruban décolle de
      # la ligne zéro », rendue explicite pour la synthèse ⑤.
      sig <- is.finite(lo) & is.finite(up) & (lo * up > 0)
      i_id <- unname(id_of[[imp_cn]]); r_id <- unname(id_of[[resp_cn[j]]])
      rows[[length(rows) + 1L]] <- data.frame(
        impulse = i_id, response = r_id,
        impulse_label = unname(lbl_of[[i_id]]), response_label = unname(lbl_of[[r_id]]),
        horizon = seq_along(v) - 1L, value = v, lower = lo, upper = up,
        significant = sig, stringsAsFactors = FALSE)
      # Pic = plus forte réponse EN VALEUR ABSOLUE parmi les horizons significatifs
      # (à défaut, parmi tous) : c'est la réponse dont on parle en interprétation.
      idx_pool <- if (any(sig)) which(sig) else seq_along(v)
      pk <- idx_pool[which.max(abs(v[idx_pool]))]
      pairs[[length(pairs) + 1L]] <- list(
        impulse = i_id, response = r_id,
        impulse_label = unname(lbl_of[[i_id]]), response_label = unname(lbl_of[[r_id]]),
        any_significant = any(sig),
        n_significant = sum(sig),
        peak_horizon = pk - 1L, peak_value = v[pk],
        peak_significant = isTRUE(sig[pk]),
        sign_fr = if (v[pk] > 0) "positive" else "négative",
        reading_fr = if (!any(sig)) sprintf(
            "Un choc sur « %s » ne déplace pas « %s » de façon distinguable de zéro : l'intervalle de confiance contient zéro à tous les horizons.",
            unname(lbl_of[[i_id]]), unname(lbl_of[[r_id]]))
          else sprintf(
            "Un choc sur « %s » fait réagir « %s » de façon %s, avec une réponse maximale de %s à l'horizon %d ; la réponse reste distinguable de zéro sur %d horizon(s).",
            unname(lbl_of[[i_id]]), unname(lbl_of[[r_id]]),
            if (v[pk] > 0) "positive" else "négative",
            formatC(v[pk], format = "f", digits = 4), pk - 1L, sum(sig)))
    }
  }
  df <- do.call(rbind, rows)
  list(rows = df, pairs = pairs,
       ortho = isTRUE(ortho), cumulative = isTRUE(cumulative),
       n_ahead = n_ahead, runs = runs, ci = ci,
       shock_fr = if (isTRUE(ortho))
         "choc structurel d'un écart-type (orthogonalisation de Cholesky)"
       else "choc d'une unité sur l'innovation de forme réduite (sans orthogonalisation)")
}

# ==============================================================================
# ② DÉCOMPOSITION DE LA VARIANCE DE L'ERREUR DE PRÉVISION (FEVD)
# ==============================================================================

#' FEVD : part de la variance de l'erreur de prévision de chaque variable
#' attribuable aux chocs de chaque variable, par horizon.
#'
#' Toujours orthogonalisée (une décomposition de variance n'a de sens qu'entre
#' chocs non corrélés) : elle dépend donc de l'ordre de Cholesky, au même titre
#' que les IRF orthogonalisées — d'où le rappel de l'ordre dans la réponse.
dyn_fevd <- function(vr, n_ahead = 12L) {
  fv <- vars::fevd(vr$object, n.ahead = n_ahead)
  id_of <- stats::setNames(vr$series, vr$colnames)
  lbl_of <- stats::setNames(vr$labels, vr$series)

  rows <- list(); readings <- list()
  for (k in seq_along(fv)) {
    resp_id <- unname(id_of[[names(fv)[k]]])
    Mk <- as.matrix(fv[[k]])
    imp_cn <- colnames(Mk)
    for (j in seq_along(imp_cn)) {
      imp_id <- unname(id_of[[imp_cn[j]]])
      rows[[length(rows) + 1L]] <- data.frame(
        response = resp_id, impulse = imp_id,
        response_label = unname(lbl_of[[resp_id]]), impulse_label = unname(lbl_of[[imp_id]]),
        horizon = seq_len(nrow(Mk)), share = as.numeric(Mk[, j]),
        stringsAsFactors = FALSE)
    }
    # Lecture automatique de la LIGNE À L'HORIZON MAXIMAL (celle qu'on commente).
    last <- as.numeric(Mk[nrow(Mk), ])
    names(last) <- vapply(imp_cn, function(c) unname(lbl_of[[unname(id_of[[c]])]]), character(1))
    o <- order(last, decreasing = TRUE)
    own <- unname(lbl_of[[resp_id]])
    others <- last[names(last) != own]
    top_fr <- if (length(others) == 0) "" else {
      oo <- others[order(others, decreasing = TRUE)]
      paste(vapply(seq_along(oo), function(i)
        sprintf("%.1f %% des chocs sur « %s »", 100 * oo[i], names(oo)[i]),
        character(1)), collapse = ", ")
    }
    readings[[length(readings) + 1L]] <- list(
      response = resp_id, response_label = own, horizon = nrow(Mk),
      own_share = unname(last[own] %||% NA_real_),
      shares = lapply(o, function(i) list(impulse_label = names(last)[i], share = unname(last[i]))),
      reading_fr = sprintf(
        "À l'horizon %d, %.1f %% de la variance de l'erreur de prévision de « %s » provient de ses propres chocs%s.",
        nrow(Mk), 100 * (last[own] %||% NA_real_), own,
        if (nzchar(top_fr)) paste0(" ; le reste vient de ", top_fr) else ""))
  }
  list(rows = do.call(rbind, rows), readings = readings, n_ahead = n_ahead)
}

# ==============================================================================
# ③ CAUSALITÉ DE GRANGER (par paire, dans l'équation de la variable expliquée)
# ==============================================================================

#' VAR auxiliaire de NIVEAU pour la procédure de Toda-Yamamoto (cas VECM).
#' Estimé avec (p + dmax) retards ; seuls les p premiers seront testés.
#' Mémoïsé par appel de `granger-all` (K² tests sinon = K² estimations).
dyn_ty_aux <- function(sp, series, p_levels, dmax = 1L) {
  mm <- econ_multivar_matrix(sp, series)
  M <- mm$matrix
  colnames(M) <- make.names(series, unique = TRUE)
  fit <- tryCatch(vars::VAR(M, p = p_levels + dmax, type = "const"), error = function(e) NULL)
  if (is.null(fit)) return(NULL)
  list(fit = fit, p = p_levels, dmax = dmax)
}

#' Test de Granger « `cause` ne cause pas `effect` » DANS L'ÉQUATION de `effect`.
#'
#' VAR stationnaire  → F(q, n-k) de nullité conjointe des q retards de `cause`.
#' VECM (via `aux`)  → Wald χ²(q) de Toda-Yamamoto sur les q PREMIERS retards du
#'                     VAR de niveau surdimensionné (les retards excédentaires ne
#'                     sont pas testés : ils ne servent qu'à rendre la loi valide).
dyn_granger_pair <- function(vr, cause, effect, aux = NULL) {
  lc <- dyn_label(vr, cause); le <- dyn_label(vr, effect)
  cn_c <- vr$colnames[dyn_idx(vr, cause)]; cn_e <- vr$colnames[dyn_idx(vr, effect)]

  toda <- isTRUE(vr$is_vecm)
  fit <- if (toda) aux$fit else vr$object
  p_test <- if (toda) aux$p else vr$p

  eq <- tryCatch(fit$varresult[[cn_e]], error = function(e) NULL)
  if (is.null(eq)) return(NULL)
  cf <- names(stats::coef(eq))
  idx <- which(cf %in% paste0(cn_c, ".l", seq_len(p_test)))
  if (length(idx) == 0) return(NULL)

  R <- matrix(0, nrow = length(idx), ncol = length(cf))
  for (i in seq_along(idx)) R[i, idx[i]] <- 1
  Fq <- tryCatch(car_linearHypothesis_F(eq, R), error = function(e) NA_real_)
  q <- length(idx)

  if (toda) {
    wald <- q * Fq                                   # car_linearHypothesis_F rend Wald/q
    pval <- if (is.finite(wald)) stats::pchisq(wald, df = q, lower.tail = FALSE) else NA_real_
    stat <- wald; stat_label <- sprintf("Wald χ²(%d)", q)
  } else {
    pval <- if (is.finite(Fq)) stats::pf(Fq, df1 = q, df2 = stats::df.residual(eq),
                                         lower.tail = FALSE) else NA_real_
    stat <- Fq; stat_label <- sprintf("F(%d, %d)", q, stats::df.residual(eq))
  }
  reject <- is.finite(pval) && pval < 0.05

  method_fr <- if (toda)
    sprintf("Procédure de Toda-Yamamoto : VAR de niveau à %d retards (%d + %d retard(s) excédentaire(s) non testé(s)), test de Wald sur les %d premiers.",
            p_test + aux$dmax, p_test, aux$dmax, p_test)
  else
    sprintf("Test de Fisher de nullité conjointe des %d retard(s) de « %s » dans l'équation de « %s ».", q, lc, le)

  verdict_fr <- if (!is.finite(pval))
    "Test non calculable sur cette paire."
  else if (reject) sprintf(
    "Le passé de « %s » aide à prévoir « %s » (p = %s) : il y a précédence prédictive. Cela ne démontre PAS un mécanisme économique de « %s » vers « %s ».",
    lc, le, fmt_p_fr(pval), lc, le)
  else sprintf(
    "Le passé de « %s » n'améliore pas la prévision de « %s » (p = %s) : aucune précédence prédictive détectée, une fois le passé de « %s » pris en compte.",
    lc, le, fmt_p_fr(pval), le)

  list(cause = cause, effect = effect, cause_label = lc, effect_label = le,
       stat = stat, stat_label = stat_label, df = q, p_value = pval,
       reject = reject, toda_yamamoto = toda, method_fr = method_fr,
       test_card = .tc(
         id = sprintf("granger_%s_%s", cause, effect),
         label_fr = sprintf("Causalité de Granger : « %s » → « %s »", lc, le),
         h0_fr = sprintf("H0 : « %s » ne cause pas « %s » au sens de Granger (les retards de « %s » sont conjointement nuls dans l'équation de « %s »).", lc, le, lc, le),
         h1_fr = sprintf("H1 : au moins un retard de « %s » contribue à expliquer « %s ».", lc, le),
         stat = stat, pvalue = pval, reject = reject,
         stat_label = stat_label, message_fr = verdict_fr))
}

#' Tableau croisé complet : chaque paire ordonnée (cause ≠ effet).
dyn_granger_all <- function(sp, vr) {
  aux <- if (isTRUE(vr$is_vecm)) dyn_ty_aux(sp, vr$series, vr$p) else NULL
  if (isTRUE(vr$is_vecm) && is.null(aux)) return(NULL)
  cells <- list()
  for (ca in vr$series) for (ef in vr$series) {
    if (identical(ca, ef)) next
    r <- dyn_granger_pair(vr, ca, ef, aux)
    if (!is.null(r)) cells[[length(cells) + 1L]] <- r
  }
  n_sig <- sum(vapply(cells, function(c) isTRUE(c$reject), logical(1)))
  list(cells = cells, n_tests = length(cells), n_significant = n_sig,
       toda_yamamoto = isTRUE(vr$is_vecm),
       summary_fr = if (length(cells) == 0) "Aucune paire testable."
         else sprintf("%d relation(s) de précédence prédictive retenue(s) sur %d paire(s) testée(s), au seuil de 5 %%.",
                      n_sig, length(cells)),
       warning_fr = "La causalité de Granger est une PRÉCÉDENCE PRÉDICTIVE, pas une causalité structurelle : elle dit que le passé de X aide à prévoir Y, pas que X agit sur Y. Une troisième variable omise, ou une anticipation des agents, produit le même résultat.")
}

# ==============================================================================
# ④ SCÉNARIOS — prévision de référence vs prévision sous choc(s)
# ==============================================================================

#' Simulation de choc(s) sur la trajectoire prévue.
#'
#' Le VAR étant LINÉAIRE, l'écart entre la prévision sous choc et la prévision de
#' référence est EXACTEMENT la fonction de réponse aux impulsions décalée à la
#' date du choc : y(T+m) sous un choc δ sur la variable v en T+k vaut
#'   référence(T+m) + Θ(m-k) · δ · e_v      pour m ≥ k
#' où Θ(j) est la matrice d'impulsion à l'horizon j. On n'a donc PAS besoin de
#' re-simuler la récursion à la main (et de rejouer les termes déterministes,
#' source d'erreurs) : on ajoute les réponses. Plusieurs chocs se superposent,
#' toujours par linéarité.
#'
#'   unité "sd"    → Θ = Psi() : chocs structurels orthogonalisés, taille en
#'                   écarts-types (dépend de l'ordre de Cholesky).
#'   unité "units" → Θ = Phi() : choc d'une unité sur l'innovation de forme
#'                   réduite (aucune hypothèse d'ordre, mais corrélation ignorée).
dyn_scenario <- function(sid, sp, vr, shocks, h = 12L) {
  h <- as.integer(h)
  future <- forecast_future_dates(utils::tail(vr$dates, 1), sp$freq, h)

  # ---- Prévision de référence (chocs futurs nuls) ----
  pr <- tryCatch(stats::predict(vr$object, n.ahead = h), error = function(e) e)
  if (inherits(pr, "error"))
    return(list(err_fr = sprintf("La prévision de référence a échoué : %s", conditionMessage(pr))))
  ref <- vapply(vr$colnames, function(c) as.numeric(pr$fcst[[c]][, "fcst"]), numeric(h))
  ref <- matrix(ref, nrow = h, ncol = vr$K, dimnames = list(NULL, vr$series))

  # ---- Normalisation + validation des chocs ----
  sh <- list()
  for (i in seq_along(shocks)) {
    s <- shocks[[i]]
    v <- as.character(s$variable %||% "")[1]
    iv <- dyn_idx(vr, v)
    if (is.na(iv)) return(list(err_fr = sprintf(
      "Le choc n° %d porte sur une variable absente du système : « %s ».", i, v)))
    size <- suppressWarnings(as.numeric(s$size %||% NA))
    if (!is.finite(size) || size == 0) return(list(err_fr = sprintf(
      "Le choc n° %d sur « %s » n'a pas d'ampleur exploitable : indiquez une valeur non nulle.",
      i, dyn_label(vr, v))))
    unit <- if (identical(as.character(s$unit %||% "sd")[1], "units")) "units" else "sd"
    dt <- suppressWarnings(as.Date(as.character(s$date_future %||% "")[1]))
    k <- if (is.na(dt)) NA_integer_ else match(dt, future)
    if (is.na(k)) return(list(err_fr = sprintf(
      "La date du choc n° %d (« %s ») n'est pas une date de l'horizon de simulation : choisissez une date entre %s et %s.",
      i, as.character(s$date_future %||% ""), format(future[1]), format(future[h]))))
    sh[[length(sh) + 1L]] <- list(variable = v, label = dyn_label(vr, v), index = iv,
                                  size = size, unit = unit, step = k, date = future[k])
  }
  if (length(sh) == 0) return(list(err_fr = "Aucun choc défini : ajoutez au moins un choc pour simuler."))

  # ---- Matrices d'impulsion (une seule fois pour tous les chocs) ----
  need_sd <- any(vapply(sh, function(s) identical(s$unit, "sd"), logical(1)))
  need_un <- any(vapply(sh, function(s) identical(s$unit, "units"), logical(1)))
  Psi_a <- if (need_sd) tryCatch(vars::Psi(vr$object, nstep = h), error = function(e) NULL) else NULL
  Phi_a <- if (need_un) tryCatch(vars::Phi(vr$object, nstep = h), error = function(e) NULL) else NULL
  if ((need_sd && is.null(Psi_a)) || (need_un && is.null(Phi_a)))
    return(list(err_fr = "Les matrices de réponse du système n'ont pas pu être calculées pour ce modèle."))

  # ---- Superposition des réponses ----
  dev <- matrix(0, nrow = h, ncol = vr$K, dimnames = list(NULL, vr$series))
  for (s in sh) {
    Th <- if (identical(s$unit, "sd")) Psi_a else Phi_a
    for (m in s$step:h) {
      dev[m, ] <- dev[m, ] + as.numeric(Th[, s$index, m - s$step + 1L]) * s$size
    }
  }
  scen <- ref + dev

  # ---- Tables & lignes de graphique ----
  lbl <- stats::setNames(vr$labels, vr$series)
  rows <- do.call(rbind, lapply(vr$series, function(s) rbind(
    data.frame(date = future, variable = s, variable_label = unname(lbl[[s]]),
               kind = "Référence", value = as.numeric(ref[, s]), stringsAsFactors = FALSE),
    data.frame(date = future, variable = s, variable_label = unname(lbl[[s]]),
               kind = "Scénario", value = as.numeric(scen[, s]), stringsAsFactors = FALSE))))

  n_hist <- min(length(vr$dates), max(12L, 3L * h))
  hist_idx <- (length(vr$dates) - n_hist + 1L):length(vr$dates)
  hist <- do.call(rbind, lapply(vr$series, function(s) data.frame(
    date = vr$dates[hist_idx], variable = s, variable_label = unname(lbl[[s]]),
    value = as.numeric(vr$data[hist_idx, vr$colnames[dyn_idx(vr, s)]]), stringsAsFactors = FALSE)))

  deviations <- do.call(rbind, lapply(vr$series, function(s) data.frame(
    date = future, variable_label = unname(lbl[[s]]),
    reference = as.numeric(ref[, s]), scenario = as.numeric(scen[, s]),
    ecart = as.numeric(dev[, s]),
    ecart_pct = ifelse(abs(ref[, s]) > .Machine$double.eps,
                       100 * dev[, s] / ref[, s], NA_real_),
    stringsAsFactors = FALSE)))

  # ---- Lecture française par variable ----
  impacts <- lapply(vr$series, function(s) {
    d <- as.numeric(dev[, s]); pk <- which.max(abs(d))
    list(variable = s, variable_label = unname(lbl[[s]]),
         peak_date = format(future[pk]), peak_deviation = d[pk],
         final_deviation = d[h],
         reading_fr = if (abs(d[pk]) < 1e-10) sprintf(
             "« %s » n'est pas affectée par ce ou ces chocs.", unname(lbl[[s]]))
           else sprintf(
             "« %s » s'écarte de sa trajectoire de référence de %s au maximum (%s), et de %s en fin d'horizon.",
             unname(lbl[[s]]), formatC(d[pk], format = "f", digits = 4), format(future[pk]),
             formatC(d[h], format = "f", digits = 4)))
  })

  shocks_fr <- paste(vapply(sh, function(s) sprintf(
    "%+g %s sur « %s » en %s", s$size,
    if (identical(s$unit, "sd")) "écart-type" else "unité(s)", s$label, format(s$date)),
    character(1)), collapse = " ; ")

  list(rows = rows, history = hist, deviations = deviations, impacts = impacts,
       shocks = sh, future_dates = future, h = h,
       shocks_fr = shocks_fr,
       method_fr = "Le modèle étant linéaire, l'écart entre la trajectoire sous choc et la trajectoire de référence est exactement la réponse du système au choc, décalée à sa date. Plusieurs chocs s'additionnent.",
       summary_fr = sprintf("Scénario : %s. %s", shocks_fr,
         paste(vapply(impacts, function(i) i$reading_fr, character(1)), collapse = " ")))
}

# ==============================================================================
# ⑤ SQUELETTE D'INTERPRÉTATION ÉCONOMIQUE
# ==============================================================================

#' Écrit une section de `context.dynamics` (robuste : la section est créée si
#' absente — une session ouverte avant P8 n'a pas la clé).
dyn_ctx_put <- function(sid, key, value) {
  ctx <- ctx_get(sid)
  d <- ctx$dynamics %||% list()
  d[[key]] <- value
  ctx_replace(sid, "dynamics", d)
}

#' Empile un scénario simulé (les scénarios s'accumulent : le rapport les reprend).
dyn_ctx_add_scenario <- function(sid, value) {
  ctx <- ctx_get(sid)
  d <- ctx$dynamics %||% list()
  sc <- d$scenarios %||% list()
  sc[[length(sc) + 1L]] <- value
  d$scenarios <- sc
  ctx_replace(sid, "dynamics", d)
}

#' Synthèse structurée de tout ce que l'étape 8 a établi, destinée à la carte IA
#' et au rapport. NE CALCULE RIEN : ne relit que ce qui a été effectivement
#' journalisé (TS-001 §2 — le contexte est la source de vérité ; règle d'or n° 4 —
#' ne jamais inventer un résultat). Un volet non visité reste vide, et le dit.
dyn_interpretation_scaffold <- function(sid) {
  ctx <- ctx_get(sid)
  d <- ctx$dynamics %||% list()

  irf <- d$irf %||% NULL
  fevd <- d$fevd %||% NULL
  granger <- d$granger %||% NULL
  scen <- d$scenarios %||% list()

  sections <- list()
  gaps <- character(0)

  # --- IRF significatives ---
  if (!is.null(irf) && length(irf$pairs %||% list()) > 0) {
    sig <- Filter(function(p) isTRUE(p$any_significant), irf$pairs)
    sig <- Filter(function(p) !identical(p$impulse, p$response), sig)
    sections[[length(sections) + 1L]] <- list(
      id = "irf", title_fr = "Réponses aux impulsions retenues",
      empty = length(sig) == 0,
      points_fr = if (length(sig) == 0)
          "Aucune réponse croisée n'est distinguable de zéro : les variables réagissent surtout à leurs propres chocs."
        else vapply(sig, function(p) p$reading_fr, character(1)),
      note_fr = sprintf("Chocs : %s. Ordre d'identification : %s.",
                        irf$shock_fr %||% "—", irf$order_fr %||% "—"))
  } else gaps <- c(gaps, "les réponses aux impulsions (volet ①)")

  # --- FEVD dominantes ---
  if (!is.null(fevd) && length(fevd$readings %||% list()) > 0) {
    sections[[length(sections) + 1L]] <- list(
      id = "fevd", title_fr = "Sources de la variance de prévision",
      empty = FALSE,
      points_fr = vapply(fevd$readings, function(r) r$reading_fr, character(1)),
      note_fr = sprintf("Horizon de décomposition : %s périodes.", fevd$n_ahead %||% "—"))
  } else gaps <- c(gaps, "la décomposition de la variance (volet ②)")

  # --- Causalités retenues ---
  if (!is.null(granger) && length(granger$cells %||% list()) > 0) {
    kept <- Filter(function(c) isTRUE(c$reject), granger$cells)
    sections[[length(sections) + 1L]] <- list(
      id = "granger", title_fr = "Précédences prédictives retenues",
      empty = length(kept) == 0,
      points_fr = if (length(kept) == 0)
          "Aucune relation de précédence prédictive n'est significative au seuil de 5 %."
        else vapply(kept, function(c) sprintf("« %s » précède « %s » (p = %s).",
                    c$cause_label, c$effect_label, fmt_p_fr(c$p_value)), character(1)),
      note_fr = granger$warning_fr %||% "")
  } else gaps <- c(gaps, "la causalité de Granger (volet ③)")

  # --- Écarts de scénario ---
  if (length(scen) > 0) {
    sections[[length(sections) + 1L]] <- list(
      id = "scenario", title_fr = "Scénarios simulés",
      empty = FALSE,
      points_fr = vapply(scen, function(s) s$summary_fr %||% "", character(1)),
      note_fr = "Écarts mesurés par rapport à la prévision de référence du même modèle.")
  } else gaps <- c(gaps, "les scénarios (volet ④)")

  questions_fr <- list(
    "Les réponses observées vont-elles dans le sens attendu par la théorie économique ? Si non, quelle hypothèse (ordre d'identification, variable omise, échelle des données) pourrait l'expliquer ?",
    "L'ordre d'identification retenu est-il défendable : la première variable est-elle bien celle qui ne réagit pas dans la période aux autres ?",
    "Les précédences prédictives retenues correspondent-elles à un mécanisme économique, ou peuvent-elles venir d'une troisième variable non incluse ?",
    "La vitesse de retour à l'équilibre après un choc est-elle plausible au vu de la fréquence des données ?")

  list(available = TRUE,
       model_fr = d$model_fr %||% NA_character_,
       representation_fr = d$representation_fr %||% NA_character_,
       scale_fr = d$scale_fr %||% NA_character_,
       order_fr = d$order_fr %||% NA_character_,
       sections = sections,
       gaps_fr = if (length(gaps) == 0) character(0)
         else sprintf("Volet(s) non encore consulté(s) : %s. La synthèse ne reprend que des résultats effectivement calculés.",
                      paste(gaps, collapse = ", ")),
       questions_fr = questions_fr)
}
