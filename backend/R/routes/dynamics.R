# ==============================================================================
# ISSEA Time Series Studio — Endpoints Analyse dynamique (P8 / TS-090)
# ------------------------------------------------------------------------------
# « Comment les variables interagissent-elles ? » — étape 8, verrouillée tant
# qu'aucun VAR/VECM n'a été estimé à l'étape 5. Enchaînement pédagogique figé :
#   ① IRF → ② FEVD → ③ Granger → ④ Scénarios → ⑤ Interprétation.
#
# Tous les endroits de calcul prennent {sid, run_id} d'un run VAR/VECM et
# reconstruisent la représentation VAR dans l'ordre de Cholesky demandé
# (dynamics_helpers.R). Chaque volet journalise son résultat dans
# `context.dynamics`, que ⑤ relit sans jamais rien recalculer.
#
# Aides sourcées globalement avant : dynamics_helpers.R, dynamics_plots.R,
# econometrics_helpers.R (runs_get, .tc), forecast_helpers.R
# (forecast_future_dates), context.R, serialization.R, session_store.R.
# ==============================================================================

# Bornes de sécurité : un horizon ou un nombre de réplications déraisonnable
# bloquerait le serveur R (mono-processus) pour tous les utilisateurs.
.dyn_h <- function(x, d, max = 60L) {
  v <- suppressWarnings(as.integer(x %||% d))
  if (is.na(v) || v < 1L) d else min(v, max)
}
.dyn_runs <- function(x) {
  v <- suppressWarnings(as.integer(x %||% 100L))
  if (is.na(v) || v < 20L) 100L else min(v, 500L)
}
.dyn_flag <- function(x, d = FALSE) {
  if (is.null(x)) return(d)
  isTRUE(as.logical(x)[1])
}

# ------------------------------------------------------------------------------
# REDESSIN (`replot`) — retracer sans recalculer
# ------------------------------------------------------------------------------
# Les trois graphiques de l'étape naissent d'une action (« Calculer », «
# Simuler »). Les rejouer parce que la fenêtre a changé de taille coûterait cher
# — l'IRF ré-estime le VAR une centaine de fois pour son intervalle bootstrap —
# et, surtout, journaliserait de nouveau : `context.dynamics` serait réécrit, et
# CHAQUE redimensionnement aurait ajouté un scénario de plus à la liste reprise
# par la synthèse ⑤ et par le rapport. On mémorise donc les seules données
# tracées, et le redessin se contente de les re-rendre.
.dyn_plot_key <- function(what) paste0("dynamics_plot::", what)

#' Porte de redessin commune : renvoie NULL si ce n'est pas un redessin, sinon la
#' réponse toute faite (SVG re-rendu, ou refus lisible si rien n'est en mémoire).
.dyn_replot <- function(body, sid, what, render, w, h) {
  if (!isTRUE(body$replot)) return(NULL)
  cd <- store_get(sid, .dyn_plot_key(what))
  if (is.null(cd)) return(clean_for_json(list(available = TRUE, ok = FALSE, replot = TRUE,
    message_fr = "Rien à redessiner : ce résultat n'est plus en mémoire.")))
  clean_for_json(list(available = TRUE, ok = TRUE, replot = TRUE,
    svg = render(cd), width = w, height = h))
}

#' Normalise `shocks` : jsonlite convertit un TABLEAU D'OBJETS JSON en
#' data.frame (et un objet seul en liste nommée). On ramène systématiquement à
#' une liste de listes — même piège que côté frontend (cf. journal P3).
.dyn_shocks <- function(x) {
  if (is.null(x)) return(list())
  if (is.data.frame(x)) return(lapply(seq_len(nrow(x)), function(i) as.list(x[i, , drop = FALSE])))
  if (is.list(x) && !is.null(names(x)) && length(names(x)) > 0) return(list(x))
  as.list(x)
}

#' Méta communes journalisées à chaque volet (rappelées par ⑤ et le rapport).
.dyn_meta <- function(rec, vr) list(
  model_fr = rec$meta$label_fr %||% rec$model_id,
  representation_fr = vr$representation_fr,
  scale_fr = vr$scale_fr,
  order_fr = vr$order_fr)

# ==============================================================================
# ÉTAT — runs éligibles à l'analyse dynamique
# ==============================================================================

