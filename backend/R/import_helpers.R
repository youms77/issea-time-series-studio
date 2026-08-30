# ==============================================================================
# ISSEA Time Series Studio — Import (P1) : détection et parsing
# ------------------------------------------------------------------------------
# Fonctions pures utilisées par R/routes/import.R :
#   - lecture CSV / Excel avec détection auto (séparateur, décimal, encodage)
#   - devinette d'orientation (long / large)
#   - pivot large -> long (format Banque mondiale)
#   - parsing de dates flexible (formats courants + libellés de période)
#   - détection de fréquence (écart médian) et avertissements calendaires
# Aucune de ces fonctions ne touche au session store : elles prennent des
# data.frame / vecteurs en entrée et renvoient des structures simples.
# ==============================================================================

`%||%` <- function(a, b) if (is.null(a) || (length(a) == 1 && is.na(a))) b else a

MAX_UPLOAD_BYTES <- 50 * 1024 * 1024

# ------------------------------------------------------------------------------
# Multipart : extraction de champs (voir plumber::parser_multi)
# ------------------------------------------------------------------------------
mp_text <- function(body, name) {
  item <- body[[name]]
  if (is.null(item)) return(NULL)
  trimws(rawToChar(item$value))
}

mp_file <- function(body, name = "file") {
  item <- body[[name]]
  if (is.null(item) || is.null(item$filename)) return(NULL)
  list(filename = item$filename, raw = item$value)
}

# ------------------------------------------------------------------------------
# Encodage
# ------------------------------------------------------------------------------
detect_encoding <- function(raw_bytes) {
  txt <- tryCatch(rawToChar(raw_bytes), error = function(e) NA_character_)
  if (!is.na(txt) && isTRUE(validUTF8(txt))) "UTF-8" else "latin1"
}

# ------------------------------------------------------------------------------
# CSV : séparateur, décimal, lecture
# ------------------------------------------------------------------------------
#' Compte les occurrences réelles d'un caractère par ligne, hors segments entre
#' guillemets (un séparateur à l'intérieur d'un champ cité n'en est pas un).
#' `gregexpr` renvoyant -1 quand il ne trouve rien, `lengths()` donnerait 1 :
#' d'où le test explicite, sans lequel un séparateur ABSENT compte pour 1.
.sep_counts <- function(lines, ch) {
  bare <- gsub('"[^"]*"', "", lines)
  vapply(bare, function(l) {
    m <- gregexpr(ch, l, fixed = TRUE)[[1]]
    if (length(m) == 1L && m[1] == -1L) 0L else length(m)
  }, integer(1), USE.NAMES = FALSE)
}

#' Détecte le séparateur d'un CSV sur les premières lignes.
#' Deux principes, issus de fichiers réels qui échouaient :
#'   - MAJORITÉ, pas unanimité : une ligne de préambule ou de pied de page ne
#'     doit pas disqualifier un séparateur par ailleurs parfaitement régulier ;
#'   - à score égal, le point-virgule (ou la tabulation) l'emporte sur la
#'     virgule : dans un fichier européen, la virgule est souvent un séparateur
#'     DÉCIMAL présent une fois par ligne, ce qui imite un vrai séparateur.
detect_sep <- function(lines) {
  cands <- c(";", "\t", "|", ",")
  lines <- lines[nzchar(trimws(lines))]
  if (length(lines) == 0) return(",")

  score <- vapply(cands, function(s) {
    n <- .sep_counts(lines, s)
    if (all(n == 0)) return(-1)
    dominant <- as.numeric(names(sort(table(n), decreasing = TRUE))[1])
    if (dominant < 1) return(-1)
    agreement <- mean(n == dominant)
    if (agreement < 0.6) return(-1)
    dominant + agreement
  }, numeric(1))

  if (max(score) < 0) return(",")
  cands[which.max(score)]
}

looks_comma_decimal <- function(df) {
  char_cols <- names(df)[vapply(df, is.character, logical(1))]
  if (length(char_cols) == 0) return(FALSE)
  pattern <- "^-?\\d+,\\d+$"
  hits <- vapply(char_cols, function(cn) {
    v <- trimws(stats::na.omit(df[[cn]]))
    if (length(v) == 0) return(0)
    mean(grepl(pattern, v))
  }, numeric(1))
  any(hits > 0.6)
}

