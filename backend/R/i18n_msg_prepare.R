# ==============================================================================
# ISSEA Time Series Studio — Catalogue i18n : module Préparation (T2)
# ------------------------------------------------------------------------------
# Complète MSG (backend/R/i18n.R). Couvre backend/R/prepare_helpers.R,
# backend/R/prepare_plots.R et backend/R/routes/prepare.R.
#
# ATTENTION : prepare_helpers.R utilise `tr` comme nom de variable locale
# (les données d'entraînement, idiome du codebase). Tous les appels de ce module
# passent donc par l'alias tr_(), jamais par tr() nu.
# ==============================================================================

# ---- Garde commune des endpoints ---------------------------------------------

MSG$prep_session_expired <- list(
  fr = "Session introuvable ou expirée. Importez de nouveau vos données.",
  en = "Session not found or expired. Import your data again."
)

MSG$prep_no_series <- list(
  fr = "Aucune série configurée : terminez d'abord l'importation.",
  en = "No series configured: complete the import first."
)

MSG$prep_invalid_series <- list(
  fr = "Série invalide ou absente.",
  en = "Invalid or missing series."
)

# ---- Volet ①a — Calendrier ---------------------------------------------------

MSG$prep_cal_unknown_freq <- list(
  fr = "Fréquence inconnue : impossible de reconstruire un calendrier régulier.",
  en = "Unknown frequency: a regular calendar cannot be rebuilt."
)

MSG$prep_cal_duplicates_remain <- list(
  fr = "Des doublons de dates subsistent : corrigez-les d'abord, sinon le calendrier ne peut être reconstruit.",
  en = "Duplicate dates remain: fix them first, otherwise the calendar cannot be rebuilt."
)

MSG$prep_agg_unsupported_freq <- list(
  fr = "Fréquence source ou cible non prise en charge pour l'agrégation.",
  en = "Source or target frequency not supported for aggregation."
)

MSG$prep_agg_target_coarser <- list(
  fr = "La fréquence cible doit être plus grossière que la fréquence actuelle (par exemple mensuel → trimestriel).",
  en = "The target frequency must be coarser than the current one (for example monthly → quarterly)."
)

# ---- Volet ①b — Valeurs manquantes ------------------------------------------

MSG$prep_impute_linear <- list(fr = "interpolation linéaire", en = "linear interpolation")
MSG$prep_impute_spline <- list(fr = "interpolation par spline", en = "spline interpolation")
MSG$prep_impute_stine <- list(fr = "interpolation de Stineman", en = "Stineman interpolation")
MSG$prep_impute_locf <- list(
  fr = "report de la dernière valeur connue (LOCF)",
  en = "last observation carried forward (LOCF)"
)
MSG$prep_impute_nocb <- list(
  fr = "report de la valeur suivante (NOCB)",
  en = "next observation carried backward (NOCB)"
)
MSG$prep_impute_ma <- list(fr = "moyenne mobile", en = "moving average")
MSG$prep_impute_kalman_struct <- list(
  fr = "lissage de Kalman (modèle structurel)",
  en = "Kalman smoothing (structural model)"
)
MSG$prep_impute_kalman_arima <- list(
  fr = "lissage de Kalman (modèle ARIMA)",
  en = "Kalman smoothing (ARIMA model)"
)
MSG$prep_impute_seadec <- list(
  fr = "imputation avec désaisonnalisation",
  en = "imputation with seasonal decomposition"
)

MSG$prep_impute_unavailable <- list(
  fr = paste0("Le module d'imputation des valeurs manquantes n'est pas disponible sur ",
              "le serveur (bibliothèque non installée). Les autres volets restent ",
              "accessibles ; signalez-le à l'administrateur."),
  en = paste0("The missing-value imputation module is not available on the server ",
              "(library not installed). The other sections remain accessible; ",
              "report this to the administrator.")
)

MSG$prep_impute_no_missing <- list(
  fr = "Cette série ne contient aucune valeur manquante : aucune imputation nécessaire.",
  en = "This series contains no missing value: no imputation needed."
)

MSG$prep_impute_seadec_short <- list(
  fr = paste0("L'imputation avec désaisonnalisation exige une série saisonnière ",
              "comptant assez de cycles complets (au moins trois). Cette série n'en ",
              "a pas suffisamment : choisissez une autre méthode (par exemple le ",
              "lissage de Kalman ou une interpolation)."),
  en = paste0("Imputation with seasonal decomposition requires a seasonal series with ",
              "enough complete cycles (at least three). This series does not have ",
              "enough: choose another method (Kalman smoothing or an interpolation, ",
              "for instance).")
)

MSG$prep_impute_unknown_method <- list(
  fr = "Méthode d'imputation inconnue.",
  en = "Unknown imputation method."
)

MSG$prep_impute_failed <- list(
  fr = "L'imputation n'a pas abouti sur cette série : %s",
  en = "Imputation did not succeed on this series: %s"
)

# ---- Volet ② — Transformation ------------------------------------------------