#* Runs VAR/VECM disponibles dans la session (l'étape 8 en exige au moins un) et
#* composition de chacun (séries + libellés, dans l'ordre d'estimation, qui est
#* aussi l'ordre de Cholesky par défaut). Sert à peupler le sélecteur de modèle
#* et l'éditeur d'ordre AVANT tout calcul.
#* @post /api/dynamics/status
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  sid <- body$sid
  if (is.null(sid) || !session_exists(sid)) {
    res$status <- 404
    return(list(error = TRUE,
                message_fr = "Session introuvable ou expirée. Importez de nouveau vos données."))
  }
  sp <- stationarity_prepared(sid)
  ctx <- ctx_get(sid)
  models <- ctx$models %||% list()
  elig <- Filter(function(m) (m$model_id %||% "") %in% DYN_MODELS, models)

  runs <- lapply(elig, function(m) {
    ss <- as.character(m$series %||% character(0))
    # Dates de choc simulables : celles de l'horizon de prévision du run. Calculées
    # SANS ré-estimer le modèle — la dernière date d'estimation est celle du dernier
    # cas complet des séries du run (une différenciation ne retire que des dates du
    # DÉBUT, la dernière est donc inchangée). Le sélecteur de dates du volet ④ ne
    # peut ainsi proposer que des dates que le scénario acceptera.
    future <- NULL
    if (!is.null(sp) && length(ss) > 0 && all(ss %in% names(sp$values))) {
      mm <- tryCatch(econ_multivar_matrix(sp, ss), error = function(e) NULL)
      if (!is.null(mm) && length(mm$dates) > 0) {
        future <- format(forecast_future_dates(utils::tail(mm$dates, 1), sp$freq, 60L))
      }
    }
    list(run_id = m$run_id, model_id = m$model_id,
         label_fr = m$label_fr %||% m$model_id, spec_fr = m$spec_fr %||% "",
         hypotheses_status = m$hypotheses_status %||% NA_character_,
         at = m$at,
         series = as.list(unname(ss)),
         # unname() OBLIGATOIRE : vapply() sur un vecteur de caractères renvoie un
         # vecteur NOMMÉ (noms = valeurs de ss), que jsonlite sérialise en OBJET
         # JSON et non en tableau — le frontend recevrait {taux:"Taux"} au lieu de
         # ["Taux"] et rendrait un objet comme enfant React (crash). Même famille
         # de piège que NULL→{} et auto_unbox (cf. journal P3).
         series_labels = as.list(unname(
           if (is.null(sp)) ss else vapply(ss, function(s) sp_label(sp, s), character(1)))),
         future_dates = as.list(unname(future %||% character(0))))
  })

  clean_for_json(list(
    available = length(runs) > 0,
    runs = runs,
    n_models = length(models),
    locked_reason_fr = if (length(runs) > 0) NA_character_
      else if (length(models) == 0)
        "Aucun modèle n'a encore été estimé. L'analyse dynamique décrit les interactions entre PLUSIEURS variables : estimez d'abord un VAR ou un VECM dans le module Multivarié de l'étape 5."
      else "Les modèles estimés sont univariés. L'analyse dynamique exige un modèle de système : estimez un VAR ou un VECM dans le module Multivarié de l'étape 5.",
    dynamics = ctx$dynamics %||% list()))
}

# ==============================================================================
# ① RÉPONSES AUX IMPULSIONS
# ==============================================================================

