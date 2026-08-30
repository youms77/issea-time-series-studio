# ==============================================================================
# ISSEA Time Series Studio — Catalogue i18n : module Exploration (T2)
# ------------------------------------------------------------------------------
# Complète MSG (backend/R/i18n.R). Couvre backend/R/explore_helpers.R et
# backend/R/routes/explore.R. explore_plots.R (libellés d'axes ggplot) est
# couvert séparément : ses appels sont peu nombreux et déjà en ligne avec trv().
# ==============================================================================

MSG$explore_session_expired <- list(
  fr = "Session introuvable ou expirée. Importez de nouveau vos données.",
  en = "Session not found or expired. Import your data again."
)
MSG$explore_no_series_configured <- list(
  fr = "Aucune série configurée : terminez d'abord l'importation.",
  en = "No series configured: finish the Import step first."
)
MSG$explore_invalid_series <- list(fr = "Série invalide ou absente.", en = "Invalid or missing series.")
MSG$explore_series_not_found <- list(
  fr = "Série « %s » introuvable dans les données.",
  en = "Series “%s” not found in the data."
)

# ---- Volet ② Buys-Ballot / Guerrero / recommandation --------------------------

MSG$explore_bb_unavailable_annual <- list(
  fr = paste0("Diagnostic de Buys-Ballot indisponible : il découpe la série en cycles ",
              "annuels et compare la dispersion au niveau à l'intérieur de chaque année. ",
              "Cela suppose une fréquence infra-annuelle (mensuelle ou trimestrielle) ; ",
              "une série annuelle n'a pas de cycle interne à examiner. Reportez-vous au ",
              "λ de Box-Cox ci-contre pour le diagnostic de variance."),
  en = paste0("Buys-Ballot diagnosis not available: it splits the series into annual ",
              "cycles and compares dispersion to level within each year. This assumes a ",
              "sub-annual frequency (monthly or quarterly); an annual series has no ",
              "internal cycle to examine. See the Box-Cox λ alongside for the variance ",
              "diagnosis.")
)
MSG$explore_bb_unavailable_few_cycles <- list(
  fr = paste0("Diagnostic de Buys-Ballot indisponible : il faut au moins 4 cycles ",
              "annuels suffisamment complets pour estimer une relation fiable entre ",
              "moyenne et dispersion ; cette série n'en fournit que %d."),
  en = paste0("Buys-Ballot diagnosis not available: at least 4 sufficiently complete ",
              "annual cycles are needed to estimate a reliable relationship between ",
              "mean and dispersion; this series provides only %d.")
)
MSG$explore_guerrero_nonpositive <- list(
  fr = paste0("Le λ de Box-Cox (méthode de Guerrero) suppose des valeurs strictement ",
              "positives ; cette série contient des valeurs nulles, négatives ou ",
              "manquantes non interpolables : la transformation de puissance n'est pas ",
              "applicable telle quelle."),
  en = paste0("The Box-Cox λ (Guerrero method) assumes strictly positive values; this ",
              "series contains zero, negative, or non-interpolable missing values: the ",
              "power transformation is not applicable as is.")
)
MSG$explore_guerrero_estimation_failed <- list(
  fr = "Le λ de Box-Cox n'a pas pu être estimé sur cette série.",
  en = "The Box-Cox λ could not be estimated for this series."
)
MSG$explore_lambda_undetermined <- list(fr = "indéterminé", en = "undetermined")
MSG$explore_bb_not_computable <- list(fr = "Buys-Ballot non calculable", en = "Buys-Ballot not computable")
MSG$explore_bb_slope_txt <- list(
  fr = "pente de Buys-Ballot = %.3g (p = %.3f)",
  en = "Buys-Ballot slope = %.3g (p = %.3f)"
)