MSG$prep_tf_none <- list(fr = "aucune transformation", en = "no transformation")
MSG$prep_tf_log <- list(fr = "transformation logarithmique", en = "logarithmic transformation")
MSG$prep_tf_boxcox <- list(fr = "transformation de Box-Cox", en = "Box-Cox transformation")
MSG$prep_tf_sqrt <- list(fr = "transformation racine carrée", en = "square root transformation")

MSG$prep_tf_changed_reco <- list(
  fr = paste0("La recommandation a changé depuis l'exploration : « %s » y était ",
              "conseillée, « %s » l'est désormais. L'imputation des valeurs ",
              "manquantes a modifié le diagnostic de variance : réexaminez le ",
              "graphique avant d'appliquer."),
  en = paste0("The recommendation has changed since exploration: \"%s\" was advised ",
              "there, \"%s\" is advised now. Imputing the missing values changed the ",
              "variance diagnostic: look at the plot again before applying.")
)

MSG$prep_tf_log_shift_insufficient <- list(
  fr = "Le décalage fourni ne rend pas toutes les valeurs strictement positives : le logarithme reste indéfini.",
  en = "The shift provided does not make every value strictly positive: the logarithm stays undefined."
)

MSG$prep_tf_log_undefined <- list(
  fr = paste0("Le logarithme n'est pas défini pour des valeurs négatives ou nulles ",
              "(minimum de la série = %.4g). Vous pouvez appliquer un logarithme ",
              "décalé log(x + c) avec c = %.4g, ou choisir une autre transformation."),
  en = paste0("The logarithm is undefined for negative or zero values (series minimum ",
              "= %.4g). You can apply a shifted logarithm log(x + c) with c = %.4g, ",
              "or choose another transformation.")
)

MSG$prep_tf_sqrt_undefined <- list(
  fr = paste0("La racine carrée n'est pas définie pour des valeurs négatives ",
              "(minimum = %.4g). Décalez la série (c = %.4g) ou choisissez une autre ",
              "transformation."),
  en = paste0("The square root is undefined for negative values (minimum = %.4g). ",
              "Shift the series (c = %.4g) or choose another transformation.")
)

MSG$prep_tf_boxcox_lambda_missing <- list(
  fr = "Le paramètre λ de la transformation de Box-Cox est manquant ou invalide.",
  en = "The λ parameter of the Box-Cox transformation is missing or invalid."
)

MSG$prep_tf_boxcox_positive <- list(
  fr = paste0("La transformation de Box-Cox exige des valeurs strictement positives ",
              "(minimum = %.4g). Utilisez la forme décalée (c = %.4g) ou une autre ",
              "transformation."),
  en = paste0("The Box-Cox transformation requires strictly positive values (minimum ",
              "= %.4g). Use the shifted form (c = %.4g) or another transformation.")
)

MSG$prep_tf_boxcox_failed <- list(
  fr = "La transformation de Box-Cox a échoué : %s",
  en = "The Box-Cox transformation failed: %s"
)

MSG$prep_tf_unknown <- list(fr = "Transformation inconnue.", en = "Unknown transformation.")

MSG$prep_tf_shifted_suffix <- list(fr = " décalée (c = %.4g)", en = " shifted (c = %.4g)")

MSG$prep_tf_panel_before <- list(fr = "Avant (échelle d'origine)", en = "Before (original scale)")
MSG$prep_tf_panel_after <- list(fr = "Après (%s)", en = "After (%s)")

# ---- Volet ③ — Points atypiques ----------------------------------------------

MSG$prep_out_type_AO <- list(fr = "choc ponctuel (AO)", en = "additive outlier (AO)")
MSG$prep_out_type_LS <- list(fr = "changement de niveau (LS)", en = "level shift (LS)")
MSG$prep_out_type_TC <- list(fr = "choc transitoire (TC)", en = "transient change (TC)")
MSG$prep_out_type_IO <- list(fr = "choc innovationnel (IO)", en = "innovational outlier (IO)")

MSG$prep_out_tr_replace_adjusted <- list(
  fr = "remplacé par la valeur ajustée du modèle",
  en = "replaced by the model's fitted value"
)
MSG$prep_out_tr_replace_interpolated <- list(
  fr = "remplacé par interpolation linéaire",
  en = "replaced by linear interpolation"
)
MSG$prep_out_tr_winsorize <- list(
  fr = "winsorisé (ramené aux 5e/95e centiles)",
  en = "winsorized (clipped to the 5th/95th percentiles)"
)
MSG$prep_out_tr_keep_indicator <- list(
  fr = "conservé, avec création d'une indicatrice",
  en = "kept, with an indicator created"
)

MSG$prep_out_unavailable <- list(
  fr = paste0("Le module de détection des points atypiques n'est pas disponible sur le ",
              "serveur (bibliothèque non installée). Signalez-le à l'administrateur."),
  en = paste0("The outlier detection module is not available on the server (library ",
              "not installed). Report this to the administrator.")
)

MSG$prep_out_missing_values <- list(
  fr = paste0("La série contient encore des valeurs manquantes : complétez l'imputation ",
              "(volet ②) avant de détecter les points atypiques."),
  en = paste0("The series still contains missing values: complete the imputation ",
              "(section ②) before detecting outlier points.")
)

