# ==============================================================================
# ISSEA Time Series Studio — Résolution de la banque de questions (P10 / TS-110)
# ------------------------------------------------------------------------------
# Assemble la banque (ai_question_bank.R + ai_bank_models.R + ai_bank_results.R),
# évalue les prédicats, extrait les faits, et compose la réponse en 3 couches.
#
# À sourcer APRÈS les trois fichiers de banque.
# ==============================================================================

AI_QUESTION_BANK <- c(AQ_IMPORT, AQ_EXPLORE, AQ_PREPARE,
                      AQ_STATIONARITY, AQ_ECONOMETRICS, AQ_ML,
                      AQ_FORECAST, AQ_DYNAMICS, AQ_REPORT)

#' Note d'expert d'une fiche, dans la langue de la requête en cours.
#' `note_fr` est le champ hérité (toujours présent) ; `note_en` est ajouté par
#' fiche. Repli sur le français si une fiche n'a pas encore de version anglaise
#' (résilience déjà pratiquée par tr() : un texte français resurgi ponctuellement
#' est un défaut visible et corrigible, une erreur 500 ne l'est pas).
.aq_note_text <- function(q) {
  if (identical(lang_get(), "en")) {
    en <- q$note_en
    if (!is.null(en) && nzchar(as.character(en)[1])) return(as.character(en)[1])
  }
  as.character(q$note_fr %||% "")[1]
}

#' Sources d'une fiche, même mécanique que .aq_note_text().
.aq_sources_text <- function(q) {
  if (identical(lang_get(), "en")) {
    en <- q$sources_en
    if (!is.null(en) && nzchar(as.character(en)[1])) return(as.character(en)[1])
  }
  q$sources_fr %||% NA_character_
}

#' Question par identifiant (NULL si inconnue).
ai_question_by_id <- function(id) {
  hit <- Filter(function(q) identical(q$id, id), AI_QUESTION_BANK)
  if (length(hit) == 0) NULL else hit[[1]]
}

#' Évalue un prédicat/libellé sans jamais laisser une erreur remonter : une
#' question mal écrite ne doit pas casser la page, elle doit simplement ne pas
#' s'afficher.
.ai_safe <- function(expr, fallback) tryCatch(expr, error = function(e) fallback)

#' Questions applicables à une étape, pour la session donnée.
#' @param step id d'étape ; NULL ou "all" → toutes les étapes.
ai_questions_for <- function(sid, step = NULL) {
  ctx <- ctx_get(sid)
  cand <- if (is.null(step) || identical(step, "all")) AI_QUESTION_BANK
          else Filter(function(q) identical(q$step, step), AI_QUESTION_BANK)

  out <- list()
  for (q in cand) {
    if (!isTRUE(.ai_safe(q$applies(ctx), FALSE))) next
    out[[length(out) + 1L]] <- list(
      id = q$id, step = q$step,
      label_fr = .ai_safe(q$label(ctx), q$id))
  }
  out
}

#' Nombre de questions applicables par étape (pastilles de l'UI).
ai_questions_count <- function(sid) {
  ctx <- ctx_get(sid)
  steps <- unique(vapply(AI_QUESTION_BANK, function(q) q$step, character(1)))
  out <- list()
  for (s in steps) {
    n <- sum(vapply(Filter(function(q) identical(q$step, s), AI_QUESTION_BANK),
                    function(q) isTRUE(.ai_safe(q$applies(ctx), FALSE)), logical(1)))
    out[[s]] <- n
  }
  out
}

# ==============================================================================
# Réponse en 3 couches
# ==============================================================================

