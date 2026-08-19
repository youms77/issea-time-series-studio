# Lance le point d'entree du backend dans un environnement R normal.
# `plumber::pr()` est reserve aux fichiers de routes annotés : l'utiliser ici
# isole les objets initialises par plumber.R (dont BACKEND_DIR).
args <- commandArgs(trailingOnly = FALSE)
file_arg <- grep("^--file=", args, value = TRUE)
run_file <- if (length(file_arg) > 0) sub("^--file=", "", file_arg[1]) else "run.R"
run_dir <- dirname(normalizePath(run_file, winslash = "/", mustWork = TRUE))
backend_dir <- normalizePath(file.path(run_dir, "backend"), winslash = "/", mustWork = TRUE)

# Transmet le chemin absolu au script source. Cela fonctionne aussi si ce
# lanceur est appelé depuis un autre repertoire de travail.
Sys.setenv(TS_BACKEND_DIR = backend_dir)
source(file.path(backend_dir, "plumber.R"), local = globalenv())
