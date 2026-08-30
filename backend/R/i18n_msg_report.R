# ==============================================================================
# ISSEA Time Series Studio — Catalogue i18n : étape 9, Rapport (T5)
# ------------------------------------------------------------------------------
# Complète MSG (backend/R/i18n.R). Couvre backend/R/report_model.R,
# report_render_{html,docx,pdf}.R et backend/R/routes/report.R.
#
# Le modèle de rapport nomme ses champs `*_fr` (title_fr, text_fr, caption_fr…) :
# ce sont des NOMS DE CHAMPS hérités de P9, pas une promesse de langue. Ils
# portent désormais le texte de la langue de la requête, et les trois rendus
# (HTML, docx, PDF) les recopient sans les regarder — traduire les valeurs à la
# construction traduit donc les trois formats d'un coup.
#
# ATTENTION, collision `tr` : report_model.R fait `tr <- explore_train(sid)`
# dans la section Données. Dans ce module, TOUJOURS appeler tr_().
# ==============================================================================

# ---- Titres des sections ------------------------------------------------------

MSG$rp_sec_donnees <- list(fr = "Données", en = "Data")
MSG$rp_sec_exploration <- list(fr = "Exploration", en = "Exploration")
MSG$rp_sec_preparation <- list(fr = "Préparation", en = "Preparation")
MSG$rp_sec_stationnarite <- list(
  fr = "Nature de la série et stationnarisation",
  en = "Nature of the series and stationarization"
)
MSG$rp_sec_modeles <- list(fr = "Modèles estimés", en = "Estimated models")
MSG$rp_sec_evaluation <- list(fr = "Évaluation et comparaison", en = "Evaluation and comparison")
MSG$rp_sec_prevision <- list(fr = "Prévision", en = "Forecast")
MSG$rp_sec_dynamique <- list(fr = "Analyse dynamique", en = "Dynamic analysis")
MSG$rp_sec_limites <- list(
  fr = "Limites et honnêteté méthodologique",
  en = "Limitations and methodological honesty"
)

# ---- Formats et repères communs ----------------------------------------------

MSG$rp_nd <- list(fr = "n.d.", en = "n/a")
MSG$rp_dash <- list(fr = "—", en = "—")
MSG$rp_kv_element <- list(fr = "Élément", en = "Item")
MSG$rp_kv_valeur <- list(fr = "Valeur", en = "Value")

# ---- 1. Données ---------------------------------------------------------------

MSG$rp_data_absent <- list(
  fr = "Aucune donnée n'a été importée : cette section reste vide.",
  en = "No data was imported: this section remains empty."
)
MSG$rp_data_test_reserved <- list(
  fr = "%s observation(s) réservée(s) à l'évaluation finale",
  en = "%s observation(s) held out for the final evaluation"
)
MSG$rp_data_test_none <- list(
  fr = "aucun jeu de test réservé",
  en = "no test set held out"
)
MSG$rp_data_intro <- list(
  fr = "L'analyse porte sur le jeu de données « %s », à fréquence %s, couvrant la période du %s au %s, soit %s observations et %s série(s).",
  en = "The analysis covers the “%s” dataset, at %s frequency, spanning %s to %s, that is %s observations and %s series."
)
MSG$rp_data_card <- list(
  fr = "Carte d'identité du jeu de données",
  en = "Dataset identity card"
)
MSG$rp_data_k_dataset <- list(fr = "Jeu de données", en = "Dataset")
MSG$rp_data_k_freq <- list(fr = "Fréquence", en = "Frequency")
MSG$rp_data_k_start <- list(fr = "Début", en = "Start")
MSG$rp_data_k_end <- list(fr = "Fin", en = "End")
MSG$rp_data_k_obs <- list(fr = "Observations", en = "Observations")
MSG$rp_data_k_series <- list(fr = "Séries", en = "Series")
MSG$rp_data_k_missing <- list(fr = "Valeurs manquantes", en = "Missing values")
MSG$rp_data_k_test <- list(fr = "Jeu de test", en = "Test set")
MSG$rp_data_series_tbl <- list(fr = "Séries retenues", en = "Selected series")
MSG$rp_data_col_label <- list(fr = "Libellé", en = "Label")
MSG$rp_data_col_id <- list(fr = "Identifiant", en = "Identifier")
MSG$rp_data_co_test_title <- list(
  fr = "Jeu de test réservé dès l'importation",
  en = "Test set held out from the import onwards"
)
MSG$rp_data_co_test_text <- list(
  fr = "Le découpage est temporel (les %s dernières observations), jamais aléatoire. Ce jeu est resté invisible jusqu'à l'étape d'évaluation : aucune métrique de test n'a pu influencer le choix des modèles.",
  en = "The split is chronological (the last %s observations), never random. This set stayed invisible until the evaluation step: no test metric could influence model selection."
)
MSG$rp_data_co_notest_title <- list(
  fr = "Aucun jeu de test réservé",
  en = "No test set held out"
)
MSG$rp_data_co_notest_text <- list(
  fr = "Faute de test réservé à l'importation, aucune évaluation hors échantillon n'est possible : les performances affichées, s'il y en a, portent sur les données d'estimation et sont donc optimistes.",
  en = "With no test set held out at import time, no out-of-sample evaluation is possible: any performance figures shown are computed on the estimation data and are therefore optimistic."
)
MSG$rp_data_note_train <- list(
  fr = "Train uniquement : les %d dernière(s) observation(s) sont réservées au test.",
  en = "Training part only: the last %d observation(s) are held out for the test."
)
MSG$rp_data_note_full <- list(
  fr = "Aucun jeu de test réservé : la totalité de la série est affichée.",
  en = "No test set held out: the entire series is shown."
)
MSG$rp_data_fig <- list(
  fr = "Série(s) importée(s), sur la partie d'estimation",
  en = "Imported series, over the estimation part"
)

