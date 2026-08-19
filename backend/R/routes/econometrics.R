# ==============================================================================
# ISSEA Time Series Studio — Endpoints Modélisation économétrique (P5 / TS-060)
# ------------------------------------------------------------------------------
# « Quel modèle est le plus adapté ? » — page à navbar de 5 modules (lissage ·
# univarié · multivarié · volatilité · avancé). Deux piliers :
#   1) un REGISTRE de modèles (métadonnée : hypothèses, prérequis, paramètres,
#      disponibilité du moteur) ;
#   2) un MOTEUR DE RECOMMANDATION qui lit l'Analysis Context et matérialise le
#      principe « l'analyse guide le modèle ».
# Estimation + diagnostics des résidus vivent aussi ici (Phase 2). Tout est estimé
# SUR LE TRAIN uniquement ; aucune métrique de test à cette étape.
#
# Aides sourcées globalement avant : model_registry.R (registry_public/…),
# recommend.R (recommend_models), context.R, serialization.R, session_store.R.
# ==============================================================================

# ==============================================================================
# PHASE 1 — Registre & recommandations
# ==============================================================================

#* Registre des modèles (métadonnée + disponibilité calculée à chaud), groupé par
#* module dans l'ordre figé de la navbar. Ne dépend d'aucune session.
#* @get /api/econometrics/registry
#* @serializer unboxedJSON
function() {
  clean_for_json(registry_public())
}

#* Modèles recommandés pour une session, ordonnés, avec raisons FR et
#* pré-remplissage (série + paramètres + indicatrices) issus de la mémoire
#* d'analyse. Matérialise « l'analyse guide le modèle ».
#* @get /api/econometrics/recommendations/<sid>
#* @serializer unboxedJSON
function(sid, res) {
  if (!session_exists(sid)) {
    res$status <- 404
    return(list(error = TRUE,
                message_fr = "Session introuvable ou expirée. Importez de nouvelles données."))
  }
  clean_for_json(recommend_models(sid))
}

#* Indicatrices (xreg candidates) d'une série : ruptures confirmées + atypiques
#* traités, cochées par défaut. Sert à pré-remplir les cases xreg des modèles.
#* @post /api/econometrics/indicators
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .econ_guard(body, res); if (!is.null(g$err)) return(g$err)
  s <- g$series[1]
  clean_for_json(list(series = s, label = sp_label(g$sp, s),
    indicators = econ_indicators(g$sid, s)))
}

# ==============================================================================
# PHASE 2 — Pré-tests, estimation, diagnostics
# ==============================================================================

#* Pré-tests préalables selon le modèle : effet ARCH (volatilité), sélection du
#* retard du VAR, test de cointégration de Johansen (VECM), test aux bornes de
#* Pesaran (ARDL), avertissement de taille d'échantillon.
#* @post /api/econometrics/pretests
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .econ_guard(body, res); if (!is.null(g$err)) return(g$err)
  model_id <- as.character(body$model_id %||% "")[1]
  pt <- econ_pretests(g$sid, g$sp, model_id, g$series, res)
  if (!is.null(pt$err)) return(pt$err)
  clean_for_json(c(list(available = TRUE, model_id = model_id), pt))
}

