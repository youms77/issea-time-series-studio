# ==============================================================================
# ISSEA Time Series Studio — Catalogue i18n : module Prévision & Comparaison (T4)
# ------------------------------------------------------------------------------
# Complète MSG (backend/R/i18n.R). Couvre backend/R/forecast_helpers.R,
# backend/R/forecast_plots.R et backend/R/routes/forecast.R.
#
# ATTENTION, collision `tr` : forecast_helpers.R utilise `tr` PARTOUT comme nom
# de variable locale (la transformation de l'étape 3, `sp$transform[[s]]`). Une
# variable locale `tr` masque la fonction globale tr() sur tout le corps de la
# fonction : dans ce fichier, TOUJOURS appeler tr_().
# ==============================================================================

# ---- Garde commune ------------------------------------------------------------

MSG$fc_session_expired <- list(
  fr = "Session introuvable ou expirée. Importez de nouveau vos données.",
  en = "Session not found or expired. Import your data again."
)
MSG$fc_no_prepared <- list(
  fr = "Aucune série préparée : terminez d'abord la Préparation puis la Stationnarisation avant la prévision.",
  en = "No prepared series: complete Preparation and then Stationarization before forecasting."
)

# ---- Détails de méthode, par famille -----------------------------------------

MSG$fc_plan_missing <- list(
  fr = "Le plan de mise en stationnarité de « %s » est introuvable : repassez par la Stationnarisation.",
  en = "The stationarization plan for “%s” cannot be found: go back through Stationarization."
)
MSG$fc_detail_arima_sim <- list(
  fr = paste0("Simulation (%d trajectoires) sur la série stationnarisée (étape 4, méthode « %s »), ",
              "ré-intégration/dé-tendance déterministe par trajectoire, puis inversion de la ",
              "transformation « %s » (étape 3)."),
  en = paste0("Simulation (%d paths) on the stationarized series (step 4, method “%s”), deterministic ",
              "re-integration/de-trending path by path, then inversion of the “%s” transformation (step 3).")
)
MSG$fc_detail_arima_direct <- list(
  fr = paste0("Prévision directe (forecast::forecast) : la différenciation d/D est interne au modèle ; ",
              "inversion de la transformation « %s » (étape 3) pour revenir à l'échelle d'origine."),
  en = paste0("Direct forecast (forecast::forecast): the d/D differencing is internal to the model; ",
              "inversion of the “%s” transformation (step 3) to return to the original scale.")
)
MSG$fc_dropped_dummies <- list(
  fr = "%d indicatrice(s) hors fenêtre écartée(s) pour la prévision.",
  en = "%d out-of-window dummy variable(s) dropped for the forecast."
)
MSG$fc_detail_regdummies <- list(
  fr = "Prévision de la régression MCO (tendance degré %d%s) ; intervalles de PRÉVISION ; inversion de la transformation « %s ».",
  en = "OLS regression forecast (trend of degree %d%s); PREDICTION intervals; inversion of the “%s” transformation."
)
MSG$fc_regdummies_seasonal <- list(fr = " + saisonnier", en = " + seasonal")
MSG$fc_detail_ets <- list(
  fr = "Prévision native du lissage exponentiel (forecast::forecast) ; inversion de la transformation « %s ».",
  en = "Native exponential-smoothing forecast (forecast::forecast); inversion of the “%s” transformation."
)
MSG$fc_detail_prophet <- list(
  fr = paste0("Prévision Prophet sur les dates du test ; intervalle à 95 %% natif (simulation a posteriori), ",
              "80 %% déduit par mise à l'échelle gaussienne ; inversion de la transformation « %s »."),
  en = paste0("Prophet forecast on the test dates; native 95%% interval (posterior simulation), 80%% derived ",
              "by Gaussian rescaling; inversion of the “%s” transformation.")
)
MSG$fc_detail_garch <- list(
  fr = paste0("Rendements (%s) cumulés depuis la dernière valeur connue, intervalles de NIVEAU par ",
              "approximation gaussienne cumulative ; inversion de la transformation « %s » (étape 3)."),
  en = paste0("Returns (%s) cumulated from the last known value, LEVEL intervals by cumulative Gaussian ",
              "approximation; inversion of the “%s” transformation (step 3).")
)
MSG$fc_returns_logdiff <- list(fr = "log-différences", en = "log-differences")
MSG$fc_returns_diff <- list(fr = "différences", en = "differences")
MSG$fc_warn_garch_levels <- list(
  fr = paste0("Intervalles de niveau approximatifs (pas de forme close pour la somme de rendements GARCH) ; ",
              "la volatilité (sigma) est en revanche le résultat natif et exact du modèle."),
  en = paste0("Approximate level intervals (no closed form for the sum of GARCH returns); the volatility ",
              "(sigma), on the other hand, is the model's native and exact output.")
)
MSG$fc_var_failed <- list(fr = "La prévision du VAR a échoué.", en = "The VAR forecast failed.")
MSG$fc_detail_var <- list(
  fr = "Prévision jointe du VAR(%s)%s ; inversion par série (différenciation puis transformation de l'étape 3).",
  en = "Joint VAR(%s) forecast%s; inversion series by series (differencing then the step-3 transformation)."
)
MSG$fc_var_reintegration <- list(fr = ", ré-intégration (d=%d)", en = ", re-integration (d=%d)")
MSG$fc_warn_var_unstable <- list(
  fr = "Le VAR estimé est instable (racine ≥ 1) : les prévisions à cet horizon peuvent diverger et sont peu fiables.",
  en = "The estimated VAR is unstable (root ≥ 1): forecasts at this horizon may diverge and are unreliable."
)
MSG$fc_warn_scenario <- list(
  fr = "Scénario appliqué par substitution simple (les autres équations ne sont pas ré-estimées conditionnellement).",
  en = "Scenario applied by plain substitution (the other equations are not re-estimated conditionally)."
)
MSG$fc_vecm_rebuild_failed <- list(
  fr = "La reconstruction VAR du VECM a échoué : %s",
  en = "Rebuilding the VAR from the VECM failed: %s"
)
MSG$fc_vecm_failed <- list(fr = "La prévision du VECM a échoué.", en = "The VECM forecast failed.")
MSG$fc_detail_vecm <- list(
  fr = paste0("VAR de niveau reconstruit du VECM (vars::vec2var, rang r=%d) ; prévision jointe directement ",
              "au niveau ; inversion de la transformation par série."),
  en = paste0("Level VAR rebuilt from the VECM (vars::vec2var, rank r=%d); joint forecast directly in level; ",
              "inversion of the transformation series by series.")
)
MSG$fc_detail_ardl <- list(
  fr = "Reconstruction récursive manuelle à partir des coefficients ECM ; régresseur(s) %s ; inversion de la transformation « %s ».",
  en = "Manual recursive reconstruction from the ECM coefficients; regressor(s) %s; inversion of the “%s” transformation."
)
MSG$fc_ardl_reg_scenario <- list(fr = "fixé(s) par le scénario", en = "set by the scenario")
MSG$fc_ardl_reg_frozen <- list(fr = "gelé(s) à la dernière valeur connue", en = "frozen at the last known value")
MSG$fc_warn_ardl_nointerval <- list(
  fr = "Pas d'intervalle de prévision pour ce modèle (forme ECM à retards distribués) : lecture du point central uniquement.",
  en = "No forecast interval for this model (distributed-lag ECM form): read the central point only."
)
MSG$fc_detail_markov <- list(
  fr = paste0("Simulation markovienne (%d trajectoires, %d régimes, matrice de transition estimée), ",
              "ré-intégration/dé-tendance et inversion de la transformation « %s »."),
  en = paste0("Markov simulation (%d paths, %d regimes, estimated transition matrix), re-integration/de-trending ",
              "and inversion of the “%s” transformation.")
)
MSG$fc_statespace_failed <- list(
  fr = "La prévision du modèle espace-état a échoué (KFAS).",
  en = "The state-space model forecast failed (KFAS)."
)
MSG$fc_detail_statespace <- list(
  fr = paste0("Prévision par filtre de Kalman (KFAS::predict, les composantes niveau/tendance/saison sont ",
              "prolongées nativement) ; inversion de la transformation « %s »."),
  en = paste0("Kalman-filter forecast (KFAS::predict, the level/trend/season components are extended natively); ",
              "inversion of the “%s” transformation.")
)
MSG$fc_detail_ml <- list(
  fr = paste0("Prévision récursive (ré-utilise la ligne de features de l'étape 6) sur %d pas ; intervalles ",
              "empiriques (écart-type des erreurs de la validation glissante par horizon%s) ; inversion de la ",
              "transformation « %s »."),
  en = paste0("Recursive forecast (reuses the step-6 feature row) over %d steps; empirical intervals (standard ",
              "deviation of the rolling-validation errors by horizon%s); inversion of the “%s” transformation.")
)
MSG$fc_ml_extrapolated <- list(fr = ", extrapolés au-delà de h=%d", en = ", extrapolated beyond h=%d")
MSG$fc_warn_ml_nocv <- list(
  fr = "Aucune validation glissante disponible pour ce run : intervalles non calculables.",
  en = "No rolling validation available for this run: intervals cannot be computed."
)
MSG$fc_note_ml <- list(
  fr = "Prévision Machine Learning : intervalles empiriques (pas de formule analytique native), à interpréter avec prudence.",
  en = "Machine Learning forecast: empirical intervals (no native analytical formula), to be read with caution."
)