MSG$prep_out_detect_failed <- list(
  fr = "La détection des points atypiques n'a pas abouti sur cette série : %s",
  en = "Outlier detection did not succeed on this series: %s"
)

MSG$prep_out_none_selected <- list(
  fr = "Aucun point atypique sélectionné à traiter.",
  en = "No outlier point selected for treatment."
)

MSG$prep_out_adjusted_gone <- list(
  fr = "La série ajustée n'est plus disponible : relancez la détection.",
  en = "The adjusted series is no longer available: run the detection again."
)

MSG$prep_out_unknown_action <- list(
  fr = "Action de traitement des atypiques inconnue.",
  en = "Unknown outlier treatment action."
)

# ---- Volet ④ — Ruptures ------------------------------------------------------

MSG$prep_brk_date_absent <- list(
  fr = "Date de rupture absente du calendrier de la série.",
  en = "Break date absent from the series calendar."
)

MSG$prep_brk_date_too_close <- list(
  fr = "Date de rupture trop proche d'une extrémité pour un test de Chow fiable.",
  en = "Break date too close to an endpoint for a reliable Chow test."
)

MSG$prep_brk_chow_failed <- list(
  fr = "Le test de Chow n'a pas abouti : %s",
  en = "The Chow test did not succeed: %s"
)

MSG$prep_brk_chow_reject <- list(
  fr = paste0("H0 rejetée (F = %.3g, p = %.3g) : une rupture est plausible à cette date. ",
              "Elle reste CANDIDATE : verdict à la Stationnarisation."),
  en = paste0("H0 rejected (F = %.3g, p = %.3g): a break is plausible at this date. ",
              "It stays a CANDIDATE: the verdict comes at Stationarization.")
)

MSG$prep_brk_chow_noreject <- list(
  fr = "H0 non rejetée (F = %.3g, p = %.3g) : pas de rupture décelée à cette date précise.",
  en = "H0 not rejected (F = %.3g, p = %.3g): no break detected at that precise date."
)

MSG$prep_brk_supf_failed <- list(
  fr = "Le test sup-F n'a pas abouti : %s",
  en = "The sup-F test did not succeed: %s"
)

MSG$prep_brk_supf_reject <- list(
  fr = paste0("Rupture significative (sup-F = %.3g, p = %.3g) : date la plus probable %s. ",
              "Elle reste CANDIDATE : verdict à la Stationnarisation."),
  en = paste0("Significant break (sup-F = %.3g, p = %.3g): most likely date %s. ",
              "It stays a CANDIDATE: the verdict comes at Stationarization.")
)

MSG$prep_brk_supf_noreject <- list(
  fr = "Pas de rupture significative (sup-F = %.3g, p = %.3g) au seuil d'Andrews.",
  en = "No significant break (sup-F = %.3g, p = %.3g) at the Andrews threshold."
)

MSG$prep_brk_bp_failed <- list(
  fr = "La procédure de Bai-Perron n'a pas abouti : %s",
  en = "The Bai-Perron procedure did not succeed: %s"
)

# Libellé affiché du critère qui a tranché. La valeur INTERNE reste
# "utilisateur" / "LWZ" (elle est comparée par identical() plus loin) : seul ce
# libellé change de langue.
MSG$prep_brk_criterion_user <- list(fr = "utilisateur", en = "user")

MSG$prep_brk_bp_none <- list(
  fr = paste0("Aucune rupture retenue : le modèle sans rupture est préféré (critère %s ; ",
              "le BIC en aurait retenu %d). Chaque segment doit compter au moins %d observations."),
  en = paste0("No break kept: the model without a break is preferred (criterion %s; ",
              "the BIC would have kept %d). Each segment must hold at least %d observations.")
)

MSG$prep_brk_bp_interval <- list(
  fr = "%s (intervalle %s à %s)",
  en = "%s (interval %s to %s)"
)

MSG$prep_brk_bp_kept <- list(
  fr = "%d rupture(s) retenue(s) par le critère %s : %s.",
  en = "%d break(s) kept by the %s criterion: %s."
)

MSG$prep_brk_bp_bic_disagree <- list(
  fr = paste0("Le BIC en retiendrait %d. Le LWZ fait foi ici : il pénalise plus lourdement ",
              "chaque rupture ajoutée, là où le BIC en surestime le nombre dès que les ",
              "erreurs sont autocorrélées."),
  en = paste0("The BIC would keep %d. The LWZ prevails here: it penalizes each added ",
              "break more heavily, whereas the BIC overstates their number as soon as ",
              "the errors are autocorrelated.")
)

MSG$prep_brk_bp_at_cap <- list(
  fr = paste0("ATTENTION : ce nombre est le MAXIMUM autorisé (%d, imposé par une longueur ",
              "minimale de %d observations par segment). Le critère n'a donc pas choisi, il ",
              "a buté sur la limite : le nombre de ruptures n'est pas identifié."),
  en = paste0("WARNING: this number is the MAXIMUM allowed (%d, imposed by a minimum ",
              "length of %d observations per segment). The criterion therefore did not ",
              "choose, it hit the ceiling: the number of breaks is not identified.")
)