#* Estime un modèle SUR LE TRAIN (aucune métrique de test). Renvoie run_id,
#* coefficients, critères d'information, graphique ajusté vs observé et, selon le
#* modèle, racines inverses / équations du VAR / relation de cointégration /
#* persistance GARCH / matrice de transition. Stocke l'objet R et journalise le
#* run dans context.models.
#* @post /api/econometrics/train
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  # Un redessin ne choisit aucune série : il retrace un run déjà estimé, dont la
  # spécification est figée. Exiger `series` n'aurait servi qu'à faire répéter au
  # frontend une information que le run porte déjà.
  g <- .econ_guard(body, res, need_series = !isTRUE(body$replot))
  if (!is.null(g$err)) return(g$err)
  sid <- g$sid; sp <- g$sp
  model_id <- as.character(body$model_id %||% "")[1]
  params <- body$params %||% list()
  include_ids <- as.character(body$include_dummies %||% character(0))
  mode <- .exp_mode(body$theme)
  w <- .exp_dim(body$width_in, 8); h <- .exp_dim(body$height_in, 3.6)

  # REDESSIN (`replot`) : les graphiques sont nés d'une estimation, mais la
  # fenêtre a changé de taille depuis. On les reconstruit depuis le run déjà
  # stocké. Rejouer l'estimation serait ici bien pire qu'ailleurs : elle crée un
  # NOUVEAU run_id et inscrit une ligne de plus dans `context.models` — un simple
  # glissement de fenêtre aurait peuplé le panneau « Modèles estimés » de
  # doublons, et le classement de l'étape 7 avec.
  if (isTRUE(body$replot)) {
    rec <- runs_get(sid, as.character(body$run_id %||% "")[1])
    if (is.null(rec)) return(clean_for_json(list(available = TRUE, ok = FALSE, replot = TRUE,
      message_fr = "Rien à redessiner : ce modèle estimé n'est plus en mémoire.")))
    return(clean_for_json(list(available = TRUE, ok = TRUE, replot = TRUE,
      run_id = as.character(body$run_id)[1],
      svgs = econ_run_svgs(rec$meta, rec$model_id, mode, w, h), width = w, height = h)))
  }

  out <- econ_fit(sid, sp, model_id, g$series, params, include_ids, res)
  if (!is.null(out$err)) return(out$err)

  run_id <- uuid::UUIDgenerate()
  multivariate <- isTRUE(out$multivariate) || identical(out$module, "multivarie")

  # --- Graphiques (même constructeur que le redessin) ---
  svgs <- econ_run_svgs(out, model_id, mode, w, h)

  # --- Stockage de l'objet R + méta (hors JSON) ---
  meta <- out; meta$object <- NULL; meta$period <- sp$period %||% 1L
  runs_set(sid, run_id, list(object = out$object, meta = meta, is_frozen = FALSE,
    model_id = model_id, series = g$series, params = params,
    at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S")))

  # --- Journalisation dans context.models ---
  # `params` est journalisé TEL QUEL : la spécification retenue est une décision,
  # et `spec_fr` n'en est qu'un affichage. L'assistant (P10) doit pouvoir répondre
  # à « pourquoi p=1 et q=1 ici ? » en LISANT les ordres, pas en analysant une
  # chaîne française à coups d'expression régulière.
  ctx_append(sid, "models", list(run_id = run_id, model_id = model_id, label_fr = out$label_fr,
    module = out$module, series = as.list(g$series), multivariate = multivariate,
    spec_fr = out$spec_fr, params = params, dummies = as.list(include_ids),
    aic = out$criteria$aic %||% NA_real_, bic = out$criteria$bic %||% NA_real_,
    hypotheses_status = NA_character_, at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S")))
  ctx_mark_visited(sid, "econometrics")
  ctx_log_decision(sid, "econometrics",
    sprintf("Modèle estimé : %s (%s) sur %s.", out$label_fr, out$spec_fr, paste(g$series, collapse = ", ")))

  clean_for_json(list(available = TRUE, run_id = run_id, model_id = model_id, label_fr = out$label_fr,
    module = out$module, multivariate = multivariate, spec_fr = out$spec_fr, scale_fr = out$scale_fr,
    coefs = out$coefs, criteria = out$criteria, extras = out$extras,
    equations = out$equations, xreg = out$xreg, n_obs = out$n_obs, note_fr = out$note_fr,
    svgs = svgs, width = w, height = h))
}

#* Diagnostics des résidus d'un run (adaptés au modèle) : autocorrélation
#* (Ljung-Box / Portmanteau), normalité (Jarque-Bera), hétéroscédasticité
#* (ARCH-LM), stabilité (CUSUM / racines du VAR), biais de signe (GARCH). Renvoie
#* des TestCards + graphiques + statut global (journalisé dans le contexte).
#* @post /api/econometrics/diagnostics
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .econ_guard(body, res, need_series = FALSE); if (!is.null(g$err)) return(g$err)
  sid <- g$sid
  run_id <- as.character(body$run_id %||% "")[1]
  rec <- runs_get(sid, run_id)
  if (is.null(rec)) {
    res$status <- 404
    return(list(error = TRUE, message_fr = "Modèle estimé introuvable : il a peut-être expiré (session de 4 h) ou le run_id est invalide. Réestimez le modèle."))
  }
  mode <- .exp_mode(body$theme)
  w <- .exp_dim(body$width_in, 8); h <- .exp_dim(body$height_in, 3.2)

  # REDESSIN : les tests sont refaits (ils sont déterministes et coûtent peu),
  # mais on ne renvoie QUE les graphiques et on ne journalise RIEN. Sans cette
  # porte, chaque redimensionnement de la fenêtre aurait ajouté une ligne
  # « Diagnostics de … » au journal des décisions, donc au rapport de l'étape 9.
  if (isTRUE(body$replot)) {
    payload <- econ_diagnostics_payload(rec, mode, w, h)
    return(clean_for_json(list(available = TRUE, ok = TRUE, replot = TRUE,
      run_id = run_id, svgs = payload$svgs, width = w, height = h)))
  }

  # `with_confirmation` : second appel, déclenché par le bouton « Lancer les tests
  # de confirmation ». Les quatre tests principaux sont recalculés (déterministes
  # et peu coûteux) et repartent avec les contre-épreuves, de sorte que le
  # frontend remplace le payload entier plutôt que d'en recoller deux moitiés.
  with_conf <- isTRUE(body$with_confirmation)
  payload <- econ_diagnostics_payload(rec, mode, w, h, with_confirmation = with_conf)

  # Journalise le statut d'hypothèses du run dans context.models (rappelé étape 7).
  ctx <- ctx_get(sid)
  models <- ctx$models %||% list()
  changed <- FALSE
  for (i in seq_along(models)) {
    if (identical(models[[i]]$run_id, run_id)) {
      models[[i]]$hypotheses_status <- payload$global_status; changed <- TRUE
    }
  }
  if (changed) ctx_replace(sid, "models", models)
  ctx_log_decision(sid, "econometrics",
    sprintf("Diagnostics de « %s » : hypothèses %s%s.",
            rec$meta$label_fr %||% rec$model_id, payload$global_status,
            if (with_conf) " (rejets soumis aux tests de confirmation)" else ""))

  clean_for_json(c(list(available = TRUE, run_id = run_id,
    model_id = rec$model_id, label_fr = rec$meta$label_fr %||% rec$model_id), payload,
    list(width = w, height = h)))
}

#* Liste des runs estimés dans la session (panneau « Modèles estimés »).
#* @post /api/econometrics/runs
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .econ_guard(body, res, need_series = FALSE); if (!is.null(g$err)) return(g$err)
  ctx <- ctx_get(g$sid)
  clean_for_json(list(models = ctx$models %||% list()))
}