# ---- Dispatcher ---------------------------------------------------------------

MSG$fc_moving_average_no_forecast <- list(
  fr = paste0("La moyenne mobile est un lissage descriptif (repère de tendance-cycle) : elle n'a pas de ",
              "mécanisme prédictif. Choisissez un autre modèle pour la prévision."),
  en = paste0("The moving average is a descriptive smoother (a trend-cycle marker): it has no predictive ",
              "mechanism. Choose another model to forecast.")
)
MSG$fc_no_procedure <- list(
  fr = "Aucune procédure de prévision n'est associée à « %s » sur ce serveur : ce modèle ne peut pas entrer dans la comparaison.",
  en = "No forecasting procedure is attached to “%s” on this server: this model cannot enter the comparison."
)
MSG$fc_dispatch_failed <- list(
  fr = "La prévision a échoué pour ce modèle : %s",
  en = "The forecast failed for this model: %s"
)

# ---- Références naïves --------------------------------------------------------

MSG$fc_baseline_naive <- list(fr = "Naïve (dernière valeur observée)", en = "Naive (last observed value)")
MSG$fc_baseline_snaive <- list(fr = "Naïve saisonnière", en = "Seasonal naive")
MSG$fc_baseline_detail <- list(
  fr = "Repère : calculé directement sur l'échelle d'origine (rien à inverser).",
  en = "Baseline: computed directly on the original scale (nothing to invert)."
)

