# ==============================================================================
# ISSEA Time Series Studio — Rendu PDF du rapport (P9 / TS-100)
# ------------------------------------------------------------------------------
# Le PDF est le HTML IMPRIMÉ par un navigateur headless (Edge ou Chrome), pas un
# document reconstruit. Conséquence directe : il est typographiquement identique
# au HTML, figures comprises — il n'y a aucun troisième rendu à maintenir, et
# donc aucun écart possible entre ce que l'utilisateur prévisualise et ce qu'il
# imprime. Les règles @media print et @page vivent dans report_render_html.R.
#
# Pourquoi pas LaTeX, que TS-100 envisageait ? pdflatex existe bien sur ce
# poste, mais y aller supposerait soit pandoc (absent du Rscript, cf.
# report_render_html.R), soit l'écriture d'un gabarit .tex à la main — un
# quatrième rendu à tenir à jour, avec ses propres règles d'échappement, pour un
# résultat visuellement DIFFÉRENT des deux autres.
#
# Si aucun navigateur n'est trouvé : available = FALSE + raison en français
# (TS-001 §7 : jamais de calcul bancal, jamais de plantage — un message honnête
# proposant HTML/docx).
# ==============================================================================

#' Navigateurs candidats, par ordre de préférence. Edge d'abord : présent par
#' défaut sur Windows, donc le pari le plus sûr sur un poste étudiant.
.rp_candidates <- function() {
  c(
    file.path(Sys.getenv("ProgramFiles(x86)", "C:/Program Files (x86)"),
              "Microsoft/Edge/Application/msedge.exe"),
    file.path(Sys.getenv("ProgramFiles", "C:/Program Files"),
              "Microsoft/Edge/Application/msedge.exe"),
    file.path(Sys.getenv("ProgramFiles", "C:/Program Files"),
              "Google/Chrome/Application/chrome.exe"),
    file.path(Sys.getenv("ProgramFiles(x86)", "C:/Program Files (x86)"),
              "Google/Chrome/Application/chrome.exe"),
    unname(Sys.which("msedge")), unname(Sys.which("chrome")),
    unname(Sys.which("google-chrome")), unname(Sys.which("chromium"))
  )
}

#' Moteur d'impression disponible ? Mémoïsé : la réponse ne change pas pendant
#' la vie du serveur, et sonder le disque à chaque appel de /report/preview
#' serait du gaspillage.
.RP_ENGINE_CACHE <- new.env(parent = emptyenv())

report_pdf_engine <- function() {
  if (!is.null(.RP_ENGINE_CACHE$val)) {
    v <- .RP_ENGINE_CACHE$val
    return(c(v, list(reason_fr = if (isTRUE(v$available)) NA_character_ else tr_("rp_pdf_no_engine"))))
  }
  found <- NULL
  for (p in .rp_candidates()) {
    if (nzchar(p) && file.exists(p)) { found <- p; break }
  }
  # Le CACHE ne porte que le fait matériel (moteur trouvé ou non) : y stocker
  # `reason_fr` figerait dans tout le processus la langue de la première requête
  # qui a sondé le disque. La phrase est donc reconstruite à chaque appel.
  val <- if (is.null(found)) {
    list(available = FALSE, path = NA_character_, name_fr = NA_character_)
  } else {
    list(available = TRUE, path = found,
         name_fr = if (grepl("msedge", found, fixed = TRUE)) "Microsoft Edge" else "Google Chrome")
  }
  .RP_ENGINE_CACHE$val <- val
  c(val, list(reason_fr = if (val$available) NA_character_ else tr_("rp_pdf_no_engine")))
}

#' Imprime un document HTML en PDF.
#' @param html chaîne HTML (sortie de report_render_html())
#' @param out_path chemin du PDF à écrire
#' @return list(ok, path, message_fr)
report_render_pdf <- function(html, out_path) {
  eng <- report_pdf_engine()
  if (!isTRUE(eng$available)) {
    return(list(ok = FALSE, path = NA_character_, message_fr = eng$reason_fr))
  }

  html_file <- tempfile(fileext = ".html")
  writeLines(html, html_file, useBytes = TRUE)

  # Profil JETABLE : sans --user-data-dir, un navigateur déjà ouvert par
  # l'utilisateur fait échouer le lancement headless (le profil par défaut est
  # verrouillé par l'instance en cours) — l'impression échouerait alors sans
  # raison compréhensible, uniquement chez les gens qui ont leur navigateur
  # ouvert, c'est-à-dire presque tout le monde.
  profile_dir <- file.path(tempdir(), paste0("ts-pdf-", as.integer(runif(1, 1e6, 9e6))))
  dir.create(profile_dir, showWarnings = FALSE, recursive = TRUE)
  on.exit({
    unlink(html_file)
    unlink(profile_dir, recursive = TRUE, force = TRUE)
  }, add = TRUE)

  # file:// exige un chemin absolu à barres obliques.
  url <- paste0("file:///", gsub("\\\\", "/", normalizePath(html_file, winslash = "/")))

  args <- c(
    "--headless=new",
    "--disable-gpu",
    # Dans un conteneur Linux, le bac à sable de Chrome réclame des espaces de
    # noms utilisateur que l'hôte n'accorde pas toujours : sans --no-sandbox, le
    # navigateur refuse de démarrer et l'export PDF échoue sans rien expliquer.
    # /dev/shm y est par ailleurs plafonné à 64 Mo, trop peu pour composer un
    # rapport illustré. Les deux drapeaux ne sont posés que hors Windows, où le
    # poste de travail n'en a nul besoin.
    if (.Platform$OS.type != "windows") c("--no-sandbox", "--disable-dev-shm-usage"),
    "--no-first-run",
    "--no-default-browser-check",
    "--disable-extensions",
    sprintf("--user-data-dir=%s", profile_dir),
    # Laisse au moteur le temps de poser la mise en page avant l'impression :
    # les SVG ggplot2 sont volumineux et la capture peut partir trop tôt.
    "--virtual-time-budget=10000",
    "--no-pdf-header-footer",
    sprintf("--print-to-pdf=%s", normalizePath(out_path, winslash = "/", mustWork = FALSE)),
    url
  )

  status <- tryCatch(
    system2(eng$path, args = args, stdout = FALSE, stderr = FALSE, wait = TRUE),
    error = function(e) -1L)

  ok <- file.exists(out_path) && file.info(out_path)$size > 0
  if (!ok) {
    return(list(ok = FALSE, path = NA_character_,
                message_fr = tr_("rp_pdf_failed", eng$name_fr, as.character(status))))
  }
  list(ok = TRUE, path = out_path, message_fr = NA_character_)
}
