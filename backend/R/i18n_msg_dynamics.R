# ==============================================================================
# ISSEA Time Series Studio — Catalogue i18n : module Analyse dynamique (T4)
# ------------------------------------------------------------------------------
# Complète MSG (backend/R/i18n.R). Couvre backend/R/dynamics_helpers.R,
# backend/R/dynamics_plots.R et backend/R/routes/dynamics.R.
#
# Deux valeurs servent à la FOIS de texte affiché et de CLÉ de correspondance :
# `dyn_kind_reference` / `dyn_kind_scenario` remplissent la colonne `kind` du
# data.frame des trajectoires, que plot_scenario() retrouve ensuite dans ses
# palettes nommées (scale_colour_manual / scale_linetype_manual). Les deux
# fichiers doivent donc appeler la MÊME clé, sans quoi la légende du scénario
# perdrait ses couleurs dès qu'on bascule de langue.
# ==============================================================================

# ---- Garde commune ------------------------------------------------------------

MSG$dyn_session_expired <- list(
  fr = "Session introuvable ou expirée. Importez de nouveau vos données.",
  en = "Session not found or expired. Import your data again."
)
MSG$dyn_session_expired_new <- list(
  fr = "Session introuvable ou expirée. Importez de nouvelles données.",
  en = "Session not found or expired. Import new data."
)
MSG$dyn_no_prepared <- list(
  fr = "Aucune série préparée : terminez la Préparation puis la Stationnarisation avant l'analyse dynamique.",
  en = "No prepared series: complete Preparation and then Stationarization before the dynamic analysis."
)
MSG$dyn_run_not_found <- list(
  fr = paste0("Modèle estimé introuvable : il a peut-être expiré (session de 4 h) ou l'identifiant est ",
              "invalide. Réestimez un modèle multivarié à l'étape 5."),
  en = paste0("Estimated model not found: it may have expired (4-hour session) or the identifier is ",
              "invalid. Re-estimate a multivariate model at step 5.")
)
MSG$dyn_wrong_family <- list(
  fr = paste0("L'analyse dynamique décrit les interactions d'un SYSTÈME de variables : elle exige un VAR ou ",
              "un VECM. Le modèle choisi (« %s ») est d'une autre famille. Estimez un VAR ou un VECM dans le ",
              "module Multivarié de l'étape 5."),
  en = paste0("The dynamic analysis describes the interactions of a SYSTEM of variables: it requires a VAR or ",
              "a VECM. The chosen model (“%s”) belongs to another family. Estimate a VAR or a VECM in the ",
              "Multivariate module of step 5.")
)

# ---- Reconstruction de la représentation VAR ----------------------------------

MSG$dyn_var_rebuild_failed <- list(
  fr = "Le VAR n'a pas pu être reconstruit pour l'analyse dynamique : %s",
  en = "The VAR could not be rebuilt for the dynamic analysis: %s"
)
MSG$dyn_vecm_rebuild_failed <- list(
  fr = "Le VECM n'a pas pu être reconstruit pour l'analyse dynamique : %s",
  en = "The VECM could not be rebuilt for the dynamic analysis: %s"
)
MSG$dyn_vec2var_failed <- list(
  fr = "La conversion du VECM en représentation VAR a échoué : %s",
  en = "Converting the VECM into a VAR representation failed: %s"
)
MSG$dyn_scale_differenced <- list(
  fr = "séries préparées, différenciées %d fois",
  en = "prepared series, differenced %d times"
)
MSG$dyn_scale_level <- list(fr = "séries préparées de niveau", en = "prepared series in level")
MSG$dyn_scale_vecm <- list(
  fr = "séries préparées de niveau I(1), liées par la relation de cointégration",
  en = "prepared I(1) level series, linked by the cointegration relationship"
)
MSG$dyn_representation_var <- list(
  fr = "VAR(%d) estimé à l'étape 5 (termes : %s%s).",
  en = "VAR(%d) estimated at step 5 (terms: %s%s)."
)
MSG$dyn_representation_var_diff <- list(
  fr = ", séries différenciées d=%d",
  en = ", differenced series d=%d"
)
MSG$dyn_representation_vecm <- list(
  fr = paste0("VECM (K=%d, rang r=%d) converti en REPRÉSENTATION VAR de niveau : c'est sous cette forme que ",
              "les impulsions se propagent. La relation de cointégration continue d'agir : elle ramène les ",
              "variables vers leur équilibre de long terme, ce qui rend les réponses convergentes."),
  en = paste0("VECM (K=%d, rank r=%d) converted into a level VAR REPRESENTATION: this is the form in which ",
              "impulses propagate. The cointegration relationship keeps acting: it pulls the variables back ",
              "towards their long-run equilibrium, which makes the responses convergent.")
)