MSG$prep_brk_bp_still_candidates <- list(
  fr = paste0("Ces ruptures restent CANDIDATES : leur verdict est rendu conjointement avec ",
              "la racine unitaire, à l'étape Stationnarisation."),
  en = paste0("These breaks stay CANDIDATES: their verdict is delivered jointly with the ",
              "unit root, at the Stationarization step.")
)

# ---- Volet ⑤ — Effets de calendrier ------------------------------------------

MSG$prep_ce_freq_na <- list(
  fr = paste0("Les effets de calendrier (jours ouvrables, année bissextile) ne concernent ",
              "que les séries mensuelles ou trimestrielles : ce volet ne s'applique pas ici."),
  en = paste0("Calendar effects (working days, leap year) only concern monthly or ",
              "quarterly series: this section does not apply here.")
)

MSG$prep_ce_incomplete <- list(
  fr = "La série doit être complète (imputée) avant l'analyse des effets de calendrier.",
  en = "The series must be complete (imputed) before analysing calendar effects."
)

MSG$prep_ce_method_x13 <- list(
  fr = "régression X-13ARIMA-SEATS",
  en = "X-13ARIMA-SEATS regression"
)

MSG$prep_ce_method_fallback <- list(
  fr = paste0("régression sur le nombre de jours ouvrables et l'année bissextile ",
              "(le moteur X-13ARIMA-SEATS n'est pas installé sur le serveur)"),
  en = paste0("regression on the number of working days and the leap year ",
              "(the X-13ARIMA-SEATS engine is not installed on the server)")
)

MSG$prep_ce_regression_failed <- list(
  fr = "La régression des effets de calendrier a échoué : %s",
  en = "The calendar effects regression failed: %s"
)

MSG$prep_ce_td <- list(fr = "jours ouvrables", en = "working days")
MSG$prep_ce_leap <- list(fr = "année bissextile", en = "leap year")

MSG$prep_ce_panel_before <- list(fr = "Avant", en = "Before")
MSG$prep_ce_panel_after <- list(fr = "Après (effets retirés)", en = "After (effects removed)")

# ---- Résolution des volets ---------------------------------------------------

MSG$prep_volet_quality <- list(fr = "Qualité des données", en = "Data quality")
MSG$prep_volet_transform <- list(fr = "Transformation", en = "Transformation")
MSG$prep_volet_outliers <- list(fr = "Points atypiques", en = "Outlier points")
MSG$prep_volet_breaks <- list(fr = "Ruptures", en = "Breaks")

MSG$prep_act_duplicates <- list(fr = "%d date(s) en double", en = "%d duplicate date(s)")
MSG$prep_act_gaps <- list(fr = "%d période(s) manquante(s)", en = "%d missing period(s)")
MSG$prep_act_and <- list(fr = " et ", en = " and ")

MSG$prep_act_fix_calendar <- list(
  fr = "corriger le calendrier (%s), ou décider de ne rien corriger",
  en = "fix the calendar (%s), or decide to fix nothing"
)
MSG$prep_act_validate_calendar <- list(
  fr = "valider le calendrier, ou décider de ne rien corriger",
  en = "validate the calendar, or decide to fix nothing"
)
MSG$prep_act_impute <- list(
  fr = "imputer %d valeur(s) manquante(s)",
  en = "impute %d missing value(s)"
)
MSG$prep_act_run_missing_detect <- list(
  fr = "lancer la détection des valeurs manquantes",
  en = "run the missing-value detection"
)
MSG$prep_act_transform <- list(
  fr = "appliquer une transformation, ou choisir « aucune »",
  en = "apply a transformation, or choose \"none\""
)
MSG$prep_act_outliers <- list(
  fr = "traiter les points atypiques détectés, ou décider de n'en traiter aucun",
  en = "treat the detected outlier points, or decide to treat none of them"
)
MSG$prep_act_breaks <- list(
  fr = "trancher le sort des ruptures candidates (conserver, écarter, ou aucune action)",
  en = "settle the candidate breaks (keep, discard, or no action)"
)
MSG$prep_act_generic <- list(fr = "résoudre ce volet", en = "resolve this section")

# ---- Récit d'étape -----------------------------------------------------------
# Les intitulés ci-dessous voyagent jusqu'au frontend, où VOLET_ICON (dans
# VoletFinalisation.jsx) les utilise comme CLÉS de recherche d'icône : la table
# côté client porte les deux langues. Toute modification ici doit y être reportée.

MSG$prep_sum_volet_structure <- list(fr = "Structure temporelle", en = "Time structure")
MSG$prep_sum_volet_missing <- list(fr = "Valeurs manquantes", en = "Missing values")
MSG$prep_sum_volet_structure_missing <- list(
  fr = "Structure et manquants",
  en = "Structure and missing values"
)
MSG$prep_sum_volet_transform <- list(fr = "Transformation", en = "Transformation")
MSG$prep_sum_volet_outliers <- list(fr = "Points atypiques", en = "Outlier points")
MSG$prep_sum_volet_breaks <- list(fr = "Ruptures", en = "Breaks")
MSG$prep_sum_volet_calendar <- list(fr = "Effets de calendrier", en = "Calendar effects")

