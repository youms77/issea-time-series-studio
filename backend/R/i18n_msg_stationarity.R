# ==============================================================================
# ISSEA Time Series Studio — Catalogue i18n : module Stationnarisation (T3)
# ------------------------------------------------------------------------------
# Complète MSG (backend/R/i18n.R). Couvre backend/R/stationarity_helpers.R,
# backend/R/stationarity_plots.R et backend/R/routes/stationarity.R.
#
# ATTENTION : stationarity_helpers.R utilise `tr` comme nom de variable locale
# (`tr <- tryCatch(r@testreg, ...)`). Tous les appels de ce module passent donc
# par l'alias tr_(), jamais par tr() nu.
#
# NE SONT PAS TRADUITS (valeurs d'ENUM échangées avec le frontend et stockées
# dans le contexte de session) : "déterministe"/"stochastique",
# "confirmée"/"écartée"/"en_attente", "stationnaire"/"stationnaire_tendance"/
# "assumé stationnaire"/"a_revoir"/"non_stationnaire", "niveau"/"tendance",
# "DS"/"TS"/"stationnaire", "posé". Seul leur LIBELLÉ affiché change de langue.
# ==============================================================================

# ---- Garde commune des endpoints ---------------------------------------------

MSG$stat_session_expired <- list(
  fr = "Session introuvable ou expirée. Importez de nouveau vos données.",
  en = "Session not found or expired. Import your data again."
)

MSG$stat_no_prepared <- list(
  fr = paste0("Aucune série préparée : terminez d'abord l'étape Préparation (le bouton ",
              "« Terminer la préparation » fige la série qui sert de base ici)."),
  en = paste0("No prepared series: finish the Preparation step first (the \"Finish the ",
              "preparation\" button freezes the series used as the basis here).")
)

MSG$stat_invalid_series <- list(
  fr = "Série invalide ou absente.",
  en = "Invalid or missing series."
)

# ---- Volet ① — Forme de tendance ---------------------------------------------

MSG$stat_term_intercept <- list(fr = "constante", en = "intercept")
MSG$stat_term_logt <- list(fr = "log(t)", en = "log(t)")

MSG$stat_form_linear <- list(fr = "Linéaire", en = "Linear")
MSG$stat_form_quadratic <- list(fr = "Quadratique", en = "Quadratic")
MSG$stat_form_cubic <- list(fr = "Cubique", en = "Cubic")
MSG$stat_form_exponential <- list(fr = "Exponentielle", en = "Exponential")
MSG$stat_form_logarithmic <- list(fr = "Logarithmique", en = "Logarithmic")

MSG$stat_excluded_transform <- list(
  fr = paste0("Formes exponentielle et logarithmique non proposées : une transformation ",
              "stabilisatrice a été appliquée en Préparation, qui les ramène déjà à une droite."),
  en = paste0("Exponential and logarithmic shapes not offered: a stabilizing transformation ",
              "was applied in Preparation, which already turns them into a straight line.")
)

MSG$stat_excluded_positive <- list(
  fr = paste0("Formes exponentielle et logarithmique non proposées : elles exigent des valeurs ",
              "strictement positives, or la série n'en a pas."),
  en = paste0("Exponential and logarithmic shapes not offered: they require strictly positive ",
              "values, and the series does not have them.")
)

MSG$stat_exp_note <- list(
  fr = "Ajustée sur log(v) ; AIC ramené à l'échelle d'origine pour rester comparable.",
  en = "Fitted on log(v); AIC brought back to the original scale to stay comparable."
)

# ---- Volet ② — Nature de la saisonnalité -------------------------------------

MSG$stat_hegy_fallback_note <- list(
  fr = paste0("Le test HEGY (paquet uroot) n'a pas pu être exécuté ; repli sur le test OCSB ",
              "via forecast::nsdiffs, qui tranche la même question (racine unitaire ",
              "saisonnière) par une autre voie."),
  en = paste0("The HEGY test (uroot package) could not be run; falling back on the OCSB test ",
              "via forecast::nsdiffs, which settles the same question (seasonal unit root) ",
              "by another route.")
)

# ---- Volet ③ — Stratégie séquentielle ADF ------------------------------------

MSG$stat_adf_ur_h0 <- list(
  fr = "La série a une racine unitaire (γ = 0).",
  en = "The series has a unit root (γ = 0)."
)

MSG$stat_adf_m3_name <- list(
  fr = "Modèle 3 (constante + tendance) : racine unitaire",
  en = "Model 3 (constant + trend): unit root"
)
MSG$stat_adf_m3_h1 <- list(
  fr = "La série est stationnaire autour d'une tendance déterministe.",
  en = "The series is stationary around a deterministic trend."
)
MSG$stat_adf_m3_method_detrend <- list(
  fr = "retirer la tendance déterministe estimée (détrendage par MCO).",
  en = "remove the estimated deterministic trend (OLS detrending)."
)
MSG$stat_adf_m3_note_ts <- list(
  fr = paste0("Racine unitaire rejetée dans le modèle 3 ; la tendance est significative ",
              "(p = %s) : série TS (stationnaire autour d'une tendance)."),
  en = paste0("Unit root rejected in model 3; the trend is significant (p = %s): TS series ",
              "(stationary around a trend).")
)
MSG$stat_adf_m3_method_none <- list(
  fr = "aucune transformation : la série est déjà stationnaire (tout au plus la centrer).",
  en = "no transformation: the series is already stationary (centring it is enough at most)."
)
MSG$stat_adf_m3_note_stat <- list(
  fr = paste0("Racine unitaire rejetée dès le modèle 3, tendance non significative (p = %s) : ",
              "série stationnaire de niveau."),
  en = paste0("Unit root rejected as early as model 3, trend not significant (p = %s): series ",
              "stationary in level.")
)