# ---- 2. Exploration -----------------------------------------------------------

MSG$rp_expl_absent <- list(
  fr = "L'étape d'exploration n'a pas été parcourue : aucun diagnostic n'est disponible.",
  en = "The exploration step was not carried out: no diagnostic is available."
)
MSG$rp_expl_intro <- list(
  fr = "L'exploration observe et diagnostique sans rien modifier. Elle établit la nature de la série (variance, saisonnalité, structure de dépendance) et identifie des anomalies candidates, que les étapes suivantes trancheront.",
  en = "Exploration observes and diagnoses without changing anything. It establishes the nature of the series (variance, seasonality, dependence structure) and flags candidate anomalies, which the following steps will settle."
)
MSG$rp_expl_seas_na <- list(
  fr = "sans objet (série annuelle)",
  en = "not applicable (annual series)"
)
MSG$rp_expl_seas_untested <- list(fr = "non testée", en = "not tested")
MSG$rp_expl_seas_present <- list(fr = "présente", en = "present")
MSG$rp_expl_seas_absent <- list(fr = "non détectée", en = "not detected")
MSG$rp_expl_na_short <- list(fr = "sans objet", en = "not applicable")
MSG$rp_expl_transform_none <- list(fr = "aucune", en = "none")
MSG$rp_expl_tbl <- list(
  fr = "Diagnostics d'exploration, par série",
  en = "Exploration diagnostics, by series"
)
MSG$rp_expl_col_series <- list(fr = "Série", en = "Series")
MSG$rp_expl_col_transform <- list(fr = "Transformation recommandée", en = "Recommended transformation")
MSG$rp_expl_col_seas <- list(fr = "Saisonnalité", en = "Seasonality")
MSG$rp_expl_col_nature <- list(fr = "Nature", en = "Nature")
MSG$rp_expl_acf_head <- list(
  fr = "Lecture des corrélogrammes : %s",
  en = "Reading the correlograms: %s"
)
MSG$rp_expl_anom_head <- list(
  fr = "Anomalies candidates repérées",
  en = "Candidate anomalies flagged"
)
MSG$rp_expl_anom_text <- list(
  fr = "Le balayage a repéré %s atypique(s) candidat(s) et %s rupture(s) candidate(s). Ces éléments sont des CANDIDATS : ils n'ont pas de valeur de verdict à ce stade : l'étape de préparation les examine et l'étape de stationnarisation tranche le cas des ruptures.",
  en = "The scan flagged %s candidate outlier(s) and %s candidate break(s). These are CANDIDATES: they carry no verdict at this stage; the preparation step examines them and the stationarization step settles the breaks."
)

# ---- 3. Préparation -----------------------------------------------------------

MSG$rp_prep_absent <- list(
  fr = "L'étape de préparation n'a pas été finalisée : aucune correction n'a été figée.",
  en = "The preparation step was not finalized: no correction was locked in."
)
MSG$rp_prep_intro <- list(
  fr = "La préparation corrige ce qui doit l'être, dans un ordre méthodologique contraint : structure du calendrier, valeurs manquantes, stabilisation de la variance, atypiques, puis ruptures candidates. Elle travaille sur une copie de travail ; les données importées restent intactes.",
  en = "Preparation fixes what needs fixing, in a constrained methodological order: calendar structure, missing values, variance stabilization, outliers, then candidate breaks. It works on a working copy; the imported data stays untouched."
)
MSG$rp_prep_kv <- list(
  fr = "Ce que la préparation a fait",
  en = "What preparation did"
)
MSG$rp_prep_k_series <- list(fr = "Séries préparées", en = "Series prepared")
MSG$rp_prep_k_imput <- list(fr = "Imputations", en = "Imputations")
MSG$rp_prep_k_transf <- list(fr = "Transformations", en = "Transformations")
MSG$rp_prep_k_out <- list(fr = "Atypiques traités", en = "Outliers treated")
MSG$rp_prep_k_breaks <- list(fr = "Ruptures candidates", en = "Candidate breaks")
MSG$rp_prep_tbl_transf <- list(fr = "Transformations appliquées", en = "Transformations applied")
MSG$rp_prep_col_transform <- list(fr = "Transformation", en = "Transformation")
MSG$rp_prep_col_params <- list(fr = "Paramètres", en = "Parameters")
MSG$rp_prep_tbl_out <- list(
  fr = "Points atypiques détectés et traités",
  en = "Outliers detected and treated"
)
MSG$rp_prep_col_date <- list(fr = "Date", en = "Date")
MSG$rp_prep_col_type <- list(fr = "Type", en = "Type")
MSG$rp_prep_col_treatment <- list(fr = "Traitement", en = "Treatment")
MSG$rp_prep_tbl_breaks <- list(
  fr = "Ruptures candidates et verdict",
  en = "Candidate breaks and verdict"
)
MSG$rp_prep_col_verdict <- list(fr = "Verdict", en = "Verdict")
MSG$rp_prep_col_just <- list(fr = "Justification", en = "Rationale")
MSG$rp_prep_verdict_pending <- list(fr = "en attente", en = "pending")
MSG$rp_prep_breaks_note <- list(
  fr = "Le verdict d'une rupture est délibérément différé à l'étape de stationnarisation : une rupture non prise en compte peut faire conclure à tort à une racine unitaire (biais de Perron), et inversement une racine unitaire peut simuler une rupture fictive.",
  en = "The verdict on a break is deliberately deferred to the stationarization step: an unaccounted break can wrongly suggest a unit root (Perron's bias), and conversely a unit root can mimic a spurious break."
)