MSG$explore_rule_bb_signif_log <- list(
  fr = paste0("La dispersion croît significativement avec le niveau (%s) et le λ de ",
              "Box-Cox est proche de 0 (λ = %s) : les deux diagnostics concordent vers ",
              "une variance proportionnelle au niveau. → Transformation logarithmique ",
              "recommandée."),
  en = paste0("Dispersion grows significantly with the level (%s) and the Box-Cox λ is ",
              "close to 0 (λ = %s): both diagnostics agree on a variance proportional to ",
              "the level. → Logarithmic transformation recommended.")
)
MSG$explore_rule_bb_signif_boxcox <- list(
  fr = paste0("La dispersion croît significativement avec le niveau (%s) mais le λ de ",
              "Box-Cox est intermédiaire (λ = %s) : une puissance de Box-Cox de paramètre ",
              "λ = %s stabilise mieux la variance qu'un simple logarithme. → Transformation ",
              "de Box-Cox recommandée."),
  en = paste0("Dispersion grows significantly with the level (%s) but the Box-Cox λ is ",
              "intermediate (λ = %s): a Box-Cox power with parameter λ = %s stabilizes the ",
              "variance better than a plain logarithm. → Box-Cox transformation recommended.")
)
MSG$explore_rule_bb_flat <- list(
  fr = paste0("La dispersion ne croît pas significativement avec le niveau (%s) : le nuage ",
              "moyenne–écart-type est globalement plat, le schéma est additif. → Aucune ",
              "transformation de variance nécessaire (λ de Box-Cox = %s à titre indicatif)."),
  en = paste0("Dispersion does not grow significantly with the level (%s): the mean–",
              "standard-deviation cloud is overall flat, the pattern is additive. → No ",
              "variance transformation needed (Box-Cox λ = %s for reference).")
)
MSG$explore_rule_guerrero_log <- list(
  fr = paste0("Série annuelle : le diagnostic graphique de Buys-Ballot ne s'applique pas. ",
              "Le seul repère disponible est le λ de Box-Cox, proche de 0 (λ = %s), qui ",
              "pointe vers une variance proportionnelle au niveau. → Transformation ",
              "logarithmique recommandée, à confirmer à l'œil sur la courbe."),
  en = paste0("Annual series: the Buys-Ballot graphical diagnosis does not apply. The ",
              "only available cue is the Box-Cox λ, close to 0 (λ = %s), pointing to a ",
              "variance proportional to the level. → Logarithmic transformation ",
              "recommended, to confirm visually on the curve.")
)
MSG$explore_rule_guerrero_boxcox <- list(
  fr = paste0("Série annuelle : Buys-Ballot ne s'applique pas. Le λ de Box-Cox est ",
              "intermédiaire (λ = %s) → transformation de Box-Cox de paramètre λ = %s ",
              "recommandée, à confirmer à l'œil sur la courbe."),
  en = paste0("Annual series: Buys-Ballot does not apply. The Box-Cox λ is intermediate ",
              "(λ = %s) → Box-Cox transformation with parameter λ = %s recommended, to ",
              "confirm visually on the curve.")
)
MSG$explore_rule_guerrero_none <- list(
  fr = paste0("Série annuelle : Buys-Ballot ne s'applique pas. Le λ de Box-Cox est proche ",
              "de 1 (λ = %s), soit quasiment aucune transformation. → Aucune transformation ",
              "de variance recommandée."),
  en = paste0("Annual series: Buys-Ballot does not apply. The Box-Cox λ is close to 1 ",
              "(λ = %s), i.e. essentially no transformation. → No variance transformation ",
              "recommended.")
)
MSG$explore_rule_no_guerrero <- list(
  fr = paste0("La série contient des valeurs nulles, négatives ou manquantes : ni le λ de ",
              "Box-Cox ni une transformation de puissance ne sont applicables tels quels. ",
              "→ Aucune transformation de variance recommandée à ce stade."),
  en = paste0("The series contains zero, negative, or missing values: neither the Box-Cox ",
              "λ nor a power transformation are applicable as is. → No variance ",
              "transformation recommended at this stage.")
)
MSG$explore_rule_default <- list(
  fr = "Aucune transformation recommandée (λ de Box-Cox = %s).",
  en = "No transformation recommended (Box-Cox λ = %s)."
)