MSG$stat_adf_phi3_name <- list(
  fr = "Modèle 3 : présence d'une tendance sous racine unitaire (φ₃)",
  en = "Model 3: presence of a trend under a unit root (φ₃)"
)
MSG$stat_adf_phi3_h0 <- list(
  fr = "Ni tendance ni dérive au-delà de la racine unitaire (γ = a₂ = 0).",
  en = "Neither trend nor drift beyond the unit root (γ = a₂ = 0)."
)
MSG$stat_adf_phi3_h1 <- list(
  fr = "Une tendance déterministe est présente.",
  en = "A deterministic trend is present."
)
MSG$stat_adf_phi3_method <- list(
  fr = "différencier la série (racine unitaire avec tendance ; une différence ordinaire retire les deux).",
  en = "difference the series (unit root with trend; one ordinary difference removes both)."
)
MSG$stat_adf_phi3_note <- list(
  fr = "Racine unitaire non rejetée et tendance présente (φ₃ significatif) : série DS avec tendance.",
  en = "Unit root not rejected and trend present (φ₃ significant): DS series with trend."
)

MSG$stat_adf_m2_name <- list(
  fr = "Modèle 2 (constante) : racine unitaire",
  en = "Model 2 (constant): unit root"
)
MSG$stat_adf_m2_h1 <- list(
  fr = "La série est stationnaire autour d'une moyenne non nulle.",
  en = "The series is stationary around a non-zero mean."
)
MSG$stat_adf_m2_method <- list(
  fr = "aucune différenciation : la série est stationnaire autour d'une moyenne (la centrer suffit).",
  en = "no differencing: the series is stationary around a mean (centring it is enough)."
)
MSG$stat_adf_m2_note <- list(
  fr = "Racine unitaire rejetée dans le modèle 2 : série stationnaire de niveau.",
  en = "Unit root rejected in model 2: series stationary in level."
)

MSG$stat_adf_phi1_name <- list(
  fr = "Modèle 2 : présence d'une dérive sous racine unitaire (φ₁)",
  en = "Model 2: presence of a drift under a unit root (φ₁)"
)
MSG$stat_adf_phi1_h0 <- list(
  fr = "Pas de dérive au-delà de la racine unitaire (a₀ = γ = 0).",
  en = "No drift beyond the unit root (a₀ = γ = 0)."
)
MSG$stat_adf_phi1_h1 <- list(
  fr = "Une dérive (constante) est présente.",
  en = "A drift (constant) is present."
)
MSG$stat_adf_phi1_method <- list(
  fr = "différencier la série (marche aléatoire avec dérive).",
  en = "difference the series (random walk with drift)."
)
MSG$stat_adf_phi1_note <- list(
  fr = "Racine unitaire non rejetée mais dérive présente (φ₁ significatif) : série DS avec dérive.",
  en = "Unit root not rejected but drift present (φ₁ significant): DS series with drift."
)

MSG$stat_adf_m1_name <- list(
  fr = "Modèle 1 (sans constante ni tendance) : racine unitaire",
  en = "Model 1 (no constant, no trend): unit root"
)
MSG$stat_adf_m1_h1 <- list(
  fr = "La série est stationnaire de moyenne nulle.",
  en = "The series is stationary with zero mean."
)
MSG$stat_adf_m1_method_none <- list(
  fr = "aucune différenciation : la série est stationnaire de moyenne nulle.",
  en = "no differencing: the series is stationary with zero mean."
)
MSG$stat_adf_m1_note_stat <- list(
  fr = "Racine unitaire rejetée dans le modèle 1 : série stationnaire (moyenne nulle).",
  en = "Unit root rejected in model 1: stationary series (zero mean)."
)
MSG$stat_adf_m1_method_diff <- list(
  fr = "différencier la série (marche aléatoire pure, sans dérive).",
  en = "difference the series (pure random walk, no drift)."
)
MSG$stat_adf_m1_note_ds <- list(
  fr = "Racine unitaire non rejetée jusqu'au modèle 1 : série DS (marche aléatoire pure).",
  en = "Unit root not rejected down to model 1: DS series (pure random walk)."
)

# ---- Volet ④ — Mise en stationnarité -----------------------------------------

MSG$stat_panel_before <- list(fr = "Avant (préparée)", en = "Before (prepared)")
MSG$stat_panel_after <- list(fr = "Après (stationnarisée)", en = "After (stationarized)")

# ---- Volet ⑤ — Validation croisée --------------------------------------------

MSG$stat_contra_ur_vs_kpss <- list(
  fr = paste("Un test au moins rejette la racine unitaire, mais les deux KPSS rejettent la",
             "stationnarité, de niveau comme autour d'une tendance. Aucune des deux formes",
             "de stationnarité ne tient : il reste vraisemblablement une rupture non traitée,",
             "ou un retard mal choisi."),
  en = paste("At least one test rejects the unit root, but both KPSS reject stationarity,",
             "in level as well as around a trend. Neither form of stationarity holds: there",
             "is most likely an untreated break, or a badly chosen lag.")
)

