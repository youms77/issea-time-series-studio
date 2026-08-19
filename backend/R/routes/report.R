# ==============================================================================
# ISSEA Time Series Studio — Étape 9 : Rapport (P9 / TS-100)
# ------------------------------------------------------------------------------
# 3 endpoints :
#   GET  /api/report/preview/<sid>     — sommaire + complétude + formats
#   POST /api/report/build             — génère, renvoie un jeton de téléchargement
#   GET  /api/report/download/<token>  — sert le fichier (octets)
#
# Le rapport est DÉRIVÉ du contexte (report_model.R) ; les rendus sont dans
# report_render_{html,docx,pdf}.R. Rien n'est recalculé ici.
#
# Le fichier produit est TEMPORAIRE et rattaché à la session (TTL 4 h comme le
# reste du store) : le rapport n'est pas une donnée à conserver, c'est une sortie.
#
# Téléchargement : le filtre d'authentification (R/auth.R) exige un en-tête
# Bearer sur toute route non publique. Un <a href> ou un window.open() n'en
# envoie pas — le frontend récupère donc les octets par fetch() authentifié puis
# fabrique un lien blob. On évite ainsi d'ouvrir une route publique, même
# protégée par un jeton dans l'URL (une URL fuit : historique, journaux, épaule).
#
# Dépendances sourcées avant ce fichier : report_model.R, report_render_html.R,
# report_render_docx.R, report_render_pdf.R.
# ==============================================================================

# ---- Garde commune -----------------------------------------------------------
.rep_guard <- function(sid, res) {
  if (is.null(sid) || !session_exists(sid)) {
    res$status <- 404
    return(list(err = list(error = TRUE,
      message_fr = "Session introuvable ou expirée. Importez de nouveau vos données.")))
  }
  ctx <- ctx_get(sid)
  if (is.null(ctx$meta$n_obs)) {
    res$status <- 400
    return(list(err = list(error = TRUE,
      message_fr = "Aucune donnée importée : il n'y a rien à restituer. Commencez par l'importation.")))
  }
  if (!("explore" %in% (ctx$steps_visited %||% character(0)))) {
    res$status <- 400
    return(list(err = list(error = TRUE,
      message_fr = "Le rapport devient disponible une fois l'exploration parcourue : un rapport qui n'a rien observé n'a rien à restituer.")))
  }
  list(sid = sid, ctx = ctx)
}

# ---- Formats disponibles -----------------------------------------------------
.rep_formats <- function() {
  pdf_eng <- report_pdf_engine()
  docx_ok <- requireNamespace("officer", quietly = TRUE)
  raster_ok <- requireNamespace("rsvg", quietly = TRUE)
  list(
    list(id = "html", label_fr = "HTML", available = TRUE, recommended = TRUE,
         detail_fr = "Document autoporteur : graphiques vectoriels intégrés, s'ouvre dans n'importe quel navigateur, sans dépendance.",
         reason_fr = NA_character_),
    list(id = "docx", label_fr = "Word", available = docx_ok, recommended = FALSE,
         detail_fr = if (raster_ok)
             "Document Word modifiable. Les graphiques y sont convertis en images haute résolution."
           else "Document Word modifiable. Les graphiques ne pourront pas y être intégrés sur ce poste.",
         reason_fr = if (docx_ok) NA_character_
           else "La génération Word n'est pas disponible sur ce poste (composant manquant côté serveur)."),
    list(id = "pdf", label_fr = "PDF", available = isTRUE(pdf_eng$available), recommended = FALSE,
         detail_fr = if (isTRUE(pdf_eng$available))
             sprintf("Mise en page identique au HTML, imprimée via %s.", pdf_eng$name_fr)
           else "Format d'impression figé.",
         reason_fr = if (isTRUE(pdf_eng$available)) NA_character_ else pdf_eng$reason_fr)
  )
}

# ==============================================================================
# 1) GET /api/report/preview/<sid> — plan du rapport, complétude, formats
# ==============================================================================

#* Table des matières + complétude par section (faite / partielle / non couverte)
#* et formats disponibles. Ne rend AUCUNE figure : cet appel pilote l'UI et doit
#* rester instantané.
#* @get /api/report/preview/<sid>
#* @serializer unboxedJSON
function(sid, res) {
  g <- .rep_guard(sid, res); if (!is.null(g$err)) return(clean_for_json(g$err))
  pv <- report_preview(sid)
  clean_for_json(list(
    available = TRUE,
    title_fr = pv$title_fr,
    dataset_fr = pv$dataset_fr,
    sections = pv$sections,
    gaps_fr = pv$gaps_fr,
    formats = .rep_formats()))
}

# ==============================================================================
# 2) POST /api/report/build — génération
# ==============================================================================