# ---- ① Réponses aux impulsions ------------------------------------------------

MSG$dyn_sign_positive <- list(fr = "positive", en = "positive")
MSG$dyn_sign_negative <- list(fr = "négative", en = "negative")
MSG$dyn_irf_reading_flat <- list(
  fr = paste0("Un choc sur « %s » ne déplace pas « %s » de façon distinguable de zéro : l'intervalle de ",
              "confiance contient zéro à tous les horizons."),
  en = paste0("A shock on “%s” does not move “%s” in a way distinguishable from zero: the confidence interval ",
              "contains zero at every horizon.")
)
MSG$dyn_irf_reading <- list(
  fr = paste0("Un choc sur « %s » fait réagir « %s » de façon %s, avec une réponse maximale de %s à l'horizon ",
              "%d ; la réponse reste distinguable de zéro sur %d horizon(s)."),
  en = paste0("A shock on “%s” makes “%s” react in a %s way, with a peak response of %s at horizon %d; the ",
              "response stays distinguishable from zero over %d horizon(s).")
)
MSG$dyn_shock_ortho <- list(
  fr = "choc structurel d'un écart-type (orthogonalisation de Cholesky)",
  en = "one-standard-deviation structural shock (Cholesky orthogonalization)"
)
MSG$dyn_shock_reduced <- list(
  fr = "choc d'une unité sur l'innovation de forme réduite (sans orthogonalisation)",
  en = "one-unit shock on the reduced-form innovation (no orthogonalization)"
)
MSG$dyn_identification_ortho <- list(
  fr = paste0("Les chocs sont orthogonalisés par la décomposition de Cholesky dans l'ordre : %s. Cet ordre est ",
              "une HYPOTHÈSE : « %s » est supposée ne réagir dans la période à aucune autre, et « %s » réagir à ",
              "toutes. Changez-le pour éprouver la robustesse des réponses."),
  en = paste0("The shocks are orthogonalized by the Cholesky decomposition in this order: %s. That order is an ",
              "ASSUMPTION: “%s” is assumed to react within the period to none of the others, and “%s” to react ",
              "to all of them. Change it to test how robust the responses are.")
)
MSG$dyn_identification_none <- list(
  fr = paste0("Sans orthogonalisation, l'ordre des variables n'intervient pas : le choc porte sur l'innovation ",
              "de forme réduite d'une seule variable, en ignorant sa corrélation avec les autres."),
  en = paste0("Without orthogonalization the order of the variables plays no part: the shock hits the ",
              "reduced-form innovation of a single variable, ignoring its correlation with the others.")
)
MSG$dyn_irf_failed <- list(
  fr = "Le calcul des réponses aux impulsions a échoué : %s",
  en = "Computing the impulse responses failed: %s"
)

# ---- ② Décomposition de la variance -------------------------------------------