#* Fonctions de réponse aux impulsions avec intervalles de confiance bootstrap.
#* `ortho=true` (défaut) : chocs orthogonalisés par Cholesky — l'ORDRE des
#* variables est alors une hypothèse d'identification, renvoyée explicitement
#* (`order`, `order_fr`) et modifiable via `order[]`. `cumulative=true` cumule
#* les réponses (effet de niveau d'un choc sur une série différenciée).
#* @post /api/dynamics/irf
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .dyn_guard(body, res); if (!is.null(g$err)) return(g$err)
  mode <- .exp_mode(body$theme)
  w <- .exp_dim(body$width_in, 9); h <- .exp_dim(body$height_in, 6)

  # Porte de redessin AVANT `dyn_var_rep()`, qui reconstruit (donc ré-estime) le
  # VAR dans l'ordre demandé — et avant le bootstrap, qui le ré-estime encore.
  rp <- .dyn_replot(body, g$sid, "irf",
                    function(cd) gg_render(plot_irf_grid(cd$rows, mode), w, h, mode = mode), w, h)
  if (!is.null(rp)) return(rp)

  vr <- dyn_var_rep(g$sid, g$sp, g$rec, body$order, res); if (!is.null(vr$err)) return(vr$err)

  n_ahead <- .dyn_h(body$n_ahead, 12L)
  ortho <- .dyn_flag(body$ortho, TRUE)
  cumulative <- .dyn_flag(body$cumulative, FALSE)
  runs <- .dyn_runs(body$runs)

  out <- tryCatch(dyn_irf(vr, body$impulse, body$response, n_ahead, ortho, cumulative, runs),
                  error = function(e) e)
  if (inherits(out, "error")) {
    res$status <- 400
    return(list(error = TRUE, message_fr = sprintf(
      "Le calcul des réponses aux impulsions a échoué : %s", conditionMessage(out))))
  }

  # Données du graphique mémorisées puis rendues : le redessin repartira
  # EXACTEMENT d'ici, sans ré-estimer ni re-bootstrapper.
  store_set(g$sid, .dyn_plot_key("irf"), list(rows = out$rows))
  svg <- gg_render(plot_irf_grid(out$rows, mode), w, h, mode = mode)

  meta <- .dyn_meta(g$rec, vr)
  dyn_ctx_put(g$sid, "irf", c(list(pairs = out$pairs, shock_fr = out$shock_fr,
    ortho = out$ortho, cumulative = out$cumulative, n_ahead = n_ahead,
    ci = out$ci, runs = runs, run_id = g$run_id), meta[c("order_fr")]))
  for (k in names(meta)) if (!is.null(meta[[k]])) dyn_ctx_put(g$sid, k, meta[[k]])
  ctx_mark_visited(g$sid, "dynamics")

  clean_for_json(list(available = TRUE, run_id = g$run_id,
    model_fr = meta$model_fr, representation_fr = vr$representation_fr,
    scale_fr = vr$scale_fr, is_vecm = vr$is_vecm,
    order = as.list(vr$series), order_labels = as.list(vr$labels),
    order_fr = vr$order_fr, reordered = vr$reordered,
    ortho = out$ortho, cumulative = out$cumulative, n_ahead = n_ahead,
    runs = runs, ci = out$ci, shock_fr = out$shock_fr,
    identification_fr = if (out$ortho) sprintf(
        "Les chocs sont orthogonalisés par la décomposition de Cholesky dans l'ordre : %s. Cet ordre est une HYPOTHÈSE : « %s » est supposée ne réagir dans la période à aucune autre, et « %s » réagir à toutes. Changez-le pour éprouver la robustesse des réponses.",
        vr$order_fr, vr$labels[1], vr$labels[vr$K])
      else "Sans orthogonalisation, l'ordre des variables n'intervient pas : le choc porte sur l'innovation de forme réduite d'une seule variable, en ignorant sa corrélation avec les autres.",
    rows = out$rows, pairs = out$pairs,
    svg = svg, width = w, height = h))
}

# ==============================================================================
# ② DÉCOMPOSITION DE LA VARIANCE
# ==============================================================================

#* Décomposition de la variance de l'erreur de prévision : parts empilées par
#* horizon + table + lecture française automatique de l'horizon maximal.
#* @post /api/dynamics/fevd
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .dyn_guard(body, res); if (!is.null(g$err)) return(g$err)
  mode <- .exp_mode(body$theme)
  w <- .exp_dim(body$width_in, 9); h <- .exp_dim(body$height_in, 4.2)

  rp <- .dyn_replot(body, g$sid, "fevd",
                    function(cd) gg_render(plot_fevd_area(cd$rows, mode), w, h, mode = mode), w, h)
  if (!is.null(rp)) return(rp)

  vr <- dyn_var_rep(g$sid, g$sp, g$rec, body$order, res); if (!is.null(vr$err)) return(vr$err)
  n_ahead <- .dyn_h(body$n_ahead, 12L)

  out <- tryCatch(dyn_fevd(vr, n_ahead), error = function(e) e)
  if (inherits(out, "error")) {
    res$status <- 400
    return(list(error = TRUE, message_fr = sprintf(
      "Le calcul de la décomposition de la variance a échoué : %s", conditionMessage(out))))
  }

  store_set(g$sid, .dyn_plot_key("fevd"), list(rows = out$rows))
  svg <- gg_render(plot_fevd_area(out$rows, mode), w, h, mode = mode)

  meta <- .dyn_meta(g$rec, vr)
  dyn_ctx_put(g$sid, "fevd", list(readings = out$readings, n_ahead = n_ahead,
                                  run_id = g$run_id, order_fr = vr$order_fr))
  for (k in names(meta)) if (!is.null(meta[[k]])) dyn_ctx_put(g$sid, k, meta[[k]])
  ctx_mark_visited(g$sid, "dynamics")

  clean_for_json(list(available = TRUE, run_id = g$run_id,
    model_fr = meta$model_fr, representation_fr = vr$representation_fr,
    order = as.list(vr$series), order_labels = as.list(vr$labels), order_fr = vr$order_fr,
    n_ahead = n_ahead, rows = out$rows, readings = out$readings,
    identification_fr = sprintf(
      "Une décomposition de variance n'a de sens qu'entre chocs NON corrélés : elle est donc toujours orthogonalisée, et dépend de l'ordre de Cholesky retenu (%s).", vr$order_fr),
    svg = svg, width = w, height = h))
}