# ---- Diebold-Mariano ----------------------------------------------------------

MSG$fc_dm_name <- list(fr = "Diebold-Mariano : %s vs %s", en = "Diebold-Mariano: %s vs %s")
MSG$fc_dm_h0 <- list(
  fr = "Les deux modèles ont la même précision de prévision espérée (perte quadratique égale).",
  en = "The two models have the same expected forecast accuracy (equal squared loss)."
)
MSG$fc_dm_h1 <- list(fr = "Les précisions diffèrent.", en = "The accuracies differ.")
MSG$fc_dm_reject <- list(
  fr = "Les précisions de « %s » et « %s » diffèrent significativement (p = %s).",
  en = "The accuracies of “%s” and “%s” differ significantly (p = %s)."
)
MSG$fc_dm_no_reject <- list(
  fr = paste0("Aucune différence significative de précision entre « %s » et « %s » (p = %s) : l'écart de RMSE ",
              "observé peut être du bruit d'échantillonnage."),
  en = paste0("No significant difference in accuracy between “%s” and “%s” (p = %s): the observed RMSE gap may ",
              "be sampling noise.")
)

# ---- Recommandations (improve-hints) ------------------------------------------

MSG$fc_hints_none <- list(fr = "Aucun modèle évalué à comparer.", en = "No evaluated model to compare.")
MSG$fc_hints_baselines_only <- list(
  fr = "Seules les références naïves sont disponibles.",
  en = "Only the naive baselines are available."
)
MSG$fc_hint_no_beat_naive <- list(
  fr = paste0("Aucun modèle ne bat la meilleure référence naïve : la série est proche d'une marche aléatoire ",
              "à cet horizon : sa prévisibilité est intrinsèquement faible. Ce n'est pas un échec de ",
              "modélisation, mais une information honnête sur la série elle-même."),
  en = paste0("No model beats the best naive baseline: the series is close to a random walk at this horizon, ",
              "so its predictability is intrinsically low. That is not a modelling failure but an honest ",
              "piece of information about the series itself.")
)
MSG$fc_hint_ml_ahead <- list(
  fr = paste0("Le Machine Learning devance l'économétrie ici : vérifiez la spécification de la saisonnalité ",
              "(ordres P/Q), envisagez davantage de retards, des non-linéarités (Markov-Switching) ou des ",
              "variables explicatives (xreg) côté économétrique avant de conclure trop vite à sa supériorité."),
  en = paste0("Machine Learning is ahead of econometrics here: check the seasonality specification (P/Q orders), ",
              "consider more lags, non-linearities (Markov-Switching) or explanatory variables (xreg) on the ",
              "econometric side before concluding too quickly that it is superior.")
)
MSG$fc_hint_econ_ahead <- list(
  fr = paste0("L'économétrie devance le Machine Learning ici : cohérent avec un échantillon court, car les ",
              "modèles ML ont besoin de plus de données pour exploiter leur flexibilité sans sur-ajuster."),
  en = paste0("Econometrics is ahead of Machine Learning here: consistent with a short sample, since ML models ",
              "need more data to exploit their flexibility without overfitting.")
)
MSG$fc_hints_headline <- list(
  fr = "Meilleur modèle : %s (%s = %s).",
  en = "Best model: %s (%s = %s)."
)
MSG$fc_hint_nothing_to_adjust <- list(
  fr = "Le classement ne suggère pas d'ajustement particulier : les résultats sont cohérents avec les hypothèses des modèles en tête.",
  en = "The ranking suggests no particular adjustment: the results are consistent with the assumptions of the leading models."
)