MSG$dyn_fevd_share_of <- list(
  fr = "%.1f %% des chocs sur « %s »",
  en = "%.1f%% from the shocks on “%s”"
)
MSG$dyn_fevd_reading <- list(
  fr = "À l'horizon %d, %.1f %% de la variance de l'erreur de prévision de « %s » provient de ses propres chocs%s.",
  en = "At horizon %d, %.1f%% of the forecast error variance of “%s” comes from its own shocks%s."
)
MSG$dyn_fevd_rest_from <- list(fr = " ; le reste vient de ", en = "; the rest comes from ")
MSG$dyn_fevd_failed <- list(
  fr = "Le calcul de la décomposition de la variance a échoué : %s",
  en = "Computing the variance decomposition failed: %s"
)
MSG$dyn_fevd_identification <- list(
  fr = paste0("Une décomposition de variance n'a de sens qu'entre chocs NON corrélés : elle est donc toujours ",
              "orthogonalisée, et dépend de l'ordre de Cholesky retenu (%s)."),
  en = paste0("A variance decomposition only makes sense between UNCORRELATED shocks: it is therefore always ",
              "orthogonalized, and depends on the Cholesky order used (%s).")
)

# ---- ③ Causalité de Granger ---------------------------------------------------

MSG$dyn_granger_method_toda <- list(
  fr = paste0("Procédure de Toda-Yamamoto : VAR de niveau à %d retards (%d + %d retard(s) excédentaire(s) non ",
              "testé(s)), test de Wald sur les %d premiers."),
  en = paste0("Toda-Yamamoto procedure: level VAR with %d lags (%d + %d extra untested lag(s)), Wald test on ",
              "the first %d.")
)
MSG$dyn_granger_method_f <- list(
  fr = "Test de Fisher de nullité conjointe des %d retard(s) de « %s » dans l'équation de « %s ».",
  en = "F test of joint nullity of the %d lag(s) of “%s” in the equation of “%s”."
)
MSG$dyn_granger_not_computable <- list(
  fr = "Test non calculable sur cette paire.",
  en = "Test not computable for this pair."
)
MSG$dyn_granger_reject <- list(
  fr = paste0("Le passé de « %s » aide à prévoir « %s » (p = %s) : il y a précédence prédictive. Cela ne ",
              "démontre PAS un mécanisme économique de « %s » vers « %s »."),
  en = paste0("The past of “%s” helps predict “%s” (p = %s): there is predictive precedence. This does NOT ",
              "demonstrate an economic mechanism from “%s” to “%s”.")
)
MSG$dyn_granger_no_reject <- list(
  fr = paste0("Le passé de « %s » n'améliore pas la prévision de « %s » (p = %s) : aucune précédence ",
              "prédictive détectée, une fois le passé de « %s » pris en compte."),
  en = paste0("The past of “%s” does not improve the forecast of “%s” (p = %s): no predictive precedence ",
              "detected, once the past of “%s” is taken into account.")
)
MSG$dyn_granger_label <- list(
  fr = "Causalité de Granger : « %s » → « %s »",
  en = "Granger causality: “%s” → “%s”"
)
MSG$dyn_granger_h0 <- list(
  fr = paste0("H0 : « %s » ne cause pas « %s » au sens de Granger (les retards de « %s » sont conjointement ",
              "nuls dans l'équation de « %s »)."),
  en = paste0("H0: “%s” does not Granger-cause “%s” (the lags of “%s” are jointly zero in the equation of ",
              "“%s”).")
)
MSG$dyn_granger_h1 <- list(
  fr = "H1 : au moins un retard de « %s » contribue à expliquer « %s ».",
  en = "H1: at least one lag of “%s” helps explain “%s”."
)
MSG$dyn_granger_no_pair <- list(fr = "Aucune paire testable.", en = "No testable pair.")
MSG$dyn_granger_summary <- list(
  fr = "%d relation(s) de précédence prédictive retenue(s) sur %d paire(s) testée(s), au seuil de 5 %%.",
  en = "%d predictive-precedence relationship(s) retained out of %d tested pair(s), at the 5%% level."
)
MSG$dyn_granger_warning <- list(
  fr = paste0("La causalité de Granger est une PRÉCÉDENCE PRÉDICTIVE, pas une causalité structurelle : elle ",
              "dit que le passé de X aide à prévoir Y, pas que X agit sur Y. Une troisième variable omise, ou ",
              "une anticipation des agents, produit le même résultat."),
  en = paste0("Granger causality is PREDICTIVE PRECEDENCE, not structural causality: it says that the past of ",
              "X helps predict Y, not that X acts on Y. An omitted third variable, or anticipation by agents, ",
              "produces the same result.")
)
MSG$dyn_granger_short_warning <- list(
  fr = "Précédence prédictive ≠ causalité structurelle.",
  en = "Predictive precedence ≠ structural causality."
)
MSG$dyn_granger_distinct <- list(
  fr = "Indiquez deux variables DISTINCTES du système : une cause présumée et une variable expliquée.",
  en = "Give two DISTINCT variables of the system: a presumed cause and an explained variable."
)
MSG$dyn_granger_var_failed <- list(
  fr = paste0("Le VAR de niveau nécessaire au test de Granger sur un VECM n'a pas pu être estimé (échantillon ",
              "trop court pour le nombre de retards requis)."),
  en = paste0("The level VAR needed for the Granger test on a VECM could not be estimated (sample too short ",
              "for the required number of lags).")
)
MSG$dyn_granger_pair_failed <- list(
  fr = "Le test de Granger n'a pas pu être calculé sur cette paire.",
  en = "The Granger test could not be computed for this pair."
)
MSG$dyn_granger_table_failed <- list(
  fr = "Le tableau de causalité n'a pas pu être calculé : %s",
  en = "The causality table could not be computed: %s"
)
MSG$dyn_granger_method_toda_note <- list(
  fr = paste0("Modèle à variables non stationnaires cointégrées : la statistique de Wald usuelle sur les ",
              "retards de niveau n'aurait pas de loi du χ² valide. On applique la procédure de Toda-Yamamoto ",
              "(VAR de niveau à %d retards, dont 1 excédentaire non testé)."),
  en = paste0("Model with cointegrated non-stationary variables: the usual Wald statistic on the level lags ",
              "would have no valid χ² distribution. The Toda-Yamamoto procedure is applied (level VAR with %d ",
              "lags, one of them extra and untested).")
)
MSG$dyn_granger_method_f_note <- list(
  fr = "Test de Fisher de nullité conjointe des retards de la variable causale dans l'équation de la variable expliquée.",
  en = "F test of joint nullity of the causal variable's lags in the equation of the explained variable."
)