#' Lecture CSV « intelligente » : détecte séparateur, décimal et encodage.
read_csv_smart <- function(raw_bytes) {
  encoding <- detect_encoding(raw_bytes)
  tmp <- tempfile(fileext = ".csv")
  on.exit(unlink(tmp), add = TRUE)
  writeBin(raw_bytes, tmp)

  lines <- tryCatch(readLines(tmp, n = 10, warn = FALSE), error = function(e) character(0))
  sep <- detect_sep(lines)

  read_with <- function(dec) {
    tryCatch(
      utils::read.table(tmp, header = TRUE, sep = sep, dec = dec,
                         quote = "\"", fileEncoding = encoding,
                         check.names = FALSE, stringsAsFactors = FALSE,
                         comment.char = "", fill = TRUE),
      error = function(e) NULL
    )
  }

  df <- read_with(".")
  dec <- "."
  if (!is.null(df) && looks_comma_decimal(df) && sep != ",") {
    alt <- read_with(",")
    if (!is.null(alt)) { df <- alt; dec <- "," }
  }
  if (is.null(df) || ncol(df) == 0) {
    stop(tr("import_csv_no_columns",
            if (identical(sep, "\t")) trv("tabulation", "tab") else sep, encoding))
  }
  if (ncol(df) == 1) {
    stop(tr("import_csv_one_column",
            if (identical(sep, "\t")) trv("tabulation", "tab") else sep))
  }

  list(df = df, sep = sep, dec = dec, encoding = encoding)
}

# ------------------------------------------------------------------------------
# Excel : feuilles, lecture
# ------------------------------------------------------------------------------
read_excel_smart <- function(raw_bytes, ext, sheet = NULL) {
  tmp <- tempfile(fileext = paste0(".", ext))
  on.exit(unlink(tmp), add = TRUE)
  writeBin(raw_bytes, tmp)

  sheets <- tryCatch(readxl::excel_sheets(tmp), error = function(e) character(0))
  if (length(sheets) == 0) stop(tr("import_no_sheet_readable"))

  if (is.null(sheet) || !nzchar(sheet)) {
    return(list(df = NULL, sheets = sheets, sheet = NULL))
  }
  if (!(sheet %in% sheets)) {
    stop(tr("import_sheet_not_found", sheet, paste(sheets, collapse = ", ")))
  }
  df <- as.data.frame(readxl::read_excel(tmp, sheet = sheet, guess_max = 10000,
                                          col_types = "text"),
                       stringsAsFactors = FALSE)
  # Reconversion honnête : les colonnes numériques passées en texte par
  # col_types="text" (nécessaire pour ne pas perdre les libellés de période
  # comme "2020 [YR2020]") sont reconverties quand elles sont uniformément
  # numériques.
  df[] <- lapply(df, function(col) {
    if (!is.character(col)) return(col)
    trial <- suppressWarnings(as.numeric(col))
    nonempty <- trimws(col) != "" & !is.na(col)
    if (any(nonempty) && all(!is.na(trial[nonempty]))) trial else col
  })
  list(df = df, sheets = sheets, sheet = sheet)
}

# ------------------------------------------------------------------------------
# Devinette de type de colonne / d'orientation
# ------------------------------------------------------------------------------
MONTH_MAP <- c(
  jan = 1, janv = 1, january = 1, janvier = 1,
  feb = 2, fev = 2, "fév" = 2, february = 2, fevrier = 2, "février" = 2,
  mar = 3, mars = 3, march = 3,
  apr = 4, avr = 4, april = 4, avril = 4,
  may = 5, mai = 5,
  jun = 6, juin = 6, june = 6,
  jul = 7, juil = 7, july = 7, juillet = 7,
  aug = 8, aou = 8, "aoû" = 8, august = 8, aout = 8, "août" = 8,
  sep = 9, sept = 9, september = 9, septembre = 9,
  oct = 10, october = 10, octobre = 10,
  nov = 11, november = 11, novembre = 11,
  dec = 12, "déc" = 12, december = 12, decembre = 12, "décembre" = 12
)

PERIOD_NAME_PATTERNS <- c(
  "^(19|20)\\d{2}$",
  "^(19|20)\\d{2}\\s*\\[.*\\]$",
  "^(19|20)\\d{2}[-_/. ]?[QqTt]\\d$",
  "^[QqTt]\\d[-_/. ]?(19|20)\\d{2}$",
  "^(19|20)\\d{2}[-_/.](0?[1-9]|1[0-2])$",
  "^[A-Za-zà-ÿ]{3,10}[-_. ]?(19|20)\\d{2}$",
  "^(19|20)\\d{2}[-_ ]?[Mm](0?[1-9]|1[0-2])$",
  "^(19|20)\\d{2}(0[1-9]|1[0-2])$"
)

