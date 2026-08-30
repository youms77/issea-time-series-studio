# ==============================================================================
# ISSEA Time Series Studio — Catalogue i18n : module Machine Learning (T4)
# ------------------------------------------------------------------------------
# Complète MSG (backend/R/i18n.R). Couvre backend/R/ml_helpers.R,
# backend/R/ml_plots.R, backend/R/ml_registry.R et backend/R/routes/ml.R.
#
# Comme en Économétrie, DEUX mécaniques :
#   1. MSG$cle <- list(fr, en) + tr_() pour les messages produits à la volée ;
#   2. ML_MODEL_EN : surcouche anglaise du registre. ML_MODEL_REGISTRY est une
#      constante évaluée au source() du fichier, donc AVANT toute requête : un
#      tr_() à l'intérieur figerait la langue au démarrage du serveur. Le
#      registre reste la source FRANÇAISE, ml_registry_public() applique la
#      surcouche à chaque requête. Un modèle sans entrée ML_MODEL_EN reste en
#      français : dégradation visible, jamais une erreur.
# ==============================================================================

# ---- Garde commune / routeur --------------------------------------------------

MSG$ml_session_expired <- list(
  fr = "Session introuvable ou expirée. Importez de nouveau vos données.",
  en = "Session not found or expired. Import your data again."
)
MSG$ml_no_prepared <- list(
  fr = "Aucune série préparée : terminez d'abord la Préparation puis la Stationnarisation avant le Machine Learning.",
  en = "No prepared series: complete Preparation and then Stationarization before Machine Learning."
)
MSG$ml_bad_series <- list(fr = "Série invalide ou absente.", en = "Invalid or missing series.")
MSG$ml_unknown_model <- list(fr = "Modèle ML inconnu.", en = "Unknown ML model.")
MSG$ml_nothing_to_replot <- list(
  fr = "Rien à redessiner : ce modèle entraîné n'est plus en mémoire.",
  en = "Nothing to redraw: this trained model is no longer in memory."
)
MSG$ml_run_not_found <- list(
  fr = "Modèle ML introuvable : il a peut-être expiré (session de 4 h) ou le run_id est invalide. Réentraînez le modèle.",
  en = "ML model not found: it may have expired (4-hour session) or the run_id is invalid. Train the model again."
)

# ---- Préréglages --------------------------------------------------------------

MSG$ml_preset_rapide <- list(fr = "Rapide", en = "Fast")
MSG$ml_preset_equilibre <- list(fr = "Équilibré", en = "Balanced")
MSG$ml_preset_precis <- list(fr = "Précis", en = "Accurate")

# ---- Matrice de features ------------------------------------------------------

MSG$ml_features_too_short <- list(
  fr = "Pas assez d'historique pour construire ne serait-ce qu'une ligne de features avec cette configuration (réduisez les retards ou la fenêtre glissante).",
  en = "Not enough history to build even one feature row with this configuration (reduce the lags or the rolling window)."
)
MSG$ml_feat_lag <- list(
  fr = "Retard %d : valeur de la série %d période(s) avant (strictement passée).",
  en = "Lag %d: value of the series %d period(s) earlier (strictly past)."
)
MSG$ml_feat_seasonal_lag <- list(
  fr = "Retard saisonnier : valeur de la série %d période(s) avant (un cycle complet).",
  en = "Seasonal lag: value of the series %d period(s) earlier (one full cycle)."
)
MSG$ml_feat_roll_mean <- list(
  fr = "Moyenne mobile des %d valeurs passées (fenêtre glissante, exclut la valeur courante).",
  en = "Rolling mean of the %d past values (rolling window, excludes the current value)."
)
MSG$ml_feat_roll_sd <- list(
  fr = "Écart-type mobile des %d valeurs passées.",
  en = "Rolling standard deviation of the %d past values."
)
MSG$ml_feat_cal_sin <- list(
  fr = "Position dans le cycle saisonnier : encodage cyclique (sinus).",
  en = "Position in the seasonal cycle: cyclical encoding (sine)."
)
MSG$ml_feat_cal_cos <- list(
  fr = "Position dans le cycle saisonnier : encodage cyclique (cosinus).",
  en = "Position in the seasonal cycle: cyclical encoding (cosine)."
)
MSG$ml_feat_trend <- list(
  fr = "Indice temporel (tendance) : rang de l'observation dans le train.",
  en = "Time index (trend): rank of the observation in the training set."
)
MSG$ml_feat_other_lag <- list(
  fr = "Retard 1 de « %s » (prédicteur exogène, retardé pour rester causal).",
  en = "Lag 1 of “%s” (exogenous predictor, lagged to stay causal)."
)
MSG$ml_feat_dummy <- list(
  fr = "Indicatrice de rupture/atypique confirmée (mémoire d'analyse).",
  en = "Dummy for a confirmed break/outlier (analysis memory)."
)

