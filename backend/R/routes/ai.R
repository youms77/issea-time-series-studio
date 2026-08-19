# ==============================================================================
# ISSEA Time Series Studio — Assistant IA (P10 / TS-110)
# ------------------------------------------------------------------------------
# 6 endpoints :
#   GET  /api/ai/status              — l'assistant est-il configuré ? (pilote l'UI)
#   GET  /api/ai/questions/<sid>     — banque filtrée par prédicat (?step=…)
#   POST /api/ai/answer              — réponse en 3 couches à une question de la banque
#   POST /api/ai/ask                 — question LIBRE écrite par l'utilisateur
#   POST /api/ai/socratic            — 3 à 5 questions de fin d'étape
#   POST /api/ai/interpret           — explication d'un résultat précis
#
# RÈGLE PRODUIT (TS-001 §4.10) : l'IA accompagne sans remplacer. Aucun endpoint
# n'est appelé automatiquement par le frontend ; les résultats calculés sont
# toujours affichés AVANT et INDÉPENDAMMENT de tout texte généré.
#
# DÉGRADATION HONNÊTE : sans clé API, /questions et /answer FONCTIONNENT toujours
# (couches 1 et 2 : faits + fiche méthodologique). /ask, /socratic et /interpret,
# qui produisent un texte neuf sans fiche de repli, deviennent indisponibles — avec
# un message clair.
#
# La clé n'apparaît jamais dans une réponse, ni dans un message d'erreur.
# ==============================================================================

.ai_guard <- function(sid, res) {
  if (is.null(sid) || !session_exists(sid)) {
    res$status <- 404
    return(list(err = list(error = TRUE,
      message_fr = "Session introuvable ou expirée. Importez de nouveau vos données.")))
  }
  list(sid = sid)
}

# ==============================================================================
# 1) GET /api/ai/status
# ==============================================================================

#* État de l'assistant : configuré ou non, et pourquoi. Ne révèle jamais la clé.
#* @get /api/ai/status
#* @serializer unboxedJSON
function() {
  av <- ai_available()
  clean_for_json(list(
    available = isTRUE(av$available),
    provider = av$provider,
    model = av$model %||% NA_character_,
    reason_fr = av$reason_fr,
    # Les couches 1 et 2 ne dépendent d'aucun service externe : la banque reste
    # utilisable même quand la rédaction automatique ne l'est pas.
    bank_available = TRUE,
    n_questions = length(AI_QUESTION_BANK),
    rate_limit = AI_RATE_LIMIT))
}

# ==============================================================================
# 2) GET /api/ai/questions/<sid>?step=…
# ==============================================================================

#* Questions de la banque APPLICABLES à cette analyse. Chaque question porte un
#* prédicat sur la mémoire d'analyse : celles qui n'ont pas de sens ici
#* n'apparaissent pas, et les libellés sont remplis avec les vraies valeurs.
#* @get /api/ai/questions/<sid>
#* @serializer unboxedJSON
function(sid, step = "", res) {
  g <- .ai_guard(sid, res); if (!is.null(g$err)) return(clean_for_json(g$err))
  st <- if (nzchar(step)) step else NULL
  qs <- ai_questions_for(sid, st)
  av <- ai_available()
  clean_for_json(list(
    available = TRUE,
    step = st %||% "all",
    questions = qs,
    n = length(qs),
    llm_available = isTRUE(av$available),
    llm_reason_fr = av$reason_fr))
}

# ==============================================================================
# 3) POST /api/ai/answer  {sid, question_id, use_llm?}
# ==============================================================================

#* Réponse en trois couches : les FAITS de votre analyse, la FICHE méthodologique
#* (sourcée, écrite à la main), et — si l'assistant est configuré — une rédaction
#* qui applique la fiche à votre cas. Les deux premières ne dépendent d'aucun
#* service externe.
#* @post /api/ai/answer
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  sid <- body$sid
  g <- .ai_guard(sid, res); if (!is.null(g$err)) return(clean_for_json(g$err))

  qid <- as.character(body$question_id %||% "")[1]
  if (!nzchar(qid)) {
    res$status <- 400
    return(clean_for_json(list(error = TRUE, message_fr = "Aucune question demandée.")))
  }
  use_llm <- if (is.null(body$use_llm)) TRUE else isTRUE(body$use_llm)

  out <- ai_answer_question(sid, qid, use_llm = use_llm)
  if (!isTRUE(out$available)) {
    res$status <- 400
    return(clean_for_json(list(error = TRUE, message_fr = out$message_fr)))
  }
  clean_for_json(out)
}