#* Génère le rapport et renvoie un jeton de téléchargement.
#* Corps : {sid, format:"html"|"docx"|"pdf", sections?:[ids], title?, author?}
#* @post /api/report/build
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  sid <- body$sid
  g <- .rep_guard(sid, res); if (!is.null(g$err)) return(clean_for_json(g$err))

  format <- as.character(body$format %||% "html")[1]
  if (!(format %in% c("html", "docx", "pdf"))) {
    res$status <- 400
    return(clean_for_json(list(error = TRUE,
      message_fr = "Format inconnu : choisissez HTML, Word ou PDF.")))
  }

  fmt_info <- Filter(function(f) identical(f$id, format), .rep_formats())[[1]]
  if (!isTRUE(fmt_info$available)) {
    res$status <- 400
    return(clean_for_json(list(error = TRUE, message_fr = fmt_info$reason_fr %||%
      "Ce format n'est pas disponible sur ce poste.")))
  }

  sections <- body$sections
  if (!is.null(sections)) sections <- as.character(unlist(sections))
  if (!is.null(sections) && length(sections) == 0) {
    res$status <- 400
    return(clean_for_json(list(error = TRUE,
      message_fr = "Sélectionnez au moins une section à inclure dans le rapport.")))
  }

  model <- tryCatch(
    report_model(sid, list(title = body$title, author = body$author,
                           sections = sections, with_plots = TRUE)),
    error = function(e) e)
  if (inherits(model, "error")) {
    res$status <- 500
    return(clean_for_json(list(error = TRUE, message_fr = sprintf(
      "Le rapport n'a pas pu être construit : %s", conditionMessage(model)))))
  }

  base <- sprintf("rapport-%s-%s",
                  gsub("[^A-Za-z0-9]+", "-", substr(model$meta$dataset_fr, 1, 40)),
                  format(Sys.time(), "%Y%m%d-%H%M"))
  out_path <- tempfile(pattern = paste0(base, "-"), fileext = paste0(".", format))

  html <- report_render_html(model)
  result <- tryCatch({
    if (identical(format, "html")) {
      writeLines(html, out_path, useBytes = TRUE)
      list(ok = TRUE, message_fr = NA_character_)
    } else if (identical(format, "docx")) {
      report_render_docx(model, out_path)
      list(ok = TRUE, message_fr = NA_character_)
    } else {
      r <- report_render_pdf(html, out_path)
      list(ok = isTRUE(r$ok), message_fr = r$message_fr)
    }
  }, error = function(e) list(ok = FALSE, message_fr = sprintf(
    "La génération a échoué : %s", conditionMessage(e))))

  if (!isTRUE(result$ok) || !file.exists(out_path)) {
    res$status <- 500
    return(clean_for_json(list(error = TRUE,
      message_fr = result$message_fr %||% "La génération du rapport a échoué.")))
  }

  ctype <- switch(format,
    "html" = "text/html; charset=utf-8",
    "docx" = "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
    "pdf"  = "application/pdf")
  filename <- paste0(base, ".", format)
  token <- uuid::UUIDgenerate()
  store_set(sid, paste0("report_file::", token),
            list(path = out_path, filename = filename, content_type = ctype,
                 at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S")))

  included <- Filter(function(s) isTRUE(s$included), model$sections)
  ctx_mark_visited(sid, "report")
  ctx_log_decision(sid, "report", sprintf(
    "Rapport généré au format %s : %d section(s) incluses sur %d.",
    toupper(format), length(included), length(REPORT_SECTION_IDS)))

  clean_for_json(list(
    available = TRUE, token = token, filename = filename, format = format,
    size_bytes = as.numeric(file.info(out_path)$size),
    n_sections = length(included),
    gaps_fr = as.list(model$gaps_fr),
    journey = journey_states(sid)))
}

# ==============================================================================
# 3) GET /api/report/download/<token> — octets du fichier
# ==============================================================================

#* Sert le fichier généré. À récupérer par fetch() authentifié côté frontend
#* (le filtre d'auth exige un en-tête Bearer, qu'un lien nu n'envoie pas).
#* @get /api/report/download/<token>
#* @serializer contentType list(type = "application/octet-stream")
function(token, sid, req, res) {
  if (is.null(sid) || !session_exists(sid)) {
    res$status <- 404
    return(charToRaw("Session introuvable ou expirée."))
  }
  rec <- store_get(sid, paste0("report_file::", token))
  if (is.null(rec) || !file.exists(rec$path)) {
    res$status <- 404
    return(charToRaw("Rapport introuvable ou expiré : générez-le de nouveau."))
  }
  res$setHeader("Content-Type", rec$content_type)
  res$setHeader("Content-Disposition",
                sprintf('attachment; filename="%s"', rec$filename))
  readBin(rec$path, "raw", n = file.info(rec$path)$size)
}