# ---- Validation à origine glissante -------------------------------------------

MSG$ml_cv_too_few_rows <- list(
  fr = "Pas assez d'observations après construction des features pour une validation croisée fiable. Réduisez les retards ou la fenêtre glissante.",
  en = "Not enough observations after building the features for a reliable cross-validation. Reduce the lags or the rolling window."
)
MSG$ml_cv_no_origin <- list(
  fr = paste0("Pas assez d'observations pour au moins une origine de validation avec cet horizon ",
              "(h = %d) : %d ligne(s) de features, fenêtre initiale %d. Réduisez l'horizon, les ",
              "retards ou la fenêtre glissante."),
  en = paste0("Not enough observations for even one validation origin at this horizon (h = %d): ",
              "%d feature row(s), initial window %d. Reduce the horizon, the lags or the rolling window.")
)
MSG$ml_cv_fit_failed <- list(
  fr = "L'entraînement a échoué à l'origine %s : %s",
  en = "Training failed at origin %s: %s"
)
MSG$ml_final_fit_failed <- list(
  fr = "L'entraînement final (sur tout le train) a échoué : %s",
  en = "The final training (on the whole training set) failed: %s"
)

# ---- Spécification affichée ---------------------------------------------------

MSG$ml_spec_xgboost <- list(
  fr = "%s : %s arbres, profondeur %s, η=%s (%d variables)",
  en = "%s: %s trees, depth %s, η=%s (%d variables)"
)
MSG$ml_spec_lightgbm <- list(
  fr = "%s : %s arbres, %s feuilles, taux %s (%d variables)",
  en = "%s: %s trees, %s leaves, rate %s (%d variables)"
)
MSG$ml_spec_random_forest <- list(
  fr = "%s : %s arbres (%d variables)",
  en = "%s: %s trees (%d variables)"
)
MSG$ml_spec_lstm <- list(
  fr = "%s : état caché %s, %s itérations (%d variables en entrée)",
  en = "%s: hidden state %s, %s iterations (%d input variables)"
)

# ---- Diagnostics --------------------------------------------------------------

MSG$ml_lb_label <- list(
  fr = "Ljung-Box sur les erreurs à un pas",
  en = "Ljung-Box on the one-step errors"
)
MSG$ml_lb_h0 <- list(
  fr = "Les erreurs de prévision à un pas ne sont pas autocorrélées.",
  en = "The one-step forecast errors are not autocorrelated."
)
MSG$ml_lb_h1 <- list(
  fr = "Les erreurs de prévision à un pas sont autocorrélées.",
  en = "The one-step forecast errors are autocorrelated."
)
MSG$ml_lb_reject <- list(
  fr = "Autocorrélation résiduelle détectée : une structure temporelle reste non captée ; augmentez les retards ou la fenêtre glissante.",
  en = "Residual autocorrelation detected: some time structure remains uncaptured; increase the lags or the rolling window."
)
MSG$ml_lb_ok <- list(
  fr = "Pas d'autocorrélation résiduelle notable sur les erreurs à un pas.",
  en = "No notable residual autocorrelation on the one-step errors."
)
MSG$ml_degradation_yes <- list(
  fr = paste0("L'erreur par origine s'aggrave sur la seconde moitié de la période de validation : ",
              "le modèle se dégrade dans le temps (dérive possible, ou tendance qui s'éloigne du ",
              "domaine observé)."),
  en = paste0("The error by origin worsens over the second half of the validation period: the model ",
              "degrades over time (possible drift, or a trend moving away from the observed range).")
)
MSG$ml_degradation_no <- list(
  fr = "L'erreur par origine ne montre pas de dégradation nette dans le temps.",
  en = "The error by origin shows no clear degradation over time."
)