# ---- 4. Stationnarisation -----------------------------------------------------

MSG$rp_stat_absent <- list(
  fr = "L'étape de stationnarisation n'a pas été finalisée : aucun verdict de stationnarité n'a été posé.",
  en = "The stationarization step was not finalized: no stationarity verdict was reached."
)
MSG$rp_stat_intro <- list(
  fr = "Cette étape établit la NATURE de la série (tendance déterministe ou stochastique, saisonnalité déterministe ou stochastique) puis la met en conformité avec les hypothèses des modèles. Le verdict de racine unitaire suit une stratégie séquentielle, et tranche conjointement le cas des ruptures candidates.",
  en = "This step establishes the NATURE of the series (deterministic or stochastic trend, deterministic or stochastic seasonality) and then brings it in line with the models' assumptions. The unit-root verdict follows a sequential strategy and settles the candidate breaks along the way."
)
MSG$rp_stat_tbl <- list(
  fr = "Verdict et mise en stationnarité, par série",
  en = "Verdict and stationarization, by series"
)
MSG$rp_stat_col_trend <- list(fr = "Forme de tendance", en = "Trend form")
MSG$rp_stat_col_diff <- list(fr = "Différenciation", en = "Differencing")
MSG$rp_stat_col_orders <- list(fr = "Ordres identifiés", en = "Identified orders")
MSG$rp_stat_unitroot <- list(fr = "Racine unitaire : %s", en = "Unit root: %s")
MSG$rp_stat_seasonality <- list(fr = "Saisonnalité : %s", en = "Seasonality: %s")
MSG$rp_stat_assumed_title <- list(
  fr = "Stationnarité assumée, non démontrée",
  en = "Stationarity assumed, not demonstrated"
)
MSG$rp_stat_assumed_text <- list(
  fr = "Pour « %s », la stationnarité a été assumée par choix explicite plutôt qu'établie par les tests. Les résultats des modèles qui en dépendent doivent être lus avec cette réserve.",
  en = "For “%s”, stationarity was assumed by explicit choice rather than established by the tests. Results from the models that rely on it must be read with that caveat."
)
MSG$rp_stat_detail <- list(fr = "Détail : %s", en = "Detail: %s")

# ---- 5. Modèles estimés -------------------------------------------------------

MSG$rp_mod_absent <- list(
  fr = "Aucun modèle n'a été estimé : cette section reste vide.",
  en = "No model was estimated: this section remains empty."
)
MSG$rp_mod_hyp_ok <- list(fr = "Hypothèses satisfaites", en = "Assumptions satisfied")
MSG$rp_mod_hyp_warn <- list(fr = "Hypothèses avec réserves", en = "Assumptions with caveats")
MSG$rp_mod_hyp_bad <- list(fr = "Hypothèses violées", en = "Assumptions violated")
MSG$rp_mod_hyp_none <- list(fr = "Diagnostics non consultés", en = "Diagnostics not consulted")
MSG$rp_mod_intro <- list(
  fr = "%s modèle(s) ont été estimés. Les critères AIC et BIC sont calculés sur les données d'estimation : ils mesurent l'ajustement pénalisé, pas la capacité de prévision ; cette dernière est établie à la section « Évaluation et comparaison », sur le jeu de test réservé.",
  en = "%s model(s) were estimated. The AIC and BIC criteria are computed on the estimation data: they measure penalized fit, not forecasting ability; the latter is established in the “Evaluation and comparison” section, on the held-out test set."
)
MSG$rp_mod_tbl <- list(fr = "Modèles estimés", en = "Estimated models")
MSG$rp_mod_col_model <- list(fr = "Modèle", en = "Model")
MSG$rp_mod_col_spec <- list(fr = "Spécification", en = "Specification")
MSG$rp_mod_col_series <- list(fr = "Série(s)", en = "Series")
MSG$rp_mod_col_module <- list(fr = "Module", en = "Module")
MSG$rp_mod_col_diag <- list(fr = "Diagnostics", en = "Diagnostics")
MSG$rp_mod_obs <- list(fr = "Observé", en = "Observed")
MSG$rp_mod_fitted <- list(fr = "Ajusté", en = "Fitted")
MSG$rp_mod_fig <- list(
  fr = "Ajusté contre observé : %s",
  en = "Fitted against observed: %s"
)

# ---- 6. Évaluation & comparaison ---------------------------------------------

