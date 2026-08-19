# ==============================================================================
# ISSEA Time Series Studio — Moteur de recommandation (P5 / TS-060 · Phase 1)
# ------------------------------------------------------------------------------
# « L'analyse guide le modèle. » Un moteur de RÈGLES lit l'Analysis Context posé
# par les étapes 2→4 (verdict TS/DS, saisonnalité déterministe/stochastique,
# ordres d/D et p/q, ruptures confirmées, atypiques conservés, diagnostic de
# variance) et en déduit une liste ORDONNÉE de modèles pertinents, chacun assorti
# de ses raisons EN FRANÇAIS et d'un pré-remplissage (série + paramètres +
# indicatrices à cocher) que la page de modélisation matérialise.
#
# Ne dépend d'aucun objet lourd ; lit le contexte (context.R) et, pour les
# indicatrices, la version préparée figée (store « prepared »). Sourcé après
# model_registry.R (registry_find) et context.R (ctx_get).
# ==============================================================================

# ---- Indicatrices disponibles pour une série (ruptures confirmées + atypiques) ----

#' Indicatrices (xreg candidates) d'une série, à partir du contexte et du pack
#' préparé figé. Ruptures CONFIRMÉES et atypiques TRAITÉS y figurent, cochés par
#' défaut (mémoire d'analyse « en action »). id stable : "break:<date>" /
#' "outlier:<date>" — résolu en colonne de conception par l'endpoint /train.
econ_indicators <- function(sid, series) {
  ctx <- ctx_get(sid)
  out <- list()

  brk <- ctx$anomalies$breaks %||% list()
  for (b in brk) {
    if (!identical(b$series, series)) next
    if (!identical(b$verdict, "confirmée")) next
    d <- b$date %||% NA_character_
    out[[length(out) + 1L]] <- list(
      id = paste0("break:", d), type = "break", kind = b$kind %||% "level", date = d,
      label_fr = sprintf("Rupture %s confirmée (%s)",
                         if (identical(b$kind, "trend")) "de pente" else "de niveau", d),
      default_checked = TRUE)
  }

  prep <- store_get(sid, "prepared")
  oi <- (prep$outlier_indicators %||% list())[[series]] %||% list()
  for (o in oi) {
    d <- o$date %||% NA_character_
    typ <- o$type %||% "AO"
    out[[length(out) + 1L]] <- list(
      id = paste0("outlier:", d), type = "outlier", kind = typ, date = d,
      label_fr = sprintf("Atypique %s traité (%s)", typ, d),
      default_checked = TRUE)
  }
  out
}

# ---- Signaux d'une série, lus dans le contexte -------------------------------

econ_series_signals <- function(ctx, sid, s) {
  row <- ctx$stationarity[[s]] %||% list()
  verdict <- row$verdict %||% NA_character_
  concl <- row$unitroot$conclusion %||% NA_character_
  io <- row$integration_order %||% list()
  d <- io$d %||% row$transform_plan$d %||% NA_integer_
  D <- io$D %||% row$transform_plan$D %||% NA_integer_
  seas_exists <- isTRUE(ctx$exploration[[s]]$seasonality_exists$value)
  seas_nat <- row$seasonality_nature_temporal$value %||% NA_character_
  p <- row$identification$p %||% NA_integer_
  q <- row$identification$q %||% NA_integer_
  trend_degree <- row$trend_form$degree %||% NA_integer_
  var_method <- ctx$exploration[[s]]$transform_recommendation$method %||% "none"
  inds <- econ_indicators(sid, s)
  n_breaks <- length(Filter(function(i) identical(i$type, "break"), inds))
  n_outliers <- length(Filter(function(i) identical(i$type, "outlier"), inds))

  # Même lecture que la révélation des moments, la finalisation et le statut du
  # sous-parcours (STAT_VERDICTS_OK, stationarity_helpers.R) : quatre définitions
  # parallèles de « stationnaire » finissaient toujours par diverger.
  is_stationary <- stat_is_stationary(row)
  d_int <- suppressWarnings(as.integer(d)); if (is.na(d_int)) d_int <- 0L
  D_int <- suppressWarnings(as.integer(D)); if (is.na(D_int)) D_int <- 0L

  list(series = s, label = ctx$series[[s]]$label %||% s,
       verdict = verdict, conclusion = concl, is_stationary = is_stationary,
       d = d_int, D = D_int, is_I1 = (d_int >= 1L),
       seas_exists = seas_exists, seas_nat = seas_nat,
       stochastic_seas = seas_exists && identical(seas_nat, "stochastique"),
       deterministic_seas = seas_exists && identical(seas_nat, "déterministe"),
       p = suppressWarnings(as.integer(p)), q = suppressWarnings(as.integer(q)),
       trend_degree = suppressWarnings(as.integer(trend_degree)),
       var_nonconstant = var_method %in% c("log", "boxcox"),
       indicators = inds, n_breaks = n_breaks, n_outliers = n_outliers)
}