MSG$stat_contra_kpss_vs_ur <- list(
  fr = paste("Aucun test ne rejette la racine unitaire, alors que le KPSS ne rejette pas la",
             "stationnarité. C'est la situation classique de faible puissance : sur un",
             "échantillon court, ni l'un ni l'autre ne tranche. Allonger l'échantillon, ou",
             "décider explicitement de ce que vous retenez."),
  en = paste("No test rejects the unit root, while the KPSS does not reject stationarity.",
             "This is the classic low-power situation: on a short sample, neither one",
             "settles the matter. Lengthen the sample, or explicitly decide what you keep.")
)

MSG$stat_rule <- list(
  fr = paste("Règle appliquée : chaque test de racine unitaire est lu contre le KPSS qui teste",
             "la même forme déterministe. Stationnaire DE NIVEAU si ADF et Phillips-Perron avec",
             "constante rejettent la racine unitaire et que le KPSS de niveau ne rejette pas ;",
             "stationnaire AUTOUR D'UNE TENDANCE si, avec constante et tendance, ils rejettent",
             "tandis que le KPSS de niveau rejette et que le KPSS de tendance, lui, ne rejette pas."),
  en = paste("Rule applied: each unit root test is read against the KPSS that tests the same",
             "deterministic form. Stationary IN LEVEL if ADF and Phillips-Perron with a constant",
             "reject the unit root and the level KPSS does not reject; stationary AROUND A TREND",
             "if, with constant and trend, they reject while the level KPSS rejects and the trend",
             "KPSS does not.")
)

MSG$stat_ur_h0 <- list(
  fr = "Racine unitaire (non stationnaire).",
  en = "Unit root (non-stationary)."
)
MSG$stat_h1_mean <- list(
  fr = "Stationnaire autour d'une moyenne.",
  en = "Stationary around a mean."
)
MSG$stat_h1_trend <- list(
  fr = "Stationnaire autour d'une tendance.",
  en = "Stationary around a trend."
)
MSG$stat_kpss_h0_level <- list(fr = "Stationnaire de niveau.", en = "Stationary in level.")
MSG$stat_kpss_h0_trend <- list(
  fr = "Stationnaire autour d'une tendance.",
  en = "Stationary around a trend."
)
MSG$stat_kpss_h1 <- list(fr = "Non stationnaire.", en = "Non-stationary.")

# ---- Libellés des verdicts (miroir de src/lib/verdicts.js) -------------------

MSG$stat_verdict_stationnaire <- list(fr = "stationnaire", en = "stationary")
MSG$stat_verdict_stationnaire_tendance <- list(
  fr = "stationnaire autour d'une tendance",
  en = "stationary around a trend"
)
MSG$stat_verdict_assume <- list(fr = "assumée stationnaire", en = "assumed stationary")
MSG$stat_verdict_a_revoir <- list(fr = "à revoir", en = "to be revisited")
MSG$stat_verdict_non_stationnaire <- list(
  fr = "encore non stationnaire",
  en = "still non-stationary"
)
MSG$stat_verdict_none <- list(fr = "non posé", en = "not settled")

# ---- Volet ⑥ — Identification ARMA -------------------------------------------

MSG$stat_reading_white_noise <- list(
  fr = paste0("Ni l'ACF ni la PACF ne montrent de structure marquée : un bruit blanc ",
              "(ARMA(0,0)) est plausible, à confirmer à la modélisation."),
  en = paste0("Neither the ACF nor the PACF shows a marked structure: white noise ",
              "(ARMA(0,0)) is plausible, to be confirmed at the modeling step.")
)
MSG$stat_reading_ar <- list(
  fr = paste0("La PACF se coupe après le retard %d alors que l'ACF décroît progressivement : ",
              "lecture compatible avec un AR(%d). Un MA d'ordre supérieur produit parfois le ",
              "même dessin : la comparaison des critères d'information, à la modélisation, ",
              "tranchera."),
  en = paste0("The PACF cuts off after lag %d while the ACF decays gradually: a reading ",
              "consistent with an AR(%d). A higher-order MA sometimes produces the same ",
              "picture: comparing the information criteria at the modeling step will settle it.")
)
MSG$stat_reading_ma <- list(
  fr = paste0("L'ACF se coupe après le retard %d alors que la PACF décroît progressivement : ",
              "lecture compatible avec un MA(%d). À confirmer par les critères d'information ",
              "à la modélisation."),
  en = paste0("The ACF cuts off after lag %d while the PACF decays gradually: a reading ",
              "consistent with an MA(%d). To be confirmed by the information criteria at the ",
              "modeling step.")
)
MSG$stat_reading_arma <- list(
  fr = paste0("ACF et PACF décroissent toutes deux sans coupure franche : un modèle ARMA mixte ",
              "(p≈%d, q≈%d) est probable. C'est le cas où la lecture graphique est la moins ",
              "sûre : ne retenez ces ordres que comme point de départ."),
  en = paste0("Both the ACF and the PACF decay without a clean cut-off: a mixed ARMA model ",
              "(p≈%d, q≈%d) is likely. This is the case where the graphical reading is least ",
              "reliable: keep these orders only as a starting point.")
)
MSG$stat_reading_seasonal_spike <- list(
  fr = paste0("Un pic subsiste au retard saisonnier %d : une composante saisonnière (P/Q) ",
              "pourra être ajoutée au modèle."),
  en = paste0("A spike remains at seasonal lag %d: a seasonal component (P/Q) may be added ",
              "to the model.")
)

