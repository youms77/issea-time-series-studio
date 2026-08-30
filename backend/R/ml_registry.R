# ==============================================================================
# ISSEA Time Series Studio — Registre de modèles Machine Learning (P6 / TS-070)
# ------------------------------------------------------------------------------
# Miroir de model_registry.R (P5) : métadonnée pure, disponibilité calculée à
# chaud (pkg_available/model_availability, réutilisés tels quels — sourcés avant
# ce fichier par model_registry.R). Quatre modèles : xgboost, lightgbm,
# random_forest (ranger), lstm (torch, optionnel — available:false honnête si
# absent). Chacun porte, EN PLUS du schéma de paramètres, 3 préréglages
# (Rapide / Équilibré / Précis) que le frontend applique en un clic.
#
# Dépendances sourcées avant : model_registry.R (.p, .opt, pkg_available,
# model_availability), import_helpers.R (%||%).
# ==============================================================================

# I18N : ce fichier EST la source FRANÇAISE du registre ML (libellés, hypothèses,
# limites, paramètres). ML_MODEL_REGISTRY étant une constante évaluée au source(),
# donc AVANT toute requête, aucun tr_() ne peut y figurer sans figer la langue au
# démarrage du serveur. La surcouche anglaise vit dans i18n_msg_ml.R
# (ML_MODEL_EN + ml_model_localize), appliquée par ml_registry_public() à chaque
# requête. Les libellés de préréglage suivent la même logique : ml_preset_label().

#' Construit une entrée du registre ML.
.mlm <- function(id, label_fr, engine, requires_pkgs = character(0),
                 hypotheses_fr = character(0), limits_fr = character(0),
                 params = list(), presets = list(), notes_fr = "") {
  list(id = id, label_fr = label_fr, engine = engine, requires_pkgs = requires_pkgs,
       hypotheses_fr = hypotheses_fr, limits_fr = limits_fr, params = params,
       presets = presets, notes_fr = notes_fr)
}

# Garde-fou commun à tous les modèles d'ensemble d'arbres : n'extrapole pas.
.ML_EXTRAPOLATION_WARNING <- paste(
  "N'EXTRAPOLE PAS une tendance hors du domaine observé : un arbre prédit la",
  "moyenne d'une feuille, toujours bornée par les valeurs vues à l'entraînement.",
  "Sur une série fortement tendancielle, c'est un vrai piège, à surveiller sur",
  "le graphique des prévisions par origine.")

