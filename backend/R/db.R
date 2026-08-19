# ==============================================================================
# ISSEA Time Series Studio — Base SQLite (utilisateurs, avis, historique)
# ------------------------------------------------------------------------------
# Fichier : backend/data/app.db (créé au démarrage si absent).
# ==============================================================================

DB_PATH <- file.path(BACKEND_DIR, "data", "app.db")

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