# ---- Volet ③ Tendance & cycle / décomposition ---------------------------------

MSG$explore_hp_too_short <- list(
  fr = "Série trop courte pour séparer tendance et cycle (%d observation(s)) : il en faut au moins cinq.",
  en = "Series too short to separate trend and cycle (%d observation(s)): at least five are needed."
)
MSG$explore_trend_estimation_failed <- list(
  fr = "La tendance n'a pas pu être estimée sur cette série.",
  en = "The trend could not be estimated for this series."
)
MSG$explore_hp_loess_fallback <- list(
  fr = paste0("Tendance lissée par régression locale (loess), le paquet mFilter ",
              "étant absent : le filtre de Hodrick-Prescott n'a pas pu être appliqué."),
  en = paste0("Trend smoothed by local regression (loess), as the mFilter package is ",
              "absent: the Hodrick-Prescott filter could not be applied.")
)
MSG$explore_trend_cycle_impossible <- list(
  fr = "Séparation tendance / cycle impossible : %s",
  en = "Trend / cycle separation not possible: %s"
)
MSG$explore_decomposition_impossible <- list(
  fr = "Décomposition impossible : %s",
  en = "Decomposition not possible: %s"
)
MSG$explore_hp_method <- list(
  fr = paste0("Filtre de Hodrick-Prescott, λ = %s. La valeur par défaut suit la règle ",
              "de Ravn-Uhlig (2002), λ = 6,25 × (observations par an)⁴, qui redonne ",
              "1600 en trimestriel et 129600 en mensuel."),
  en = paste0("Hodrick-Prescott filter, λ = %s. The default value follows the ",
              "Ravn-Uhlig (2002) rule, λ = 6.25 × (observations per year)⁴, which gives ",
              "1600 quarterly and 129600 monthly.")
)
MSG$explore_scheme_multiplicative_refused <- list(
  fr = paste0("Schéma multiplicatif impossible : la série contient des valeurs nulles ou négatives. ",
              "Décomposition additive appliquée à la place."),
  en = paste0("Multiplicative scheme not possible: the series contains zero or negative values. ",
              "Additive decomposition applied instead.")
)

MSG$explore_compare_nonpositive <- list(
  fr = "Comparaison des schémas impossible : la série contient des valeurs nulles ou négatives, ce qui exclut le schéma multiplicatif.",
  en = "Scheme comparison not possible: the series contains zero or negative values, which excludes the multiplicative scheme."
)
MSG$explore_compare_unavailable <- list(
  fr = "Comparaison des schémas indisponible sur cette série.",
  en = "Scheme comparison not available for this series."
)
MSG$explore_compare_close <- list(
  fr = paste0("Les deux schémas se valent à peu de chose près (dispersion relative des résidus ",
              "%s en additif contre %s en multiplicatif). Rien ne permet de trancher ici ; ",
              "le diagnostic de variance du volet suivant sera plus informatif."),
  en = paste0("The two schemes are close to equivalent (relative residual dispersion ",
              "%s additive versus %s multiplicative). Nothing settles it here; the ",
              "variance diagnosis in the next section will be more informative.")
)
MSG$explore_compare_multiplicative <- list(
  fr = paste0("Il semblerait qu'une décomposition MULTIPLICATIVE convienne mieux à cette série : ",
              "la dispersion relative des résidus y est plus faible (%s contre %s en additif). ",
              "Ce n'est qu'une lecture graphique, pas un verdict."),
  en = paste0("A MULTIPLICATIVE decomposition would seem to suit this series better: ",
              "the relative residual dispersion is lower there (%s versus %s additive). ",
              "This is only a graphical reading, not a verdict.")
)
MSG$explore_compare_additive <- list(
  fr = paste0("Il semblerait qu'une décomposition ADDITIVE convienne mieux à cette série : ",
              "la dispersion relative des résidus y est plus faible (%s contre %s en multiplicatif). ",
              "Ce n'est qu'une lecture graphique, pas un verdict."),
  en = paste0("An ADDITIVE decomposition would seem to suit this series better: ",
              "the relative residual dispersion is lower there (%s versus %s multiplicative). ",
              "This is only a graphical reading, not a verdict.")
)