# ---- Résolution des volets ---------------------------------------------------

MSG$stat_volet_trend <- list(fr = "Forme de tendance", en = "Trend shape")
MSG$stat_volet_seasonality <- list(fr = "Nature saisonnière", en = "Seasonal nature")
MSG$stat_volet_unitroot <- list(fr = "Racine unitaire", en = "Unit root")
MSG$stat_volet_transform <- list(fr = "Mise en stationnarité", en = "Making it stationary")
MSG$stat_volet_validation <- list(fr = "Validation", en = "Validation")

MSG$stat_action_run_validation <- list(
  fr = "lancer la validation croisée au volet ⑤",
  en = "run the cross-validation in section ⑤"
)
MSG$stat_action_adjust <- list(
  fr = paste0("le verdict est « %s » : ajustez la mise en stationnarité au volet ④ puis ",
              "revalidez, ou assumez explicitement la stationnarité"),
  en = paste0("the verdict is \"%s\": adjust the stationarization in section ④ then revalidate, ",
              "or explicitly assume stationarity")
)

# ---- Graphiques (stationarity_plots.R) ---------------------------------------

MSG$stat_plot_cap_trend <- list(
  fr = "Série préparée (gris) et tendances polynomiales ajustées (MCO).",
  en = "Prepared series (grey) and fitted polynomial trends (OLS)."
)
MSG$stat_plot_cap_seasonal_acf <- list(
  fr = "Une ACF encore forte aux retards saisonniers signale une saisonnalité stochastique.",
  en = "An ACF still strong at the seasonal lags points to stochastic seasonality."
)

# ---- Routeur (routes/stationarity.R) -----------------------------------------

MSG$stat_r_source_recommended <- list(fr = "recommandé", en = "recommended")
MSG$stat_r_source_user <- list(fr = "choix utilisateur", en = "user choice")
MSG$stat_r_log_trend <- list(
  fr = "Forme de tendance (série « %s ») : %s (degré %d).",
  en = "Trend shape (series “%s”): %s (degree %d)."
)
MSG$stat_r_best_aic <- list(fr = "Meilleur AIC : forme %s.", en = "Best AIC: %s shape.")

MSG$stat_r_skip_annual <- list(
  fr = paste0("Fréquence annuelle : une seule observation par an, donc aucun cycle ",
              "intra-annuel. Il n'y a pas de racine unitaire saisonnière à tester ",
              "(le test HEGY suppose une fréquence infra-annuelle). Ce volet est sans ",
              "objet par construction, et non faute de résultat."),
  en = paste0("Annual frequency: one observation per year, hence no intra-year cycle. ",
              "There is no seasonal unit root to test (the HEGY test assumes a sub-annual ",
              "frequency). This section is out of scope by construction, not for want of ",
              "a result.")
)
MSG$stat_r_skip_no_seasonality <- list(
  fr = "Aucune saisonnalité détectée à l'exploration : ce volet est sans objet pour cette série.",
  en = "No seasonality detected at exploration: this section is out of scope for this series."
)

MSG$stat_r_hegy_clause <- list(
  fr = "le test HEGY %s la racine unitaire saisonnière (p = %s)",
  en = "the HEGY test %s the seasonal unit root (p = %s)"
)
MSG$stat_r_hegy_not_reject <- list(fr = "ne rejette pas", en = "does not reject")
MSG$stat_r_hegy_reject <- list(fr = "rejette", en = "rejects")
MSG$stat_r_ocsb_clause <- list(
  fr = "le test OCSB (repli, HEGY indisponible) %s une différenciation saisonnière",
  en = "the OCSB test (fallback, HEGY unavailable) %s a seasonal differencing"
)
MSG$stat_r_ocsb_suggests <- list(fr = "suggère", en = "suggests")
MSG$stat_r_ocsb_not_suggests <- list(fr = "ne suggère pas", en = "does not suggest")

MSG$stat_r_acf_persists <- list(
  fr = paste0("l'autocorrélation confirme par ailleurs qu'un motif saisonnier subsiste après ",
              "retrait de la tendance (sans pouvoir, elle, en dire la nature)"),
  en = paste0("the autocorrelation further confirms that a seasonal pattern remains once the ",
              "trend is removed (without being able, itself, to say of what nature)")
)
MSG$stat_r_acf_decays <- list(
  fr = "l'autocorrélation saisonnière décroît nettement une fois la tendance retirée",
  en = "the seasonal autocorrelation decays clearly once the trend is removed"
)

MSG$stat_r_justif_stochastic <- list(
  fr = paste0("Saisonnalité STOCHASTIQUE : %s ; %s. On la traitera par différenciation ",
              "saisonnière (D = %s)."),
  en = paste0("STOCHASTIC seasonality: %s; %s. It will be handled by seasonal differencing ",
              "(D = %s).")
)
MSG$stat_r_justif_deterministic <- list(
  fr = paste0("Saisonnalité DÉTERMINISTE : %s ; %s. On la traitera par indicatrices de ",
              "période, sans différenciation saisonnière (D = 0)."),
  en = paste0("DETERMINISTIC seasonality: %s; %s. It will be handled by period dummies, with ",
              "no seasonal differencing (D = 0).")
)