MSG$rp_eval_absent <- list(
  fr = "Le jeu de test n'a pas été ouvert : aucune évaluation hors échantillon n'a été réalisée. Les modèles n'ont donc pas été confrontés à des données qu'ils n'avaient jamais vues.",
  en = "The test set was never opened: no out-of-sample evaluation was carried out. The models were therefore never confronted with data they had not seen."
)
MSG$rp_eval_intro <- list(
  fr = "L'évaluation a été menée sur le jeu de test réservé à l'importation, resté invisible jusque-là. La métrique de classement retenue est %s. Cette action est irréversible : les modèles évalués ont été figés.",
  en = "The evaluation was run on the test set held out at import time, invisible until then. The ranking metric used is %s. This action is irreversible: the evaluated models were frozen."
)
MSG$rp_eval_kv <- list(fr = "Résultat de l'évaluation", en = "Evaluation outcome")
MSG$rp_eval_k_series <- list(fr = "Série principale", en = "Primary series")
MSG$rp_eval_k_metric <- list(fr = "Métrique de classement", en = "Ranking metric")
MSG$rp_eval_k_best <- list(fr = "Meilleur modèle", en = "Best model")
MSG$rp_eval_k_value <- list(fr = "Valeur de la métrique", en = "Metric value")
MSG$rp_eval_k_count <- list(fr = "Modèles évalués", en = "Models evaluated")
MSG$rp_eval_tbl <- list(fr = "Classement sur le jeu de test", en = "Ranking on the test set")
MSG$rp_eval_col_rank <- list(fr = "Rang", en = "Rank")
MSG$rp_eval_col_theil <- list(fr = "U de Theil", en = "Theil's U")
MSG$rp_eval_col_kind <- list(fr = "Nature", en = "Kind")
MSG$rp_eval_baseline <- list(fr = "Référence naïve", en = "Naive benchmark")
MSG$rp_eval_model <- list(fr = "Modèle", en = "Model")
MSG$rp_eval_theil_note <- list(
  fr = "Le U de Theil vaut 1 pour une marche aléatoire : en dessous de 1, le modèle fait mieux que la persistance naïve ; au-dessus, il fait moins bien. Les lignes « Référence naïve » ne sont pas des modèles estimés mais les repères que tout modèle doit battre pour justifier sa complexité.",
  en = "Theil's U equals 1 for a random walk: below 1 the model beats naive persistence; above 1 it does worse. The “Naive benchmark” rows are not estimated models but the yardsticks any model must beat to justify its complexity."
)
MSG$rp_eval_dm_head <- list(
  fr = "Les écarts sont-ils significatifs ?",
  en = "Are the gaps significant?"
)
MSG$rp_eval_dm_note <- list(
  fr = "Un écart de métrique n'est pas une preuve de supériorité : sur un test court, deux modèles peuvent être départagés par le hasard. Le test de Diebold-Mariano est ce qui permet de dire si l'écart observé tient.",
  en = "A gap in a metric is not proof of superiority: on a short test set, chance alone can separate two models. The Diebold-Mariano test is what tells whether the observed gap holds."
)

# ---- 7. Prévision -------------------------------------------------------------

MSG$rp_fc_absent <- list(
  fr = "Aucune prévision du futur n'a été produite et retenue : cette section reste vide.",
  en = "No forecast of the future was produced and kept: this section remains empty."
)
MSG$rp_fc_intro <- list(
  fr = "Prévision produite avec le modèle « %s », sur un horizon de %s période(s), ramenée à l'échelle d'origine des données.",
  en = "Forecast produced with the “%s” model, over a %s-period horizon, brought back to the original scale of the data."
)
MSG$rp_fc_tbl <- list(
  fr = "Valeurs prévues et intervalles",
  en = "Forecast values and intervals"
)
MSG$rp_fc_col_point <- list(fr = "Prévision", en = "Forecast")
MSG$rp_fc_col_lo80 <- list(fr = "Borne basse 80 %%", en = "Lower bound 80%%")
MSG$rp_fc_col_hi80 <- list(fr = "Borne haute 80 %%", en = "Upper bound 80%%")
MSG$rp_fc_col_lo95 <- list(fr = "Borne basse 95 %%", en = "Lower bound 95%%")
MSG$rp_fc_col_hi95 <- list(fr = "Borne haute 95 %%", en = "Upper bound 95%%")
MSG$rp_fc_co_title <- list(
  fr = "Ce que la prévision ne dit pas",
  en = "What the forecast does not say"
)
MSG$rp_fc_co_text <- list(
  fr = "L'intervalle s'élargit avec l'horizon parce que l'incertitude s'accumule. Il ne couvre QUE l'aléa du modèle retenu : il suppose que la structure estimée sur le passé reste valable, et n'intègre ni les ruptures futures, ni les erreurs de spécification, ni les chocs inédits.",
  en = "The interval widens with the horizon because uncertainty accumulates. It covers ONLY the randomness of the chosen model: it assumes the structure estimated on the past still holds, and accounts for neither future breaks, nor specification errors, nor unprecedented shocks."
)

# ---- 8. Analyse dynamique -----------------------------------------------------