# ---- Volet ④ Saisonnalité ------------------------------------------------------

MSG$explore_too_few_cycle_positions <- list(
  fr = "Trop peu de positions de cycle distinctes pour tester la saisonnalité.",
  en = "Too few distinct cycle positions to test for seasonality."
)
MSG$explore_kruskal_failed <- list(
  fr = "Le test de Kruskal-Wallis n'a pas pu être calculé.",
  en = "The Kruskal-Wallis test could not be computed."
)
MSG$explore_too_few_years <- list(
  fr = "Trop peu d'années complètes pour juger de la nature de la saisonnalité.",
  en = "Too few complete years to judge the nature of the seasonality."
)

# ---- Volet ⑤ Autocorrélations --------------------------------------------------

MSG$explore_acf_slow_decay <- list(
  fr = "Décroissance lente et régulière de l'autocorrélation : forte persistance, tendance probable.",
  en = "Slow, steady decay of the autocorrelation: strong persistence, a trend is likely."
)
MSG$explore_acf_seasonal_peaks <- list(
  fr = "Pics d'autocorrélation persistants aux retards saisonniers (%s) : saisonnalité persistante.",
  en = "Persistent autocorrelation peaks at the seasonal lags (%s): persistent seasonality."
)
MSG$explore_acf_no_pattern <- list(
  fr = "Pas de motif marqué de persistance ni de pic saisonnier net sur l'ACF empirique.",
  en = "No marked persistence pattern nor clear seasonal peak on the empirical ACF."
)

# ---- Volet ⑥ Balayage d'anomalies (scan_one_series) ----------------------------

MSG$explore_scan_missing <- list(
  fr = "%d valeur(s) manquante(s) sur %d, en %d plage(s).",
  en = "%d missing value(s) out of %d, in %d range(s)."
)
MSG$explore_scan_outliers <- list(
  fr = paste0("%d point(s) atypique(s) candidat(s) : leur résidu de ",
              "décomposition s'écarte fortement du motif tendance/saisonnalité."),
  en = paste0("%d candidate outlier point(s): their decomposition residual departs ",
              "strongly from the trend/seasonal pattern.")
)
MSG$explore_scan_break <- list(
  fr = "Rupture de niveau candidate autour du %s (supF, p = %.3f).",
  en = "Candidate level break around %s (supF, p = %.3f)."
)
MSG$explore_scan_transform_log <- list(fr = "transformation logarithmique recommandée", en = "logarithmic transformation recommended")
MSG$explore_scan_transform_boxcox <- list(
  fr = "transformation de Box-Cox (λ = %.2f) recommandée",
  en = "Box-Cox transformation (λ = %.2f) recommended"
)
MSG$explore_scan_transform_none <- list(
  fr = "aucune transformation de variance recommandée",
  en = "no variance transformation recommended"
)
MSG$explore_scan_variance_prefix <- list(fr = "Variance : %s.", en = "Variance: %s.")
MSG$explore_scan_seasonality_confirmed <- list(
  fr = "Saisonnalité : présence confirmée (Kruskal-Wallis, p = %.3g).",
  en = "Seasonality: presence confirmed (Kruskal-Wallis, p = %.3g)."
)
MSG$explore_scan_seasonality_not_detected <- list(
  fr = "Saisonnalité : non détectée par le test de Kruskal-Wallis.",
  en = "Seasonality: not detected by the Kruskal-Wallis test."
)
MSG$explore_scan_seasonality_nature <- list(
  fr = "Saisonnalité de nature %s.",
  en = "Seasonality nature: %s."
)
MSG$explore_scan_acf_prefix <- list(fr = "Autocorrélations : %s", en = "Autocorrelations: %s")

# ---- Volet ⑥ Synthèse (explore_synthesis) --------------------------------------