MSG$prep_sum_sep <- list(fr = " ; ", en = "; ")

MSG$prep_sum_calendar_fixed <- list(fr = "Calendrier corrigé : %s.", en = "Calendar fixed: %s.")
MSG$prep_sum_fix_applied <- list(fr = "correction appliquée", en = "fix applied")

MSG$prep_sum_missing_imputed <- list(
  fr = "Valeurs manquantes imputées (%s).",
  en = "Missing values imputed (%s)."
)
MSG$prep_sum_method_unspecified <- list(fr = "méthode non précisée", en = "method not specified")

MSG$prep_sum_no_correction_needed <- list(
  fr = "Aucune correction nécessaire : calendrier régulier et série complète.",
  en = "No correction needed: regular calendar and complete series."
)

MSG$prep_sum_no_transform <- list(
  fr = "Aucune transformation de variance appliquée (choix assumé).",
  en = "No variance transformation applied (a deliberate choice)."
)
MSG$prep_sum_transform_applied <- list(fr = "%s appliquée.", en = "%s applied.")

MSG$prep_sum_kept <- list(fr = "conservé", en = "kept")
MSG$prep_sum_outliers <- list(
  fr = "%d point(s) atypique(s) détecté(s) ; traitement retenu : %s.",
  en = "%d outlier point(s) detected; treatment chosen: %s."
)

MSG$prep_sum_breaks_kept <- list(
  fr = paste0("%d rupture(s) conservée(s) comme candidate(s) (%s). Leur verdict sera ",
              "rendu à la Stationnarisation."),
  en = paste0("%d break(s) kept as candidate(s) (%s). Their verdict will be delivered ",
              "at Stationarization.")
)
MSG$prep_sum_breaks_discarded <- list(
  fr = "%d rupture(s) testée(s), toutes écartées.",
  en = "%d break(s) tested, all discarded."
)

MSG$prep_sum_ce_removed <- list(
  fr = "Effets de calendrier retirés (%s).",
  en = "Calendar effects removed (%s)."
)
MSG$prep_sum_ce_significant <- list(fr = "effets significatifs", en = "significant effects")

MSG$prep_sum_ce_na_annual <- list(
  fr = paste0("Sans objet en fréquence annuelle : les jours ouvrables et l'année ",
              "bissextile se mesurent à l'intérieur d'une année."),
  en = paste0("Not applicable at annual frequency: working days and the leap year are ",
              "measured within a year.")
)

MSG$prep_sum_note <- list(
  fr = paste0("Cette version préparée sera figée au moment de terminer l'étape, et ",
              "servira de base à toute la suite du parcours."),
  en = paste0("This prepared version will be frozen when the step is finished, and will ",
              "serve as the basis for the whole rest of the journey.")
)

# ---- Graphiques (prepare_plots.R) --------------------------------------------

MSG$prep_plot_leg_present <- list(fr = "Présent", en = "Present")
MSG$prep_plot_leg_gap <- list(fr = "Trou (manquant)", en = "Gap (missing)")
MSG$prep_plot_leg_duplicate <- list(fr = "Doublon", en = "Duplicate")

MSG$prep_plot_cap_calendar <- list(
  fr = "Chaque case représente une période attendue du calendrier régulier.",
  en = "Each cell is one period expected by the regular calendar."
)
MSG$prep_plot_cap_missing <- list(
  fr = "Plages de valeurs manquantes surlignées.",
  en = "Runs of missing values highlighted."
)
MSG$prep_plot_cap_imputed <- list(
  fr = "Valeurs imputées en surbrillance.",
  en = "Imputed values highlighted."
)
MSG$prep_plot_cap_outliers <- list(
  fr = "Points atypiques repérés sur la série transformée.",
  en = "Outlier points marked on the transformed series."
)

MSG$prep_plot_out_AO <- list(fr = "Choc ponctuel (AO)", en = "Additive outlier (AO)")
MSG$prep_plot_out_LS <- list(fr = "Changement de niveau (LS)", en = "Level shift (LS)")
MSG$prep_plot_out_TC <- list(fr = "Choc transitoire (TC)", en = "Transient change (TC)")
MSG$prep_plot_out_IO <- list(fr = "Choc innovationnel (IO)", en = "Innovational outlier (IO)")

MSG$prep_plot_y_fstat <- list(fr = "Statistique F", en = "F statistic")
MSG$prep_plot_x_nbreaks <- list(fr = "Nombre de ruptures", en = "Number of breaks")
MSG$prep_plot_cap_bic <- list(
  fr = paste0("Point plein : nombre retenu (LWZ). Cercle creux : argmin du BIC. ",
              "Chaque facette a sa propre echelle verticale."),
  en = paste0("Filled point: number kept (LWZ). Hollow circle: argmin of the BIC. ",
              "Each facet has its own vertical scale.")
)

# ---- Routeur (routes/prepare.R) ----------------------------------------------