looks_like_period_name <- function(name) {
  n <- trimws(as.character(name))
  any(vapply(PERIOD_NAME_PATTERNS, function(p) grepl(p, n, ignore.case = TRUE, perl = TRUE), logical(1)))
}

#' Devine l'orientation d'un tableau importé : "wide" (large, à pivoter) ou
#' "long" (déjà exploitable : une colonne date + une colonne par série).
guess_orientation <- function(df) {
  nm <- names(df)
  hits <- vapply(nm, looks_like_period_name, logical(1))
  n_hits <- sum(hits)
  frac <- n_hits / max(length(nm), 1)
  if (n_hits >= 3 && frac >= 0.4) "wide" else "long"
}

#' Devine le type d'une colonne pour l'aperçu ("numeric" | "date" | "text").
guess_col_type <- function(x) {
  if (is.numeric(x)) return("numeric")
  if (inherits(x, "Date")) return("date")
  xc <- trimws(as.character(stats::na.omit(x)))
  xc <- xc[nzchar(xc)]
  if (length(xc) == 0) return("text")
  parsed <- parse_period_label(xc)
  frac <- mean(!is.na(parsed$dates))
  if (frac >= 0.8) "date" else "text"
}

#' Score « ressemble à une date/période » d'une colonne, y compris quand elle
#' est déjà numérique (ex. une colonne "Year" lue comme 1960, 1961… reste
#' numérique — elle n'en est pas moins une date). Sert uniquement à SUGGÉRER
#' un choix par défaut : le frontend laisse l'utilisateur choisir librement.
date_likeness_score <- function(x) {
  if (is.numeric(x)) {
    v <- stats::na.omit(x)
    if (length(v) == 0) return(0)
    return(mean(v >= 1500 & v <= 2100 & v == round(v)))
  }
  xc <- trimws(as.character(stats::na.omit(x)))
  xc <- xc[nzchar(xc)]
  if (length(xc) == 0) return(0)
  mean(!is.na(parse_period_label(xc)$dates))
}

DATE_COL_NAME_HINTS <- c("date", "year", "annee", "année", "month", "mois",
                          "period", "periode", "période", "time", "temps",
                          "trimestre", "quarter", "jour", "day")

#' Suggère la colonne de date la plus plausible (nom évocateur, sinon score).
#' Renvoie NULL si aucune colonne ne s'en approche.
guess_date_col <- function(df) {
  nm <- names(df)
  by_name <- which(tolower(trimws(nm)) %in% DATE_COL_NAME_HINTS)
  if (length(by_name) > 0) return(nm[by_name[1]])

  scores <- vapply(df, date_likeness_score, numeric(1))
  if (length(scores) == 0 || max(scores) < 0.8) return(NULL)
  nm[which.max(scores)]
}