# ---- Fabrique d'une carte de recommandation ----------------------------------

# `tier` : « systeme » (le modele decrit les k series ensemble) ou
# « serie_par_serie ». C'est LUI qui ordonne l'affichage quand plusieurs series
# ont ete retenues, et non le score absolu. Bricoler les scores aurait marche par
# accident : un SARIMA a 100 domine structurellement un VECM a 84, et la
# recommandation principale ne pouvait donc JAMAIS etre multivariee des qu'une
# serie etait TS ou DS.
.rec <- function(model_id, reasons_fr, score, sig = NULL, params = list(),
                 series_field = NULL, tier = "serie_par_serie") {
  m <- registry_find(model_id)
  if (is.null(m)) return(NULL)
  av <- model_availability(m)
  dummies <- if (!is.null(sig) && isTRUE(m$uses_xreg)) sig$indicators else list()
  prefill <- list(params = params)
  if (!is.null(series_field)) prefill$series <- series_field
  else if (!is.null(sig)) prefill$series <- sig$series
  if (length(dummies) > 0) prefill$dummies <- dummies
  list(model_id = model_id, label = m$label_fr, module = m$module,
       available = av$available, unavailable_reason_fr = av$unavailable_reason_fr,
       reasons_fr = as.list(reasons_fr), prefill = prefill, score = score,
       tier = tier, min_series = m$min_series %||% 1L)
}

# ==============================================================================
# Règles — chaque série produit ses cartes ; les règles multivariées sont posées
# au niveau de la session. Score décroissant = priorité d'affichage.
# ==============================================================================