MSG$rp_dyn_na <- list(
  fr = "L'analyse dynamique étudie comment plusieurs variables réagissent les unes aux autres. Elle est sans objet ici : l'analyse ne porte que sur une seule série, et une variable n'interagit pas avec elle-même.",
  en = "Dynamic analysis studies how several variables respond to one another. It is moot here: the analysis covers a single series, and a variable does not interact with itself."
)
MSG$rp_dyn_absent <- list(
  fr = "L'analyse dynamique n'a pas été menée : elle suppose un modèle multivarié (VAR ou VECM) estimé à l'étape de modélisation. Cette section reste donc vide.",
  en = "Dynamic analysis was not carried out: it requires a multivariate model (VAR or VECM) estimated at the modelling step. This section therefore remains empty."
)
MSG$rp_dyn_unreadable <- list(
  fr = "Les résultats de l'analyse dynamique n'ont pas pu être relus.",
  en = "The dynamic-analysis results could not be read back."
)
MSG$rp_dyn_intro <- list(
  fr = "Analyse conduite sur le modèle %s (%s), à l'échelle %s. Ordre d'identification retenu : %s.",
  en = "Analysis carried out on the %s model (%s), on the %s scale. Identification order used: %s."
)
MSG$rp_dyn_order_title <- list(
  fr = "L'ordre d'identification est une hypothèse",
  en = "The identification order is an assumption"
)
MSG$rp_dyn_order_text <- list(
  fr = "Les réponses aux impulsions orthogonalisées dépendent de l'ordre choisi : il postule quelle variable ne réagit pas dans la période aux autres. Changer cet ordre change les résultats : ce n'est pas un réglage d'affichage mais une hypothèse économique à défendre.",
  en = "Orthogonalized impulse responses depend on the chosen order: it posits which variable does not react within the period to the others. Changing that order changes the results: it is not a display setting but an economic assumption to defend."
)
MSG$rp_dyn_partial <- list(
  fr = "Analyse dynamique partielle",
  en = "Partial dynamic analysis"
)

# ---- 9. Limites & honnêteté méthodologique ------------------------------------

