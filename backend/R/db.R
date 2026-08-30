# ==============================================================================
# ISSEA Time Series Studio — Base SQLite (utilisateurs, avis, historique)
# ------------------------------------------------------------------------------
# Fichier : backend/data/app.db (créé au démarrage si absent).
# ==============================================================================

# TS_DB_PATH permet à un conteneur de poser la base dans un dossier inscriptible
# (/tmp chez la plupart des hébergeurs) sans toucher au code. Variable absente,
# rien ne change : backend/data/app.db, comme sur le poste de travail.
DB_PATH <- {
  configured <- Sys.getenv("TS_DB_PATH", unset = "")
  if (nzchar(configured)) configured else file.path(BACKEND_DIR, "data", "app.db")
}

# Anti-spam avis : dernière soumission par IP (1 avis / 5 min / IP).
.REVIEW_RATE <- new.env(parent = emptyenv())

#' Ouvre une connexion SQLite (à fermer par l'appelant).
db_connect <- function() {
  dir.create(dirname(DB_PATH), showWarnings = FALSE, recursive = TRUE)
  RSQLite::dbConnect(RSQLite::SQLite(), DB_PATH)
}

#' Crée les tables si elles n'existent pas encore.
db_init <- function() {
  con <- db_connect()
  on.exit(RSQLite::dbDisconnect(con), add = TRUE)

  RSQLite::dbExecute(con, "
    CREATE TABLE IF NOT EXISTS users (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      email TEXT UNIQUE NOT NULL,
      password_hash TEXT NOT NULL,
      created_at TEXT NOT NULL
    )
  ")

  RSQLite::dbExecute(con, "
    CREATE TABLE IF NOT EXISTS reviews (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      user_id INTEGER,
      rating INTEGER NOT NULL CHECK (rating BETWEEN 1 AND 5),
      comment TEXT,
      ip TEXT,
      created_at TEXT NOT NULL
    )
  ")

  RSQLite::dbExecute(con, "
    CREATE TABLE IF NOT EXISTS history (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      user_id INTEGER NOT NULL,
      dataset_name TEXT,
      n_series INTEGER,
      n_obs INTEGER,
      frequency TEXT,
      best_model TEXT,
      metric_name TEXT,
      metric_value REAL,
      created_at TEXT NOT NULL
    )
  ")

  invisible(TRUE)
}

#' Ajoute une ligne d'historique léger (étape 7 : évaluation sur le test).
history_insert <- function(user_id, dataset_name, n_series, n_obs, frequency,
                            best_model, metric_name, metric_value) {
  con <- db_connect()
  on.exit(RSQLite::dbDisconnect(con), add = TRUE)
  RSQLite::dbExecute(con, "
    INSERT INTO history (user_id, dataset_name, n_series, n_obs, frequency,
                          best_model, metric_name, metric_value, created_at)
    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
    params = list(user_id, dataset_name, n_series, n_obs, frequency,
                  best_model, metric_name, metric_value,
                  format(Sys.time(), "%Y-%m-%dT%H:%M:%S")))
  invisible(TRUE)
}

# ------------------------------------------------------------------------------
# Compte de démonstration
# ------------------------------------------------------------------------------
# Un jury qui dispose de dix minutes et d'un navigateur ne doit pas avoir à
# créer un compte pour voir l'application. Le compte n'est semé QUE si
# l'environnement fournit les deux variables : sur un poste de développement,
# elles sont absentes et cette fonction ne fait rien.
#
# Le mot de passe n'est écrit NULLE PART dans le dépôt : il est fourni en
# secret par l'hébergeur. La règle de longueur est celle de
# /api/auth/register, volontairement, pour qu'un compte semé ne puisse pas
# être plus faible qu'un compte créé par un visiteur.
db_seed_demo_user <- function() {
  email <- trimws(tolower(Sys.getenv("TS_DEMO_EMAIL", "")))
  password <- Sys.getenv("TS_DEMO_PASSWORD", "")
  if (!nzchar(email) || !nzchar(password)) return(invisible(FALSE))

  if (nchar(password) < 8) {
    message("TS_DEMO_PASSWORD fait moins de 8 caractères : compte de ",
            "démonstration NON créé.")
    return(invisible(FALSE))
  }

  con <- db_connect()
  on.exit(RSQLite::dbDisconnect(con), add = TRUE)

  existing <- RSQLite::dbGetQuery(con, "SELECT id FROM users WHERE email = ?",
                                  params = list(email))
  if (nrow(existing) > 0) return(invisible(FALSE))

  RSQLite::dbExecute(con,
    "INSERT INTO users (email, password_hash, created_at) VALUES (?, ?, ?)",
    params = list(email, auth_hash_password(password),
                  format(Sys.time(), "%Y-%m-%dT%H:%M:%S")))
  message("Compte de démonstration créé : ", email)
  invisible(TRUE)
}
