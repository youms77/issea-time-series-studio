# ==============================================================================
# ISSEA Time Series Studio — Client LLM (P10 / TS-110)
# ------------------------------------------------------------------------------
# Appel d'un fournisseur compatible OpenAI (Groq par défaut). La CLÉ NE QUITTE
# JAMAIS LE BACKEND (TS-001 §11 : « clé LLM côté frontend » est un interdit) et
# n'est jamais écrite dans le dépôt : elle est lue dans TS_LLM_API_KEY.
#
# Le LLM n'est PAS la source du savoir de cette application. Il reçoit des faits
# déjà calculés et une note méthodologique déjà écrite, et il les met en forme.
# Toute la valeur est dans ce qu'on lui donne ; s'il est indisponible, les
# couches 1 (faits) et 2 (note d'expert) restent servies telles quelles.
#
# Rien de ce qui est généré n'est stocké en base (TS-110) : seul un cache MÉMOIRE
# par session évite de repayer deux fois la même question sur le même contexte.
# ==============================================================================

TS_LLM_ENDPOINTS <- list(
  groq     = "https://api.groq.com/openai/v1/chat/completions",
  openai   = "https://api.openai.com/v1/chat/completions",
  mistral  = "https://api.mistral.ai/v1/chat/completions"
)

# `llama-3.3-70b-versatile` a été DÉCOMMISSIONNÉ par Groq le 16 août 2026 : il ne
# figure plus dans /v1/models et tout appel répond 404. Remplaçant retenu :
# `openai/gpt-oss-120b` (131 072 jetons de contexte, raisonnement renvoyé dans un
# champ séparé, donc contenu propre). L'autre remplaçant proposé par Groq,
# `qwen/qwen3.6-27b`, écrit son monologue <think> DANS le contenu et consomme tout
# le budget de jetons en raisonnement : il reste atteignable via LLM_MODEL, grâce
# au filet posé plus bas.
TS_LLM_DEFAULT_MODELS <- list(
  groq    = "openai/gpt-oss-120b",
  openai  = "gpt-4o-mini",
  mistral = "mistral-small-latest"
)

#' Première variable d'environnement non vide parmi celles proposées.
#' TS-110 prescrit les noms `TS_LLM_*`, mais le `backend/.env` de ce projet porte
#' déjà les noms `LLM_*` hérités de l'application sœur. Plutôt que d'imposer un
#' renommage (et de casser silencieusement une configuration qui existe), on
#' accepte les deux : `TS_LLM_*` fait foi, `LLM_*` sert de repli.
.ai_env <- function(..., default = "") {
  for (nm in c(...)) {
    v <- Sys.getenv(nm, "")
    if (nzchar(v)) return(v)
  }
  default
}

#' Configuration courante (relue à chaque appel : permet de poser la clé sans
#' redémarrer le serveur).
ai_config <- function() {
  provider <- tolower(.ai_env("TS_LLM_PROVIDER", "LLM_PROVIDER", default = "groq"))
  if (!(provider %in% names(TS_LLM_ENDPOINTS))) provider <- "groq"
  timeout <- suppressWarnings(as.numeric(
    .ai_env("TS_LLM_TIMEOUT", "LLM_TIMEOUT_SECONDS", default = "30")))
  list(
    provider = provider,
    endpoint = .ai_env("TS_LLM_ENDPOINT", "LLM_BASE_URL", default = TS_LLM_ENDPOINTS[[provider]]),
    model    = .ai_env("TS_LLM_MODEL", "LLM_MODEL", default = TS_LLM_DEFAULT_MODELS[[provider]]),
    key      = .ai_env("TS_LLM_API_KEY", "LLM_API_KEY", default = ""),
    timeout  = if (is.na(timeout) || timeout <= 0) 30 else timeout
  )
}

#' L'assistant est-il utilisable ? (Diagnostic honnête pour l'UI.)
ai_available <- function() {
  cfg <- ai_config()
  if (!nzchar(cfg$key)) {
    return(list(available = FALSE, provider = cfg$provider,
                reason_fr = paste("L'assistant IA n'est pas configuré sur ce serveur (aucune clé d'accès).",
                                  "Les faits de votre analyse et la fiche méthodologique restent affichés :",
                                  "seule la rédaction automatique est indisponible.")))
  }
  if (!requireNamespace("httr2", quietly = TRUE)) {
    return(list(available = FALSE, provider = cfg$provider,
                reason_fr = "Le composant réseau nécessaire à l'assistant IA est absent du serveur."))
  }
  list(available = TRUE, provider = cfg$provider, model = cfg$model, reason_fr = NA_character_)
}