# ==============================================================================
# ③ CAUSALITÉ DE GRANGER
# ==============================================================================

#* Causalité de Granger d'une paire : H0 « `cause` ne cause pas `effect` au sens
#* de Granger ». Renvoie une TestCard.
#* @post /api/dynamics/granger
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .dyn_guard(body, res); if (!is.null(g$err)) return(g$err)
  vr <- dyn_var_rep(g$sid, g$sp, g$rec, body$order, res); if (!is.null(vr$err)) return(vr$err)

  cause <- as.character(body$cause %||% "")[1]
  effect <- as.character(body$effect %||% "")[1]
  if (is.na(dyn_idx(vr, cause)) || is.na(dyn_idx(vr, effect)) || identical(cause, effect)) {
    res$status <- 400
    return(list(error = TRUE, message_fr = "Indiquez deux variables DISTINCTES du système : une cause présumée et une variable expliquée."))
  }
  aux <- if (isTRUE(vr$is_vecm)) dyn_ty_aux(g$sp, vr$series, vr$p) else NULL
  if (isTRUE(vr$is_vecm) && is.null(aux)) {
    res$status <- 400
    return(list(error = TRUE, message_fr = "Le VAR de niveau nécessaire au test de Granger sur un VECM n'a pas pu être estimé (échantillon trop court pour le nombre de retards requis)."))
  }
  out <- dyn_granger_pair(vr, cause, effect, aux)
  if (is.null(out)) {
    res$status <- 400
    return(list(error = TRUE, message_fr = "Le test de Granger n'a pas pu être calculé sur cette paire."))
  }
  ctx_mark_visited(g$sid, "dynamics")
  clean_for_json(c(list(available = TRUE, run_id = g$run_id), out,
    list(warning_fr = "Précédence prédictive ≠ causalité structurelle.")))
}

#* Tableau croisé complet : toutes les paires ordonnées (cause ≠ effet).
#* @post /api/dynamics/granger-all
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .dyn_guard(body, res); if (!is.null(g$err)) return(g$err)
  vr <- dyn_var_rep(g$sid, g$sp, g$rec, body$order, res); if (!is.null(vr$err)) return(vr$err)

  out <- tryCatch(dyn_granger_all(g$sp, vr), error = function(e) e)
  if (inherits(out, "error") || is.null(out)) {
    res$status <- 400
    return(list(error = TRUE, message_fr = if (inherits(out, "error"))
      sprintf("Le tableau de causalité n'a pas pu être calculé : %s", conditionMessage(out))
      else "Le VAR de niveau nécessaire au test de Granger sur un VECM n'a pas pu être estimé (échantillon trop court pour le nombre de retards requis)."))
  }

  meta <- .dyn_meta(g$rec, vr)
  dyn_ctx_put(g$sid, "granger", list(
    cells = lapply(out$cells, function(c) c[c("cause", "effect", "cause_label", "effect_label",
                                              "stat", "p_value", "reject", "toda_yamamoto")]),
    n_significant = out$n_significant, n_tests = out$n_tests,
    summary_fr = out$summary_fr, warning_fr = out$warning_fr, run_id = g$run_id))
  for (k in names(meta)) if (!is.null(meta[[k]])) dyn_ctx_put(g$sid, k, meta[[k]])
  ctx_mark_visited(g$sid, "dynamics")

  clean_for_json(list(available = TRUE, run_id = g$run_id,
    variables = as.list(vr$series), variable_labels = as.list(vr$labels),
    cells = out$cells, n_tests = out$n_tests, n_significant = out$n_significant,
    toda_yamamoto = out$toda_yamamoto,
    method_fr = if (out$toda_yamamoto)
        sprintf("Modèle à variables non stationnaires cointégrées : la statistique de Wald usuelle sur les retards de niveau n'aurait pas de loi du χ² valide. On applique la procédure de Toda-Yamamoto (VAR de niveau à %d retards, dont 1 excédentaire non testé).", vr$p + 1L)
      else "Test de Fisher de nullité conjointe des retards de la variable causale dans l'équation de la variable expliquée.",
    summary_fr = out$summary_fr, warning_fr = out$warning_fr))
}