#' Compose la réponse à une question de la banque.
#'
#' Couches 1 (faits) et 2 (note d'expert) sont TOUJOURS produites : elles ne
#' dépendent d'aucun service externe. La couche 3 (rédaction par le LLM) est un
#' PLUS — son absence est signalée, elle n'est jamais un échec.
#'
#' @param use_llm si FALSE, on ne tente même pas l'appel (utile pour l'UI qui
#'   veut d'abord afficher les faits, et pour les tests).
ai_answer_question <- function(sid, question_id, use_llm = TRUE) {
  q <- ai_question_by_id(question_id)
  if (is.null(q)) return(list(available = FALSE, message_fr = tr_("ai_unknown_question")))

  ctx <- ctx_get(sid)
  if (!isTRUE(.ai_safe(q$applies(ctx), FALSE))) {
    return(list(available = FALSE, message_fr = tr_("ai_not_applicable")))
  }

  question_fr <- .ai_safe(q$label(ctx), q$id)
  facts <- .ai_safe(q$facts(sid, ctx), list())
  # Un extracteur de faits qui échoue ne doit pas priver l'utilisateur de la
  # fiche méthodologique : on dégrade, on ne refuse pas.
  if (is.null(facts)) facts <- list()

  res <- list(
    available = TRUE,
    id = q$id, step = q$step,
    question_fr = question_fr,
    facts = facts,
    note_fr = .aq_note_text(q),
    sources_fr = .aq_sources_text(q),
    answer_fr = NA_character_,
    llm_used = FALSE,
    llm_message_fr = NA_character_)

  if (!isTRUE(use_llm)) return(res)

  av <- ai_available()
  if (!isTRUE(av$available)) {
    res$llm_message_fr <- av$reason_fr
    return(res)
  }

  # Cache : même question + même contexte ⇒ même réponse. Inutile de repayer.
  ckey <- ai_cache_key("answer", question_id, list(facts = facts))
  cached <- store_get(sid, ckey)
  if (!is.null(cached)) {
    res$answer_fr <- cached
    res$llm_used <- TRUE
    return(res)
  }

  rl <- ai_rate_ok(sid)
  if (!isTRUE(rl$ok)) {
    res$llm_message_fr <- rl$reason_fr
    return(res)
  }

  # Les sources ne sont PAS transmises au modèle : l'UI les affiche séparément,
  # et les lui donner l'incitait à les recopier dans le texte (cf. note de
  # conception dans ai_prompts.R).
  p <- aip_answer(question_fr, facts, .aq_note_text(q))
  # 1100 et non 700 : chez un modèle à raisonnement, les jetons de raisonnement
  # sont décomptés de `max_tokens`. Le budget doit couvrir le brouillon ET la
  # réponse, sans quoi la réponse revient vide ou coupée en plein milieu.
  out <- ai_complete(p$system, p$user, max_tokens = 1100)
  if (isTRUE(out$ok)) {
    res$answer_fr <- out$text_fr
    res$llm_used <- TRUE
    store_set(sid, ckey, out$text_fr)
  } else {
    res$llm_message_fr <- out$message_fr
  }
  res
}

