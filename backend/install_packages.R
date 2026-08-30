# ==============================================================================
# ISSEA Time Series Studio — Installation des packages du socle (P0)
# ------------------------------------------------------------------------------
# Installe uniquement ce qui manque. Les packages d'analyse (forecast, urca, …)
# seront ajoutés phase par phase (TS-020 → TS-100).
# Usage :  Rscript backend/install_packages.R
# ==============================================================================

pkgs <- c(
  "plumber",    # API REST
  "jsonlite",   # sérialisation JSON
  "uuid",       # identifiants de session
  "ggplot2",    # graphiques (thème centralisé)
  "svglite",    # rendu SVG
  "ggiraph",    # interactivité légère (tooltips)
  "RSQLite",    # base utilisateurs / avis / historique
  "sodium",     # hachage des mots de passe
  "jose",       # JWT
  "readxl",     # import Excel (phase P1)
  "lubridate",  # dates
  "zoo",        # séries temporelles (structures)
  "xts",        # séries temporelles (structures)
  "xgboost",    # Machine Learning (P6) : boosting de gradient
  "lightgbm",   # Machine Learning (P6) : boosting par histogrammes
  "ranger",     # Machine Learning (P6) : forêt aléatoire
  "imputeTS",   # Préparation (P3) : imputation des valeurs manquantes
  "tsoutliers", # Préparation (P3) : atypiques (Chen & Liu)
  "strucchange",# Préparation (P3) / Stationnarisation (P4) : ruptures (Chow, sup-F, Bai-Perron), CUSUM
  "uroot",      # Stationnarisation (P4) : test HEGY de saisonnalité stochastique
  "moments",    # Stationnarisation (P4) : asymétrie / aplatissement
  "tseries",    # Économétrie (P5) : Jarque-Bera
  "nortest",    # Économétrie (P5) : Anderson-Darling / Lilliefors — tests de
                # CONFIRMATION de la normalité quand Jarque-Bera rejette. Son
                # absence ne casse rien : le diagnostic dit alors qu'aucun test
                # de confirmation n'est disponible, au lieu d'en substituer un
                # inadapté.
  "FinTS",      # Économétrie (P5) : ARCH-LM
  "forecast",   # Économétrie (P5) / Prévision (P7) : ARIMA/SARIMA/ETS/dm.test/InvBoxCox
  "rugarch",    # Économétrie (P5) / Prévision (P7) : ARCH/GARCH/EGARCH/TGARCH/IGARCH
  "vars",       # Économétrie (P5) / Prévision (P7) : VAR, vec2var
  "urca",       # Économétrie (P5) : racines unitaires, Johansen (VECM)
  "dynlm",      # Économétrie (P5) / Prévision (P7) : ARDL/ECM
  "MSwM",       # Économétrie (P5) / Prévision (P7) : Markov-Switching
  "KFAS",       # Économétrie (P5) / Prévision (P7) : espace-état structurel

  # --- Découverts en conteneurisant (30 août 2026) ------------------------------
  # Ces paquets étaient APPELÉS par le code sans figurer dans cette liste. Sur un
  # poste où ils avaient été installés à la main, rien ne le signalait ; dans une
  # image neuve, leur absence n'aurait éclaté qu'à l'exécution, au moment précis
  # d'exporter un rapport ou de tracer une décomposition.
  "mFilter",    # filtre de Hodrick-Prescott (explore_helpers.R)
  "officer",    # export DOCX du rapport (report_render_docx.R)
  "rsvg",       # conversion SVG vers PNG pour ce même export DOCX
  "httr2",      # client HTTP de l'assistant IA (ai_client.R)
  "scales",     # mise en forme des axes (gg_theme.R)
  "htmltools"   # sérialisation des graphiques ggiraph (gg_theme.R)
  # "torch" (P6, LSTM) et "prophet" (P5) volontairement PAS auto-installés :
  # poids lourds / dépendances système (~GB, rstan) — le registre renvoie
  # available:false avec un message honnête si absents. Installer manuellement
  # au besoin : install.packages("torch") / install.packages("prophet").
  #
  # PIÈGE PROPHET SOUS WINDOWS : « successfully unpacked » ne veut PAS dire
  # utilisable. Le binaire CRAN est lié à une version précise de la pile Stan ;
  # si rstan/StanHeaders diffèrent, prophet.dll se charge en erreur
  # (« LoadLibrary failure : la procédure spécifiée est introuvable ») et
  # requireNamespace("prophet") reste FALSE — le modèle demeure donc verrouillé,
  # à juste titre. Le remède est de recompiler depuis les sources, ce qui exige
  # Rtools :  install.packages("prophet", type = "source")
  # Vérifier d'abord :  pkgbuild::has_build_tools(debug = TRUE)
)

#' Dépôt d'où installer.
#'
#' Sur le poste de travail, le miroir CRAN habituel. Dans une image Docker
#' fondée sur rocker, R est DÉJÀ configuré sur le Posit Public Package Manager,
#' qui sert des BINAIRES Linux : les mêmes paquets s'installent alors en quelques
#' minutes au lieu de se compiler pendant une heure, avec le risque qu'une
#' compilation échoue et casse la construction de l'image. Écraser ce réglage
#' par un miroir CRAN de sources, ce que faisait ce script, revenait à jeter cet
#' avantage sans le savoir.
install_repo <- function() {
  repos <- getOption("repos")
  configured <- if (!is.null(repos) && "CRAN" %in% names(repos)) repos[["CRAN"]] else ""
  if (nzchar(configured) && !identical(configured, "@CRAN@")) return(configured)
  "https://cloud.r-project.org"
}

installed <- rownames(installed.packages())
missing <- setdiff(pkgs, installed)

if (length(missing) == 0) {
  message("Tous les packages du socle sont déjà installés.")
} else {
  message("Installation de : ", paste(missing, collapse = ", "))
  install.packages(missing, repos = install_repo())
}

# Vérification finale honnête : on liste ce qui manque encore, sans planter.
still_missing <- setdiff(pkgs, rownames(installed.packages()))
if (length(still_missing) > 0) {
  msg <- paste0("packages toujours manquants : ",
                paste(still_missing, collapse = ", "))
  # Dans une image Docker, un paquet manquant DOIT faire échouer la construction.
  # Une image qui démarre puis tombe en panne à la première requête coûte
  # infiniment plus cher à diagnostiquer qu'une construction rouge, qui dit tout
  # de suite ce qui manque. R_INSTALL_STRICT est posé par le Dockerfile, jamais
  # sur le poste de travail.
  if (identical(Sys.getenv("R_INSTALL_STRICT"), "true")) stop(msg)
  message("ATTENTION, ", msg)
} else {
  message("Socle prêt : tous les packages sont disponibles.")
}