# ---- ④ Scénarios --------------------------------------------------------------

MSG$dyn_kind_reference <- list(fr = "Référence", en = "Reference")
MSG$dyn_kind_scenario <- list(fr = "Scénario", en = "Scenario")
MSG$dyn_ref_forecast_failed <- list(
  fr = "La prévision de référence a échoué : %s",
  en = "The reference forecast failed: %s"
)
MSG$dyn_shock_unknown_var <- list(
  fr = "Le choc n° %d porte sur une variable absente du système : « %s ».",
  en = "Shock no. %d targets a variable absent from the system: “%s”."
)
MSG$dyn_shock_bad_size <- list(
  fr = "Le choc n° %d sur « %s » n'a pas d'ampleur exploitable : indiquez une valeur non nulle.",
  en = "Shock no. %d on “%s” has no usable size: give a non-zero value."
)
MSG$dyn_shock_bad_date <- list(
  fr = paste0("La date du choc n° %d (« %s ») n'est pas une date de l'horizon de simulation : choisissez une ",
              "date entre %s et %s."),
  en = paste0("The date of shock no. %d (“%s”) is not a date of the simulation horizon: choose a date between ",
              "%s and %s.")
)
MSG$dyn_no_shock <- list(
  fr = "Aucun choc défini : ajoutez au moins un choc pour simuler.",
  en = "No shock defined: add at least one shock to simulate."
)
MSG$dyn_psi_failed <- list(
  fr = "Les matrices de réponse du système n'ont pas pu être calculées pour ce modèle.",
  en = "The system's response matrices could not be computed for this model."
)
MSG$dyn_impact_none <- list(
  fr = "« %s » n'est pas affectée par ce ou ces chocs.",
  en = "“%s” is not affected by this shock or these shocks."
)
MSG$dyn_impact_reading <- list(
  fr = "« %s » s'écarte de sa trajectoire de référence de %s au maximum (%s), et de %s en fin d'horizon.",
  en = "“%s” departs from its reference path by %s at most (%s), and by %s at the end of the horizon."
)
MSG$dyn_shock_desc <- list(
  fr = "%+g %s sur « %s » en %s",
  en = "%+g %s on “%s” at %s"
)
MSG$dyn_unit_sd <- list(fr = "écart-type", en = "standard deviation")
MSG$dyn_unit_units <- list(fr = "unité(s)", en = "unit(s)")
MSG$dyn_scenario_method <- list(
  fr = paste0("Le modèle étant linéaire, l'écart entre la trajectoire sous choc et la trajectoire de référence ",
              "est exactement la réponse du système au choc, décalée à sa date. Plusieurs chocs s'additionnent."),
  en = paste0("Since the model is linear, the gap between the shocked path and the reference path is exactly ",
              "the system's response to the shock, shifted to its date. Several shocks add up.")
)
MSG$dyn_scenario_summary <- list(fr = "Scénario : %s. %s", en = "Scenario: %s. %s")
MSG$dyn_scenario_failed <- list(
  fr = "La simulation a échoué : %s",
  en = "The simulation failed: %s"
)
MSG$dyn_log_scenario <- list(
  fr = "Scénario simulé sur %s : %s.",
  en = "Scenario simulated over %s: %s."
)