MSG$stat_r_disagreement <- list(
  fr = paste0("Les deux lectures divergent. Le test HEGY ne rejette pas la racine unitaire ",
              "saisonnière, alors que l'autocorrélation saisonnière décroît nettement. Le test ",
              "manque parfois de puissance sur les séries courtes. Une différenciation saisonnière ",
              "reste le choix prudent, mais surveillez qu'elle ne sur-différencie pas la série ",
              "(autocorrélation d'ordre 1 fortement négative après traitement)."),
  en = paste0("The two readings diverge. The HEGY test does not reject the seasonal unit root, ",
              "while the seasonal autocorrelation decays clearly. The test sometimes lacks power ",
              "on short series. A seasonal differencing remains the prudent choice, but watch ",
              "that it does not over-difference the series (strongly negative first-order ",
              "autocorrelation after treatment).")
)

MSG$stat_r_log_seasonality <- list(
  fr = "Nature de la saisonnalité (série « %s ») : %s.",
  en = "Nature of the seasonality (series “%s”): %s."
)
MSG$stat_r_hegy_h0 <- list(
  fr = "Racine unitaire à la fréquence saisonnière (saisonnalité stochastique).",
  en = "Unit root at the seasonal frequency (stochastic seasonality)."
)
MSG$stat_r_hegy_h1 <- list(
  fr = "Saisonnalité stable (déterministe).",
  en = "Stable (deterministic) seasonality."
)

MSG$stat_r_log_unitroot <- list(
  fr = "Racine unitaire, série « %s » : %s (retards choisis par %s). %s",
  en = "Unit root, series “%s”: %s (lags chosen by %s). %s"
)

MSG$stat_r_no_break_to_settle <- list(
  fr = "Aucune rupture candidate à trancher pour cette série.",
  en = "No candidate break to settle for this series."
)

MSG$stat_r_break_unusable <- list(
  fr = paste0("Rupture non exploitable par le test à ruptures multiples (trop proche d'un bord ",
              "ou colinéaire avec une autre) : écartée par prudence."),
  en = paste0("Break not usable by the multiple-break test (too close to an edge, or collinear ",
              "with another): discarded as a precaution.")
)
MSG$stat_r_break_multi_confirmed <- list(
  fr = paste0("Test de racine unitaire à %d ruptures fixées : l'indicatrice de cette rupture ",
              "est significative (t = %.2f, p = %.3f contre la loi nulle I(1)-sans-rupture, ",
              "%d tirages Monte-Carlo)%s. Rupture réelle, intégrée au détrendage."),
  en = paste0("Unit root test with %d fixed breaks: the dummy for this break is significant ",
              "(t = %.2f, p = %.3f against the I(1)-without-break null distribution, %d ",
              "Monte-Carlo draws)%s. A real break, included in the detrending.")
)
MSG$stat_r_break_multi_rejects_ur <- list(
  fr = " ; le test rejette par ailleurs la racine unitaire (t_α = %.2f < seuil 5%% = %.2f) : série TS à ruptures",
  en = "; the test also rejects the unit root (t_α = %.2f < 5%% threshold = %.2f): TS series with breaks"
)
MSG$stat_r_break_multi_discarded <- list(
  fr = paste0("Test de racine unitaire à %d ruptures fixées : l'indicatrice de cette rupture ",
              "n'est pas significative (t = %.2f, p = %.3f). Elle ne « charge » pas plus qu'une ",
              "trajectoire intégrée sans rupture ne le ferait à cette date ",
              "(Nunes-Kuan-Newbold, 1995). Écartée."),
  en = paste0("Unit root test with %d fixed breaks: the dummy for this break is not significant ",
              "(t = %.2f, p = %.3f). It does not \"load\" more than an integrated path without ",
              "a break would at that date (Nunes-Kuan-Newbold, 1995). Discarded.")
)
MSG$stat_r_log_break_multi <- list(
  fr = "Verdict de rupture multiple (série « %s », %s) : %s.",
  en = "Multiple-break verdict (series “%s”, %s): %s."
)