# ------------------------------------------------------------------------------
# Parsing de dates flexible
# ------------------------------------------------------------------------------
#' Parse un vecteur de libellés de date/période en dates (début de période).
#' `format` : format explicite type strptime (ex. "%Y-%m-%d", "%Y-%m", "%Y") ;
#' si NULL, tente successivement les formats/motifs les plus courants.
parse_period_label <- function(x, format = NULL) {
  x <- trimws(as.character(x))
  n <- length(x)
  out <- as.Date(rep(NA_real_, n), origin = "1970-01-01")

  set_where <- function(mask, dates) {
    ok <- mask & is.na(out) & !is.na(dates)
    out[ok] <<- dates[ok]
  }

  if (!is.null(format) && nzchar(format)) {
    if (!grepl("%d", format, fixed = TRUE)) {
      d <- suppressWarnings(as.Date(paste(x, "01"), format = paste(format, "%d")))
    } else {
      d <- suppressWarnings(as.Date(x, format = format))
    }
    set_where(rep(TRUE, n), d)
    return(list(dates = out))
  }

  # 1) Dates complètes (formats courants)
  full_formats <- c("%Y-%m-%d", "%Y/%m/%d", "%d/%m/%Y", "%d-%m-%Y", "%m/%d/%Y")
  for (fmt in full_formats) {
    d <- suppressWarnings(as.Date(x, format = fmt))
    set_where(rep(TRUE, n), d)
  }

  # 2) Année-mois : 2020-01, 2020/01
  m <- regmatches(x, regexec("^(\\d{4})[-/](\\d{1,2})$", x))
  ok <- vapply(m, length, integer(1)) == 3
  if (any(ok)) {
    yy <- as.integer(vapply(m[ok], `[`, character(1), 2))
    mm <- as.integer(vapply(m[ok], `[`, character(1), 3))
    d <- rep(as.Date(NA), n)
    d[ok] <- as.Date(sprintf("%04d-%02d-01", yy, mm))
    set_where(ok, d)
  }

  # 3) Trimestre : 2020T1 / 2020Q1 / 2020-Q1 / T1-2020 / Q1 2020
  m <- regmatches(x, regexec("^(\\d{4})[-_ ]?[QqTt](\\d)$", x))
  ok <- vapply(m, length, integer(1)) == 3
  if (any(ok)) {
    yy <- as.integer(vapply(m[ok], `[`, character(1), 2))
    qq <- as.integer(vapply(m[ok], `[`, character(1), 3))
    d <- rep(as.Date(NA), n)
    d[ok] <- as.Date(sprintf("%04d-%02d-01", yy, (qq - 1) * 3 + 1))
    set_where(ok, d)
  }
  m <- regmatches(x, regexec("^[QqTt](\\d)[-_ ]?(\\d{4})$", x))
  ok <- vapply(m, length, integer(1)) == 3
  if (any(ok)) {
    qq <- as.integer(vapply(m[ok], `[`, character(1), 2))
    yy <- as.integer(vapply(m[ok], `[`, character(1), 3))
    d <- rep(as.Date(NA), n)
    d[ok] <- as.Date(sprintf("%04d-%02d-01", yy, (qq - 1) * 3 + 1))
    set_where(ok, d)
  }

  # 4) Mois nommé - année : jan-2020, janvier 2020, Jan2020
  m <- regmatches(x, regexec("^([A-Za-zà-ÿ]+)[-_. ]?(\\d{4})$", x))
  ok <- vapply(m, length, integer(1)) == 3
  if (any(ok)) {
    idx_ok <- which(ok)
    mon <- tolower(vapply(m[ok], `[`, character(1), 2))
    yy <- as.integer(vapply(m[ok], `[`, character(1), 3))
    mm <- unname(MONTH_MAP[mon])
    valid <- !is.na(mm)
    d <- rep(as.Date(NA), n)
    d[idx_ok[valid]] <- as.Date(sprintf("%04d-%02d-01", yy[valid], mm[valid]))
    set_where(seq_len(n) %in% idx_ok[valid], d)
  }

  # 5) Notation officielle « M » : 1961M01, 1961-M01, 1961 M1 (Eurostat, INS,
  #    FMI…). Très répandue dans les exports statistiques, et absente jusqu'ici.
  m <- regmatches(x, regexec("^(\\d{4})[-_ ]?[Mm](\\d{1,2})$", x))
  ok <- vapply(m, length, integer(1)) == 3
  if (any(ok)) {
    idx_ok <- which(ok)
    yy <- as.integer(vapply(m[ok], `[`, character(1), 2))
    mm <- as.integer(vapply(m[ok], `[`, character(1), 3))
    valid <- mm >= 1 & mm <= 12
    d <- rep(as.Date(NA), n)
    d[idx_ok[valid]] <- as.Date(sprintf("%04d-%02d-01", yy[valid], mm[valid]))
    set_where(seq_len(n) %in% idx_ok[valid], d)
  }

  # 6) Mois/année compacts : 196101 (YYYYMM). Six chiffres dont les deux
  #    derniers forment un mois valide — sinon on laisse passer (ce pourrait
  #    être un identifiant, et inventer une date serait pire que de refuser).
  m <- regmatches(x, regexec("^(\\d{4})(\\d{2})$", x))
  ok <- vapply(m, length, integer(1)) == 3
  if (any(ok)) {
    idx_ok <- which(ok)
    yy <- as.integer(vapply(m[ok], `[`, character(1), 2))
    mm <- as.integer(vapply(m[ok], `[`, character(1), 3))
    valid <- mm >= 1 & mm <= 12 & yy >= 1500 & yy <= 2100
    d <- rep(as.Date(NA), n)
    d[idx_ok[valid]] <- as.Date(sprintf("%04d-%02d-01", yy[valid], mm[valid]))
    set_where(seq_len(n) %in% idx_ok[valid], d)
  }

  # 7) Mois/année numérique : 01/2020, 1-2020.
  m <- regmatches(x, regexec("^(\\d{1,2})[-/](\\d{4})$", x))
  ok <- vapply(m, length, integer(1)) == 3
  if (any(ok)) {
    idx_ok <- which(ok)
    mm <- as.integer(vapply(m[ok], `[`, character(1), 2))
    yy <- as.integer(vapply(m[ok], `[`, character(1), 3))
    valid <- mm >= 1 & mm <= 12
    d <- rep(as.Date(NA), n)
    d[idx_ok[valid]] <- as.Date(sprintf("%04d-%02d-01", yy[valid], mm[valid]))
    set_where(seq_len(n) %in% idx_ok[valid], d)
  }

  # 8) Mois nommé + année à DEUX chiffres : Jan-61, janv 99.
  #    Le siècle n'est PAS déduit par la convention POSIX (pivot à 69), qui
  #    donnerait « Jan-61 » → 2061. Une période observée ne peut pas être dans
  #    le futur : on prend 20xx si cette année est déjà passée, 19xx sinon.
  #    « 61 » → 2061 est à venir → 1961 ; « 05 » → 2005 est passé → 2005.
  m <- regmatches(x, regexec("^([A-Za-zà-ÿ]+)[-_. ]?(\\d{2})$", x))
  ok <- vapply(m, length, integer(1)) == 3
  if (any(ok)) {
    this_year <- as.integer(format(Sys.Date(), "%Y"))
    idx_ok <- which(ok)
    mon <- tolower(vapply(m[ok], `[`, character(1), 2))
    y2 <- as.integer(vapply(m[ok], `[`, character(1), 3))
    mm <- unname(MONTH_MAP[mon])
    yy <- ifelse(2000 + y2 <= this_year, 2000 + y2, 1900 + y2)
    valid <- !is.na(mm)
    d <- rep(as.Date(NA), n)
    d[idx_ok[valid]] <- as.Date(sprintf("%04d-%02d-01", yy[valid], mm[valid]))
    set_where(seq_len(n) %in% idx_ok[valid], d)
  }

  # 9) Année seule (avec ou sans suffixe type Banque mondiale "[YR1990]")
  m <- regmatches(x, regexec("^(\\d{4})(\\s*\\[.*\\])?$", x))
  ok <- vapply(m, length, integer(1)) == 3
  if (any(ok)) {
    yy <- as.integer(vapply(m[ok], `[`, character(1), 2))
    d <- rep(as.Date(NA), n)
    d[ok] <- as.Date(sprintf("%04d-01-01", yy))
    set_where(ok, d)
  }

  list(dates = out)
}