recommend_models <- function(sid) {
  ctx <- ctx_get(sid)
  series <- intersect(names(ctx$series %||% list()), names(ctx$stationarity %||% list()))
  if (length(series) == 0) series <- names(ctx$series %||% list())
  recs <- list()
  system_note <- ""
  add <- function(r) { if (!is.null(r)) recs[[length(recs) + 1L]] <<- r }

  sigs <- lapply(series, function(s) econ_series_signals(ctx, sid, s))
  names(sigs) <- series

  for (sig in sigs) {
    lbl <- sig$label
    xreg_note <- if (sig$n_breaks + sig$n_outliers > 0)
      sprintf("Indicatrices du contexte pré-cochées (%d rupture(s) confirmée(s), %d atypique(s) traité(s)), passées en variables explicatives.",
              sig$n_breaks, sig$n_outliers) else NULL

    # --- Cas DS + saisonnalité STOCHASTIQUE → SARIMA (règle 3) ---------------
    if (identical(sig$conclusion, "DS") && sig$stochastic_seas) {
      reasons <- c(
        sprintf("« %s » : verdict DS (série intégrée, d = %d) avec saisonnalité STOCHASTIQUE (D = %d).", lbl, sig$d, max(1L, sig$D)),
        sprintf("Ordres ordinaires suggérés par l'ACF/PACF d'identification : p = %s, q = %s.",
                sig$p %||% "?", sig$q %||% "?"),
        "La double différenciation (ordinaire d et saisonnière D) et la structure ARMA saisonnière (P,Q) traitent conjointement tendance et saison.")
      if (!is.null(xreg_note)) reasons <- c(reasons, xreg_note)
      add(.rec("sarima", reasons, 100, sig, params = list(
        p = sig$p %||% 0L, d = max(1L, sig$d), q = sig$q %||% 1L,
        P = 0L, D = max(1L, sig$D), Q = 1L)))
      add(.rec("auto_arima", c(
        sprintf("Référence automatique pour « %s » : laisse AICc choisir (p,d,q)(P,D,Q).", lbl),
        "À confronter au SARIMA identifié manuellement."), 82, sig,
        params = list(seasonal = TRUE)))

    # --- Cas DS non saisonnier (ou saison déterministe) → ARIMA (règle 2) ----
    } else if (identical(sig$conclusion, "DS")) {
      reasons <- c(
        sprintf("« %s » : verdict DS (série intégrée, d = %d), pas de racine unitaire saisonnière.", lbl, max(1L, sig$d)),
        sprintf("Ordres ARMA suggérés par l'ACF/PACF d'identification : p = %s, q = %s.", sig$p %||% "?", sig$q %||% "?"))
      if (sig$deterministic_seas)
        reasons <- c(reasons, "Saisonnalité déterministe : elle sera captée par des indicatrices plutôt que par une différenciation saisonnière.")
      if (!is.null(xreg_note)) reasons <- c(reasons, xreg_note)
      add(.rec("arima", reasons, 90, sig, params = list(
        p = sig$p %||% 0L, d = max(1L, sig$d), q = sig$q %||% 1L)))
      add(.rec("auto_arima", c(
        sprintf("Référence automatique pour « %s » (sélection AICc des ordres).", lbl),
        "Utile pour valider ou nuancer l'identification manuelle."), 80, sig,
        params = list(seasonal = sig$seas_exists)))

    # --- Cas TS (stationnaire autour d'une tendance) → déterministe (règle 1) -
    } else if (identical(sig$conclusion, "TS")) {
      reasons <- c(
        sprintf("« %s » : verdict TS : stationnaire autour d'une tendance déterministe (forme de degré %s).", lbl, sig$trend_degree %||% 1L),
        if (sig$deterministic_seas) "Saisonnalité déterministe : indicatrices de période plutôt que différenciation."
        else "Tendance déterministe retirée par régression.")
      if (!is.null(xreg_note)) reasons <- c(reasons, xreg_note)
      add(.rec("reg_tendance_dummies", reasons, 92, sig, params = list(
        trend_degree = sig$trend_degree %||% 1L,
        seasonal_dummies = sig$deterministic_seas)))
      if (sig$seas_exists) {
        add(.rec("holt_winters", c(
          sprintf("« %s » a tendance ET saisonnalité : Holt-Winters lisse les deux directement.", lbl),
          sprintf("Saisonnalité %s diagnostiquée à l'exploration.",
                  ctx$exploration[[sig$series]]$seasonality_nature$nature %||% "additive")), 78,
          series_field = sig$series, params = list(
            seasonal = if (identical(ctx$exploration[[sig$series]]$seasonality_nature$nature, "multiplicative")) "multiplicative" else "additive")))
      }
      add(.rec("ets", c(
        sprintf("« %s » : ETS choisit automatiquement erreur/tendance/saison par AICc.", lbl),
        "Alternative espace-état au modèle déterministe explicite."), 74,
        series_field = sig$series, params = list(model = "ZZZ")))

    # --- Cas stationnaire de niveau → ARMA (naturel, hors numérotation) ------
    } else if (sig$is_stationary || identical(sig$conclusion, "stationnaire")) {
      reasons <- c(
        sprintf("« %s » : série déclarée stationnaire (d = 0).", lbl),
        sprintf("ACF/PACF d'identification : p = %s, q = %s.", sig$p %||% "?", sig$q %||% "?"))
      if (!is.null(xreg_note)) reasons <- c(reasons, xreg_note)
      model <- if (identical(sig$q %||% 0L, 0L) && (sig$p %||% 0L) > 0L) "ar"
               else if (identical(sig$p %||% 0L, 0L) && (sig$q %||% 0L) > 0L) "ma"
               else "arma"
      add(.rec(model, reasons, 88, sig, params = list(
        p = sig$p %||% 1L, q = sig$q %||% 1L)))
      add(.rec("auto_arima", c(
        sprintf("Référence automatique pour « %s ».", lbl)), 78, sig, params = list(seasonal = sig$seas_exists)))
    }

    # --- Volatilité : variance non constante détectée (règle 5) -------------
    if (sig$var_nonconstant) {
      add(.rec("garch", c(
        sprintf("« %s » : une variance non constante a été diagnostiquée à l'exploration (transformation de variance recommandée).", lbl),
        "Si les rendements présentent des regroupements de volatilité, un GARCH modélise la variance conditionnelle.",
        "À CONFIRMER par le pré-test ARCH-LM du module Volatilité (rien n'est imposé)."), 60,
        series_field = sig$series, params = list(p = 1L, q = 1L)))
    }

    # --- Ruptures confirmées → Markov-Switching en complément (règle 6) ------
    if (sig$n_breaks > 0) {
      add(.rec("markov_switching", c(
        sprintf("« %s » : %d rupture(s) confirmée(s). Si les régimes sont RÉCURRENTS (et non une cassure unique), un modèle à changements de régime les capte.",
                lbl, sig$n_breaks),
        "Sinon, préférez inclure les indicatrices de rupture en xreg dans le modèle principal (déjà pré-cochées)."), 52,
        series_field = sig$series, params = list(k = 2L, p = 1L)))
    }
  }

  # --- Règle 4 : multivarié (≥ 2 séries) ------------------------------------
  if (length(sigs) >= 2) {
    n_i1 <- sum(vapply(sigs, function(s) isTRUE(s$is_I1), logical(1)))
    n_i0 <- sum(vapply(sigs, function(s) isTRUE(s$is_stationary) && !isTRUE(s$is_I1), logical(1)))
    all_names <- unname(vapply(sigs, function(s) s$series, character(1)))
    k <- length(sigs)
    if (n_i1 >= 2) {
      add(.rec("vecm", c(
        sprintf("%d séries intégrées I(1) : un équilibre de long terme (cointégration) est possible.", n_i1),
        "Lancez d'abord le test de Johansen (pré-test) ; s'il y a cointégration, le VECM sépare court terme et force de rappel.",
        "Sinon, un VAR sur séries différenciées reste valable."), 84,
        series_field = as.list(all_names), tier = "systeme"))
      add(.rec("var", c(
        "Alternative si l'hypothèse de cointégration est rejetée : VAR estimé sur les séries différenciées.",
        "Base de l'analyse dynamique (IRF, FEVD, causalité de Granger) à l'étape 8."), 70,
        series_field = as.list(all_names), params = list(p = 1L), tier = "systeme"))
    }
    if (n_i1 >= 1 && n_i0 >= 1) {
      add(.rec("ardl_ecm", c(
        sprintf("Ordres d'intégration MIXTES détectés (%d série(s) I(1), %d série(s) I(0)) : le VECM les interdit.", n_i1, n_i0),
        "Le modèle ARDL/ECM autorise le mélange I(0)/I(1) ; le test aux bornes de Pesaran tranche la relation de long terme."), 72,
        series_field = as.list(all_names), tier = "systeme"))
    }
    # TROU COMBLÉ : `var` et `vecm` étaient tous deux conditionnés à n_i1 >= 2.
    # Quand toutes les séries sont stationnaires de niveau, AUCUNE recommandation
    # multivariée n'apparaissait, alors que le VAR EN NIVEAU est exactement le
    # modèle indiqué : ni différenciation, ni cointégration à chercher.
    if (n_i0 >= 2 && n_i1 == 0) {
      add(.rec("var", c(
        sprintf("Les %d séries retenues sont stationnaires de niveau : le VAR s'estime directement sur les niveaux.", n_i0),
        "Ni différenciation ni test de cointégration : il n'y a pas de tendance stochastique commune à chercher.",
        "Base de l'analyse dynamique (IRF, FEVD, causalité de Granger) à l'étape 8."), 86,
        series_field = as.list(all_names), params = list(p = 1L), tier = "systeme"))
    }
    # Aucune règle multivariée n'a pu s'appliquer (ordres d'intégration non encore
    # posés, par exemple) : on le DIT plutôt que de laisser croire que le système
    # n'a pas été envisagé.
    if (!any(vapply(recs, function(r) identical(r$tier, "systeme"), logical(1)))) {
      # `<-` et NON `<<-` : cette ligne n'est pas dans une fonction imbriquée. Le
      # `<<-` sautait l'environnement courant et créait une variable GLOBALE, si
      # bien que la note restait vide là où on la relit.
      system_note <- sprintf(paste0(
        "Vous avez retenu %d séries, mais aucun modèle de système n'est proposé : ",
        "les ordres d'intégration ne permettent pas encore de trancher entre VECM, ",
        "VAR et ARDL. Terminez la Stationnarisation pour chaque série."), k)
    }
  }

  # --- Tri par score décroissant, puis dé-duplication (model_id + série) -----
  if (length(recs) == 0) {
    # La sortie anticipée perdait `system_note` et le cardinal : avec deux séries
    # sans verdict, l'utilisateur ne lisait rien sur le système, alors que c'est
    # précisément ce qu'il attendait en les retenant ensemble.
    base_fr <- "Aucune recommandation automatique : terminez la stationnarisation (verdict par série) pour que la mémoire d'analyse guide le choix du modèle. Tous les modules restent accessibles manuellement."
    return(list(recommendations = list(), n = 0L, n_system = 0L,
      multivariate = length(sigs) >= 2, n_series = length(sigs),
      system_note_fr = if (nzchar(system_note)) system_note else NULL,
      headline_fr = if (nzchar(system_note)) paste(system_note, base_fr) else base_fr))
  }
  # Le tier PRIME sur le score. À l'intérieur d'un tier, rien ne change.
  multivar <- length(sigs) >= 2
  tier_rank <- vapply(recs, function(r)
    if (multivar && identical(r$tier, "systeme")) 0L else 1L, integer(1))
  ord <- order(tier_rank, -vapply(recs, function(r) r$score, numeric(1)))
  recs <- recs[ord]
  seen <- character(0)
  uniq <- list()
  for (r in recs) {
    sfield <- r$prefill$series
    key <- paste0(r$model_id, "|", paste(unlist(sfield), collapse = ","))
    if (key %in% seen) next
    seen <- c(seen, key)
    uniq[[length(uniq) + 1L]] <- r
  }

  top <- uniq[[1]]
  n_sys <- sum(vapply(uniq, function(r) identical(r$tier, "systeme"), logical(1)))
  headline_fr <- if (multivar && identical(top$tier, "systeme")) {
    sprintf(paste0(
      "Vous avez retenu %d séries : commencez par le système. Recommandation ",
      "principale : %s. %s"),
      length(sigs), top$label,
      if (length(top$reasons_fr) > 0) top$reasons_fr[[1]] else "Dérivée de la mémoire d'analyse.")
  } else {
    sprintf("Recommandation principale : %s. %s",
      top$label,
      if (length(top$reasons_fr) > 0) top$reasons_fr[[1]] else "Dérivée de la mémoire d'analyse.")
  }
  if (multivar && n_sys == 0L && nzchar(system_note)) {
    headline_fr <- paste(system_note, headline_fr)
  }

  list(recommendations = uniq, n = length(uniq), n_system = n_sys,
       multivariate = multivar, n_series = length(sigs),
       system_note_fr = if (nzchar(system_note)) system_note else NULL,
       headline_fr = headline_fr)
}