# ==============================================================================
# Extraits de contexte pour les questions socratiques (par étape)
# ------------------------------------------------------------------------------
# Le LLM ne reçoit qu'un extrait PERTINENT : donner tout le contexte coûterait
# des jetons pour rien et noierait le signal.
# ==============================================================================
ai_socratic_facts <- function(sid, step) {
  # `step %in% c(...)` sur un NULL renvoie logical(0), et `if (logical(0))` LÈVE une
  # erreur. La question libre (ci-dessous) peut être posée depuis une page dont
  # l'étape n'est pas renseignée : on normalise ici plutôt que chez l'appelant, et
  # une étape inconnue se contente alors des faits d'en-tête.
  step <- as.character(step %||% "")[1]
  if (is.na(step)) step <- ""
  ctx <- ctx_get(sid)
  f <- list()
  add <- function(l, v) f[[length(f) + 1L]] <<- .aq_fact(l, v)

  add(trv("Jeu de données", "Dataset"), .aq_chr(ctx$meta$dataset_name))
  add(trv("Fréquence", "Frequency"), .aq_chr(ctx$meta$frequency_fr))
  add(trv("Observations", "Observations"), .aq_num(ctx$meta$n_obs, 6))

  if (step %in% c("explore", "prepare")) {
    sc <- (ctx$anomalies %||% list())$scan %||% list()
    add(trv("Atypiques candidats", "Candidate outliers"), sprintf("%d", length(sc$outliers %||% list())))
    add(trv("Ruptures candidates", "Candidate breaks"), sprintf("%d", length(sc$breaks %||% list())))
    for (s in names(ctx$exploration %||% list())) {
      add(sprintf(trv("Transformation recommandée (%s)", "Recommended transformation (%s)"), .aq_series_label(ctx, s)),
          .aq_chr(.aq_transform_reco(ctx, s), trv("non déterminée", "not determined")))
      add(sprintf(trv("Saisonnalité (%s)", "Seasonality (%s)"), .aq_series_label(ctx, s)),
          .aq_seasonality_fr(ctx, s))
    }
    for (o in (ctx$anomalies %||% list())$outliers %||% list())
      add(sprintf(trv("Atypique traité (%s)", "Outlier treated (%s)"), .aq_chr(o$date)),
          sprintf("type %s, %s", .aq_chr(o$type), .aq_chr(o$treatment_fr %||% o$treatment, trv("—", "—"))))
  }

  if (step == "stationarity") {
    for (s in setdiff(names(ctx$stationarity %||% list()), c("done", "verdict", "summary"))) {
      row <- .aq_stat_row(ctx, s); lbl <- .aq_series_label(ctx, s)
      add(sprintf(trv("Verdict (%s)", "Verdict (%s)"), lbl), stat_verdict_fr(row$verdict))
      io <- row$integration_order %||% list()
      add(sprintf(trv("Différenciation (%s)", "Differencing (%s)"), lbl),
          sprintf("d = %s, D = %s", .aq_num(io$d %||% 0, 2), .aq_num(io$D %||% 0, 2)))
      add(sprintf(trv("Conclusion racine unitaire (%s)", "Unit-root conclusion (%s)"), lbl),
          .aq_chr((row$unitroot %||% list())$conclusion_fr))
    }
    for (b in (ctx$anomalies %||% list())$breaks %||% list())
      add(sprintf(trv("Rupture du %s", "Break of %s"), .aq_chr(b$date)), .aq_chr(b$verdict, trv("en attente", "pending")))
  }

  if (step %in% c("econometrics", "ml")) {
    for (m in .aq_models(ctx))
      add(sprintf(trv("Modèle (%s)", "Model (%s)"), .aq_chr(m$label_fr)),
          sprintf("%s · AIC = %s · %s : %s", .aq_chr(m$spec_fr, trv("—", "—")),
                  .aq_num(m$aic), trv("diagnostics", "diagnostics"), .aq_chr(m$hypotheses_status, trv("non consultés", "not consulted"))))
  }

  if (step == "forecast") {
    ev <- ctx$evaluation %||% list()
    if (length(ev) > 0) {
      add(trv("Métrique de classement", "Ranking metric"), toupper(.aq_chr(ev$metric_used)))
      for (r in ev$ranking %||% list())
        add(sprintf(trv("Test : %s%s", "Test: %s%s"), .aq_chr(r$label_fr),
                    if (isTRUE(r$is_baseline)) trv(" (référence naïve)", " (naive benchmark)") else ""),
            sprintf(trv("RMSE = %s · U de Theil = %s", "RMSE = %s · Theil's U = %s"), .aq_num(r$rmse), .aq_num(r$theil_u)))
      for (t in ev$dm_tests %||% list()) add("Diebold-Mariano", .aq_chr(t$message_fr))
    }
  }

  if (step == "dynamics") {
    d <- ctx$dynamics %||% list()
    add(trv("Modèle", "Model"), .aq_chr(d$model_fr))
    add(trv("Ordre d'identification", "Identification order"), .aq_chr(d$order_fr))
    for (r in (d$fevd %||% list())$readings %||% list()) add(trv("Variance de prévision", "Forecast variance"), .aq_chr(r$reading_fr))
    kept <- Filter(function(c) isTRUE(c$reject), (d$granger %||% list())$cells %||% list())
    for (c in kept) add(trv("Précédence retenue", "Precedence found"),
                        sprintf("%s → %s", .aq_chr(c$cause_label), .aq_chr(c$effect_label)))
  }

  if (step == "report") {
    ev <- ctx$evaluation %||% list()
    if (length(ev) > 0) add(trv("Meilleur modèle sur le test", "Best model on the test set"), .aq_chr(ev$best_model))
    add(trv("Décisions journalisées", "Decisions logged"), sprintf("%d", length(ctx$decisions %||% list())))
    bad <- Filter(function(m) .aq_chr(m$hypotheses_status, "") %in%
                  c("violees", "violées", "reserves", "réserves"), .aq_models(ctx))
    add(trv("Modèles avec réserves ou hypothèses violées", "Models with caveats or violated assumptions"), sprintf("%d", length(bad)))
  }

  f
}