# ------------------------------------------------------------------------------
# Fréquence
# ------------------------------------------------------------------------------
FREQ_LABELS_FR <- c(annual = "Annuelle", quarterly = "Trimestrielle",
                     monthly = "Mensuelle", weekly = "Hebdomadaire",
                     daily = "Quotidienne")
# NOM HÉRITÉ : FREQ_LABELS_FR reste en français (utilisé tel quel par
# ctx_log_decision et par tout code qui n'est pas encore passé à freq_label()).
# freq_label(code), lui, résout dans la langue de la requête en cours : c'est
# lui qu'il faut appeler pour tout ce qui part vers le frontend (frequency_fr,
# frequency_detected_fr...).
FREQ_LABELS_EN <- c(annual = "Annual", quarterly = "Quarterly",
                     monthly = "Monthly", weekly = "Weekly",
                     daily = "Daily")
freq_label <- function(code) {
  tbl <- if (identical(lang_get(), "en")) FREQ_LABELS_EN else FREQ_LABELS_FR
  unname(tbl[code])
}
FREQ_PERIODS_PER_YEAR <- c(annual = 1, quarterly = 4, monthly = 12,
                            weekly = 52, daily = 365.25)
FREQ_SEQ_BY <- c(annual = "year", quarterly = "3 months", monthly = "month",
                  weekly = "week", daily = "day")