MSG$prep_r_cal_clean <- list(
  fr = "Calendrier régulier : aucun doublon, aucun trou, aucune date hors grille. Rien à corriger.",
  en = "Regular calendar: no duplicate, no gap, no off-grid date. Nothing to fix."
)
MSG$prep_r_cal_off_grid <- list(
  fr = "%d date(s) hors du pas régulier",
  en = "%d date(s) off the regular step"
)
MSG$prep_r_cal_gaps <- list(
  fr = "%d période(s) manquante(s) sur %d plage(s)",
  en = "%d missing period(s) over %d range(s)"
)
MSG$prep_r_cal_anomalies <- list(
  fr = "Anomalies de calendrier détectées : %s.",
  en = "Calendar anomalies detected: %s."
)
MSG$prep_r_cal_unknown_action <- list(
  fr = "Action de calendrier inconnue.",
  en = "Unknown calendar action."
)
MSG$prep_r_keep_first <- list(fr = "première valeur", en = "first value")
MSG$prep_r_keep_last <- list(fr = "dernière valeur", en = "last value")
MSG$prep_r_keep_mean <- list(fr = "moyenne", en = "mean")
MSG$prep_r_dup_merged <- list(
  fr = "%d groupe(s) de doublons fusionné(s) (%s) ; %d ligne(s) supprimée(s).",
  en = "%d group(s) of duplicates merged (%s); %d row(s) removed."
)
MSG$prep_r_gaps_inserted <- list(
  fr = "%d période(s) manquante(s) insérée(s) dans le calendrier (valeurs à imputer au volet suivant).",
  en = "%d missing period(s) inserted into the calendar (values to impute in the next section)."
)
MSG$prep_r_agg_sum <- list(fr = "somme (série de flux)", en = "sum (flow series)")
MSG$prep_r_agg_mean <- list(fr = "moyenne (série de stock)", en = "mean (stock series)")
MSG$prep_r_agg_done <- list(
  fr = "Agrégation vers la fréquence %s par %s : %d observations regroupées en %d.",
  en = "Aggregation to the %s frequency by %s: %d observations grouped into %d."
)
MSG$prep_r_cal_none <- list(
  fr = "Décision explicite : le calendrier est conservé tel quel (aucune correction).",
  en = "Explicit decision: the calendar is kept as it is (no correction)."
)
MSG$prep_r_log_structure <- list(fr = "Structure temporelle : %s", en = "Time structure: %s")

MSG$prep_r_missing_none <- list(
  fr = "Série complète : aucune valeur manquante.",
  en = "Complete series: no missing value."
)
MSG$prep_r_missing_count <- list(
  fr = paste0("%d valeur(s) manquante(s) sur %d (%.1f %%), réparties en %d plage(s). ",
              "Une imputation est nécessaire avant la transformation."),
  en = paste0("%d missing value(s) out of %d (%.1f %%), spread over %d range(s). ",
              "An imputation is needed before the transformation.")
)
MSG$prep_r_log_imputed <- list(
  fr = "Valeurs manquantes (série « %s ») : %d point(s) imputé(s) par %s.",
  en = "Missing values (series “%s”): %d point(s) imputed by %s."
)
MSG$prep_r_imputed_complete <- list(
  fr = paste0("%d valeur(s) imputée(s) par %s. La série est maintenant complète : ",
              "vous pouvez passer à la transformation."),
  en = paste0("%d value(s) imputed by %s. The series is now complete: you can move on ",
              "to the transformation.")
)
MSG$prep_r_imputed_partial <- list(
  fr = paste0("%d valeur(s) imputée(s) par %s, mais %d valeur(s) restent manquantes ",
              "(souvent en début ou fin de série). Complétez-les avant de poursuivre."),
  en = paste0("%d value(s) imputed by %s, but %d value(s) are still missing (often at ",
              "the start or the end of the series). Fill them before moving on.")
)

MSG$prep_r_tf_nothing_to_replot <- list(
  fr = "Rien à redessiner : aucune transformation n'a encore été appliquée.",
  en = "Nothing to redraw: no transformation has been applied yet."
)
MSG$prep_r_log_transform <- list(
  fr = "Transformation (série « %s ») : %s appliquée.",
  en = "Transformation (series “%s”): %s applied."
)
MSG$prep_r_tf_none_applied <- list(
  fr = "Aucune transformation appliquée : la série reste à son échelle d'origine.",
  en = "No transformation applied: the series stays on its original scale."
)
MSG$prep_r_tf_applied <- list(
  fr = paste0("%s appliquée. Les volets suivants (atypiques, ruptures) travailleront sur ",
              "cette échelle ; l'inversion sera automatique au moment des prévisions."),
  en = paste0("%s applied. The next sections (outliers, breaks) will work on this scale; ",
              "the inversion will be automatic at forecasting time.")
)