# ---- Garde-fou anti-abus : 20 appels / session / heure (TS-110) ---------------
.AI_CALLS <- new.env(parent = emptyenv())
AI_RATE_LIMIT <- 20L
AI_RATE_WINDOW <- 3600

#' Enregistre un appel et dit s'il est autorisé. Compteur EN MÉMOIRE seulement.
ai_rate_ok <- function(sid) {
  now <- as.numeric(Sys.time())
  hist <- .AI_CALLS[[sid]] %||% numeric(0)
  hist <- hist[now - hist < AI_RATE_WINDOW]
  if (length(hist) >= AI_RATE_LIMIT) {
    .AI_CALLS[[sid]] <- hist
    return(list(ok = FALSE, remaining = 0L, reason_fr = sprintf(
      "Limite d'utilisation atteinte (%d demandes par heure et par session). Les faits et la fiche méthodologique restent consultables sans limite.",
      AI_RATE_LIMIT)))
  }
  .AI_CALLS[[sid]] <- c(hist, now)
  list(ok = TRUE, remaining = AI_RATE_LIMIT - length(hist) - 1L, reason_fr = NA_character_)
}

# ---- Cache mémoire par session ------------------------------------------------
#' Clé de cache : (type, identifiant, empreinte du contexte transmis). Si le
#' contexte change, la réponse doit changer — d'où l'empreinte plutôt qu'une clé
#' figée sur le seul identifiant de question.
ai_cache_key <- function(kind, id, payload) {
  paste0("ai_cache::", kind, "::", id, "::",
         substr(digest_chr(paste(utils::capture.output(str(payload)), collapse = "")), 1, 16))
}

#' Empreinte courte, sans dépendance à `digest` (non listé dans TS-001 §7).
digest_chr <- function(x) {
  # Somme de contrôle déterministe : suffisante pour distinguer deux contextes,
  # ce n'est pas un usage cryptographique.
  paste0(as.character(sum(utils::head(utf8ToInt(x), 5000))), "-", nchar(x))
}

# ---- Appel ---------------------------------------------------------------------

#' Retire un monologue de raisonnement encadré par <think></think> (ou <thinking>).
#' Un modèle à raisonnement dont le fournisseur n'a pas honoré `reasoning_format`
#' livre ce bloc DANS le contenu : l'afficher tel quel donnerait à lire, en anglais,
#' le brouillon du modèle à la place de la réponse. Le dernier `gsub` traite le bloc
#' OUVERT mais jamais refermé (réponse coupée par `max_tokens`) : il n'y a alors
#' rien d'exploitable après la balise.
.ai_strip_reasoning <- function(txt) {
  if (!is.character(txt) || length(txt) != 1L || is.na(txt)) return("")
  # Pas de référence arrière ici : en R, "\1" dans un littéral de chaîne est une
  # échappée OCTALE (caractère 001), pas un renvoi de groupe. Deux motifs explicites
  # coûtent une ligne et ne peuvent pas se tromper.
  out <- gsub("(?s)<think>.*?</think>", "", txt, perl = TRUE)
  out <- gsub("(?s)<thinking>.*?</thinking>", "", out, perl = TRUE)
  out <- gsub("(?s)<(think|thinking)>.*$", "", out, perl = TRUE)
  trimws(out)
}