#' Détecte la fréquence par l'écart médian (en jours) entre dates triées.
detect_frequency <- function(dates) {
  d <- sort(unique(stats::na.omit(dates)))
  if (length(d) < 2) {
    return(list(code = NA_character_, label_fr = NA_character_, median_days = NA_real_))
  }
  med <- stats::median(as.numeric(diff(d)))
  code <- if (med >= 300) "annual"
    else if (med >= 80 && med <= 100) "quarterly"
    else if (med >= 25 && med <= 35) "monthly"
    else if (med >= 6 && med <= 8) "weekly"
    else if (med >= 0.5 && med <= 2) "daily"
    else {
      ref <- c(annual = 365.25, quarterly = 91.3, monthly = 30.4, weekly = 7, daily = 1)
      names(which.min(abs(ref - med)))
    }
  list(code = code, label_fr = freq_label(code), median_days = med)
}

#' Doublons de dates, trous de calendrier, périodes incomplètes en bordure.
#' Signale sans corriger — la correction est le rôle de l'étape Préparation.
calendar_warnings <- function(dates, freq_code) {
  d <- dates[!is.na(dates)]
  dup_tab <- table(as.character(d))
  duplicates <- names(dup_tab)[dup_tab > 1]

  gaps <- character(0)
  boundary <- character(0)
  if (!is.na(freq_code) && freq_code %in% names(FREQ_SEQ_BY) && length(d) >= 2) {
    u <- sort(unique(d))
    full <- seq.Date(u[1], u[length(u)], by = FREQ_SEQ_BY[[freq_code]])
    gaps <- as.character(full[!(full %in% u)])

    if (freq_code == "monthly") {
      if (as.integer(format(u[1], "%m")) != 1)
        boundary <- c(boundary, tr("import_boundary_start_month"))
      if (as.integer(format(u[length(u)], "%m")) != 12)
        boundary <- c(boundary, tr("import_boundary_end_month"))
    } else if (freq_code == "quarterly") {
      q1 <- (as.integer(format(u[1], "%m")) - 1) %/% 3 + 1
      qn <- (as.integer(format(u[length(u)], "%m")) - 1) %/% 3 + 1
      if (q1 != 1)
        boundary <- c(boundary, tr("import_boundary_start_quarter"))
      if (qn != 4)
        boundary <- c(boundary, tr("import_boundary_end_quarter"))
    }
  }

  # as.list() n'est PAS cosmétique : jsonlite (auto_unbox = TRUE) réduit un
  # vecteur de longueur 1 en scalaire JSON. Un fichier ne présentant QU'UN seul
  # trou, QU'UN seul doublon ou QU'UN seul avertissement de bordure renverrait
  # alors une chaîne là où le frontend attend un tableau — et `.join()` casse le
  # rendu React. Une liste R se sérialise toujours en tableau, quelle que soit
  # sa longueur. Voir aussi clean_for_json() (serialization.R), qui préserve la
  # distinction liste/vecteur.
  list(
    duplicates = as.list(utils::head(duplicates, 20)), n_duplicates = length(duplicates),
    gaps = as.list(utils::head(gaps, 20)), n_gaps = length(gaps),
    boundary = as.list(boundary)
  )
}

# ------------------------------------------------------------------------------
# Pivot large -> long (format Banque mondiale)
# ------------------------------------------------------------------------------
#' Bascule un tableau large (une ligne par série, une colonne par période) en
#' une colonne "period" + une colonne par série (identifiée par id_cols).
pivot_wide_to_long <- function(df, id_cols, period_cols) {
  missing_id <- setdiff(id_cols, names(df))
  missing_period <- setdiff(period_cols, names(df))
  if (length(missing_id) > 0) {
    stop(tr("import_id_cols_not_found", paste(missing_id, collapse = ", ")))
  }
  if (length(missing_period) > 0) {
    stop(tr("import_period_cols_not_found", paste(missing_period, collapse = ", ")))
  }
  if (length(period_cols) < 1) stop(tr("import_select_period_col"))
  if (length(id_cols) < 1) stop(tr("import_select_id_col"))

  # Écarte les lignes sans aucune identification (pieds de page de type
  # "Data from database: ..." fréquents dans les extractions Banque mondiale) :
  # ce ne sont pas des séries, juste des métadonnées éditoriales du fichier.
  has_id <- apply(df[id_cols], 1, function(r) any(!is.na(r) & nzchar(trimws(as.character(r)))))
  df <- df[has_id, , drop = FALSE]
  if (nrow(df) == 0) stop(tr("import_no_usable_row"))

  series_id <- apply(df[id_cols], 1, function(r) paste(trimws(as.character(r)), collapse = " · "))
  series_id[!nzchar(series_id)] <- tr("import_series_fallback_label")
  series_id <- make.unique(series_id, sep = " #")

  vals <- df[period_cols]
  vals[] <- lapply(vals, function(col) {
    col <- as.character(col)
    col[trimws(col) %in% c("..", "", "NA", "N/A", "n/a", ":")] <- NA
    suppressWarnings(as.numeric(gsub(",", ".", col, fixed = TRUE)))
  })

  mat <- t(as.matrix(vals))
  colnames(mat) <- series_id
  out <- data.frame(period = clean_period_labels(period_cols), mat, check.names = FALSE, stringsAsFactors = FALSE)
  rownames(out) <- NULL
  out
}