MSG$stat_r_za_failed <- list(
  fr = paste0("Le test de Zivot-Andrews n'a pas pu être estimé ; la rupture est écartée par ",
              "prudence (aucune preuve qu'elle change la conclusion)."),
  en = paste0("The Zivot-Andrews test could not be estimated; the break is discarded as a ",
              "precaution (no evidence that it changes the conclusion).")
)
MSG$stat_r_za_confirmed <- list(
  fr = paste0("Zivot-Andrews rejette la racine unitaire (stat = %.3f < seuil 5%% = %.3f) en ",
              "datant LA rupture décisive au %s, qui coïncide avec cette candidate. Rupture ",
              "réelle : série TS à rupture, non DS."),
  en = paste0("Zivot-Andrews rejects the unit root (stat = %.3f < 5%% threshold = %.3f), dating ",
              "THE decisive break at %s, which coincides with this candidate. A real break: TS ",
              "series with a break, not DS.")
)
MSG$stat_r_za_elsewhere <- list(
  fr = paste0("Zivot-Andrews localise LA rupture décisive au %s, à l'écart de cette candidate : ",
              "ce n'est pas elle qui expliquait l'apparente non-stationnarité. Écartée."),
  en = paste0("Zivot-Andrews locates THE decisive break at %s, away from this candidate: it is ",
              "not the one that explained the apparent non-stationarity. Discarded.")
)
MSG$stat_r_za_adf_already <- list(
  fr = paste0("L'ADF standard rejetait déjà la racine unitaire : la rupture n'était pas ",
              "nécessaire pour conclure à la stationnarité. Écartée (Zivot-Andrews stat = %.3f)."),
  en = paste0("The standard ADF already rejected the unit root: the break was not needed to ",
              "conclude stationarity. Discarded (Zivot-Andrews stat = %.3f).")
)
MSG$stat_r_za_not_reject <- list(
  fr = paste0("Zivot-Andrews ne rejette pas non plus la racine unitaire (stat = %.3f ≥ seuil ",
              "5%% = %.3f) : la rupture n'apporte rien. Écartée : une série intégrée peut, par ",
              "sa seule trajectoire, simuler des ruptures inexistantes (Nunes-Kuan-Newbold, 1995)."),
  en = paste0("Zivot-Andrews does not reject the unit root either (stat = %.3f ≥ 5%% threshold ",
              "= %.3f): the break adds nothing. Discarded: an integrated series can, by its path ",
              "alone, mimic breaks that do not exist (Nunes-Kuan-Newbold, 1995).")
)
MSG$stat_r_log_break <- list(
  fr = "Verdict de rupture (série « %s », %s) : %s.",
  en = "Break verdict (series “%s”, %s): %s."
)
MSG$stat_r_breaks_settled <- list(
  fr = "%d rupture(s) tranchée(s) : %d confirmée(s), %d écartée(s).",
  en = "%d break(s) settled: %d confirmed, %d discarded."
)

MSG$stat_r_nothing_to_replot <- list(
  fr = "Rien à redessiner : la mise en stationnarité n'a pas encore été appliquée.",
  en = "Nothing to redraw: the stationarization has not been applied yet."
)
MSG$stat_r_desc_difference <- list(
  fr = "Différenciation : D = %d (saisonnière) puis d = %d (ordinaire).",
  en = "Differencing: D = %d (seasonal) then d = %d (ordinary)."
)
MSG$stat_r_desc_detrend <- list(
  fr = "Détrendage MCO (forme de degré %d)%s%s.",
  en = "OLS detrending (shape of degree %d)%s%s."
)
MSG$stat_r_desc_break_dummies <- list(
  fr = ", %d indicatrice(s) de rupture confirmée(s)",
  en = ", %d dummy(ies) for confirmed breaks"
)
MSG$stat_r_desc_seasonal_dummies <- list(
  fr = ", dummies saisonniers (saisonnalité déterministe)",
  en = ", seasonal dummies (deterministic seasonality)"
)
MSG$stat_r_desc_none <- list(
  fr = "Série déjà stationnaire : simple centrage (aucune différenciation ni détrendage).",
  en = "Series already stationary: simple centring (no differencing, no detrending)."
)
MSG$stat_r_log_transform <- list(
  fr = "Mise en stationnarité (série « %s ») : %s",
  en = "Stationarization (series “%s”): %s"
)

MSG$stat_r_apply_first <- list(
  fr = "Appliquez d'abord la mise en stationnarité (volet ④) avant de valider.",
  en = "Apply the stationarization first (section ④) before validating."
)
MSG$stat_r_verdict_stationnaire <- list(
  fr = paste0("Les trois tests convergent : ADF et Phillips-Perron rejettent la racine ",
              "unitaire, le KPSS de niveau ne rejette pas la stationnarité. La série est ",
              "stationnaire de niveau, conclusion solide."),
  en = paste0("The three tests agree: ADF and Phillips-Perron reject the unit root, the level ",
              "KPSS does not reject stationarity. The series is stationary in level, a solid ",
              "conclusion.")
)
MSG$stat_r_verdict_tendance <- list(
  fr = paste("Les trois tests convergent, mais vers une stationnarité AUTOUR D'UNE TENDANCE :",
             "ADF et Phillips-Perron rejettent la racine unitaire, le KPSS de niveau rejette la",
             "stationnarité de niveau (il subsiste une tendance), et le KPSS de tendance ne la",
             "rejette pas. Il ne reste donc aucune racine unitaire, mais une tendance déterministe",
             "que la modélisation devra porter explicitement (terme de tendance), ou que le volet ④",
             "peut retirer par détrendage si vous préférez travailler sur une série centrée."),
  en = paste("The three tests agree, but on stationarity AROUND A TREND: ADF and Phillips-Perron",
             "with a trend reject the unit root, the KPSS rejects level stationarity (a trend",
             "remains), and the trend KPSS does not reject it. No unit root is left, but a",
             "deterministic trend that the modeling step will have to carry explicitly (a trend",
             "term), or that section ④ can remove by detrending if you prefer to work on a",
             "centred series.")
)
MSG$stat_r_verdict_non_stationnaire <- list(
  fr = paste0("Les tests indiquent une série encore non stationnaire : revenez au volet ③ ",
              "(racine unitaire) pour ajuster le traitement."),
  en = paste0("The tests point to a series that is still non-stationary: go back to section ③ ",
              "(unit root) to adjust the treatment.")
)
MSG$stat_r_verdict_default <- list(
  fr = paste0("Verdicts partiellement contradictoires : prudence. Causes possibles : rupture ",
              "résiduelle non traitée, choix des retards, ou échantillon trop court."),
  en = paste0("Partly contradictory verdicts: proceed with care. Possible causes: an untreated ",
              "residual break, the choice of lags, or too short a sample.")
)
MSG$stat_r_log_validation <- list(
  fr = "Validation (série « %s ») : %s (d=%s, D=%s).",
  en = "Validation (series “%s”): %s (d=%s, D=%s)."
)