MSG$prep_r_out_nothing_to_replot_detect <- list(
  fr = "Rien à redessiner : aucune détection en mémoire.",
  en = "Nothing to redraw: no detection in memory."
)
MSG$prep_r_out_nothing_to_replot_treat <- list(
  fr = "Rien à redessiner : aucun traitement en mémoire.",
  en = "Nothing to redraw: no treatment in memory."
)
MSG$prep_r_out_recovery <- list(
  fr = paste0("La détection n'a pas abouti : le modèle ARIMA sur lequel elle s'appuie ",
              "n'a pas pu être estimé sur cette série. Vous pouvez poursuivre en ",
              "déclarant explicitement qu'aucun point atypique ne sera traité ; ",
              "l'analyse le mentionnera, plutôt que de laisser croire qu'il n'y en avait ",
              "aucun."),
  en = paste0("Detection did not succeed: the ARIMA model it relies on could not be ",
              "estimated on this series. You can move on by explicitly declaring that no ",
              "outlier point will be treated; the analysis will say so, rather than let ",
              "it be assumed there were none.")
)
MSG$prep_r_out_ls_bridge <- list(
  fr = paste0("%d changement(s) de niveau (LS) détecté(s) : proposé(s) automatiquement ",
              "comme candidat(s) de rupture au volet suivant."),
  en = paste0("%d level shift(s) (LS) detected: automatically proposed as break ",
              "candidate(s) in the next section.")
)
MSG$prep_r_out_none_found <- list(
  fr = "Aucun point atypique détecté au seuil retenu (modèle %s).",
  en = "No outlier point detected at the chosen threshold (model %s)."
)
MSG$prep_r_out_found <- list(
  fr = "%d point(s) atypique(s) détecté(s) par la méthode conjointe ARIMA + effets (modèle %s, seuil %.2g).",
  en = "%d outlier point(s) detected by the joint ARIMA + effects method (model %s, threshold %.2g)."
)
MSG$prep_r_out_motive_failed <- list(
  fr = "la détection n'ayant pas abouti sur cette série",
  en = "detection having failed on this series"
)
MSG$prep_r_out_motive_explicit <- list(fr = "décision explicite", en = "explicit decision")
MSG$prep_r_log_out_none <- list(
  fr = "Atypiques (série « %s ») : aucun point traité (%s).",
  en = "Outliers (series “%s”): no point treated (%s)."
)
MSG$prep_r_out_untreated <- list(fr = "non traité(s)", en = "untreated")
MSG$prep_r_out_verdict_none <- list(
  fr = "Aucun point atypique traité (%s).",
  en = "No outlier point treated (%s)."
)
MSG$prep_r_out_rerun_detect <- list(
  fr = "Relancez la détection des atypiques avant de les traiter.",
  en = "Run the outlier detection again before treating them."
)
MSG$prep_r_log_out_treated <- list(
  fr = "Atypiques (série « %s ») : %d point(s) %s.",
  en = "Outliers (series “%s”): %d point(s) %s."
)
MSG$prep_r_out_verdict_treated <- list(
  fr = "%d point(s) atypique(s) %s.",
  en = "%d outlier point(s) %s."
)

MSG$prep_r_brk_candidates_note <- list(
  fr = "Chaque changement de niveau (LS) détecté au volet précédent est proposé comme candidat de rupture.",
  en = "Each level shift (LS) detected in the previous section is proposed as a break candidate."
)
MSG$prep_r_brk_need_date <- list(
  fr = "Indiquez une date de rupture à tester (aucun candidat disponible).",
  en = "Give a break date to test (no candidate available)."
)
MSG$prep_r_brk_chow_h0 <- list(
  fr = "Aucune rupture des coefficients à cette date.",
  en = "No break in the coefficients at this date."
)
MSG$prep_r_brk_chow_h1 <- list(
  fr = "Les coefficients diffèrent avant et après cette date.",
  en = "The coefficients differ before and after this date."
)
MSG$prep_r_brk_supf_h0 <- list(
  fr = "Aucune rupture sur l'ensemble de la période testée.",
  en = "No break over the whole period tested."
)
MSG$prep_r_brk_supf_h1 <- list(
  fr = "Il existe une rupture à une date (inconnue) de la période.",
  en = "There is a break at some (unknown) date of the period."
)
MSG$prep_r_brk_nothing_to_replot_supf <- list(
  fr = "Rien à redessiner : aucun test sup-F en mémoire.",
  en = "Nothing to redraw: no sup-F test in memory."
)
MSG$prep_r_brk_nothing_to_replot_bp <- list(
  fr = "Rien à redessiner : aucune procédure de Bai-Perron en mémoire.",
  en = "Nothing to redraw: no Bai-Perron procedure in memory."
)
MSG$prep_r_brk_unknown_decision <- list(
  fr = "Décision de rupture inconnue.",
  en = "Unknown break decision."
)
MSG$prep_r_brk_select_date <- list(
  fr = "Sélectionnez au moins une date de rupture.",
  en = "Select at least one break date."
)
MSG$prep_r_brk_kind_trend <- list(fr = "tendance", en = "trend")
MSG$prep_r_brk_kind_level <- list(fr = "niveau", en = "level")
MSG$prep_r_brk_decision_keep <- list(
  fr = paste0("%d rupture(s) conservée(s) comme candidate(s) (indicatrices de %s créées) ; ",
              "verdict en attente de la Stationnarisation."),
  en = paste0("%d break(s) kept as candidate(s) (%s dummies created); verdict pending ",
              "at Stationarization.")
)
MSG$prep_r_brk_decision_discard <- list(
  fr = "%d rupture(s) écartée(s).",
  en = "%d break(s) discarded."
)
MSG$prep_r_brk_decision_none <- list(
  fr = "Aucune action sur les ruptures (décision explicite).",
  en = "No action on the breaks (explicit decision)."
)
MSG$prep_r_log_breaks <- list(fr = "Ruptures : %s", en = "Breaks: %s")
MSG$prep_r_brk_reminder <- list(
  fr = paste0("Ces ruptures restent des candidates : leur verdict sera tranché à la ",
              "Stationnarisation, avec les tests de racine unitaire."),
  en = paste0("These breaks remain candidates: their verdict will be settled at ",
              "Stationarization, with the unit root tests.")
)