MSG$explore_volet_decomposition <- list(fr = "Décomposition", en = "Decomposition")
MSG$explore_volet_variance <- list(fr = "Variance", en = "Variance")
MSG$explore_volet_seasonality <- list(fr = "Saisonnalité", en = "Seasonality")
MSG$explore_volet_acf <- list(fr = "Autocorrélations", en = "Autocorrelations")
MSG$explore_volet_trend <- list(fr = "Tendance", en = "Trend")

MSG$explore_synth_scheme_word <- list(fr = "%s", en = "%s") # MULTIPLICATIF/ADDITIF, cf. explore_synth_multiplicative/additive
MSG$explore_synth_multiplicative_upper <- list(fr = "MULTIPLICATIF", en = "MULTIPLICATIVE")
MSG$explore_synth_additive_upper <- list(fr = "ADDITIF", en = "ADDITIVE")
MSG$explore_synth_scheme_decisive <- list(
  fr = "Il semblerait que le schéma soit %s.",
  en = "The pattern would seem to be %s."
)
MSG$explore_synth_scheme_undecided <- list(
  fr = "Les schémas additif et multiplicatif se valent à peu près : rien ne les départage à ce stade.",
  en = "The additive and multiplicative patterns are roughly equivalent: nothing tells them apart at this stage."
)
MSG$explore_synth_transform_log <- list(
  fr = "Une transformation logarithmique semble indiquée pour stabiliser la variance.",
  en = "A logarithmic transformation seems indicated to stabilize the variance."
)
MSG$explore_synth_transform_boxcox <- list(
  fr = "Une transformation de Box-Cox avec λ ≈ %.2f semble indiquée pour stabiliser la variance.",
  en = "A Box-Cox transformation with λ ≈ %.2f seems indicated to stabilize the variance."
)
MSG$explore_synth_transform_none <- list(
  fr = "Aucune transformation de variance ne paraît nécessaire.",
  en = "No variance transformation appears necessary."
)
MSG$explore_synth_seasonal_present <- list(
  fr = "Une saisonnalité paraît présente (Kruskal-Wallis, p = %.3g).",
  en = "Seasonality appears to be present (Kruskal-Wallis, p = %.3g)."
)
MSG$explore_synth_seasonal_absent <- list(
  fr = "Aucune saisonnalité ne ressort du test de Kruskal-Wallis.",
  en = "No seasonality emerges from the Kruskal-Wallis test."
)
MSG$explore_synth_seasonal_nature <- list(
  fr = "Cette saisonnalité semblerait %s.",
  en = "This seasonality would seem to be %s."
)
MSG$explore_synth_trend_warning <- list(
  fr = paste0("La persistance de l'autocorrélation évoque une tendance ; savoir si elle est ",
              "DÉTERMINISTE ou STOCHASTIQUE demande un test de racine unitaire, à l'étape ",
              "Stationnarisation."),
  en = paste0("The persistence of the autocorrelation suggests a trend; whether it is ",
              "DETERMINISTIC or STOCHASTIC requires a unit root test, in the ",
              "Stationarity step.")
)
MSG$explore_select_series_to_display <- list(
  fr = "Sélectionnez au moins une série à afficher.",
  en = "Select at least one series to display."
)
MSG$explore_range_no_observation <- list(
  fr = "La plage choisie ne contient aucune observation.",
  en = "The chosen range contains no observation."
)
MSG$explore_no_seasonal_frequency_existence <- list(
  fr = "Série sans fréquence saisonnière (ou trop peu de cycles) : le volet Saisonnalité ne s'applique pas.",
  en = "Series with no seasonal frequency (or too few cycles): the Seasonality section does not apply."
)
MSG$explore_no_seasonal_frequency_nature <- list(
  fr = "Série sans fréquence saisonnière : la nature de la saisonnalité ne s'applique pas.",
  en = "Series with no seasonal frequency: the nature of seasonality does not apply."
)
MSG$explore_trend_cycle_prefix <- list(
  fr = "Aucune composante saisonnière à extraire : la série est séparée en TENDANCE et CYCLE (écart à la tendance). %s",
  en = "No seasonal component to extract: the series is split into TREND and CYCLE (deviation from trend). %s"
)
MSG$explore_kw_h0_rejected <- list(
  fr = "H0 rejetée (p = %.3g) : au moins une période diffère systématiquement des autres : saisonnalité présente.",
  en = "H0 rejected (p = %.3g): at least one period systematically differs from the others: seasonality present."
)
MSG$explore_kw_h0_not_rejected <- list(
  fr = "H0 non rejetée (p = %.3g) : les distributions des périodes ne diffèrent pas significativement : pas de saisonnalité détectée.",
  en = "H0 not rejected (p = %.3g): the period distributions do not differ significantly: no seasonality detected."
)
MSG$explore_kw_h0 <- list(
  fr = "Les distributions des périodes du cycle sont identiques (pas de saisonnalité).",
  en = "The distributions of the cycle's periods are identical (no seasonality)."
)
MSG$explore_kw_h1 <- list(
  fr = "Au moins une période du cycle diffère des autres.",
  en = "At least one period of the cycle differs from the others."
)
MSG$explore_coherence_multiplicative_no_transform <- list(
  fr = paste0("Incohérence apparente : le graphique saisonnier suggère une saisonnalité ",
              "MULTIPLICATIVE (l'amplitude grandit avec le niveau), alors que le diagnostic de variance ne ",
              "recommande AUCUNE transformation. Ces deux lectures devraient se confirmer : réexaminez les ",
              "deux graphiques avant de conclure."),
  en = paste0("Apparent inconsistency: the seasonal plot suggests MULTIPLICATIVE seasonality ",
              "(the amplitude grows with the level), while the variance diagnosis recommends NO ",
              "transformation. These two readings should confirm each other: re-examine both charts ",
              "before concluding.")
)
MSG$explore_coherence_additive_transform <- list(
  fr = paste0("Incohérence apparente : le graphique saisonnier suggère une saisonnalité ",
              "ADDITIVE (amplitude stable), alors que le diagnostic de variance recommande une transformation ",
              "(log/Box-Cox). Ces deux lectures devraient se confirmer : réexaminez les deux graphiques."),
  en = paste0("Apparent inconsistency: the seasonal plot suggests ADDITIVE seasonality ",
              "(stable amplitude), while the variance diagnosis recommends a transformation ",
              "(log/Box-Cox). These two readings should confirm each other: re-examine both charts.")
)
MSG$explore_nature_multiplicative <- list(
  fr = paste0("Saisonnalité MULTIPLICATIVE : l'amplitude du motif grandit avec le niveau (pente ",
              "amplitude~niveau = %.3g, p = %.3f). Un passage en logarithme la rendrait additive."),
  en = paste0("MULTIPLICATIVE seasonality: the pattern's amplitude grows with the level (slope ",
              "amplitude~level = %.3g, p = %.3f). Switching to logarithm would make it additive.")
)
MSG$explore_nature_additive <- list(
  fr = paste0("Saisonnalité ADDITIVE : l'amplitude du motif reste stable quel que soit le niveau ",
              "(pente amplitude~niveau = %.3g, p = %.3f)."),
  en = paste0("ADDITIVE seasonality: the pattern's amplitude stays stable regardless of the level ",
              "(slope amplitude~level = %.3g, p = %.3f).")
)
MSG$explore_too_few_obs_acf <- list(
  fr = "Trop peu d'observations pour estimer l'autocorrélation.",
  en = "Too few observations to estimate the autocorrelation."
)
MSG$explore_decision_complete <- list(
  fr = "Exploration terminée : passage à la préparation.",
  en = "Exploration finished: moving on to Preparation."
)