# ==============================================================================
# 4) POST /api/ai/ask  {sid, question, step?}
# ==============================================================================

#* QUESTION LIBRE. La banque couvre les questions fréquentes ; elle n'a jamais eu
#* vocation à être la seule porte d'entrée. Ici l'utilisateur écrit sa question, et
#* le modèle y répond en s'appuyant sur les faits de son analyse.
#*
#* Contrairement à /answer, il n'existe pas de fiche méthodologique de repli :
#* cette fonction dépend donc RÉELLEMENT du modèle, comme /socratic. Sans clé, elle
#* répond 503 avec un message honnête, et la banque reste utilisable.
#* @post /api/ai/ask
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  sid <- body$sid
  g <- .ai_guard(sid, res); if (!is.null(g$err)) return(clean_for_json(g$err))

  question <- trimws(as.character(body$question %||% "")[1])
  if (is.na(question) || !nzchar(question)) {
    res$status <- 400
    return(clean_for_json(list(error = TRUE, message_fr = "Écrivez d'abord votre question.")))
  }
  # Plafond : une question n'est pas un corpus. Coupé plutôt que refusé, pour ne
  # pas perdre la saisie de quelqu'un qui a écrit un paragraphe.
  if (nchar(question) > 500) question <- substr(question, 1, 500)

  step <- as.character(body$step %||% "")[1]
  if (is.na(step) || !(step %in% STEP_ORDER)) step <- ""

  out <- ai_free_answer(sid, question, step)
  if (!isTRUE(out$available)) {
    res$status <- if (isTRUE(out$rate_limited)) 429 else 503
    return(clean_for_json(list(error = TRUE, available = FALSE,
      message_fr = out$message_fr %||% "Assistant IA indisponible pour le moment.")))
  }
  clean_for_json(out)
}

# ==============================================================================
# 5) POST /api/ai/socratic  {sid, step}
# ==============================================================================

#* 3 à 5 questions de fin d'étape, ancrées dans des éléments réels du contexte.
#* Contrairement à /answer, cette fonction dépend RÉELLEMENT du modèle : il s'agit
#* de formuler des questions neuves, pas de mettre en forme un savoir existant.
#* Sans clé, elle renvoie 503 + un message honnête (l'UI reste intacte).
#* @post /api/ai/socratic
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  sid <- body$sid
  g <- .ai_guard(sid, res); if (!is.null(g$err)) return(clean_for_json(g$err))

  step <- as.character(body$step %||% "")[1]
  if (!(step %in% STEP_ORDER)) {
    res$status <- 400
    return(clean_for_json(list(error = TRUE, message_fr = "Étape inconnue.")))
  }

  out <- ai_socratic(sid, step)
  if (!isTRUE(out$available)) {
    res$status <- 503
    return(clean_for_json(list(error = TRUE, available = FALSE,
      message_fr = out$message_fr %||% "Assistant IA indisponible pour le moment.")))
  }
  clean_for_json(out)
}

# ==============================================================================
# 6) POST /api/ai/interpret  {sid, target:{kind, id}}
# ==============================================================================