#' Questions socratiques (couche 3 uniquement : sans LLM, il n'y a rien à servir
#' — c'est la seule fonction de l'assistant qui dépend RÉELLEMENT du modèle,
#' puisqu'il s'agit de formuler des questions neuves à partir de constats).
ai_socratic <- function(sid, step) {
  av <- ai_available()
  facts <- ai_socratic_facts(sid, step)
  if (!isTRUE(av$available)) {
    return(list(available = FALSE, questions = list(), message_fr = av$reason_fr))
  }
  ckey <- ai_cache_key("socratic", step, facts)
  cached <- store_get(sid, ckey)
  if (!is.null(cached)) return(list(available = TRUE, questions = as.list(cached),
                                    cached = TRUE, message_fr = NA_character_))
  rl <- ai_rate_ok(sid)
  if (!isTRUE(rl$ok)) return(list(available = FALSE, questions = list(), message_fr = rl$reason_fr))

  p <- aip_socratic(step, facts)
  out <- ai_complete(p$system, p$user, max_tokens = 900, temperature = 0.5)
  if (!isTRUE(out$ok)) return(list(available = FALSE, questions = list(), message_fr = out$message_fr))

  qs <- trimws(strsplit(out$text_fr, "\n", fixed = TRUE)[[1]])
  qs <- qs[nzchar(qs)]
  # Le modèle numérote parfois malgré la consigne : on nettoie plutôt que de
  # renvoyer « 1. » collé au texte.
  qs <- sub("^\\s*(?:[0-9]+[.)]|[-•*])\\s*", "", qs)
  qs <- qs[nzchar(qs)]
  store_set(sid, ckey, qs)
  list(available = TRUE, questions = as.list(qs), cached = FALSE, message_fr = NA_character_)
}


# ==============================================================================
# QUESTION LIBRE
# ------------------------------------------------------------------------------
# La banque répond aux questions fréquentes avec une fiche écrite à la main. Elle
# n'a jamais eu vocation à être la SEULE porte d'entrée : l'assistant est d'abord
# là pour répondre à ce que l'utilisateur demande.
#
# Différence de nature avec `ai_answer_question`, et elle est assumée : ici il n'y
# a pas de fiche méthodologique de repli. Sans modèle, il n'y a donc rien à servir
# — exactement comme `ai_socratic`. La banque, elle, reste utilisable.
# ==============================================================================

#' Répond à une question écrite par l'utilisateur, ancrée dans les faits de l'étape.
#' @param step étape du parcours (pour choisir l'extrait de contexte) ; peut être
#'   NULL ou inconnue, auquel cas seuls les faits d'en-tête sont transmis.
ai_free_answer <- function(sid, question, step = NULL) {
  question <- trimws(as.character(question %||% "")[1])
  if (!nzchar(question)) {
    return(list(available = FALSE, message_fr = tr_("ai_no_question_asked")))
  }

  facts <- .ai_safe(ai_socratic_facts(sid, step), list())
  if (is.null(facts)) facts <- list()
  step_fr <- aip_step_label(step)

  av <- ai_available()
  if (!isTRUE(av$available)) {
    return(list(available = FALSE, message_fr = av$reason_fr))
  }

  # Même contexte + même question ⇒ même réponse : inutile de repayer.
  ckey <- ai_cache_key("ask", substr(question, 1, 200), list(facts = facts, q = question))
  cached <- store_get(sid, ckey)
  if (!is.null(cached)) {
    return(list(available = TRUE, question_fr = question, facts = facts,
                answer_fr = cached, llm_used = TRUE, cached = TRUE))
  }

  rl <- ai_rate_ok(sid)
  if (!isTRUE(rl$ok)) {
    return(list(available = FALSE, rate_limited = TRUE, message_fr = rl$reason_fr))
  }

  p <- aip_free_question(question, facts, step_fr)
  out <- ai_complete(p$system, p$user, max_tokens = 1100)
  if (!isTRUE(out$ok)) {
    return(list(available = FALSE, message_fr = out$message_fr))
  }
  store_set(sid, ckey, out$text_fr)
  # `note_fr` est volontairement ABSENT (et non NA) : le sérialiseur rendrait un NA
  # en chaîne « NA », et le frontend afficherait une fiche méthodologique vide.
  list(available = TRUE, question_fr = question, facts = facts,
       answer_fr = out$text_fr, llm_used = TRUE, cached = FALSE)
}