MSG$stat_r_moments_no_validation <- list(
  fr = paste0("La validation croisée n'a pas encore été lancée pour « %s » : revenez au volet ⑤ ",
              "et lancez-la. Sur une série dont la stationnarité n'est pas établie, moyenne et ",
              "variance dépendent du temps et n'estiment aucun paramètre stable."),
  en = paste0("The cross-validation has not been run yet for “%s”: go back to section ⑤ and run ",
              "it. On a series whose stationarity is not established, the mean and variance ",
              "depend on time and estimate no stable parameter.")
)
MSG$stat_r_moments_bad_verdict <- list(
  fr = paste0("Le verdict de « %s » est « %s » : la stationnarité n'est pas établie, les moments ",
              "restent donc sans objet (sur une telle série, moyenne et variance dépendent du ",
              "temps). Deux issues au volet ⑤ : ajuster la mise en stationnarité puis revalider, ",
              "ou déclarer explicitement la série « assumée stationnaire »."),
  en = paste0("The verdict for “%s” is “%s”: stationarity is not established, so the moments ",
              "remain out of scope (on such a series, the mean and variance depend on time). Two ",
              "ways out in section ⑤: adjust the stationarization then revalidate, or explicitly ",
              "declare the series “assumed stationary”.")
)
MSG$stat_r_series_missing_reapply <- list(
  fr = "Série stationnarisée introuvable : réappliquez le volet ④.",
  en = "Stationarized series not found: apply section ④ again."
)
MSG$stat_r_series_missing_apply <- list(
  fr = "Série stationnarisée introuvable : appliquez d'abord le volet ④.",
  en = "Stationarized series not found: apply section ④ first."
)

MSG$stat_r_log_assumed_with <- list(
  fr = "Série « %s » déclarée ASSUMÉE stationnaire (décision explicite de l'utilisateur) : %s",
  en = "Series “%s” declared ASSUMED stationary (explicit user decision): %s"
)
MSG$stat_r_log_assumed <- list(
  fr = "Série « %s » déclarée ASSUMÉE stationnaire (décision explicite de l'utilisateur).",
  en = "Series “%s” declared ASSUMED stationary (explicit user decision)."
)

MSG$stat_r_finish_missing_verdicts <- list(
  fr = paste0("Certaines séries n'ont pas de verdict de stationnarité (valider le volet ⑤, ou ",
              "cocher « assumé stationnaire ») : %s."),
  en = paste0("Some series have no stationarity verdict (validate section ⑤, or tick “assumed ",
              "stationary”): %s.")
)
MSG$stat_r_log_finish <- list(
  fr = "Stationnarisation terminée : %d série(s), %d rupture(s) confirmée(s). Modélisation déverrouillée.",
  en = "Stationarization finished: %d series, %d confirmed break(s). Modeling unlocked."
)
MSG$stat_r_finish_verdict <- list(
  fr = paste0("Stationnarisation posée. Les ordres d'intégration et les ruptures confirmées ",
              "pré-rempliront la Modélisation, désormais déverrouillée."),
  en = paste0("Stationarity settled. The integration orders and the confirmed breaks will ",
              "pre-fill the Modeling step, now unlocked.")
)

MSG$stat_r_single_series <- list(
  fr = paste0("Une seule série retenue : il n'y a pas de système à décrire. Cette carte compare ",
              "les ordres d'intégration de plusieurs séries pour dire quel modèle multivarié ",
              "elles autorisent."),
  en = paste0("Only one series kept: there is no system to describe. This card compares the ",
              "integration orders of several series to say which multivariate model they allow.")
)

# ---- Libellés affichés des ENUMS de ce module --------------------------------
# La VALEUR stockée ne change jamais ("confirmée", "déterministe"…) ; seul son
# libellé suit la langue. Sans cela l'enum brut atterrissait tel quel dans le
# journal des décisions et dans les messages.

MSG$stat_break_confirmee <- list(fr = "confirmée", en = "confirmed")
MSG$stat_break_ecartee <- list(fr = "écartée", en = "discarded")
MSG$stat_nature_deterministe <- list(fr = "déterministe", en = "deterministic")
MSG$stat_nature_stochastique <- list(fr = "stochastique", en = "stochastic")

# ---- Couche transversale (multivariate_helpers.R) — carte de décision du système,
#      corrélations sur séries stationnarisées -----------------------------------