#' Nettoie les libellés de période pour l'affichage : les exports type Banque
#' mondiale suffixent chaque année d'une annotation entre crochets
#' ("1966 [YR1966]") — on ne garde que la partie utile ("1966"), toujours
#' reconnue ensuite par parse_period_label() comme une année.
clean_period_labels <- function(x) {
  trimws(sub("\\s*\\[[^]]*\\]\\s*$", "", x))
}

# ------------------------------------------------------------------------------
# Aperçu générique (colonnes typées + 20 premières lignes)
# ------------------------------------------------------------------------------
preview_of <- function(df, n = 20) {
  cols <- lapply(names(df), function(nm) list(name = nm, type = guess_col_type(df[[nm]])))
  list(columns = cols, rows = utils::head(df, n), n_rows = nrow(df), n_cols = ncol(df))
}

# ==============================================================================
# INGESTION PARTAGÉE + JEUX DE DÉMONSTRATION
# ------------------------------------------------------------------------------
# `import_ingest_bytes()` est le corps de POST /api/import/upload, extrait du
# routeur pour que la démonstration emprunte EXACTEMENT le même chemin : même
# lecture, même résolution de session, même invalidation en cascade, même
# devinette d'orientation, même aperçu. Sans cette extraction, les deux portes
# d'entrée de la plateforme finiraient par diverger sans que rien ne le signale.
# ==============================================================================

#' Ingère un fichier déjà en mémoire (octets bruts) et rend la charge utile
#' publique de l'import. Modifie `res$status` en place en cas d'erreur.
#'
#' @param raw      vecteur d'octets du fichier
#' @param filename nom affiché (sert aussi à deviner l'extension si `ext` manque)
#' @param sid_in   session à réutiliser, ou NULL pour en créer une
#' @param sheet    feuille Excel choisie, ou NULL
#' @param res      objet réponse plumber
import_ingest_bytes <- function(raw, filename, sid_in = NULL, sheet = NULL, res = NULL) {
  if (is.null(raw) || length(raw) == 0) {
    if (!is.null(res)) res$status <- 400
    return(list(error = TRUE, message_fr = tr("import_no_file")))
  }
  if (length(raw) > MAX_UPLOAD_BYTES) {
    if (!is.null(res)) res$status <- 413
    return(list(error = TRUE, message_fr = tr("import_file_too_large")))
  }

  ext <- tolower(tools::file_ext(filename))
  if (!(ext %in% c("csv", "xlsx", "xls"))) {
    if (!is.null(res)) res$status <- 400
    return(list(error = TRUE, message_fr = tr("import_unrecognized_format")))
  }

  # Session : réutilise si fournie et valide (nouvel import = donnée amont qui
  # change -> invalidation en cascade si un import précédent était complet).
  invalidated <- character(0)
  sid <- sid_in
  if (!is.null(sid) && session_exists(sid)) {
    if (!is.null(ctx_get(sid)$meta$n_obs)) {
      invalidated <- ctx_invalidate_downstream(sid, "import")
    }
    # Un AUTRE fichier arrive : les séries retenues, les métadonnées et tout ce
    # que le magasin de session a dérivé de l'ancien jeu ne décrivent plus rien.
    invalidated <- c(invalidated, ctx_reset_dataset(sid))
    store_reset_dataset(sid)
  } else {
    sid <- new_session()
  }

  if (ext == "csv") {
    parsed <- tryCatch(read_csv_smart(raw), error = function(e) e)
    if (inherits(parsed, "error")) {
      if (!is.null(res)) res$status <- 400
      return(list(error = TRUE, message_fr = tr("import_csv_read_failed", conditionMessage(parsed))))
    }
    df <- parsed$df
    store_set(sid, "import_filename", filename)
    store_set(sid, "import_format", "csv")
    store_set(sid, "import_detect", list(sep = parsed$sep, dec = parsed$dec, encoding = parsed$encoding))
    store_set(sid, "import_raw_df", df)
    store_set(sid, "import_working_df", df)
    orientation <- guess_orientation(df)
    store_set(sid, "import_orientation", orientation)

    return(list(
      sid = sid, format = "csv", filename = filename, size_bytes = length(raw),
      detect = list(separator = parsed$sep, decimal = parsed$dec, encoding = parsed$encoding),
      orientation_guess = orientation,
      date_col_guess = guess_date_col(df),
      preview = preview_of(df),
      invalidated = as.list(invalidated)
    ))
  }

  # Excel
  parsed <- tryCatch(read_excel_smart(raw, ext = ext, sheet = sheet), error = function(e) e)
  if (inherits(parsed, "error")) {
    if (!is.null(res)) res$status <- 400
    return(list(error = TRUE, message_fr = tr("import_excel_read_failed", conditionMessage(parsed))))
  }

  store_set(sid, "import_filename", filename)
  store_set(sid, "import_format", "excel")
  store_set(sid, "import_sheets", parsed$sheets)

  if (is.null(parsed$df)) {
    # Feuille pas encore choisie : on renvoie la liste des feuilles seulement.
    return(list(
      sid = sid, format = "excel", filename = filename, size_bytes = length(raw),
      sheets = as.list(parsed$sheets),
      invalidated = as.list(invalidated)
    ))
  }

  df <- parsed$df
  store_set(sid, "import_sheet", parsed$sheet)
  store_set(sid, "import_raw_df", df)
  store_set(sid, "import_working_df", df)
  orientation <- guess_orientation(df)
  store_set(sid, "import_orientation", orientation)

  list(
    sid = sid, format = "excel", filename = filename, size_bytes = length(raw),
    sheets = as.list(parsed$sheets), sheet = parsed$sheet,
    orientation_guess = orientation,
    date_col_guess = guess_date_col(df),
    preview = preview_of(df),
    invalidated = as.list(invalidated)
  )
}