#' Faits d'une cible d'interprétation, relus du contexte (aucun recalcul).
.ai_target_facts <- function(sid, kind, id) {
  ctx <- ctx_get(sid)
  f <- list()
  add <- function(l, v) f[[length(f) + 1L]] <<- .aq_fact(l, v)

  if (identical(kind, "model_run")) {
    m <- Filter(function(m) identical(.aq_chr(m$run_id), id), .aq_models(ctx))
    if (length(m) == 0) return(NULL)
    m <- m[[1]]
    add("Modèle", .aq_chr(m$label_fr))
    add("Spécification", .aq_chr(m$spec_fr, "—"))
    add("Série(s)", paste(unlist(m$series %||% list()), collapse = ", "))
    add("AIC", .aq_num(m$aic)); add("BIC", .aq_num(m$bic))
    add("Diagnostics des résidus", .aq_chr(m$hypotheses_status, "non consultés"))
    return(f)
  }

  if (identical(kind, "comparison")) {
    ev <- ctx$evaluation %||% list()
    if (length(ev) == 0) return(NULL)
    add("Métrique de classement", toupper(.aq_chr(ev$metric_used)))
    add("Taille du test", sprintf("%s observations", .aq_num(ev$test_h, 6)))
    for (r in ev$ranking %||% list())
      add(sprintf("%s%s", .aq_chr(r$label_fr), if (isTRUE(r$is_baseline)) " (référence naïve)" else ""),
          sprintf("RMSE = %s · MAE = %s · U de Theil = %s",
                  .aq_num(r$rmse), .aq_num(r$mae), .aq_num(r$theil_u)))
    for (t in ev$dm_tests %||% list()) add("Diebold-Mariano", .aq_chr(t$message_fr))
    return(f)
  }

  if (identical(kind, "irf")) {
    d <- (ctx$dynamics %||% list())$irf %||% NULL
    if (is.null(d)) return(NULL)
    add("Type de choc", .aq_chr(d$shock_fr))
    add("Ordre d'identification", .aq_chr(d$order_fr %||% (ctx$dynamics %||% list())$order_fr))
    sig <- Filter(function(p) isTRUE(p$any_significant) && !identical(p$impulse, p$response),
                  d$pairs %||% list())
    if (length(sig) == 0) add("Réponses croisées significatives", "aucune")
    for (p in sig) add("Réponse retenue", .aq_chr(p$reading_fr))
    return(f)
  }

  if (identical(kind, "fevd")) {
    d <- (ctx$dynamics %||% list())$fevd %||% NULL
    if (is.null(d)) return(NULL)
    add("Horizon", .aq_chr(d$n_ahead))
    for (r in d$readings %||% list()) add("Lecture", .aq_chr(r$reading_fr))
    return(f)
  }

  if (identical(kind, "test")) {
    # Un test isolé : l'appelant fournit ses champs, on ne les invente pas.
    return(NULL)
  }
  NULL
}

#* Explique un résultat précis : ce qu'il dit, ce qu'il ne dit pas, la prudence
#* d'usage. Corps : {sid, target:{kind, id}, facts?} — `facts` permet au frontend
#* de passer les champs d'une TestCard déjà affichée (les résultats calculés
#* restent la source ; l'IA ne recalcule rien).
#* @post /api/ai/interpret
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody, simplifyVector = FALSE),
                   error = function(e) NULL)
  sid <- body$sid
  g <- .ai_guard(sid, res); if (!is.null(g$err)) return(clean_for_json(g$err))

  kind <- as.character((body$target %||% list())$kind %||% "")[1]
  id <- as.character((body$target %||% list())$id %||% "")[1]
  if (!(kind %in% c("test", "model_run", "irf", "fevd", "comparison"))) {
    res$status <- 400
    return(clean_for_json(list(error = TRUE, message_fr = "Type de résultat inconnu.")))
  }

  # Faits fournis par le frontend (cas d'une TestCard) ou relus du contexte.
  facts <- NULL
  if (!is.null(body$facts) && length(body$facts) > 0) {
    facts <- lapply(body$facts, function(x)
      .aq_fact(.aq_chr(x$label_fr), .aq_chr(x$value_fr)))
  } else {
    facts <- .ai_target_facts(sid, kind, id)
  }
  if (is.null(facts) || length(facts) == 0) {
    res$status <- 400
    return(clean_for_json(list(error = TRUE, message_fr = paste(
      "Ce résultat n'a pas été trouvé dans la mémoire d'analyse :",
      "il a peut-être expiré, ou n'a pas encore été calculé."))))
  }

  av <- ai_available()
  if (!isTRUE(av$available)) {
    res$status <- 503
    return(clean_for_json(list(error = TRUE, available = FALSE, message_fr = av$reason_fr)))
  }

  ckey <- ai_cache_key("interpret", paste0(kind, "::", id), facts)
  cached <- store_get(sid, ckey)
  if (!is.null(cached)) {
    return(clean_for_json(list(available = TRUE, text_fr = cached, cached = TRUE,
                               facts = facts)))
  }

  rl <- ai_rate_ok(sid)
  if (!isTRUE(rl$ok)) {
    res$status <- 429
    return(clean_for_json(list(error = TRUE, available = FALSE, message_fr = rl$reason_fr)))
  }

  p <- aip_interpret(kind, facts)
  out <- ai_complete(p$system, p$user, max_tokens = 1000)
  if (!isTRUE(out$ok)) {
    res$status <- 503
    return(clean_for_json(list(error = TRUE, available = FALSE, message_fr = out$message_fr)))
  }
  store_set(sid, ckey, out$text_fr)
  clean_for_json(list(available = TRUE, text_fr = out$text_fr, cached = FALSE, facts = facts))
}