MSG$prep_r_ce_significant <- list(
  fr = "Au moins un effet de calendrier est significatif : vous pouvez le retirer de la série.",
  en = "At least one calendar effect is significant: you can remove it from the series."
)
MSG$prep_r_ce_none_significant <- list(
  fr = "Aucun effet de calendrier significatif : rien à retirer.",
  en = "No significant calendar effect: nothing to remove."
)
MSG$prep_r_ce_nothing_to_replot <- list(
  fr = "Rien à redessiner : aucun retrait d'effet en mémoire.",
  en = "Nothing to redraw: no effect removal in memory."
)
MSG$prep_r_ce_nothing_removed <- list(
  fr = "Aucun effet significatif à retirer : la série est inchangée.",
  en = "No significant effect to remove: the series is unchanged."
)
MSG$prep_r_log_ce <- list(
  fr = "Effets de calendrier (série « %s ») : %s retiré(s).",
  en = "Calendar effects (series “%s”): %s removed."
)
MSG$prep_r_ce_removed <- list(
  fr = "Effet(s) de calendrier retiré(s) : %s.",
  en = "Calendar effect(s) removed: %s."
)

MSG$prep_r_finish_blocker_item <- list(fr = "%s (%s)", en = "%s (%s)")
MSG$prep_r_finish_blocker_series <- list(fr = "%s : %s", en = "%s: %s")
MSG$prep_r_finish_unresolved <- list(
  fr = paste0("Certaines séries ont des volets non résolus (traiter ou décider ",
              "explicitement de ne rien faire) : %s."),
  en = paste0("Some series have unresolved sections (treat them, or explicitly decide to ",
              "do nothing): %s.")
)
MSG$prep_r_log_finish <- list(
  fr = paste0("Préparation terminée : %d série(s), %d imputation(s), %d transformation(s), ",
              "%d atypique(s) traité(s), %d rupture(s) candidate(s)."),
  en = paste0("Preparation finished: %d series, %d imputation(s), %d transformation(s), ",
              "%d outlier(s) treated, %d candidate break(s).")
)
MSG$prep_r_finish_verdict <- list(
  fr = "Préparation figée. La série préparée servira de base à la Stationnarisation, désormais déverrouillée.",
  en = "Preparation frozen. The prepared series will serve as the basis for Stationarization, now unlocked."
)

# ---- Ruptures communes (mv_common_breaks, multivariate_helpers.R) -------------
# Cette fonction sert la carte « Ruptures communes aux séries » du volet ④ de la
# Préparation : ses messages vivent donc dans ce catalogue, même si le helper est
# rangé avec la couche transversale.

MSG$prep_mv_no_candidate <- list(
  fr = paste0("Aucune rupture candidate n'a encore été conservée. Testez les ",
              "ruptures série par série, puis revenez : les dates proches d'une ",
              "série à l'autre seront rapprochées ici."),
  en = paste0("No candidate break has been kept yet. Test the breaks series by ",
              "series, then come back: dates that are close from one series to ",
              "another will be brought together here.")
)

MSG$prep_mv_none_shared <- list(
  fr = paste0("Aucune date de rupture n'est partagée par plusieurs séries. Chaque ",
              "rupture semble propre à sa série. Ce rapprochement lit des résultats ",
              "obtenus série par série ; il ne remplace pas un test de rupture en ",
              "système (Bai, 2000 ; Qu et Perron, 2007), hors du périmètre de l'application."),
  en = paste0("No break date is shared by several series. Each break looks specific ",
              "to its own series. This comparison reads results obtained series by ",
              "series; it does not replace a system break test (Bai, 2000; Qu and ",
              "Perron, 2007), which is outside the scope of the application.")
)

MSG$prep_mv_shared <- list(
  fr = paste0("%d date(s) de rupture reviennent sur au moins deux séries : c'est le ",
              "signe d'un choc commun plutôt que d'accidents indépendants. Ce ",
              "rapprochement lit des résultats obtenus série par série ; il ne remplace ",
              "pas un test de rupture en système (Bai, 2000 ; Qu et Perron, 2007), hors ",
              "du périmètre de l'application."),
  en = paste0("%d break date(s) recur on at least two series: that points to a common ",
              "shock rather than independent accidents. This comparison reads results ",
              "obtained series by series; it does not replace a system break test ",
              "(Bai, 2000; Qu and Perron, 2007), which is outside the scope of the ",
              "application.")
)