MSG$rp_lim_noeval_title <- list(
  fr = "Aucune évaluation hors échantillon",
  en = "No out-of-sample evaluation"
)
MSG$rp_lim_noeval_text <- list(
  fr = "Aucun jeu de test n'a été réservé à l'importation. Les modèles n'ont donc jamais été confrontés à des données inconnues d'eux : tout jugement de qualité repose sur l'ajustement aux données d'estimation, qui favorise mécaniquement les modèles les plus complexes.",
  en = "No test set was held out at import time. The models were therefore never confronted with data unknown to them: any judgement of quality rests on the fit to the estimation data, which mechanically favours the most complex models."
)
MSG$rp_lim_unopened_title <- list(
  fr = "Jeu de test réservé mais non ouvert",
  en = "Test set held out but never opened"
)
MSG$rp_lim_unopened_text <- list(
  fr = "%s observation(s) avaient été réservées à l'évaluation, mais l'évaluation sur le test n'a pas été lancée. Les modèles présentés ne sont donc comparés que sur des critères d'ajustement (AIC/BIC), pas sur leur capacité de prévision.",
  en = "%s observation(s) had been held out for evaluation, but the test-set evaluation was never run. The models presented are therefore compared only on fit criteria (AIC/BIC), not on their forecasting ability."
)
MSG$rp_lim_shorttest_title <- list(
  fr = "Jeu de test très court",
  en = "Very short test set"
)
MSG$rp_lim_shorttest_text <- list(
  fr = "Le jeu de test ne compte que %s observation(s). Un classement établi sur si peu de points est fragile : l'écart entre deux modèles peut relever du hasard d'échantillonnage. Le test de Diebold-Mariano est ici le seul juge recevable, et il manquera souvent de puissance.",
  en = "The test set holds only %s observation(s). A ranking built on so few points is fragile: the gap between two models may be sampling noise. The Diebold-Mariano test is the only admissible judge here, and it will often lack power."
)
MSG$rp_lim_seasshort_title <- list(
  fr = "Échantillon court au regard de la saisonnalité",
  en = "Sample short relative to seasonality"
)
MSG$rp_lim_seasshort_text <- list(
  fr = "La série compte %s observations pour une périodicité de %s : moins de trois cycles complets. L'estimation d'un profil saisonnier et les tests de saisonnalité manquent alors de puissance, et un modèle saisonnier risque d'ajuster du bruit.",
  en = "The series holds %s observations for a periodicity of %s: fewer than three complete cycles. Estimating a seasonal profile and testing for seasonality then lack power, and a seasonal model risks fitting noise."
)
MSG$rp_lim_short_title <- list(fr = "Échantillon court", en = "Short sample")
MSG$rp_lim_short_text <- list(
  fr = "La série ne compte que %s observations. Les tests de racine unitaire ont une puissance faible sur de tels échantillons : ne pas rejeter l'hypothèse de racine unitaire n'y prouve pas grand-chose.",
  en = "The series holds only %s observations. Unit-root tests have low power on such samples: failing to reject the unit-root hypothesis proves little there."
)
MSG$rp_lim_assumed_title <- list(
  fr = "Stationnarité assumée, non établie",
  en = "Stationarity assumed, not established"
)
MSG$rp_lim_assumed_text <- list(
  fr = "Pour %s, la stationnarité a été assumée par choix explicite plutôt qu'établie par les tests. Tous les résultats qui en dépendent (ordres identifiés, modèles ARMA, inférence sur les coefficients) héritent de cette hypothèse non vérifiée.",
  en = "For %s, stationarity was assumed by explicit choice rather than established by the tests. Every result that depends on it (identified orders, ARMA models, inference on the coefficients) inherits that unverified assumption."
)
MSG$rp_lim_bad_title <- list(
  fr = "Modèles dont les hypothèses sont violées",
  en = "Models whose assumptions are violated"
)
MSG$rp_lim_bad_text <- list(
  fr = "%s : les diagnostics de résidus rejettent une ou plusieurs hypothèses du modèle. L'inférence sur les coefficients (écarts-types, tests de significativité) et les intervalles de prévision n'y sont pas valides ; les prévisions ponctuelles peuvent rester utilisables, mais leur incertitude est mal mesurée.",
  en = "%s: the residual diagnostics reject one or more of the model's assumptions. Inference on the coefficients (standard errors, significance tests) and the forecast intervals are not valid there; point forecasts may remain usable, but their uncertainty is mismeasured."
)
MSG$rp_lim_warn_title <- list(
  fr = "Modèles conservés malgré des réserves",
  en = "Models kept despite caveats"
)
MSG$rp_lim_warn_text <- list(
  fr = "%s : au moins une hypothèse est rejetée sans que l'ensemble le soit. Le cas le plus fréquent est la non-normalité des résidus, qui affecte les intervalles de prévision plus que les prévisions ponctuelles.",
  en = "%s: at least one assumption is rejected without the whole set being rejected. The most frequent case is non-normal residuals, which affects forecast intervals more than point forecasts."
)
MSG$rp_lim_undiag_title <- list(
  fr = "Modèles dont les diagnostics n'ont pas été consultés",
  en = "Models whose diagnostics were never consulted"
)
MSG$rp_lim_undiag_text <- list(
  fr = "%s modèle(s) n'ont pas fait l'objet d'un examen de leurs résidus. Un modèle dont on n'a pas vérifié les hypothèses n'est pas un modèle validé, quel que soit son AIC.",
  en = "%s model(s) had no examination of their residuals. A model whose assumptions were not checked is not a validated model, whatever its AIC."
)
MSG$rp_lim_later_title <- list(
  fr = "Modèles estimés après l'ouverture du jeu de test",
  en = "Models estimated after the test set was opened"
)
MSG$rp_lim_later_text <- list(
  fr = "%s modèle(s) ont été estimés APRÈS que le jeu de test a été ouvert. Leur conception a donc pu être influencée, même involontairement, par la connaissance des données de test : pour ces modèles, le test n'est plus un jeu vierge et leur performance annoncée est optimiste.",
  en = "%s model(s) were estimated AFTER the test set had been opened. Their design may therefore have been influenced, however unintentionally, by knowledge of the test data: for those models the test set is no longer pristine and their reported performance is optimistic."
)
MSG$rp_lim_breaks_title <- list(
  fr = "Ruptures structurelles confirmées",
  en = "Confirmed structural breaks"
)
MSG$rp_lim_breaks_text <- list(
  fr = "%s rupture(s) ont été confirmées. La série ne suit donc pas le même régime sur toute la période : les paramètres estimés sont une moyenne entre des régimes différents, et une prévision les prolonge en supposant qu'aucune nouvelle rupture ne surviendra.",
  en = "%s break(s) were confirmed. The series therefore does not follow the same regime over the whole period: the estimated parameters are an average across different regimes, and a forecast extends them assuming no new break occurs."
)
MSG$rp_lim_imput_title <- list(
  fr = "Valeurs manquantes imputées",
  en = "Missing values imputed"
)
MSG$rp_lim_imput_text <- list(
  fr = "%s valeur(s) ont été imputées. Une valeur imputée est une valeur reconstruite par un modèle, pas une observation : elle réduit artificiellement la variabilité apparente et peut rendre la série plus lisse, donc plus prévisible, qu'elle ne l'est réellement.",
  en = "%s value(s) were imputed. An imputed value is a value rebuilt by a model, not an observation: it artificially reduces apparent variability and can make the series smoother, hence more predictable, than it really is."
)
MSG$rp_lim_noexplore_title <- list(
  fr = "Exploration non conduite",
  en = "Exploration not carried out"
)
MSG$rp_lim_noexplore_text <- list(
  fr = "L'étape d'exploration n'a pas été parcourue : la nature de la série (variance, saisonnalité, anomalies) n'a pas été diagnostiquée avant modélisation.",
  en = "The exploration step was not carried out: the nature of the series (variance, seasonality, anomalies) was not diagnosed before modelling."
)
MSG$rp_lim_none_text <- list(
  fr = "Aucune réserve automatique n'a été déclenchée par les règles d'audit de cette application : jeu de test réservé et ouvert, hypothèses des modèles satisfaites, échantillon de taille suffisante, stationnarité établie par les tests.",
  en = "No automatic caveat was triggered by this application's audit rules: test set held out and opened, model assumptions satisfied, sample large enough, stationarity established by the tests."
)
MSG$rp_lim_none_title <- list(
  fr = "L'absence de réserve automatique n'est pas un quitus",
  en = "The absence of automatic caveats is not a clean bill of health"
)
MSG$rp_lim_none_co <- list(
  fr = "Ces règles ne détectent que ce qui est mesurable dans le parcours. Elles ne disent rien de la pertinence des variables retenues, de la qualité de la source, ni de la validité du modèle pour la question posée, qui restent votre responsabilité.",
  en = "These rules detect only what is measurable within the journey. They say nothing about the relevance of the variables chosen, the quality of the source, or the validity of the model for the question asked, which remain your responsibility."
)
MSG$rp_lim_intro <- list(
  fr = "Cette section est produite automatiquement à partir de ce que le parcours a réellement établi. Elle recense les réserves qui pèsent sur les résultats présentés ci-dessus. La liste est là pour être lue avec les conclusions, pas pour les annuler.",
  en = "This section is produced automatically from what the journey actually established. It lists the caveats that bear on the results presented above. The list is there to be read alongside the conclusions, not to cancel them."
)

# ---- Journal des décisions (annexe) -------------------------------------------

