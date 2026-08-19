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
  "KFAS"        # Économétrie (P5) / Prévision (P7) : espace-état structurel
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

installed <- rownames(installed.packages())
missing <- setdiff(pkgs, installed)

if (length(missing) == 0) {
  message("Tous les packages du socle sont déjà installés.")
} else {
  message("Installation de : ", paste(missing, collapse = ", "))
  install.packages(missing, repos = "https://cloud.r-project.org")
}

# Vérification finale honnête : on liste ce qui manque encore, sans planter.
still_missing <- setdiff(pkgs, rownames(installed.packages()))
if (length(still_missing) > 0) {
  message("ATTENTION, packages toujours manquants : ",
          paste(still_missing, collapse = ", "))
} else {
  message("Socle prêt : tous les packages sont disponibles.")
}