# ---- ⑤ Squelette d'interprétation ---------------------------------------------

MSG$dyn_sc_irf_title <- list(fr = "Réponses aux impulsions retenues", en = "Impulse responses retained")
MSG$dyn_sc_irf_empty <- list(
  fr = "Aucune réponse croisée n'est distinguable de zéro : les variables réagissent surtout à leurs propres chocs.",
  en = "No cross response is distinguishable from zero: the variables react mostly to their own shocks."
)
MSG$dyn_sc_irf_note <- list(
  fr = "Chocs : %s. Ordre d'identification : %s.",
  en = "Shocks: %s. Identification order: %s."
)
MSG$dyn_sc_fevd_title <- list(fr = "Sources de la variance de prévision", en = "Sources of the forecast variance")
MSG$dyn_sc_fevd_note <- list(
  fr = "Horizon de décomposition : %s périodes.",
  en = "Decomposition horizon: %s periods."
)
MSG$dyn_sc_granger_title <- list(fr = "Précédences prédictives retenues", en = "Predictive precedences retained")
MSG$dyn_sc_granger_empty <- list(
  fr = "Aucune relation de précédence prédictive n'est significative au seuil de 5 %.",
  en = "No predictive-precedence relationship is significant at the 5% level."
)
MSG$dyn_sc_granger_point <- list(
  fr = "« %s » précède « %s » (p = %s).",
  en = "“%s” precedes “%s” (p = %s)."
)
MSG$dyn_sc_scenario_title <- list(fr = "Scénarios simulés", en = "Simulated scenarios")
MSG$dyn_sc_scenario_note <- list(
  fr = "Écarts mesurés par rapport à la prévision de référence du même modèle.",
  en = "Deviations measured against the reference forecast of the same model."
)
MSG$dyn_gap_irf <- list(fr = "les réponses aux impulsions (volet ①)", en = "the impulse responses (section ①)")
MSG$dyn_gap_fevd <- list(fr = "la décomposition de la variance (volet ②)", en = "the variance decomposition (section ②)")
MSG$dyn_gap_granger <- list(fr = "la causalité de Granger (volet ③)", en = "Granger causality (section ③)")
MSG$dyn_gap_scenario <- list(fr = "les scénarios (volet ④)", en = "the scenarios (section ④)")
MSG$dyn_gaps_note <- list(
  fr = "Volet(s) non encore consulté(s) : %s. La synthèse ne reprend que des résultats effectivement calculés.",
  en = "Section(s) not yet visited: %s. The summary only restates results that were actually computed."
)
MSG$dyn_q_theory <- list(
  fr = paste0("Les réponses observées vont-elles dans le sens attendu par la théorie économique ? Si non, ",
              "quelle hypothèse (ordre d'identification, variable omise, échelle des données) pourrait ",
              "l'expliquer ?"),
  en = paste0("Do the observed responses go in the direction economic theory expects? If not, which assumption ",
              "(identification order, omitted variable, data scale) could explain it?")
)
MSG$dyn_q_order <- list(
  fr = paste0("L'ordre d'identification retenu est-il défendable : la première variable est-elle bien celle qui ",
              "ne réagit pas dans la période aux autres ?"),
  en = paste0("Is the identification order used defensible: is the first variable really the one that does not ",
              "react within the period to the others?")
)
MSG$dyn_q_granger <- list(
  fr = paste0("Les précédences prédictives retenues correspondent-elles à un mécanisme économique, ou ",
              "peuvent-elles venir d'une troisième variable non incluse ?"),
  en = paste0("Do the retained predictive precedences correspond to an economic mechanism, or could they come ",
              "from an omitted third variable?")
)
MSG$dyn_q_speed <- list(
  fr = "La vitesse de retour à l'équilibre après un choc est-elle plausible au vu de la fréquence des données ?",
  en = "Is the speed of return to equilibrium after a shock plausible given the data frequency?"
)