# ---- Graphiques ---------------------------------------------------------------

MSG$fc_plot_observed_test <- list(fr = "Observé (test)", en = "Observed (test)")
MSG$fc_plot_sigma_axis <- list(
  fr = "σ (écart-type conditionnel prévu)",
  en = "σ (forecast conditional standard deviation)"
)

# ---- Routeur ------------------------------------------------------------------

MSG$fc_nothing_to_replot_eval <- list(
  fr = "Rien à redessiner : aucune évaluation en mémoire.",
  en = "Nothing to redraw: no evaluation in memory."
)
MSG$fc_nothing_to_replot_future <- list(
  fr = "Rien à redessiner : aucune prévision en mémoire pour ce modèle.",
  en = "Nothing to redraw: no forecast in memory for this model."
)
MSG$fc_select_one_model <- list(
  fr = "Sélectionnez au moins un modèle à évaluer.",
  en = "Select at least one model to evaluate."
)
MSG$fc_no_test_reserved <- list(
  fr = paste0("Aucun test n'a été réservé à l'import : la comparaison honnête sur le test est impossible. ",
              "Repli proposé : comparez les modèles ML par leur validation glissante (étape 6) et les modèles ",
              "économétriques par AIC/BIC (étape 5) ; ce ne sont pas des métriques comparables entre familles, ",
              "à interpréter avec prudence."),
  en = paste0("No test set was held out at import time: an honest comparison on the test set is impossible. ",
              "Suggested fallback: compare the ML models through their rolling validation (step 6) and the ",
              "econometric models through AIC/BIC (step 5); these are not metrics comparable across families, ",
              "so read them with caution.")
)
MSG$fc_no_test_fallback_note <- list(
  fr = "Repli honnête : pas de comparaison sur le test.",
  en = "Honest fallback: no comparison on a test set."
)
MSG$fc_test_misaligned <- list(
  fr = paste0("Le nombre d'observations préparées ne correspond plus au train + test réservé (la Préparation ",
              "a peut-être changé la fréquence, ex. agrégation de calendrier) : le test n'est plus aligné. ",
              "Vérifiez la Préparation ou réservez un nouveau test à l'import."),
  en = paste0("The number of prepared observations no longer matches train + held-out test (Preparation may ",
              "have changed the frequency, e.g. calendar aggregation): the test set is no longer aligned. ",
              "Check Preparation, or hold out a new test set at import time.")
)
MSG$fc_models_not_found <- list(
  fr = "Modèle(s) introuvable(s) (expiré ou run_id invalide) : %s.",
  en = "Model(s) not found (expired or invalid run_id): %s."
)
MSG$fc_forecast_failure <- list(fr = "Échec de prévision.", en = "Forecast failure.")
MSG$fc_none_evaluable <- list(
  fr = "Aucun des modèles sélectionnés n'a pu être évalué.",
  en = "None of the selected models could be evaluated."
)
MSG$fc_log_evaluation <- list(
  fr = "Évaluation sur le test (%d observation(s)) : %d modèle(s) figé(s), meilleur = %s (%s = %s).",
  en = "Evaluation on the test set (%d observation(s)): %d model(s) frozen, best = %s (%s = %s)."
)
MSG$fc_run_not_found <- list(
  fr = "Modèle introuvable : il a peut-être expiré (session de 4 h) ou le run_id est invalide.",
  en = "Model not found: it may have expired (4-hour session) or the run_id is invalid."
)
MSG$fc_evaluate_first <- list(
  fr = paste0("Un test a été réservé à l'import : évaluez d'abord ce modèle sur le test (« Évaluer sur le jeu ",
              "de test ») avant de prévoir le futur : on ne prévoit pas un modèle qui n'a pas encore fait ",
              "ses preuves."),
  en = paste0("A test set was held out at import time: evaluate this model on the test set first (“Evaluate on ",
              "the test set”) before forecasting the future; one does not forecast with a model that has not ",
              "yet proved itself.")
)
MSG$fc_future_failed <- list(fr = "La prévision a échoué.", en = "The forecast failed.")
MSG$fc_log_future <- list(
  fr = "Prévision future : %s sur %d pas (%s).",
  en = "Future forecast: %s over %d steps (%s)."
)
MSG$fc_log_no_test_existed <- list(fr = "aucun test n'existait", en = "no test set existed")
MSG$fc_log_frozen_model <- list(fr = "modèle figé", en = "frozen model")
MSG$fc_no_evaluation <- list(
  fr = "Aucune évaluation sur le test disponible : évaluez d'abord des modèles.",
  en = "No test-set evaluation available: evaluate some models first."
)
MSG$fc_test_unavailable <- list(
  fr = "Le test réservé n'est plus disponible ou alignable.",
  en = "The held-out test set is no longer available or alignable."
)