# ---- explore_plots.R (libellés d'axes ggplot) ----------------------------------

MSG$explore_axis_log_value <- list(fr = "log(valeur)", en = "log(value)")
MSG$explore_axis_cycle_mean <- list(fr = "Moyenne du cycle (année)", en = "Cycle mean (year)")
MSG$explore_axis_cycle_sd <- list(fr = "Écart-type du cycle", en = "Cycle standard deviation")
MSG$explore_decomp_caption <- list(
  fr = "Chaque composante a son propre axe vertical : les amplitudes ne se comparent pas d'un panneau à l'autre.",
  en = "Each component has its own vertical axis: amplitudes are not comparable from one panel to another."
)
MSG$explore_axis_detrended <- list(fr = "Valeur détrendée", en = "Detrended value")
MSG$explore_first_years <- list(fr = "%d premières années", en = "first %d years")
MSG$explore_last_years <- list(fr = "%d dernières années", en = "last %d years")
MSG$explore_all_years <- list(fr = "Toutes les années", en = "All years")
MSG$explore_spaghetti_subtitle <- list(
  fr = "Années %d-%d et %d-%d, sur %d années disponibles.",
  en = "Years %d-%d and %d-%d, out of %d available years."
)
MSG$explore_test_reserved_annotation <- list(
  fr = " test réservé · %s → %s",
  en = " test set reserved · %s → %s"
)
MSG$explore_axis_lag <- list(fr = "Retard", en = "Lag")
MSG$explore_axis_base100 <- list(fr = "Base 100", en = "Base 100")