# ---- Journal des décisions ----------------------------------------------------

MSG$ml_log_train <- list(
  fr = paste0("Modèle ML entraîné : %s sur %s (validation glissante, %d origine(s), h=%d), ",
              "RMSE %s vs naïve saisonnière %s (%s la naïve saisonnière)."),
  en = paste0("ML model trained: %s on %s (rolling validation, %d origin(s), h=%d), ",
              "RMSE %s vs seasonal naive %s (%s the seasonal naive).")
)
MSG$ml_log_beats <- list(fr = "bat", en = "beats")
MSG$ml_log_not_beats <- list(fr = "ne bat pas", en = "does not beat")
MSG$ml_log_diagnostics <- list(
  fr = "Diagnostics ML de « %s » : %s",
  en = "ML diagnostics for “%s”: %s"
)
MSG$ml_log_degraded <- list(
  fr = "dégradation dans le temps observée",
  en = "degradation over time observed"
)
MSG$ml_log_not_degraded <- list(fr = "pas de dégradation nette", en = "no clear degradation")

# ---- Axes des graphiques ------------------------------------------------------

MSG$ml_axis_origin <- list(fr = "Origine", en = "Origin")
MSG$ml_axis_rmse_origin <- list(fr = "RMSE (fenêtre de l'origine)", en = "RMSE (window of the origin)")
MSG$ml_axis_observed_h1 <- list(fr = "Observé (h = 1)", en = "Observed (h = 1)")
MSG$ml_axis_pred_h1 <- list(fr = "Prédit (h = 1)", en = "Predicted (h = 1)")

# ==============================================================================
# SURCOUCHE ANGLAISE DU REGISTRE ML
# ------------------------------------------------------------------------------
# Une entrée par modèle, sous son id. Champs (tous facultatifs) :
#   label   : le nom affiché
#   hyp     : vecteur des hypothèses (même longueur que hypotheses_fr)
#   limits  : vecteur des limites (même longueur que limits_fr)
#   notes   : la note libre
#   params  : list(<nom du paramètre> = list(label=, help=))
# ==============================================================================

.ML_EXTRAPOLATION_WARNING_EN <- paste(
  "DOES NOT EXTRAPOLATE a trend beyond the observed range: a tree predicts the",
  "mean of a leaf, always bounded by the values seen during training. On a",
  "strongly trending series this is a real trap, to be watched on the",
  "forecasts-by-origin chart.")

ML_MODEL_EN <- list()

ML_MODEL_EN$xgboost <- list(
  label = "XGBoost (gradient boosting)",
  hyp = c("Potentially non-linear features to target relationship, with interactions between variables, without specifying them a priori.",
          "Assumes strictly CAUSAL features (no information from the future may leak into a lag or a moving average)."),
  limits = c(.ML_EXTRAPOLATION_WARNING_EN,
             "Less interpretable than an econometric model: variable importance measures predictive usefulness, not a causal effect."),
  notes = "Gradient boosting (Chen & Guestrin, 2016). Robust, handles residual missing values natively.",
  params = list(
    nrounds = list(label = "Number of trees", help = "Number of boosting iterations."),
    max_depth = list(label = "Max. depth"),
    eta = list(label = "Learning rate (η)"),
    subsample = list(label = "Row subsampling"),
    colsample_bytree = list(label = "Variable subsampling"),
    min_child_weight = list(label = "Min. weight per leaf"))
)