ML_MODEL_REGISTRY <- list(

  .mlm("xgboost", "XGBoost (boosting de gradient)", "xgboost::xgb.train",
    requires_pkgs = "xgboost",
    hypotheses_fr = c(
      "Relation features → cible potentiellement non linéaire, avec interactions entre variables, sans les spécifier a priori.",
      "Suppose des features rigoureusement CAUSALES (aucune information du futur ne doit fuiter dans un retard ou une moyenne mobile)."),
    limits_fr = c(.ML_EXTRAPOLATION_WARNING,
      "Moins interprétable qu'un modèle économétrique : l'importance des variables mesure l'utilité prédictive, pas un effet causal."),
    params = list(
      .p("nrounds", "Nombre d'arbres", "int", 300, 20, 2000, help_fr = "Nombre d'itérations de boosting."),
      .p("max_depth", "Profondeur max.", "int", 4, 1, 12),
      .p("eta", "Taux d'apprentissage (η)", "number", 0.1, 0.01, 0.5, 0.01),
      .p("subsample", "Sous-échantillonnage des lignes", "number", 0.8, 0.5, 1, 0.05, advanced = TRUE),
      .p("colsample_bytree", "Sous-échantillonnage des variables", "number", 0.8, 0.5, 1, 0.05, advanced = TRUE),
      .p("min_child_weight", "Poids min. par feuille", "int", 1, 1, 20, advanced = TRUE)),
    presets = list(
      rapide    = list(nrounds = 60,  max_depth = 3, eta = 0.3),
      equilibre = list(nrounds = 300, max_depth = 4, eta = 0.1),
      precis    = list(nrounds = 800, max_depth = 6, eta = 0.03)),
    notes_fr = "Boosting de gradient (Chen & Guestrin, 2016). Robuste, gère nativement les valeurs manquantes résiduelles."),

  .mlm("lightgbm", "LightGBM (boosting par histogrammes)", "lightgbm::lgb.train",
    requires_pkgs = "lightgbm",
    hypotheses_fr = c(
      "Mêmes hypothèses que XGBoost : relation non linéaire, features causales.",
      "Construit ses arbres feuille-par-feuille (plutôt que niveau-par-niveau) : plus rapide sur de grandes bases, plus sensible au surapprentissage sur de petites."),
    limits_fr = c(.ML_EXTRAPOLATION_WARNING,
      "Sur les séries courtes (quelques dizaines de points), préférer peu de feuilles et un taux d'apprentissage faible."),
    params = list(
      .p("num_iterations", "Nombre d'arbres", "int", 300, 20, 2000),
      .p("num_leaves", "Feuilles par arbre", "int", 31, 3, 255),
      .p("learning_rate", "Taux d'apprentissage", "number", 0.1, 0.01, 0.5, 0.01),
      .p("feature_fraction", "Fraction de variables/arbre", "number", 0.9, 0.4, 1, 0.05, advanced = TRUE),
      .p("bagging_fraction", "Fraction de lignes/itération", "number", 0.9, 0.4, 1, 0.05, advanced = TRUE),
      .p("min_data_in_leaf", "Observations min. par feuille", "int", 10, 1, 100, advanced = TRUE)),
    presets = list(
      rapide    = list(num_iterations = 60,  num_leaves = 15, learning_rate = 0.3),
      equilibre = list(num_iterations = 300, num_leaves = 31, learning_rate = 0.1),
      precis    = list(num_iterations = 800, num_leaves = 63, learning_rate = 0.03)),
    notes_fr = "Boosting de gradient par histogrammes (Ke et al., 2017), conçu pour la vitesse sur données volumineuses."),

  .mlm("random_forest", "Forêt aléatoire (ranger)", "ranger::ranger",
    requires_pkgs = "ranger",
    hypotheses_fr = c(
      "Moyenne d'arbres décorrélés par tirage aléatoire des observations (bagging) et des variables à chaque split.",
      "Suppose, comme les autres modèles d'ensemble, des features causales."),
    limits_fr = c(.ML_EXTRAPOLATION_WARNING,
      "Le bagging LISSE encore plus les prévisions qu'un arbre isolé : l'extrapolation de tendance y est donc PLUS limitée qu'en boosting."),
    params = list(
      .p("num_trees", "Nombre d'arbres", "int", 500, 50, 2000),
      .p("mtry", "Variables tirées par split (0 = auto √p)", "int", 0, 0, 50, advanced = TRUE),
      .p("min_node_size", "Taille min. de feuille", "int", 5, 1, 50, advanced = TRUE),
      .p("max_depth", "Profondeur max. (0 = illimitée)", "int", 0, 0, 30, advanced = TRUE)),
    presets = list(
      rapide    = list(num_trees = 100),
      equilibre = list(num_trees = 500),
      precis    = list(num_trees = 1500)),
    notes_fr = "Forêt aléatoire (Breiman, 2001). Importance par permutation : perte de qualité prédictive quand une variable est mélangée."),

  .mlm("lstm", "LSTM (réseau récurrent, optionnel)", "torch::nn_lstm",
    requires_pkgs = "torch",
    hypotheses_fr = c(
      "Mémoire séquentielle : en principe apprend des dépendances temporelles sans qu'on les code en dur (retards, saisonnalité).",
      "Exige davantage d'observations que les modèles d'arbres pour généraliser correctement."),
    limits_fr = c(
      "Implémenté ici sur le MÊME tableau de features retardées que les autres modèles (une séquence à un seul pas), pour garder la comparaison homogène, au prix de la vraie mémoire séquentielle du LSTM.",
      "Boîte noire : ni importance des variables, ni garantie de stabilité numérique sur de très petits échantillons."),
    params = list(
      .p("hidden_size", "Taille de l'état caché", "int", 16, 4, 128),
      .p("epochs", "Itérations d'entraînement", "int", 60, 5, 300),
      .p("lr", "Taux d'apprentissage", "number", 0.01, 0.0005, 0.1, 0.0005, advanced = TRUE)),
    presets = list(
      rapide    = list(hidden_size = 8,  epochs = 20),
      equilibre = list(hidden_size = 16, epochs = 60),
      precis    = list(hidden_size = 32, epochs = 150)),
    notes_fr = "Hochreiter & Schmidhuber (1997). Optionnel : nécessite le paquet R « torch » (poids lourd), absent par défaut.")
)

#' Retrouve une entrée du registre ML par id (NULL si absente).
ml_registry_find <- function(id) {
  for (m in ML_MODEL_REGISTRY) if (identical(m$id, id)) return(m)
  NULL
}

#' Registre PUBLIC (sérialisable) : métadonnée + disponibilité + préréglages,
#' groupés sous un unique module "ml" (pas de navbar ici, page à 4 blocs).
ml_registry_public <- function() {
  entries <- lapply(ML_MODEL_REGISTRY, function(m0) {
    m <- ml_model_localize(m0)
    av <- model_availability(m)
    preset_list <- lapply(names(m$presets), function(pid) {
      list(id = pid, label_fr = ml_preset_label(pid), values = m$presets[[pid]])
    })
    c(m[c("id", "label_fr", "engine", "hypotheses_fr", "limits_fr", "params", "notes_fr")],
      list(available = av$available, unavailable_reason_fr = av$unavailable_reason_fr,
           requires_pkgs = as.list(m$requires_pkgs %||% character(0)),
           presets = preset_list))
  })
  list(models = entries, n_models = length(entries),
       n_available = sum(vapply(entries, function(e) isTRUE(e$available), logical(1))))
}