MSG$rp_dec_tbl <- list(fr = "Journal des décisions", en = "Decision log")
MSG$rp_dec_col_at <- list(fr = "Horodatage", en = "Timestamp")
MSG$rp_dec_col_step <- list(fr = "Étape", en = "Step")
MSG$rp_dec_col_text <- list(fr = "Décision", en = "Decision")
MSG$rp_step_import <- list(fr = "Importation", en = "Import")
MSG$rp_step_explore <- list(fr = "Exploration", en = "Exploration")
MSG$rp_step_prepare <- list(fr = "Préparation", en = "Preparation")
MSG$rp_step_stationarity <- list(fr = "Stationnarisation", en = "Stationarization")
MSG$rp_step_econometrics <- list(fr = "Économétrie", en = "Econometrics")
MSG$rp_step_ml <- list(fr = "Machine Learning", en = "Machine learning")
MSG$rp_step_forecast <- list(fr = "Prévision", en = "Forecasting")
MSG$rp_step_dynamics <- list(fr = "Analyse dynamique", en = "Dynamic analysis")
MSG$rp_step_report <- list(fr = "Rapport", en = "Report")

# ---- Assemblage du modèle -----------------------------------------------------

MSG$rp_default_title <- list(
  fr = "Analyse de série temporelle : %s",
  en = "Time series analysis: %s"
)
MSG$rp_default_dataset <- list(fr = "jeu de données", en = "dataset")
MSG$rp_section_failed <- list(
  fr = "Cette section n'a pas pu être produite : %s",
  en = "This section could not be produced: %s"
)
MSG$rp_gaps <- list(
  fr = "Le parcours n'a pas couvert : %s. Le rapport le signale plutôt que de combler ces sections.",
  en = "The journey did not cover: %s. The report says so rather than filling those sections in."
)
MSG$rp_completeness_done <- list(fr = "Couverte", en = "Covered")
MSG$rp_completeness_partial <- list(fr = "Partielle", en = "Partial")
MSG$rp_completeness_na <- list(fr = "Sans objet", en = "Not applicable")
MSG$rp_completeness_absent <- list(fr = "Non couverte", en = "Not covered")

# ---- Rendus (HTML / docx / PDF) ----------------------------------------------

MSG$rp_html_toc <- list(fr = "Sommaire", en = "Contents")
MSG$rp_html_gaps_title <- list(
  fr = "Ce que ce rapport ne couvre pas",
  en = "What this report does not cover"
)
MSG$rp_html_annex <- list(fr = "Annexe", en = "Appendix")
MSG$rp_html_generated <- list(
  fr = "Document produit le %s par ISSEA Time Series Studio",
  en = "Document produced on %s by ISSEA Time Series Studio"
)
MSG$rp_html_author <- list(fr = "Auteur", en = "Author")
MSG$rp_html_dataset <- list(fr = "Jeu de données", en = "Dataset")
MSG$rp_html_period <- list(fr = "Période", en = "Period")
MSG$rp_html_obs <- list(fr = "Observations", en = "Observations")
MSG$rp_html_coverage <- list(
  fr = "%s section(s) couverte(s) sur %s incluse(s)",
  en = "%s section(s) covered out of %s included"
)
MSG$rp_html_h0 <- list(fr = "H0", en = "H0")
MSG$rp_html_h1 <- list(fr = "H1", en = "H1")
MSG$rp_html_stat <- list(fr = "Statistique", en = "Statistic")
MSG$rp_html_pvalue <- list(fr = "p-valeur", en = "p-value")
MSG$rp_html_verdict <- list(fr = "Verdict", en = "Verdict")
MSG$rp_html_lang <- list(fr = "fr", en = "en")

# ---- Route /report ------------------------------------------------------------

MSG$rp_err_session <- list(
  fr = "Session introuvable ou expirée. Importez de nouveau vos données.",
  en = "Session not found or expired. Import your data again."
)
MSG$rp_err_format <- list(
  fr = "Format de rapport inconnu : %s. Formats disponibles : html, docx, pdf.",
  en = "Unknown report format: %s. Available formats: html, docx, pdf."
)
MSG$rp_err_build <- list(
  fr = "Le rapport n'a pas pu être produit : %s",
  en = "The report could not be produced: %s"
)
MSG$rp_log_build <- list(
  fr = "Rapport produit au format %s (%s section(s) incluse(s)).",
  en = "Report produced in %s format (%s section(s) included)."
)

# ---- Couverture, sommaire et pied (HTML et docx partagent les mêmes phrases) --