MSG$stat_mv_incomplete_title <- list(
  fr = "Ordres d'intégration incomplets", en = "Incomplete integration orders"
)
MSG$stat_mv_incomplete_body <- list(
  fr = paste0("%d série(s) sur %d ont un ordre d'intégration posé. Terminez la ",
              "validation pour les autres : c'est lui qui décide du modèle de système ",
              "possible."),
  en = paste0("%d out of %d series have an integration order set. Finish the ",
              "validation for the others: it decides which system model is ",
              "possible.")
)
MSG$stat_mv_i2_title <- list(
  fr = "Une série est intégrée d'ordre 2", en = "One series is integrated of order 2"
)
MSG$stat_mv_i2_body <- list(
  fr = paste0("Le cadre habituel ne s'applique plus : ni le VECM ni le test aux bornes ",
              "de Pesaran n'admettent une série I(2). Différenciez-la une fois de plus, ",
              "ou retirez-la du système."),
  en = paste0("The usual framework no longer applies: neither the VECM nor the Pesaran ",
              "bounds test admits an I(2) series. Difference it once more, or remove it ",
              "from the system.")
)
MSG$stat_mv_vecm_title <- list(
  fr = "Toutes les séries sont I(1) : testez la cointégration",
  en = "All series are I(1): test for cointegration"
)
MSG$stat_mv_vecm_body <- list(
  fr = paste0("Des séries toutes intégrées d'ordre 1 peuvent partager une tendance ",
              "stochastique commune. Le test de Johansen tranche : s'il trouve au moins ",
              "une relation de cointégration, le VECM sépare l'ajustement de court terme ",
              "de l'équilibre de long terme. S'il n'en trouve aucune, un VAR sur séries ",
              "différenciées reste valable."),
  en = paste0("Series all integrated of order 1 may share a common stochastic trend. ",
              "The Johansen test settles it: if it finds at least one cointegration ",
              "relation, the VECM separates short-run adjustment from the long-run ",
              "equilibrium. If it finds none, a VAR on differenced series remains valid.")
)
MSG$stat_mv_ardl_title <- list(
  fr = "Ordres d'intégration mixtes : ARDL et bornes de Pesaran",
  en = "Mixed integration orders: ARDL and the Pesaran bounds test"
)
MSG$stat_mv_ardl_body <- list(
  fr = paste0("%d série(s) I(1) et %d série(s) I(0) : le VECM exige un ordre commun et ne ",
              "s'applique donc pas. Le modèle ARDL admet ce mélange, et le test aux bornes ",
              "de Pesaran, Shin et Smith y tranche l'existence d'une relation de long terme."),
  en = paste0("%d I(1) series and %d I(0) series: the VECM requires a common order and ",
              "therefore does not apply. The ARDL model admits this mix, and the Pesaran, ",
              "Shin and Smith bounds test settles whether a long-run relation exists.")
)
MSG$stat_mv_var_title <- list(
  fr = "Toutes les séries sont stationnaires : VAR en niveau",
  en = "All series are stationary: VAR in levels"
)
MSG$stat_mv_var_body <- list(
  fr = paste0("Aucune tendance stochastique à éliminer, donc aucune cointégration à ",
              "chercher : le VAR s'estime directement sur les niveaux. C'est le cas le ",
              "plus simple, et il ne demande aucune transformation supplémentaire."),
  en = paste0("No stochastic trend to remove, so no cointegration to look for: the VAR ",
              "is estimated directly on the levels. This is the simplest case, and it ",
              "needs no further transformation.")
)
MSG$stat_mv_single_title <- list(
  fr = "Une seule série exploitable", en = "Only one usable series"
)
MSG$stat_mv_single_body <- list(
  fr = "Un modèle de système demande au moins deux séries résolues.",
  en = "A system model needs at least two resolved series."
)
MSG$stat_mv_corr_need_two <- list(
  fr = paste0("Les corrélations sont calculées sur les séries STATIONNARISÉES : appliquez ",
              "la mise en stationnarité à au moins deux séries pour les obtenir. Sur des ",
              "séries de niveau, une corrélation forte peut n'être qu'un artefact de deux ",
              "tendances parallèles."),
  en = paste0("Correlations are computed on STATIONARIZED series: apply the ",
              "stationarization to at least two series to obtain them. On level ",
              "series, a strong correlation may only be an artifact of two parallel ",
              "trends.")
)
MSG$stat_mv_corr_too_few_dates <- list(
  fr = "Seules %d dates sont communes aux séries stationnarisées : trop peu pour une corrélation lisible.",
  en = "Only %d dates are common to the stationarized series: too few for a readable correlation."
)
MSG$stat_mv_corr_computed <- list(
  fr = paste0("Corrélations calculées sur %d dates communes des séries STATIONNARISÉES. ",
              "C'est le seul endroit du parcours où elles sont licites : sur des séries de ",
              "niveau non stationnaires, elles mesureraient surtout des tendances ",
              "parallèles. Un décalage optimal non nul suggère qu'une série précède ",
              "l'autre, ce que l'analyse dynamique (étape 8) permettra d'examiner."),
  en = paste0("Correlations computed on %d dates common to the STATIONARIZED series. ",
              "This is the only place in the journey where they are legitimate: on ",
              "non-stationary level series, they would mostly measure parallel trends. ",
              "A non-zero optimal lag suggests that one series leads the other, which ",
              "the dynamic analysis (step 8) will allow examining.")
)