# ==============================================================================
# ④ SCÉNARIOS & SIMULATION
# ==============================================================================

#* Simulation : prévision de référence vs prévision sous choc(s).
#* `shocks:[{variable, date_future, size, unit:"sd"|"units"}]`, `h` = horizon.
#* Journalise le scénario dans le contexte (repris par ⑤ et par le rapport).
#* @post /api/dynamics/scenario
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .dyn_guard(body, res); if (!is.null(g$err)) return(g$err)
  mode <- .exp_mode(body$theme)
  # La hauteur dépend du nombre de variables ; le frontend, qui les connaît, la
  # transmet. Le repli ne peut pas la déduire ici, `vr` n'étant pas encore bâti.
  w <- .exp_dim(body$width_in, 9); ht <- .exp_dim(body$height_in, 5)

  rp <- .dyn_replot(body, g$sid, "scenario",
                    function(cd) gg_render(plot_scenario(cd$history, cd$rows, cd$shock_dates, mode),
                                           w, ht, mode = mode), w, ht)
  if (!is.null(rp)) return(rp)

  vr <- dyn_var_rep(g$sid, g$sp, g$rec, body$order, res); if (!is.null(vr$err)) return(vr$err)

  h <- .dyn_h(body$h, 12L)
  shocks <- .dyn_shocks(body$shocks)
  if (is.null(body$height_in)) ht <- .exp_dim(NULL, 2.2 * vr$K + 1)

  out <- tryCatch(dyn_scenario(g$sid, g$sp, vr, shocks, h), error = function(e) e)
  if (inherits(out, "error")) {
    res$status <- 400
    return(list(error = TRUE, message_fr = sprintf("La simulation a échoué : %s",
                                                   conditionMessage(out))))
  }
  if (!is.null(out$err_fr)) {
    res$status <- 400
    return(list(error = TRUE, message_fr = out$err_fr))
  }

  shock_dates <- vapply(out$shocks, function(s) format(s$date), character(1))
  store_set(g$sid, .dyn_plot_key("scenario"),
            list(history = out$history, rows = out$rows, shock_dates = shock_dates))
  svg <- gg_render(plot_scenario(out$history, out$rows, shock_dates, mode), w, ht, mode = mode)

  meta <- .dyn_meta(g$rec, vr)
  dyn_ctx_add_scenario(g$sid, list(
    run_id = g$run_id, h = h, shocks_fr = out$shocks_fr, summary_fr = out$summary_fr,
    impacts = lapply(out$impacts, function(i) i[c("variable_label", "peak_date",
                                                  "peak_deviation", "final_deviation")]),
    at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S")))
  for (k in names(meta)) if (!is.null(meta[[k]])) dyn_ctx_put(g$sid, k, meta[[k]])
  ctx_mark_visited(g$sid, "dynamics")
  ctx_log_decision(g$sid, "dynamics", sprintf("Scénario simulé sur %s : %s.",
    meta$model_fr, out$shocks_fr))

  clean_for_json(list(available = TRUE, run_id = g$run_id,
    model_fr = meta$model_fr, representation_fr = vr$representation_fr,
    scale_fr = vr$scale_fr, order_fr = vr$order_fr, h = h,
    future_dates = format(out$future_dates),
    rows = out$rows, deviations = out$deviations, impacts = out$impacts,
    shocks_fr = out$shocks_fr, method_fr = out$method_fr, summary_fr = out$summary_fr,
    svg = svg, width = w, height = ht))
}

# ==============================================================================
# ⑤ SQUELETTE D'INTERPRÉTATION
# ==============================================================================

#* Synthèse structurée des résultats de l'étape (IRF significatives, parts de
#* FEVD dominantes, causalités retenues, écarts de scénario), destinée à nourrir
#* la carte IA et le rapport. Ne relit que le contexte : aucun résultat inventé,
#* aucun recalcul — un volet non consulté est signalé comme tel.
#* @get /api/dynamics/interpretation-scaffold/<sid>
#* @serializer unboxedJSON
function(sid, res) {
  if (!session_exists(sid)) {
    res$status <- 404
    return(list(error = TRUE,
                message_fr = "Session introuvable ou expirée. Importez de nouvelles données."))
  }
  clean_for_json(dyn_interpretation_scaffold(sid))
}