#' Appelle le LLM. Renvoie list(ok, text_fr, message_fr).
#' N'échoue JAMAIS par exception : toute panne devient un refus lisible.
ai_complete <- function(system_prompt, user_prompt, max_tokens = 900, temperature = 0.3) {
  cfg <- ai_config()
  av <- ai_available()
  if (!isTRUE(av$available)) {
    return(list(ok = FALSE, text_fr = NA_character_, message_fr = av$reason_fr))
  }

  body <- list(
    model = cfg$model,
    messages = list(
      list(role = "system", content = system_prompt),
      list(role = "user", content = user_prompt)
    ),
    temperature = temperature,
    max_tokens = as.integer(max_tokens)
  )

  # MODÈLES À RAISONNEMENT (gpt-oss, qwen3). Deux paramètres propres à Groq :
  # `reasoning_format = "hidden"` sort le raisonnement du champ `content` (sans lui,
  # qwen3 écrit son <think> dans la réponse affichée) ; `reasoning_effort = "low"`
  # borne les jetons de raisonnement, qui sont DÉCOMPTÉS DE `max_tokens` et peuvent,
  # à eux seuls, épuiser le budget et renvoyer un contenu vide. Ces deux clés sont
  # spécifiques à Groq : les envoyer à OpenAI ou Mistral ferait un 400.
  if (identical(cfg$provider, "groq") &&
      grepl("gpt-oss|qwen", cfg$model, ignore.case = TRUE)) {
    body$reasoning_format <- "hidden"
    body$reasoning_effort <- "low"
  }

  out <- tryCatch({
    resp <- httr2::request(cfg$endpoint) |>
      httr2::req_headers(Authorization = paste("Bearer", cfg$key),
                         `Content-Type` = "application/json") |>
      httr2::req_body_json(body) |>
      httr2::req_timeout(if (is.na(cfg$timeout)) 30 else cfg$timeout) |>
      httr2::req_error(is_error = function(x) FALSE) |>
      httr2::req_perform()

    st <- httr2::resp_status(resp)
    if (st == 401 || st == 403) {
      return(list(ok = FALSE, text_fr = NA_character_, message_fr =
        "L'assistant IA a refusé la clé d'accès du serveur. Les faits et la fiche méthodologique restent affichés."))
    }
    if (st == 429) {
      return(list(ok = FALSE, text_fr = NA_character_, message_fr =
        "L'assistant IA est momentanément saturé (quota du fournisseur). Réessayez dans un instant : les faits et la fiche méthodologique restent affichés."))
    }
    # 404 = LE modèle n'existe pas (retiré, renommé, ou identifiant erroné). C'est
    # exactement la panne vécue en août 2026, et elle est indiscernable d'une panne
    # réseau si le message ne NOMME pas le modèle configuré : /api/ai/status répond
    # « disponible » (une clé est présente) tandis que chaque appel échoue.
    if (st == 404) {
      j <- tryCatch(httr2::resp_body_json(resp), error = function(e) NULL)
      detail <- j$error$message %||% ""
      return(list(ok = FALSE, text_fr = NA_character_, message_fr = sprintf(
        paste0("Le modèle « %s » est introuvable chez ce fournisseur (retiré, renommé, ",
               "ou identifiant erroné)%s. Corrigez LLM_MODEL dans backend/.env. Les faits ",
               "et la fiche méthodologique restent affichés."),
        cfg$model, if (nzchar(detail)) paste0(" : ", substr(detail, 1, 160)) else "")))
    }
    if (st >= 400) {
      j <- tryCatch(httr2::resp_body_json(resp), error = function(e) NULL)
      detail <- j$error$message %||% ""
      return(list(ok = FALSE, text_fr = NA_character_, message_fr = sprintf(
        "L'assistant IA est indisponible pour le moment (erreur %d%s).", st,
        if (nzchar(detail)) paste0(" : ", substr(detail, 1, 160)) else "")))
    }
    j <- httr2::resp_body_json(resp)
    txt <- .ai_strip_reasoning(j$choices[[1]]$message$content %||% "")
    fin <- as.character(j$choices[[1]]$finish_reason %||% "")[1]
    if (!nzchar(trimws(txt))) {
      return(list(ok = FALSE, text_fr = NA_character_, message_fr =
        if (identical(fin, "length"))
          paste("L'assistant IA a épuisé son budget de jetons en raisonnement avant",
                "d'écrire sa réponse. Les faits et la fiche méthodologique restent affichés.")
        else "L'assistant IA n'a renvoyé aucun texte."))
    }
    list(ok = TRUE, text_fr = trimws(txt), truncated = identical(fin, "length"),
         message_fr = NA_character_)
  },
  error = function(e) list(ok = FALSE, text_fr = NA_character_, message_fr = paste0(
    "L'assistant IA est injoignable (réseau ou délai dépassé). Les faits et la fiche méthodologique restent affichés.")))

  out
}