MSG$rp_doc_eyebrow <- list(
  fr = "ISSEA Time Series Studio · Rapport d'analyse",
  en = "ISSEA Time Series Studio · Analysis report"
)
MSG$rp_doc_generated <- list(fr = "Généré le %s", en = "Generated on %s")
MSG$rp_doc_meta <- list(
  fr = "Jeu de données %s · fréquence %s · %s · %s observations",
  en = "Dataset %s · %s frequency · %s · %s observations"
)
MSG$rp_doc_partial <- list(fr = "Rapport partiel", en = "Partial report")
MSG$rp_doc_annex_title <- list(
  fr = "Annexe : Journal des décisions",
  en = "Appendix: Decision log"
)
MSG$rp_doc_annex_intro <- list(
  fr = "Ce journal retrace les choix effectués au cours de l'analyse, dans l'ordre où ils ont été faits. Il est ce qui rend le rapport reproductible : une conclusion sans les décisions qui y mènent n'est pas vérifiable.",
  en = "This log traces the choices made during the analysis, in the order they were made. It is what makes the report reproducible: a conclusion without the decisions leading to it cannot be checked."
)
MSG$rp_doc_footer <- list(
  fr = "Rapport produit automatiquement par ISSEA Time Series Studio à partir de la mémoire d'analyse de la session. Tous les chiffres présentés proviennent des calculs effectués au cours du parcours : aucun n'a été recalculé ni estimé pour ce document. Les sections non couvertes sont signalées comme telles plutôt que comblées.",
  en = "Report produced automatically by ISSEA Time Series Studio from the session's analysis memory. Every figure shown comes from computations carried out during the journey: none was recomputed or estimated for this document. Sections that were not covered are flagged as such rather than filled in."
)
MSG$rp_doc_state_done <- list(fr = "couverte", en = "covered")
MSG$rp_doc_state_partial <- list(fr = "partielle", en = "partial")
MSG$rp_doc_state_na <- list(fr = "sans objet", en = "not applicable")
MSG$rp_doc_state_absent <- list(fr = "non couverte", en = "not covered")
MSG$rp_doc_section_state <- list(fr = "Section %s", en = "Section %s")
MSG$rp_doc_h0 <- list(fr = "H0 : %s", en = "H0: %s")
MSG$rp_doc_h1 <- list(fr = "H1 : %s", en = "H1: %s")
MSG$rp_doc_stat_p <- list(fr = "Statistique : %s · p : %s", en = "Statistic: %s · p: %s")

# ---- PDF ----------------------------------------------------------------------

MSG$rp_pdf_no_engine <- list(
  fr = "Le format PDF nécessite Microsoft Edge ou Google Chrome, qui n'a pas été trouvé sur ce poste. Les formats HTML et Word restent disponibles et contiennent exactement le même rapport.",
  en = "The PDF format requires Microsoft Edge or Google Chrome, which was not found on this machine. The HTML and Word formats remain available and contain exactly the same report."
)
MSG$rp_pdf_failed <- list(
  fr = "L'impression du PDF par %s a échoué (code %s). Le rapport reste disponible aux formats HTML et Word.",
  en = "Printing the PDF through %s failed (code %s). The report remains available in HTML and Word formats."
)

# ---- Route /api/report --------------------------------------------------------

MSG$rp_guard_no_data <- list(
  fr = "Aucune donnée importée : il n'y a rien à restituer. Commencez par l'importation.",
  en = "No data imported: there is nothing to report on. Start with the import step."
)
MSG$rp_guard_no_explore <- list(
  fr = "Le rapport devient disponible une fois l'exploration parcourue : un rapport qui n'a rien observé n'a rien à restituer.",
  en = "The report becomes available once exploration has been carried out: a report that observed nothing has nothing to say."
)
MSG$rp_fmt_html_detail <- list(
  fr = "Document autoporteur : graphiques vectoriels intégrés, s'ouvre dans n'importe quel navigateur, sans dépendance.",
  en = "Self-contained document: vector charts embedded, opens in any browser, no dependency."
)
MSG$rp_fmt_docx_detail <- list(
  fr = "Document Word modifiable. Les graphiques y sont convertis en images haute résolution.",
  en = "Editable Word document. Charts are converted to high-resolution images."
)
MSG$rp_fmt_docx_detail_noraster <- list(
  fr = "Document Word modifiable. Les graphiques ne pourront pas y être intégrés sur ce poste.",
  en = "Editable Word document. Charts cannot be embedded on this machine."
)
MSG$rp_fmt_docx_unavailable <- list(
  fr = "La génération Word n'est pas disponible sur ce poste (composant manquant côté serveur).",
  en = "Word generation is not available on this machine (server-side component missing)."
)
MSG$rp_fmt_pdf_detail <- list(
  fr = "Mise en page identique au HTML, imprimée via %s.",
  en = "Same layout as the HTML, printed through %s."
)
MSG$rp_fmt_pdf_detail_off <- list(
  fr = "Format d'impression figé.",
  en = "Fixed print format."
)
MSG$rp_err_unknown_format <- list(
  fr = "Format inconnu : choisissez HTML, Word ou PDF.",
  en = "Unknown format: choose HTML, Word or PDF."
)
MSG$rp_err_format_off <- list(
  fr = "Ce format n'est pas disponible sur ce poste.",
  en = "This format is not available on this machine."
)
MSG$rp_err_no_section <- list(
  fr = "Sélectionnez au moins une section à inclure dans le rapport.",
  en = "Select at least one section to include in the report."
)
MSG$rp_err_model <- list(
  fr = "Le rapport n'a pas pu être construit : %s",
  en = "The report could not be built: %s"
)
MSG$rp_err_generate <- list(
  fr = "La génération a échoué : %s",
  en = "Generation failed: %s"
)
MSG$rp_err_generate_plain <- list(
  fr = "La génération du rapport a échoué.",
  en = "Report generation failed."
)
MSG$rp_err_download_session <- list(
  fr = "Session introuvable ou expirée.",
  en = "Session not found or expired."
)
MSG$rp_err_download_missing <- list(
  fr = "Rapport introuvable ou expiré : générez-le de nouveau.",
  en = "Report not found or expired: generate it again."
)
MSG$rp_log_generated <- list(
  fr = "Rapport généré au format %s : %d section(s) incluses sur %d.",
  en = "Report generated in %s format: %d section(s) included out of %d."
)
MSG$rp_file_prefix <- list(fr = "rapport", en = "report")