# ---- Routeur ------------------------------------------------------------------

MSG$dyn_nothing_to_replot <- list(
  fr = "Rien à redessiner : ce résultat n'est plus en mémoire.",
  en = "Nothing to redraw: this result is no longer in memory."
)
MSG$dyn_locked_no_model <- list(
  fr = paste0("Aucun modèle n'a encore été estimé. L'analyse dynamique décrit les interactions entre PLUSIEURS ",
              "variables : estimez d'abord un VAR ou un VECM dans le module Multivarié de l'étape 5."),
  en = paste0("No model has been estimated yet. The dynamic analysis describes the interactions between ",
              "SEVERAL variables: estimate a VAR or a VECM first, in the Multivariate module of step 5.")
)
MSG$dyn_locked_univariate <- list(
  fr = paste0("Les modèles estimés sont univariés. L'analyse dynamique exige un modèle de système : estimez un ",
              "VAR ou un VECM dans le module Multivarié de l'étape 5."),
  en = paste0("The estimated models are univariate. The dynamic analysis requires a system model: estimate a ",
              "VAR or a VECM in the Multivariate module of step 5.")
)

# ---- Graphiques ---------------------------------------------------------------

MSG$dyn_facet_response_of <- list(fr = "Réponse de %s", en = "Response of %s")
MSG$dyn_facet_shock_on <- list(fr = "Choc sur %s", en = "Shock on %s")
MSG$dyn_axis_irf_horizon <- list(
  fr = "Horizon (périodes après le choc)",
  en = "Horizon (periods after the shock)"
)
MSG$dyn_facet_variance_of <- list(fr = "Variance de %s", en = "Variance of %s")
MSG$dyn_legend_shocks_on <- list(fr = "Chocs sur", en = "Shocks on")
MSG$dyn_axis_fevd_horizon <- list(
  fr = "Horizon de prévision (périodes)",
  en = "Forecast horizon (periods)"
)