MSG$explore_synth_caveat <- list(
  fr = paste0("Toutes ces lectures sont des hypothèses de travail, formulées au ",
              "conditionnel : aucun test formel n'a encore été mené. Elles orientent ",
              "la Préparation et seront tranchées à la Stationnarisation."),
  en = paste0("All these readings are working hypotheses, phrased conditionally: no ",
              "formal test has been run yet. They guide Preparation and will be settled ",
              "at Stationarity.")
)

# ---- Couche transversale (multivariate_helpers.R) — co-mouvement -------------

MSG$explore_mv_need_two <- list(
  fr = "Ce volet compare plusieurs séries entre elles : sélectionnez-en au moins deux.",
  en = "This panel compares several series against one another: select at least two."
)
MSG$explore_mv_no_common_dates <- list(
  fr = paste0("Aucune date ne porte une valeur pour toutes les séries retenues : leur ",
              "échantillon commun est vide, et rien ne peut être comparé."),
  en = paste0("No date carries a value for all the selected series: their common ",
              "sample is empty, and nothing can be compared.")
)
MSG$explore_mv_base_zero <- list(
  fr = paste0("La mise en base 100 exige une valeur non nulle à la date de référence pour ",
              "chaque série. Ce n'est pas le cas ici."),
  en = paste0("Rebasing to 100 requires a non-zero value at the reference date for ",
              "each series. That is not the case here.")
)
MSG$explore_panel_observed <- list(fr = "Observé", en = "Observed")
MSG$explore_panel_trend <- list(fr = "Tendance", en = "Trend")
MSG$explore_panel_cycle <- list(fr = "Cycle", en = "Cycle")
MSG$explore_panel_seasonal <- list(fr = "Saisonnier", en = "Seasonal")
MSG$explore_panel_residual <- list(fr = "Résidu", en = "Residual")

MSG$explore_mv_rebased <- list(
  fr = paste0("Séries ramenées à une base 100 au %s, la première date où toutes sont ",
              "observées. L'échantillon commun compte %d observations sur %d. Aucun ",
              "coefficient de liaison n'est calculé ici : sur des séries de niveau non ",
              "stationnaires, une corrélation forte peut n'être que le reflet de deux ",
              "tendances parallèles (régression fallacieuse, Granger et Newbold, 1974). ",
              "Les corrélations sont calculées à la Stationnarisation, une fois les ",
              "séries rendues stationnaires."),
  en = paste0("Series rebased to 100 at %s, the first date where all of them are ",
              "observed. The common sample has %d observations out of %d. No ",
              "correlation coefficient is computed here: on non-stationary level ",
              "series, a strong correlation may only reflect two parallel trends ",
              "(spurious regression, Granger and Newbold, 1974). Correlations are ",
              "computed at Stationarity, once the series are made stationary.")
)