# ------------------------------------------------------------------------------
# Catalogue des jeux de démonstration
# ------------------------------------------------------------------------------
# LISTE BLANCHE, jamais un chemin venu du client : `dataset_id` est comparé aux
# clés de cette liste, et le nom de fichier n'est jamais construit à partir de
# la requête. Les libellés vivent dans i18n_msg_import.R et sont résolus À
# CHAQUE requête par demo_datasets_public(), jamais figés ici.
DEMO_DATASETS <- list(
  zone_euro = list(
    file = "demo_zone_euro.csv",
    label_key = "import_demo_euro_label",
    desc_key = "import_demo_euro_desc",
    n_series = 5L, n_obs = 309L, freq = "monthly"
  ),
  air_passengers = list(
    file = "AirPassengers.csv",
    label_key = "import_demo_air_label",
    desc_key = "import_demo_air_desc",
    n_series = 1L, n_obs = 144L, freq = "monthly"
  )
)

#' Dossier des jeux de démonstration, en absolu. BACKEND_DIR est posé par
#' plumber.R ; le repli sur "backend" ne sert qu'aux tests hors serveur.
demo_dir <- function() {
  root <- if (exists("BACKEND_DIR", inherits = TRUE)) get("BACKEND_DIR", inherits = TRUE) else "backend"
  file.path(root, "bases")
}

#' Chemin absolu d'un jeu de démonstration, ou NULL si l'id est inconnu ou si le
#' fichier a disparu du disque.
demo_dataset_path <- function(id) {
  entry <- DEMO_DATASETS[[id]]
  if (is.null(entry)) return(NULL)
  p <- file.path(demo_dir(), entry$file)
  if (!file.exists(p)) return(NULL)
  p
}

#' Catalogue PUBLIC (sérialisable), libellés résolus dans la langue de la
#' requête. Un jeu dont le fichier manque sur le serveur n'est pas annoncé :
#' mieux vaut un bouton absent qu'un bouton qui échoue.
demo_datasets_public <- function() {
  ids <- names(DEMO_DATASETS)
  entries <- lapply(ids, function(id) {
    if (is.null(demo_dataset_path(id))) return(NULL)
    e <- DEMO_DATASETS[[id]]
    list(id = id, label_fr = tr(e$label_key), description_fr = tr(e$desc_key),
         n_series = e$n_series, n_obs = e$n_obs,
         frequency = e$freq, frequency_fr = freq_label(e$freq))
  })
  Filter(Negate(is.null), entries)
}