ML_MODEL_EN$lightgbm <- list(
  label = "LightGBM (histogram-based boosting)",
  hyp = c("Same assumptions as XGBoost: non-linear relationship, causal features.",
          "Grows its trees leaf-wise (rather than level-wise): faster on large datasets, more prone to overfitting on small ones."),
  limits = c(.ML_EXTRAPOLATION_WARNING_EN,
             "On short series (a few dozen points), prefer few leaves and a low learning rate."),
  notes = "Histogram-based gradient boosting (Ke et al., 2017), designed for speed on large data.",
  params = list(
    num_iterations = list(label = "Number of trees"),
    num_leaves = list(label = "Leaves per tree"),
    learning_rate = list(label = "Learning rate"),
    feature_fraction = list(label = "Fraction of variables/tree"),
    bagging_fraction = list(label = "Fraction of rows/iteration"),
    min_data_in_leaf = list(label = "Min. observations per leaf"))
)

ML_MODEL_EN$random_forest <- list(
  label = "Random forest (ranger)",
  hyp = c("Average of trees decorrelated by random draws of observations (bagging) and of variables at each split.",
          "Assumes, like the other ensemble models, causal features."),
  limits = c(.ML_EXTRAPOLATION_WARNING_EN,
             "Bagging SMOOTHS the forecasts even more than a single tree: trend extrapolation is therefore MORE limited than in boosting."),
  notes = "Random forest (Breiman, 2001). Permutation importance: loss of predictive quality when a variable is shuffled.",
  params = list(
    num_trees = list(label = "Number of trees"),
    mtry = list(label = "Variables drawn per split (0 = auto sqrt(p))"),
    min_node_size = list(label = "Min. leaf size"),
    max_depth = list(label = "Max. depth (0 = unlimited)"))
)

ML_MODEL_EN$lstm <- list(
  label = "LSTM (recurrent network, optional)",
  hyp = c("Sequential memory: in principle learns temporal dependencies without hard-coding them (lags, seasonality).",
          "Requires more observations than tree models to generalize properly."),
  limits = c("Implemented here on the SAME table of lagged features as the other models (a single-step sequence), to keep the comparison homogeneous, at the cost of the LSTM's true sequential memory.",
             "Black box: neither variable importance nor a guarantee of numerical stability on very small samples."),
  notes = "Hochreiter & Schmidhuber (1997). Optional: requires the R package “torch” (heavyweight), absent by default.",
  params = list(
    hidden_size = list(label = "Hidden state size"),
    epochs = list(label = "Training iterations"),
    lr = list(label = "Learning rate"))
)

#' Applique la surcouche anglaise à UNE entrée du registre ML. Miroir de
#' model_localize() (model_registry.R), avec en plus le champ `limits_fr`, propre
#' au registre ML : le garde-fou d'extrapolation y vit.
ml_model_localize <- function(m) {
  if (!identical(lang_get(), "en")) return(m)
  en <- ML_MODEL_EN[[m$id]]
  if (is.null(en)) return(m)
  if (!is.null(en$label)) m$label_fr <- en$label
  if (!is.null(en$notes)) m$notes_fr <- en$notes
  # Les vecteurs ne sont remplacés que s'ils ont la MÊME longueur : une
  # traduction incomplète ferait sinon disparaître une hypothèse ou une limite.
  if (!is.null(en$hyp) && length(en$hyp) == length(m$hypotheses_fr %||% character(0)))
    m$hypotheses_fr <- en$hyp
  if (!is.null(en$limits) && length(en$limits) == length(m$limits_fr %||% character(0)))
    m$limits_fr <- en$limits
  if (!is.null(en$params) && length(m$params) > 0) {
    m$params <- lapply(m$params, function(p) {
      tp <- en$params[[p$name]]
      if (is.null(tp)) return(p)
      if (!is.null(tp$label)) p$label_fr <- tp$label
      if (!is.null(tp$help)) p$help_fr <- tp$help
      p
    })
  }
  m
}

#' Libellé d'un préréglage (Rapide / Équilibré / Précis), résolu À CHAQUE appel.
#' Remplace la constante PRESET_LABELS_FR, figée au démarrage du serveur.
ml_preset_label <- function(pid) {
  key <- switch(pid,
    rapide = "ml_preset_rapide",
    equilibre = "ml_preset_equilibre",
    precis = "ml_preset_precis",
    NULL)
  if (is.null(key)) pid else tr_(key)
}
