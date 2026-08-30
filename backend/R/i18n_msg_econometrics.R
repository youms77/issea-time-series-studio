# ==============================================================================
# ISSEA Time Series Studio — Catalogue i18n : module Économétrie (T3)
# ------------------------------------------------------------------------------
# Complète MSG (backend/R/i18n.R). Couvre backend/R/econometrics_helpers.R,
# backend/R/econometrics_plots.R, backend/R/model_registry.R,
# backend/R/recommend.R et backend/R/routes/econometrics.R.
#
# DEUX MÉCANIQUES, et la seconde est propre à ce module.
#
#   1. MSG$cle <- list(fr, en) + tr_() — comme partout ailleurs, pour les
#      messages produits À LA VOLÉE pendant une requête.
#
#   2. MODEL_EN : une SURCOUCHE anglaise du registre de modèles. Pourquoi pas
#      des clés MSG dans model_registry.R ? Parce que `MODEL_REGISTRY` est une
#      constante évaluée UNE FOIS au démarrage du serveur (au source du fichier) :
#      un tr_() écrit à l'intérieur figerait la langue de la requête qui n'a pas
#      encore eu lieu — exactement le piège des tableaux mémoïsés côté React. Le
#      registre reste donc la source FRANÇAISE, et registry_public(), qui lui est
#      appelée à chaque requête, y applique la surcouche anglaise. Ajouter un
#      modèle sans l'entrée MODEL_EN correspondante le laisse simplement en
#      français : dégradation visible, jamais une erreur.
# ==============================================================================

# ---- Registre : intitulés de module & disponibilité ---------------------------

MSG$econ_module_lissage <- list(fr = "Lissage & tendance", en = "Smoothing & trend")
MSG$econ_module_univarie <- list(fr = "Univarié stochastique", en = "Univariate stochastic")
MSG$econ_module_multivarie <- list(fr = "Multivarié", en = "Multivariate")
MSG$econ_module_volatilite <- list(fr = "Volatilité", en = "Volatility")
MSG$econ_module_avance <- list(fr = "Avancé", en = "Advanced")

MSG$econ_model_unavailable <- list(
  fr = paste0("Modèle indisponible : le(s) paquet(s) R %s ne sont pas installés sur le ",
              "serveur. Installez-les (install.packages) pour activer ce modèle."),
  en = paste0("Model unavailable: the R package(s) %s are not installed on the server. ",
              "Install them (install.packages) to enable this model.")
)

# ---- Routeur ------------------------------------------------------------------

MSG$econ_session_expired <- list(
  fr = "Session introuvable ou expirée. Importez de nouvelles données.",
  en = "Session not found or expired. Import new data."
)

# ==============================================================================
# SURCOUCHE ANGLAISE DU REGISTRE
# ------------------------------------------------------------------------------
# Une entrée par modèle, sous son id. Champs (tous facultatifs) :
#   label   : le nom affiché
#   hyp     : vecteur des hypothèses (même longueur que hypotheses_fr)
#   pre     : vecteur des prérequis
#   notes   : la note libre
#   scale   : l'échelle d'estimation
#   params  : list(<nom du paramètre> = list(label=, help=, options=c(valeur=libellé)))
# ==============================================================================

MODEL_EN <- list()

MODEL_EN$moyenne_mobile <- list(
  label = "Moving average",
  hyp = c("No distributional assumption: purely descriptive smoothing.",
          "Assumes a locally regular trend (a window narrow enough to follow it)."),
  pre = c("None (applies to the level series)."),
  notes = "A visual trend-cycle marker, not a predictive model in the strict sense.",
  scale = "Level series (prepared).",
  params = list(order = list(label = "Window order",
                             help = "Number of points in the (centred) rolling mean."))
)

MODEL_EN$ses <- list(
  label = "Simple exponential smoothing (SES)",
  hyp = c("Series with no marked trend or seasonality (locally constant level).",
          "Innovations uncorrelated after smoothing."),
  pre = c("Series without a strong trend (otherwise prefer Holt)."),
  notes = "The ETS(A,N,N) case. The level is a geometrically decaying weighted mean.",
  scale = "Level series (the model handles the structure itself).",
  params = list(alpha = list(label = "α (level smoothing)",
                             help = "Leave empty for automatic estimation by likelihood."))
)

MODEL_EN$holt <- list(
  label = "Holt's smoothing (trend)",
  hyp = c("Locally linear trend, no seasonality.", "Uncorrelated innovations."),
  pre = c("Series with a trend, without seasonality (otherwise Holt-Winters)."),
  notes = "The ETS(A,A,N) case, or ETS(A,Ad,N) with a damped trend.",
  scale = "Level series.",
  params = list(
    damped = list(label = "Damped trend",
                  help = "Damps the long-run slope (less explosive forecasts)."),
    alpha = list(label = "α (level)"),
    beta = list(label = "β (slope)"))
)

MODEL_EN$holt_winters <- list(
  label = "Holt-Winters (trend + seasonality)",
  hyp = c("Trend AND seasonality present, of known period.",
          "Additive OR multiplicative seasonality (chosen from the diagnosed nature).",
          "Uncorrelated innovations."),
  pre = c("Seasonal series (period ≥ 2)."),
  notes = "The ETS(A,A,A) or (A,A,M) case. Multiplicative seasonality requires a strictly positive series.",
  scale = "Level series (the smoothing absorbs trend and season).",
  params = list(
    seasonal = list(label = "Type of seasonality",
                    help = "Multiplicative if the seasonal amplitude grows with the level (exploration diagnostic).",
                    options = c(additive = "Additive", multiplicative = "Multiplicative")),
    damped = list(label = "Damped trend"))
)

MODEL_EN$ets <- list(
  label = "ETS (automatic selection)",
  hyp = c("Innovations state-space framework; error/trend/season additive or multiplicative.",
          "The best (E,T,S) triplet is chosen by AICc."),
  pre = c("None a priori: the structure is selected automatically."),
  notes = "The unified exponential family (Hyndman et al.). Handles trend and season itself.",
  scale = "Level series.",
  params = list(model = list(label = "Specification (E,T,S)",
                             help = "Z = let AICc decide for that component.",
                             options = c(ZZZ = "Automatic (AICc)", AAA = "Fully additive",
                                         MAM = "Multipl. error/season, additive trend",
                                         ANN = "Level only (=SES)")))
)

MODEL_EN$reg_tendance_dummies <- list(
  label = "Trend + seasonal dummies regression",
  hyp = c("The \"deterministic model\": the series is stationary AROUND a fixed trend and seasonal pattern.",
          "Residuals i.i.d., homoscedastic, uncorrelated (to be checked after estimation).",
          "Assumes a TS verdict (stationary around a deterministic trend)."),
  pre = c("A TS (deterministic) stationarity verdict is recommended."),
  notes = "Estimated by OLS. Dummies for confirmed breaks/outliers can be added as xreg.",
  scale = "Prepared (level) series: the trend is removed by the model.",
  params = list(
    trend_degree = list(label = "Degree of the trend",
                        help = "0 = no trend, 1 = linear, 2 = quadratic, 3 = cubic. Pre-filled from the shape kept at stationarization."),
    seasonal_dummies = list(label = "Seasonal dummies",
                            help = "One dummy per position in the cycle (deterministic)."))
)

MODEL_EN$ar <- list(
  label = "AR(p), autoregressive",
  hyp = c("STATIONARY series.", "Pure autoregressive process of order p (PACF cut off at p).",
          "Residuals = white noise."),
  pre = c("Stationary series (or d/D integration orders supplied)."),
  notes = "The ARIMA(p,0,0) case. The half-life of a shock follows from the dominant root.",
  scale = "Stationarized series (step 4).",
  params = list(p = list(label = "AR order (p)",
                         help = "Pre-filled from the ACF/PACF identification at stationarization."))
)

MODEL_EN$ma <- list(
  label = "MA(q), moving average",
  hyp = c("STATIONARY series.", "Pure moving-average process of order q (ACF cut off at q).",
          "Residuals = white noise."),
  pre = c("Stationary series (or d/D supplied)."),
  notes = "The ARIMA(0,0,q) case. Always invertible/stationary by construction.",
  scale = "Stationarized series.",
  params = list(q = list(label = "MA order (q)", help = "Pre-filled from the ACF/PACF identification."))
)

MODEL_EN$arma <- list(
  label = "ARMA(p,q)",
  hyp = c("STATIONARY series.", "A mix of AR(p) + MA(q).", "Residuals = white noise."),
  pre = c("Stationary series (or d/D supplied)."),
  notes = "The ARIMA(p,0,q) case. Parsimony: prefer small orders.",
  scale = "Stationarized series.",
  params = list(p = list(label = "AR order (p)"), q = list(label = "MA order (q)"))
)

MODEL_EN$arima <- list(
  label = "ARIMA(p,d,q)",
  hyp = c("Series INTEGRATED of order d (DS): d differences make it stationary.",
          "ARMA(p,q) structure on the differenced series.", "Residuals = white noise."),
  pre = c("A DS verdict (d ≥ 1) is recommended; d pre-filled from stationarization."),
  notes = "Box-Jenkins. Estimated directly on the level series, the differencing being internal.",
  scale = "Prepared level series (the differencing d is applied by the model).",
  params = list(
    p = list(label = "AR order (p)"),
    d = list(label = "Differencing (d)", help = "Pre-filled from the integration order kept."),
    q = list(label = "MA order (q)"),
    include_mean = list(label = "Include a constant",
                        help = "Drift; ignored unless d = 0."))
)

MODEL_EN$sarima <- list(
  label = "SARIMA(p,d,q)(P,D,Q)ₛ",
  hyp = c("Series integrated at the ordinary (d) AND seasonal (D) frequencies.",
          "Ordinary ARMA (p,q) AND seasonal (P,Q) structure of period s.",
          "Residuals = white noise, including at the seasonal lags."),
  pre = c("A DS verdict with STOCHASTIC seasonality (D ≥ 1); d/D pre-filled."),
  notes = "The \"airline\" model (0,1,1)(0,1,1) by default for a stochastic monthly series.",
  scale = "Prepared level series (the d and D differencings are internal to the model).",
  params = list(
    p = list(label = "Ordinary AR (p)"), d = list(label = "Ordinary diff. (d)"),
    q = list(label = "Ordinary MA (q)"),
    P = list(label = "Seasonal AR (P)"), D = list(label = "Seasonal diff. (D)"),
    Q = list(label = "Seasonal MA (Q)"))
)

MODEL_EN$auto_arima <- list(
  label = "Auto-ARIMA (automatic selection)",
  hyp = c("Same assumptions as ARIMA/SARIMA; the (p,d,q)(P,D,Q) orders are chosen by AICc.",
          "The integration orders are tested automatically (KPSS / OCSB)."),
  pre = c("None a priori: the search is automatic (but restricted by the context's d/D when supplied)."),
  notes = "Useful as an automatic benchmark to set against the manual identification.",
  scale = "Prepared level series.",
  params = list(
    seasonal = list(label = "Allow a seasonal component"),
    stepwise = list(label = "Stepwise search (fast)",
                    help = "Turn off for an exhaustive search (slower, sometimes better)."))
)

MODEL_EN$prophet <- list(
  label = "Prophet (trend + seasonalities)",
  hyp = c("A decomposable additive model: piecewise trend + Fourier seasonalities + calendar effects.",
          "Robust to missing values and to trend changepoints."),
  pre = c("A dated series at a regular frequency; particularly suited to long series with multiple seasonalities."),
  notes = "Facebook's \"analyst\" approach. Complementary, not a classical stochastic model.",
  scale = "Level series (the model handles trend and season).",
  params = list(
    yearly = list(label = "Yearly seasonality"),
    weekly = list(label = "Weekly seasonality"),
    changepoint_prior = list(label = "Flexibility of the trend"))
)

MODEL_EN$var <- list(
  label = "VAR(p), vector autoregression",
  hyp = c("At least 2 STATIONARY series (or already differenced).",
          "Each variable depends on its own lags AND on those of the others.",
          "Multivariate residuals uncorrelated (Portmanteau)."),
  pre = c("≥ 2 series.", "Stationary series: otherwise difference them, or move to a VECM if cointegrated."),
  notes = "The basis of the dynamic analysis (IRF, FEVD, Granger) at step 8.",
  scale = "Stationary series (differenced if I(1) and not cointegrated).",
  params = list(
    p = list(label = "Number of lags (p)", help = "To be chosen by AIC/BIC/HQ (see the pre-tests)."),
    type = list(label = "Deterministic terms",
                options = c(const = "Constant", trend = "Trend",
                            both = "Constant + trend", none = "None")))
)

MODEL_EN$vecm <- list(
  label = "VECM, vector error correction model (Johansen)",
  hyp = c("≥ 2 series integrated of the same order, I(1).",
          "At least one COINTEGRATION relation (long-run equilibrium).",
          "Cointegration rank r determined by the Johansen test (trace / max eigenvalue)."),
  pre = c("≥ 2 I(1) series.", "Cointegration confirmed by Johansen (pre-test)."),
  notes = "A reparametrization of a cointegrated VAR: short-run dynamics + pull back towards equilibrium.",
  scale = "I(1) level series (the VECM works on levels + differences).",
  params = list(
    K = list(label = "Lags in level (K)",
             help = "Lags of the underlying VAR; the VECM has K−1 of them in differences."),
    ecdet = list(label = "Deterministic term",
                 options = c(const = "Constant in the cointegration", trend = "Trend", none = "None")),
    r = list(label = "Cointegration rank (r)",
             help = "Number of cointegration relations kept from Johansen."))
)

MODEL_EN$ardl_ecm <- list(
  label = "ARDL / ECM (Pesaran bounds)",
  hyp = c("One dependent variable, regressors of MIXED integration orders I(0)/I(1) (but none I(2)).",
          "Long-run relation tested by the Pesaran-Shin-Smith bounds test.",
          "Uncorrelated residuals."),
  pre = c("Mixed I(0)/I(1) integration orders.", "A bounds test concluding to a level relation."),
  notes = "Allows the I(0)/I(1) mix that the VECM forbids. The ECM form separates short and long run.",
  scale = "Level series (distributed lags).",
  params = list(
    p = list(label = "Lags of the dependent variable"),
    q = list(label = "Lags of the regressors"))
)

MODEL_EN$arch <- list(
  label = "ARCH(q)",
  hyp = c("Returns with a ~constant mean, but a changing conditional VARIANCE (volatility clustering).",
          "σ²ₜ depends on the q past squared shocks.", "Significant ARCH effect (ARCH-LM pre-test)."),
  pre = c("Significant ARCH effect (ARCH-LM on the returns or on the residuals of a mean model)."),
  notes = "Engle (1982). The GARCH(0,q) case. Rarely enough on its own: q is often high.",
  scale = "Returns (log-differences) of the prepared series.",
  params = list(
    q = list(label = "ARCH order (q)"),
    dist = list(label = "Distribution of the innovations",
                options = c(norm = "Normal", std = "Student", sstd = "Skewed Student")))
)

MODEL_EN$garch <- list(
  label = "GARCH(p,q)",
  hyp = c("Conditional variance as a function of past squared shocks (q) AND past variances (p).",
          "Persistence α+β < 1 (finite unconditional variance).", "Significant ARCH effect."),
  pre = c("Significant ARCH effect (ARCH-LM pre-test)."),
  notes = "Bollerslev (1986). GARCH(1,1) is enough most of the time. α+β measures the persistence.",
  scale = "Returns (log-differences).",
  params = list(
    p = list(label = "GARCH order (p)"), q = list(label = "ARCH order (q)"),
    dist = list(label = "Distribution of the innovations",
                options = c(norm = "Normal", std = "Student", sstd = "Skewed Student")))
)

MODEL_EN$egarch <- list(
  label = "EGARCH(p,q), leverage effect",
  hyp = c("log(σ²ₜ) is modelled: the variance stays positive with no constraint on the parameters.",
          "ASYMMETRY: a negative and a positive shock of the same size do not have the same effect (leverage).",
          "Justified by a significant sign bias (Engle-Ng test)."),
  pre = c("Significant ARCH effect.", "Asymmetry suspected (sign bias / leverage)."),
  notes = "Nelson (1991). The γ parameter captures the leverage effect (γ < 0 is typical for equities).",
  scale = "Returns (log-differences).",
  params = list(
    p = list(label = "Order (p)"), q = list(label = "Order (q)"),
    dist = list(label = "Distribution of the innovations",
                options = c(norm = "Normal", std = "Student", sstd = "Skewed Student")))
)

MODEL_EN$tgarch <- list(
  label = "TGARCH / GJR-GARCH, leverage threshold",
  hyp = c("THRESHOLD variance: negative shocks (bad news) amplify volatility more.",
          "An indicator term γ·1(εₜ₋₁<0)·ε²ₜ₋₁.", "Significant asymmetry."),
  pre = c("Significant ARCH effect.", "Asymmetry / leverage effect suspected."),
  notes = "Glosten-Jagannathan-Runkle (1993), implemented as \"gjrGARCH\" in rugarch. γ > 0 = leverage.",
  scale = "Returns (log-differences).",
  params = list(
    p = list(label = "Order (p)"), q = list(label = "Order (q)"),
    dist = list(label = "Distribution of the innovations",
                options = c(norm = "Normal", std = "Student", sstd = "Skewed Student")))
)

MODEL_EN$igarch <- list(
  label = "IGARCH, integrated persistence",
  hyp = c("UNIT persistence: α+β = 1 (a volatility shock never fully fades).",
          "Unconditional variance undefined (long memory in volatility)."),
  pre = c("Significant ARCH effect.", "A GARCH persistence close to 1 observed."),
  notes = "The α+β = 1 constraint is imposed. Close to the RiskMetrics EWMA.",
  scale = "Returns (log-differences).",
  params = list(
    p = list(label = "Order (p)"), q = list(label = "Order (q)"),
    dist = list(label = "Distribution of the innovations",
                options = c(norm = "Normal", std = "Student")))
)

MODEL_EN$markov_switching <- list(
  label = "Markov-Switching (regime changes)",
  hyp = c("The parameters change according to a hidden STATE (regime) following a Markov chain.",
          "Constant transition probabilities; recurring regimes (e.g. expansion / recession).",
          "Residuals conditional on the state = white noise."),
  pre = c("Recurring regimes suspected (rather than a single, permanent break)."),
  notes = "Hamilton (1989). Provides the transition matrix and the smoothed probabilities of being in each regime.",
  scale = "Stationarized series (an AR model per regime).",
  params = list(
    k = list(label = "Number of regimes (k)"),
    p = list(label = "Autoregressive order per regime"),
    sw_var = list(label = "Variance changing with the regime"))
)

MODEL_EN$reg_dynamique <- list(
  label = "Dynamic regression (ARIMA errors)",
  hyp = c("A regression on explanatory variables (xreg) whose ERRORS follow an ARIMA process.",
          "Corrects the residual autocorrelation of a plain regression (otherwise standard errors are biased).",
          "Exogenous regressors."),
  pre = c("At least one explanatory variable (break/outlier dummies, calendar, another series)."),
  notes = "forecast::Arima with xreg. Separates the effect of the regressors from the dynamics of the noise.",
  scale = "Prepared series + regressors (dummies from the context).",
  params = list(
    p = list(label = "AR of the errors (p)"), d = list(label = "Diff. (d)"),
    q = list(label = "MA of the errors (q)"))
)

MODEL_EN$espace_etat <- list(
  label = "Structural state-space model",
  hyp = c("A decomposition into UNOBSERVED components: local level + trend + season, each with its own noise.",
          "Estimation by the Kalman filter (maximum likelihood of the variances).",
          "Independent Gaussian disturbances."),
  pre = c("None a priori: the components are estimated; useful to extract a smooth trend/season."),
  notes = "The basic structural model (Harvey). The Kalman filter provides smoothed states and intervals.",
  scale = "Prepared level series (the components absorb trend and season).",
  params = list(
    level = list(label = "Level component",
                 help = "Random walk (level) or random walk with changing drift (trend).",
                 options = c(local = "Local level", trend = "Local linear trend")),
    seasonal = list(label = "Seasonal component"))
)

# ---- Indicatrices du contexte (recommend.R) ----------------------------------

MSG$econ_ind_break <- list(fr = "Rupture %s confirmée (%s)", en = "%s break confirmed (%s)")
MSG$econ_ind_break_slope <- list(fr = "de pente", en = "Slope")
MSG$econ_ind_break_level <- list(fr = "de niveau", en = "Level")
MSG$econ_ind_outlier <- list(fr = "Atypique %s traité (%s)", en = "%s outlier treated (%s)")

# ---- Moteur de recommandation ------------------------------------------------

MSG$econ_rec_xreg_note <- list(
  fr = paste0("Indicatrices du contexte pré-cochées (%d rupture(s) confirmée(s), ",
              "%d atypique(s) traité(s)), passées en variables explicatives."),
  en = paste0("Context dummies pre-ticked (%d confirmed break(s), %d treated outlier(s)), ",
              "passed as explanatory variables.")
)

MSG$econ_rec_ds_seasonal <- list(
  fr = "« %s » : verdict DS (série intégrée, d = %d) avec saisonnalité STOCHASTIQUE (D = %d).",
  en = "“%s”: DS verdict (integrated series, d = %d) with STOCHASTIC seasonality (D = %d)."
)
MSG$econ_rec_orders_ordinary <- list(
  fr = "Ordres ordinaires suggérés par l'ACF/PACF d'identification : p = %s, q = %s.",
  en = "Ordinary orders suggested by the identification ACF/PACF: p = %s, q = %s."
)
MSG$econ_rec_double_diff <- list(
  fr = paste0("La double différenciation (ordinaire d et saisonnière D) et la structure ARMA ",
              "saisonnière (P,Q) traitent conjointement tendance et saison."),
  en = paste0("The double differencing (ordinary d and seasonal D) and the seasonal ARMA ",
              "structure (P,Q) handle trend and season together.")
)
MSG$econ_rec_auto_ref_seasonal <- list(
  fr = "Référence automatique pour « %s » : laisse AICc choisir (p,d,q)(P,D,Q).",
  en = "Automatic benchmark for “%s”: lets AICc choose (p,d,q)(P,D,Q)."
)
MSG$econ_rec_vs_manual_sarima <- list(
  fr = "À confronter au SARIMA identifié manuellement.",
  en = "To be set against the manually identified SARIMA."
)
MSG$econ_rec_ds_no_seasonal <- list(
  fr = "« %s » : verdict DS (série intégrée, d = %d), pas de racine unitaire saisonnière.",
  en = "“%s”: DS verdict (integrated series, d = %d), no seasonal unit root."
)
MSG$econ_rec_orders_arma <- list(
  fr = "Ordres ARMA suggérés par l'ACF/PACF d'identification : p = %s, q = %s.",
  en = "ARMA orders suggested by the identification ACF/PACF: p = %s, q = %s."
)
MSG$econ_rec_det_seasonality <- list(
  fr = paste0("Saisonnalité déterministe : elle sera captée par des indicatrices plutôt que ",
              "par une différenciation saisonnière."),
  en = paste0("Deterministic seasonality: it will be captured by dummies rather than by a ",
              "seasonal differencing.")
)
MSG$econ_rec_auto_ref <- list(
  fr = "Référence automatique pour « %s » (sélection AICc des ordres).",
  en = "Automatic benchmark for “%s” (AICc selection of the orders)."
)
MSG$econ_rec_ts_verdict <- list(
  fr = "« %s » : verdict TS : stationnaire autour d'une tendance déterministe (forme de degré %s).",
  en = "“%s”: TS verdict: stationary around a deterministic trend (shape of degree %s)."
)
MSG$econ_rec_det_seas_dummies <- list(
  fr = "Saisonnalité déterministe : indicatrices de période plutôt que différenciation.",
  en = "Deterministic seasonality: period dummies rather than differencing."
)
MSG$econ_rec_trend_removed <- list(
  fr = "Tendance déterministe retirée par régression.",
  en = "Deterministic trend removed by regression."
)
MSG$econ_rec_hw <- list(
  fr = "« %s » a tendance ET saisonnalité : Holt-Winters lisse les deux directement.",
  en = "“%s” has trend AND seasonality: Holt-Winters smooths both directly."
)
MSG$econ_rec_seas_nature <- list(
  fr = "Saisonnalité %s diagnostiquée à l'exploration.",
  en = "%s seasonality diagnosed at exploration."
)
MSG$econ_rec_ets <- list(
  fr = "« %s » : ETS choisit automatiquement erreur/tendance/saison par AICc.",
  en = "“%s”: ETS automatically chooses error/trend/season by AICc."
)
MSG$econ_rec_ets_alt <- list(
  fr = "Alternative espace-état au modèle déterministe explicite.",
  en = "A state-space alternative to the explicit deterministic model."
)
MSG$econ_rec_stationary <- list(
  fr = "« %s » : série déclarée stationnaire (d = 0).",
  en = "“%s”: series declared stationary (d = 0)."
)
MSG$econ_rec_acf_pacf <- list(
  fr = "ACF/PACF d'identification : p = %s, q = %s.",
  en = "Identification ACF/PACF: p = %s, q = %s."
)
MSG$econ_rec_auto_ref_plain <- list(
  fr = "Référence automatique pour « %s ».",
  en = "Automatic benchmark for “%s”."
)
MSG$econ_rec_variance <- list(
  fr = paste0("« %s » : une variance non constante a été diagnostiquée à l'exploration ",
              "(transformation de variance recommandée)."),
  en = paste0("“%s”: a non-constant variance was diagnosed at exploration (a variance ",
              "transformation was recommended).")
)
MSG$econ_rec_garch_hint <- list(
  fr = paste0("Si les rendements présentent des regroupements de volatilité, un GARCH ",
              "modélise la variance conditionnelle."),
  en = paste0("If the returns show volatility clustering, a GARCH models the conditional ",
              "variance.")
)
MSG$econ_rec_garch_confirm <- list(
  fr = "À CONFIRMER par le pré-test ARCH-LM du module Volatilité (rien n'est imposé).",
  en = "TO BE CONFIRMED by the ARCH-LM pre-test of the Volatility module (nothing is imposed)."
)
MSG$econ_rec_regimes <- list(
  fr = paste0("« %s » : %d rupture(s) confirmée(s). Si les régimes sont RÉCURRENTS (et non ",
              "une cassure unique), un modèle à changements de régime les capte."),
  en = paste0("“%s”: %d confirmed break(s). If the regimes are RECURRING (rather than one ",
              "permanent break), a regime-switching model captures them.")
)
MSG$econ_rec_regimes_alt <- list(
  fr = paste0("Sinon, préférez inclure les indicatrices de rupture en xreg dans le modèle ",
              "principal (déjà pré-cochées)."),
  en = paste0("Otherwise, prefer including the break dummies as xreg in the main model ",
              "(already pre-ticked).")
)
MSG$econ_rec_vecm <- list(
  fr = "%d séries intégrées I(1) : un équilibre de long terme (cointégration) est possible.",
  en = "%d series integrated I(1): a long-run equilibrium (cointegration) is possible."
)
MSG$econ_rec_vecm_johansen <- list(
  fr = paste0("Lancez d'abord le test de Johansen (pré-test) ; s'il y a cointégration, le VECM ",
              "sépare court terme et force de rappel."),
  en = paste0("Run the Johansen test first (pre-test); if there is cointegration, the VECM ",
              "separates the short run from the pull back to equilibrium.")
)
MSG$econ_rec_vecm_else_var <- list(
  fr = "Sinon, un VAR sur séries différenciées reste valable.",
  en = "Otherwise, a VAR on differenced series remains valid."
)
MSG$econ_rec_var_diff <- list(
  fr = "Alternative si l'hypothèse de cointégration est rejetée : VAR estimé sur les séries différenciées.",
  en = "An alternative if the cointegration hypothesis is rejected: a VAR estimated on the differenced series."
)
MSG$econ_rec_var_dynamics <- list(
  fr = "Base de l'analyse dynamique (IRF, FEVD, causalité de Granger) à l'étape 8.",
  en = "The basis of the dynamic analysis (IRF, FEVD, Granger causality) at step 8."
)
MSG$econ_rec_mixed_orders <- list(
  fr = "Ordres d'intégration MIXTES détectés (%d série(s) I(1), %d série(s) I(0)) : le VECM les interdit.",
  en = "MIXED integration orders detected (%d I(1) series, %d I(0) series): the VECM forbids them."
)
MSG$econ_rec_ardl <- list(
  fr = paste0("Le modèle ARDL/ECM autorise le mélange I(0)/I(1) ; le test aux bornes de Pesaran ",
              "tranche la relation de long terme."),
  en = paste0("The ARDL/ECM model allows the I(0)/I(1) mix; the Pesaran bounds test settles the ",
              "long-run relation.")
)
MSG$econ_rec_all_i0 <- list(
  fr = "Les %d séries retenues sont stationnaires de niveau : le VAR s'estime directement sur les niveaux.",
  en = "The %d series kept are stationary in level: the VAR is estimated directly on the levels."
)
MSG$econ_rec_all_i0_note <- list(
  fr = paste0("Ni différenciation ni test de cointégration : il n'y a pas de tendance stochastique ",
              "commune à chercher."),
  en = paste0("Neither differencing nor a cointegration test: there is no common stochastic trend ",
              "to look for.")
)
MSG$econ_rec_system_note <- list(
  fr = paste0("Vous avez retenu %d séries, mais aucun modèle de système n'est proposé : les ordres ",
              "d'intégration ne permettent pas encore de trancher entre VECM, VAR et ARDL. ",
              "Terminez la Stationnarisation pour chaque série."),
  en = paste0("You kept %d series, but no system model is proposed: the integration orders do not ",
              "yet allow a choice between VECM, VAR and ARDL. Finish the Stationarization for ",
              "each series.")
)
MSG$econ_rec_none <- list(
  fr = paste0("Aucune recommandation automatique : terminez la stationnarisation (verdict par ",
              "série) pour que la mémoire d'analyse guide le choix du modèle. Tous les modules ",
              "restent accessibles manuellement."),
  en = paste0("No automatic recommendation: finish the stationarization (a verdict per series) so ",
              "that the analysis memory can drive the choice of model. All modules remain ",
              "available manually.")
)
MSG$econ_rec_headline_system <- list(
  fr = "Vous avez retenu %d séries : commencez par le système. Recommandation principale : %s. %s",
  en = "You kept %d series: start with the system. Main recommendation: %s. %s"
)
MSG$econ_rec_headline <- list(
  fr = "Recommandation principale : %s. %s",
  en = "Main recommendation: %s. %s"
)
MSG$econ_rec_from_memory <- list(
  fr = "Dérivée de la mémoire d'analyse.",
  en = "Derived from the analysis memory."
)

# ---- Graphiques (econometrics_plots.R) ---------------------------------------

MSG$econ_plot_observed <- list(fr = "Observé", en = "Observed")
MSG$econ_plot_fitted <- list(fr = "Ajusté", en = "Fitted")
MSG$econ_plot_real_part <- list(fr = "Partie réelle", en = "Real part")
MSG$econ_plot_imag_part <- list(fr = "Partie imaginaire", en = "Imaginary part")
MSG$econ_plot_lag <- list(fr = "Retard", en = "Lag")
MSG$econ_plot_resid_acf <- list(fr = "ACF des résidus", en = "ACF of the residuals")
MSG$econ_plot_theoretical_q <- list(
  fr = "Quantiles théoriques (normale)",
  en = "Theoretical quantiles (normal)"
)
MSG$econ_plot_resid_q <- list(fr = "Quantiles des résidus", en = "Quantiles of the residuals")
MSG$econ_plot_residual <- list(fr = "Résidu", en = "Residual")
MSG$econ_plot_density <- list(fr = "Densité", en = "Density")
MSG$econ_plot_observation <- list(fr = "Observation", en = "Observation")
MSG$econ_plot_cusum <- list(
  fr = "CUSUM (résidus standardisés cumulés)",
  en = "CUSUM (cumulative standardized residuals)"
)
MSG$econ_plot_regime <- list(fr = "Régime", en = "Regime")
MSG$econ_plot_smoothed_prob <- list(fr = "Probabilité lissée", en = "Smoothed probability")

# ---- Routeur ------------------------------------------------------------------

MSG$econ_r_nothing_to_replot <- list(
  fr = "Rien à redessiner : ce modèle estimé n'est plus en mémoire.",
  en = "Nothing to redraw: this estimated model is no longer in memory."
)
MSG$econ_r_log_fit <- list(
  fr = "Modèle estimé : %s (%s) sur %s.",
  en = "Model estimated: %s (%s) on %s."
)
MSG$econ_r_run_not_found <- list(
  fr = paste0("Modèle estimé introuvable : il a peut-être expiré (session de 4 h) ou le run_id ",
              "est invalide. Réestimez le modèle."),
  en = paste0("Estimated model not found: it may have expired (4 h session) or the run_id is ",
              "invalid. Estimate the model again.")
)
MSG$econ_r_log_diagnostics <- list(
  fr = "Diagnostics de « %s » : hypothèses %s%s.",
  en = "Diagnostics of “%s”: assumptions %s%s."
)
MSG$econ_r_log_diag_confirmed <- list(
  fr = " (rejets soumis aux tests de confirmation)",
  en = " (rejections put to the confirmation tests)"
)

# ---- Statuts d'hypothèses (libellés affichés des ENUMS) ----------------------
# Les valeurs stockées restent "satisfaites"/"réserves"/"violées" : elles pilotent
# la couleur du badge côté frontend et sont relues par l'étape 7.

MSG$econ_status_satisfaites <- list(fr = "satisfaites", en = "satisfied")
MSG$econ_status_reserves <- list(fr = "réserves", en = "reservations")
MSG$econ_status_violees <- list(fr = "violées", en = "violated")

# ==============================================================================
# econometrics_helpers.R
# ==============================================================================

# ---- Garde commune -----------------------------------------------------------

MSG$econ_h_session_expired <- list(
  fr = "Session introuvable ou expirée. Importez de nouveau vos données.",
  en = "Session not found or expired. Import your data again."
)
MSG$econ_h_no_prepared <- list(
  fr = paste0("Aucune série préparée : terminez d'abord la Préparation puis la ",
              "Stationnarisation avant de modéliser."),
  en = paste0("No prepared series: finish the Preparation then the Stationarization ",
              "before modeling.")
)
MSG$econ_h_no_series_selected <- list(
  fr = "Aucune série sélectionnée.",
  en = "No series selected."
)
MSG$econ_h_invalid_series <- list(
  fr = "Série(s) invalide(s) : %s.",
  en = "Invalid series: %s."
)

# ---- Échelles d'estimation ---------------------------------------------------

MSG$econ_h_scale_returns_log <- list(
  fr = "rendements = Δlog(série préparée)",
  en = "returns = Δlog(prepared series)"
)
MSG$econ_h_scale_returns_diff <- list(
  fr = "rendements = Δ(série préparée) [série non strictement positive : log impossible]",
  en = "returns = Δ(prepared series) [series not strictly positive: log impossible]"
)
MSG$econ_h_scale_level <- list(
  fr = "série préparée de niveau",
  en = "prepared level series"
)
MSG$econ_h_scale_stationary <- list(
  fr = "série stationnarisée (étape 4)",
  en = "stationarized series (step 4)"
)
MSG$econ_h_scale_level_multi <- list(
  fr = "séries préparées de niveau",
  en = "prepared level series"
)
MSG$econ_h_scale_diff_multi <- list(
  fr = "séries préparées, différenciées %d fois",
  en = "prepared series, differenced %d times"
)
MSG$econ_h_scale_i1 <- list(
  fr = "séries préparées de niveau I(1)",
  en = "prepared I(1) level series"
)
MSG$econ_h_scale_distributed <- list(
  fr = "séries préparées de niveau (retards distribués)",
  en = "prepared level series (distributed lags)"
)
MSG$econ_h_stationary_missing <- list(
  fr = paste0("La série stationnarisée de « %s » est introuvable : repassez par la ",
              "Stationnarisation (volet ④) avant d'estimer ce modèle, qui exige une ",
              "série stationnaire."),
  en = paste0("The stationarized series of “%s” cannot be found: go back through ",
              "Stationarization (section ④) before estimating this model, which requires ",
              "a stationary series.")
)

# ---- Estimation --------------------------------------------------------------

MSG$econ_h_unknown_model <- list(fr = "Modèle inconnu.", en = "Unknown model.")
MSG$econ_h_no_procedure <- list(
  fr = paste0("« %s » figure au registre mais aucune procédure d'estimation ne lui est ",
              "encore associée sur ce serveur. Choisissez un autre modèle."),
  en = paste0("“%s” is in the registry but no estimation procedure is attached to it on ",
              "this server yet. Choose another model.")
)
MSG$econ_h_fit_failed <- list(
  fr = "L'estimation de « %s » a échoué : %s",
  en = "The estimation of “%s” failed: %s"
)
MSG$econ_h_note_estimated_on <- list(
  fr = "Estimé sur la %s (%d points).%s",
  en = "Estimated on the %s (%d points).%s"
)
MSG$econ_h_note_dropped <- list(
  fr = " %d indicatrice(s) hors fenêtre écartée(s).",
  en = " %d dummy(ies) outside the window discarded."
)
MSG$econ_h_spec_ols_trend <- list(
  fr = "MCO : tendance degré %d%s",
  en = "OLS: trend of degree %d%s"
)
MSG$econ_h_spec_seasonal_dummies <- list(
  fr = " + indicatrices saisonnières",
  en = " + seasonal dummies"
)
MSG$econ_h_note_deterministic <- list(
  fr = "Modèle déterministe estimé par moindres carrés ordinaires.",
  en = "Deterministic model estimated by ordinary least squares."
)
MSG$econ_h_spec_ma <- list(
  fr = "Moyenne mobile centrée d'ordre %d",
  en = "Centred moving average of order %d"
)
MSG$econ_h_note_ma <- list(
  fr = "Lissage descriptif (pas un modèle prédictif) : sert de repère de tendance-cycle.",
  en = "Descriptive smoothing (not a predictive model): serves as a trend-cycle marker."
)
MSG$econ_h_spec_holt_damped <- list(fr = "Holt à tendance amortie", en = "Holt with damped trend")
MSG$econ_h_spec_holt <- list(fr = "Holt (tendance linéaire)", en = "Holt (linear trend)")
MSG$econ_h_hw_needs_seasonal <- list(
  fr = "Holt-Winters exige une série saisonnière (période ≥ 2).",
  en = "Holt-Winters requires a seasonal series (period ≥ 2)."
)
MSG$econ_h_note_smoothing <- list(
  fr = "Lissage exponentiel : le modèle gère lui-même tendance et saison (série de niveau).",
  en = "Exponential smoothing: the model handles trend and season itself (level series)."
)
MSG$econ_h_prophet_dates <- list(
  fr = "Prophet exige des dates exploitables : le calendrier de cette série n'a pas pu être lu.",
  en = "Prophet requires usable dates: the calendar of this series could not be read."
)
MSG$econ_h_prophet_yearly <- list(
  fr = "amplitude de la saisonnalité annuelle",
  en = "amplitude of the yearly seasonality"
)
MSG$econ_h_prophet_weekly <- list(
  fr = "amplitude de la saisonnalité hebdomadaire",
  en = "amplitude of the weekly seasonality"
)
MSG$econ_h_spec_prophet <- list(
  fr = "Prophet · saisonnalité %s · souplesse de tendance %s",
  en = "Prophet · %s seasonality · trend flexibility %s"
)
MSG$econ_h_prophet_disabled <- list(fr = "désactivée", en = "disabled")
MSG$econ_h_note_prophet <- list(
  fr = paste0("Prophet n'expose ni vraisemblance ni critère d'information : AIC et BIC restent ",
              "vides. Sa comparaison honnête avec les autres familles a lieu à l'étape 7, sur ",
              "le jeu de test."),
  en = paste0("Prophet exposes neither a likelihood nor an information criterion: AIC and BIC ",
              "stay empty. Its honest comparison with the other families happens at step 7, on ",
              "the test set.")
)
MSG$econ_h_solver_failed <- list(
  fr = "le solveur n'a pas convergé (essayez un ordre plus faible ou une autre loi d'innovations)",
  en = "the solver did not converge (try a lower order or another innovation distribution)"
)
MSG$econ_h_note_garch <- list(
  fr = "Estimé sur les %s (%d points). Persistance α+β = %s.",
  en = "Estimated on the %s (%d points). Persistence α+β = %s."
)
MSG$econ_h_coef_shape <- list(fr = "degrés de liberté (ν)", en = "degrees of freedom (ν)")
MSG$econ_h_coef_mu <- list(fr = "moyenne (μ)", en = "mean (μ)")
MSG$econ_h_coef_omega <- list(fr = "constante (ω)", en = "constant (ω)")
MSG$econ_h_coef_alpha1 <- list(fr = "ARCH (α₁)", en = "ARCH (α₁)")
MSG$econ_h_coef_alpha2 <- list(fr = "ARCH (α₂)", en = "ARCH (α₂)")
MSG$econ_h_coef_beta1 <- list(fr = "GARCH (β₁)", en = "GARCH (β₁)")
MSG$econ_h_coef_beta2 <- list(fr = "GARCH (β₂)", en = "GARCH (β₂)")
MSG$econ_h_coef_gamma1 <- list(fr = "levier (γ₁)", en = "leverage (γ₁)")
MSG$econ_h_coef_gamma2 <- list(fr = "levier (γ₂)", en = "leverage (γ₂)")
MSG$econ_h_roots_unstable <- list(fr = "≥ (INSTABLE)", en = "≥ (UNSTABLE)")
MSG$econ_h_coef_skew <- list(fr = "asymétrie (ξ)", en = "skewness (ξ)")
MSG$econ_h_needs_two_series <- list(
  fr = "Ce modèle multivarié exige au moins 2 séries.",
  en = "This multivariate model requires at least 2 series."
)
MSG$econ_h_spec_var_diff <- list(
  fr = ", séries différenciées d=%d",
  en = ", series differenced d=%d"
)
MSG$econ_h_note_var <- list(
  fr = "VAR à %d variables. Racines de stabilité toutes %s 1.",
  en = "VAR with %d variables. Stability roots all %s 1."
)
MSG$econ_h_note_vecm <- list(
  fr = "VECM à %d variables, %d relation(s) de cointégration normalisée(s).",
  en = "VECM with %d variables, %d normalized cointegration relation(s)."
)
MSG$econ_h_spec_ardl <- list(
  fr = "ARDL(%d,%d) sous forme ECM, variable dépendante « %s »",
  en = "ARDL(%d,%d) in ECM form, dependent variable “%s”"
)
MSG$econ_h_note_ardl <- list(
  fr = paste0("Forme à correction d'erreur (ECM). Test aux bornes de Pesaran à consulter dans ",
              "les pré-tests."),
  en = paste0("Error correction form (ECM). See the Pesaran bounds test in the pre-tests.")
)
MSG$econ_h_coef_regime <- list(fr = "régime %d : %s", en = "regime %d: %s")
MSG$econ_h_spec_ms <- list(fr = "MS-AR : %d régimes, AR(%d)%s", en = "MS-AR: %d regimes, AR(%d)%s")
MSG$econ_h_note_ms <- list(
  fr = "Modèle à %d régimes markoviens estimé sur la %s.",
  en = "Model with %d Markov regimes estimated on the %s."
)
MSG$econ_h_coef_irregular <- list(fr = "var. irrégulière (H)", en = "irregular var. (H)")
MSG$econ_h_coef_state <- list(fr = "var. état %d (Q)", en = "state var. %d (Q)")
MSG$econ_h_spec_ss <- list(fr = "Modèle structurel : %s%s", en = "Structural model: %s%s")
MSG$econ_h_ss_local <- list(fr = "niveau local", en = "local level")
MSG$econ_h_ss_trend <- list(fr = "tendance locale linéaire", en = "local linear trend")
MSG$econ_h_note_ss <- list(
  fr = "Composantes inobservées estimées par filtre de Kalman (maximum de vraisemblance).",
  en = "Unobserved components estimated by the Kalman filter (maximum likelihood)."
)

# ---- Tests de confirmation (cascade) -----------------------------------------

MSG$econ_h_sw_label <- list(
  fr = "Shapiro-Wilk (confirmation de la normalité)",
  en = "Shapiro-Wilk (normality confirmation)"
)
MSG$econ_h_normal_h0 <- list(
  fr = "Les résidus proviennent d'une loi normale.",
  en = "The residuals come from a normal distribution."
)
MSG$econ_h_sw_h1 <- list(
  fr = "Ils n'en proviennent pas (forme de la distribution).",
  en = "They do not (shape of the distribution)."
)
MSG$econ_h_sw_why <- list(
  fr = paste0("Shapiro-Wilk compare les statistiques d'ordre des résidus à celles d'une loi ",
              "normale : il regarde la FORME de la distribution, là où Jarque-Bera ne regarde ",
              "que l'asymétrie et l'aplatissement."),
  en = paste0("Shapiro-Wilk compares the order statistics of the residuals with those of a ",
              "normal distribution: it looks at the SHAPE of the distribution, where ",
              "Jarque-Bera only looks at skewness and kurtosis.")
)
MSG$econ_h_ad_label <- list(
  fr = "Anderson-Darling (confirmation de la normalité)",
  en = "Anderson-Darling (normality confirmation)"
)
MSG$econ_h_ad_h1 <- list(
  fr = "Ils n'en proviennent pas (écart concentré dans les queues).",
  en = "They do not (the departure is concentrated in the tails)."
)
MSG$econ_h_ad_why <- list(
  fr = paste0("Anderson-Darling pondère les QUEUES de la distribution, la zone qui décide en ",
              "économétrie : c'est là que se logent les événements rares dont dépendent les ",
              "intervalles de prévision."),
  en = paste0("Anderson-Darling weights the TAILS of the distribution, the area that decides ",
              "in econometrics: that is where the rare events on which the forecast intervals ",
              "depend are found.")
)
MSG$econ_h_lil_label <- list(
  fr = "Lilliefors (confirmation de la normalité)",
  en = "Lilliefors (normality confirmation)"
)
MSG$econ_h_lil_h1 <- list(fr = "Ils n'en proviennent pas.", en = "They do not.")
MSG$econ_h_lil_why <- list(
  fr = paste0("Lilliefors est le Kolmogorov-Smirnov corrigé pour une moyenne et une variance ",
              "estimées sur les données mêmes : la seule variante licite sur des résidus."),
  en = paste0("Lilliefors is the Kolmogorov-Smirnov test corrected for a mean and a variance ",
              "estimated on the data themselves: the only admissible variant on residuals.")
)
MSG$econ_h_bp_label <- list(
  fr = "Breusch-Pagan (confirmation de l'homoscédasticité)",
  en = "Breusch-Pagan (homoscedasticity confirmation)"
)
MSG$econ_h_bp_h0 <- list(
  fr = "La variance des résidus ne dépend pas des variables du modèle.",
  en = "The variance of the residuals does not depend on the model's variables."
)
MSG$econ_h_bp_h1 <- list(
  fr = "Elle en dépend : hétéroscédasticité.",
  en = "It does: heteroscedasticity."
)
MSG$econ_h_bp_why <- list(
  fr = paste0("Ce modèle EST une régression : on peut donc demander directement si sa variance ",
              "résiduelle dépend de ses propres régresseurs (version studentisée de Koenker, ",
              "robuste à la non-normalité)."),
  en = paste0("This model IS a regression: we can therefore ask directly whether its residual ",
              "variance depends on its own regressors (Koenker's studentized version, robust ",
              "to non-normality).")
)
MSG$econ_h_ml_label <- list(
  fr = "McLeod-Li (confirmation de l'homoscédasticité)",
  en = "McLeod-Li (homoscedasticity confirmation)"
)
MSG$econ_h_ml_h0 <- list(
  fr = "Les résidus AU CARRÉ ne sont pas autocorrélés : variance stable.",
  en = "The SQUARED residuals are not autocorrelated: stable variance."
)
MSG$econ_h_ml_h1 <- list(
  fr = "Ils le sont : la volatilité se regroupe dans le temps.",
  en = "They are: volatility clusters over time."
)
MSG$econ_h_ml_why <- list(
  fr = paste0("McLeod-Li applique le Ljung-Box aux résidus au carré : il cherche le même ",
              "phénomène que l'ARCH-LM, mais sur plusieurs retards à la fois plutôt qu'en une ",
              "régression auxiliaire."),
  en = paste0("McLeod-Li applies the Ljung-Box test to the squared residuals: it looks for the ",
              "same phenomenon as the ARCH-LM, but over several lags at once rather than in an ",
              "auxiliary regression.")
)

# ---- Conseil déduit de l'ACF des résidus -------------------------------------

MSG$econ_h_acf_diffuse <- list(
  fr = paste0("Aucun retard ne sort nettement de sa bande : l'autocorrélation détectée est ",
              "diffuse. Regardez l'amplitude des pics plutôt que la seule p-value."),
  en = paste0("No lag clearly leaves its band: the autocorrelation detected is diffuse. Look ",
              "at the size of the spikes rather than at the p-value alone.")
)
MSG$econ_h_acf_out <- list(
  fr = "L'ACF des résidus sort de sa bande %s.",
  en = "The ACF of the residuals leaves its band %s."
)
MSG$econ_h_acf_at_lags <- list(fr = "aux retards %s", en = "at lags %s")
MSG$econ_h_acf_at_lag <- list(fr = "au retard %d", en = "at lag %d")
MSG$econ_h_acf_subject_many <- list(fr = "Les retards %s", en = "Lags %s")
MSG$econ_h_acf_subject_one <- list(fr = "Le retard %d", en = "Lag %d")
MSG$econ_h_acf_multiple_many <- list(
  fr = "sont des multiples de la période (%d)",
  en = "are multiples of the period (%d)"
)
MSG$econ_h_acf_multiple_one <- list(
  fr = "est un multiple de la période (%d)",
  en = "is a multiple of the period (%d)"
)
MSG$econ_h_acf_near_many <- list(
  fr = "se situent au voisinage de la période (%d)",
  en = "lie in the neighbourhood of the period (%d)"
)
MSG$econ_h_acf_near_one <- list(
  fr = "se situe au voisinage de la période (%d)",
  en = "lies in the neighbourhood of the period (%d)"
)
MSG$econ_h_acf_seasonal <- list(
  fr = paste0("%s %s : c'est une signature SAISONNIÈRE. Augmentez P ou Q, ou passez à un ",
              "SARIMA si le modèle n'en a pas."),
  en = paste0("%s %s: that is a SEASONAL signature. Increase P or Q, or move to a SARIMA if ",
              "the model has none.")
)
MSG$econ_h_acf_around <- list(
  fr = paste0("Les pics encadrent le retard %d sans l'atteindre : c'est le motif typique d'une ",
              "composante saisonnière MA insuffisante."),
  en = paste0("The spikes straddle lag %d without reaching it: the typical pattern of an ",
              "insufficient seasonal MA component.")
)
MSG$econ_h_acf_short <- list(
  fr = paste0("Un pic au retard %s appelle un ordre ORDINAIRE de plus : augmentez p (si la ",
              "PACF tronque) ou q (si l'ACF tronque)."),
  en = paste0("A spike at lag %s calls for one more ORDINARY order: increase p (if the PACF ",
              "cuts off) or q (if the ACF cuts off).")
)
MSG$econ_h_acf_neither <- list(
  fr = paste0("Aucun de ces retards n'est court ni voisin de la période : une rupture ou un ",
              "point atypique non traité est une cause plus probable qu'un ordre manquant. ",
              "Repassez par les étapes 3 et 4 avant d'ajouter des paramètres."),
  en = paste0("None of these lags is short or close to the period: an untreated break or ",
              "outlier is a more likely cause than a missing order. Go back through steps 3 ",
              "and 4 before adding parameters.")
)

# ---- Diagnostics MULTIVARIÉS (VAR / VECM) ------------------------------------

MSG$econ_h_mv_pt_label <- list(
  fr = "Portmanteau multivarié ajusté, %d retards",
  en = "Adjusted multivariate Portmanteau, %d lags"
)
MSG$econ_h_mv_serial_h0 <- list(
  fr = "Les résidus du système ne sont pas autocorrélés.",
  en = "The residuals of the system are not autocorrelated."
)
MSG$econ_h_mv_serial_h1 <- list(
  fr = "Il reste de l'autocorrélation dans les résidus du système.",
  en = "Autocorrelation remains in the residuals of the system."
)
MSG$econ_h_mv_pt_reject <- list(
  fr = paste0("Autocorrélation résiduelle : l'ordre de retard retenu ne suffit pas à épuiser ",
              "la dynamique. Augmentez p."),
  en = paste0("Residual autocorrelation: the lag order chosen is not enough to exhaust the ",
              "dynamics. Increase p.")
)
MSG$econ_h_mv_pt_ok <- list(
  fr = "Aucune autocorrélation résiduelle notable : l'ordre de retard retenu épuise la dynamique.",
  en = "No notable residual autocorrelation: the lag order chosen exhausts the dynamics."
)
MSG$econ_h_mv_es_label <- list(
  fr = "LM de Breusch-Godfrey multivarié, version F d'Edgerton-Shukur (%d retards)",
  en = "Multivariate Breusch-Godfrey LM, Edgerton-Shukur F version (%d lags)"
)
MSG$econ_h_mv_es_why <- list(
  fr = paste0("Le Portmanteau rejette. La version F d'Edgerton-Shukur corrige la taille du test ",
              "en petit échantillon, là où la version usuelle rejette trop souvent : elle mesure ",
              "donc la SOLIDITÉ du rejet, elle ne l'annule pas."),
  en = paste0("The Portmanteau rejects. The Edgerton-Shukur F version corrects the size of the ",
              "test in small samples, where the usual version rejects too often: it therefore ",
              "measures how SOLID the rejection is, it does not cancel it.")
)
MSG$econ_h_mv_es_confirmed <- list(
  fr = "Rejet CONFIRMÉ : l'autocorrélation résiduelle est réelle. Augmentez l'ordre de retard.",
  en = "Rejection CONFIRMED: the residual autocorrelation is real. Increase the lag order."
)
MSG$econ_h_mv_es_diverge <- list(
  fr = paste0("Les deux tests divergent : le rejet du Portmanteau tient peut-être à la taille de ",
              "l'échantillon. À prendre comme une réserve."),
  en = paste0("The two tests disagree: the Portmanteau rejection may be down to the sample size. ",
              "Take it as a reservation.")
)
MSG$econ_h_mv_es_none_label <- list(
  fr = "Confirmation de l'autocorrélation",
  en = "Autocorrelation confirmation"
)
MSG$econ_h_mv_es_none <- list(
  fr = paste0("Aucun test de confirmation n'a pu être calculé sur ce système ; le rejet du ",
              "Portmanteau reste seul."),
  en = paste0("No confirmation test could be computed on this system; the Portmanteau rejection ",
              "stands alone.")
)

MSG$econ_h_mv_jb_label <- list(
  fr = "Jarque-Bera multivarié (normalité)",
  en = "Multivariate Jarque-Bera (normality)"
)
MSG$econ_h_mv_jb_h0 <- list(
  fr = "Les résidus du système sont gaussiens.",
  en = "The residuals of the system are Gaussian."
)
MSG$econ_h_mv_jb_h1 <- list(
  fr = "Les résidus ne sont pas gaussiens.",
  en = "The residuals are not Gaussian."
)
MSG$econ_h_mv_jb_reject <- list(
  fr = paste0("Non-normalité : les coefficients restent valides, ce sont les intervalles de ",
              "prévision qui deviennent approximatifs."),
  en = paste0("Non-normality: the coefficients remain valid, it is the forecast intervals that ",
              "become approximate.")
)
MSG$econ_h_mv_jb_ok <- list(
  fr = "Rien ne contredit la normalité des résidus.",
  en = "Nothing contradicts the normality of the residuals."
)
MSG$econ_h_mv_both_moments <- list(
  fr = "l'asymétrie ET l'aplatissement",
  en = "skewness AND kurtosis"
)
MSG$econ_h_mv_skew <- list(fr = "l'asymétrie", en = "skewness")
MSG$econ_h_mv_kurt <- list(fr = "l'aplatissement", en = "kurtosis")
MSG$econ_h_mv_neither_moment <- list(
  fr = "ni l'asymétrie ni l'aplatissement pris séparément",
  en = "neither skewness nor kurtosis taken separately"
)
MSG$econ_h_mv_decomp_label <- list(
  fr = "Décomposition : asymétrie et aplatissement",
  en = "Decomposition: skewness and kurtosis"
)
MSG$econ_h_mv_decomp_h0 <- list(
  fr = "Asymétrie et aplatissement conformes à une loi normale.",
  en = "Skewness and kurtosis consistent with a normal distribution."
)
MSG$econ_h_mv_decomp_h1 <- list(
  fr = "L'un des deux moments s'en écarte.",
  en = "One of the two moments departs from it."
)
MSG$econ_h_mv_stat_skew <- list(fr = "asymétrie", en = "skewness")
MSG$econ_h_mv_stat_kurt <- list(fr = "aplatissement", en = "kurtosis")
MSG$econ_h_mv_stat_p_kurt <- list(fr = "p (aplatissement)", en = "p (kurtosis)")
MSG$econ_h_mv_decomp_why <- list(
  fr = paste0("Jarque-Bera rejette la normalité, mais ne dit pas pourquoi. Sa décomposition ",
              "sépare les deux causes possibles : une distribution asymétrique, ou des queues ",
              "trop épaisses. Le remède n'est pas le même."),
  en = paste0("Jarque-Bera rejects normality, but does not say why. Its decomposition separates ",
              "the two possible causes: a skewed distribution, or tails that are too heavy. The ",
              "remedy is not the same.")
)
MSG$econ_h_mv_decomp_msg <- list(
  fr = "Ce qui s'écarte de la normale : %s.",
  en = "What departs from normality: %s."
)

MSG$econ_h_mv_arch_label <- list(
  fr = "ARCH multivarié, %d retards (hétéroscédasticité)",
  en = "Multivariate ARCH, %d lags (heteroscedasticity)"
)
MSG$econ_h_mv_arch_h0 <- list(
  fr = "La variance des résidus du système est constante.",
  en = "The variance of the system's residuals is constant."
)
MSG$econ_h_mv_arch_h1 <- list(
  fr = "La variance des résidus change dans le temps.",
  en = "The variance of the residuals changes over time."
)
MSG$econ_h_mv_arch_reject <- list(
  fr = paste0("Effets ARCH : la volatilité varie dans le temps. Les coefficients restent ",
              "valides, les intervalles sont à prendre avec prudence."),
  en = paste0("ARCH effects: volatility varies over time. The coefficients remain valid, the ",
              "intervals should be treated with care.")
)
MSG$econ_h_mv_arch_ok <- list(
  fr = "Rien ne contredit une variance constante.",
  en = "Nothing contradicts a constant variance."
)
MSG$econ_h_mv_arch_none_eq <- list(
  fr = "aucune équation prise isolément",
  en = "no equation taken on its own"
)
MSG$econ_h_mv_arch_uni_label <- list(fr = "ARCH-LM par équation", en = "ARCH-LM by equation")
MSG$econ_h_mv_arch_uni_h0 <- list(
  fr = "Variance constante dans chaque équation.",
  en = "Constant variance in every equation."
)
MSG$econ_h_mv_arch_uni_h1 <- list(
  fr = "Au moins une équation est hétéroscédastique.",
  en = "At least one equation is heteroscedastic."
)
MSG$econ_h_mv_arch_uni_why <- list(
  fr = paste0("Le test multivarié rejette pour le système entier. Le décliner équation par ",
              "équation LOCALISE le problème : une seule variable turbulente ne se traite pas ",
              "comme une turbulence générale."),
  en = paste0("The multivariate test rejects for the whole system. Breaking it down equation by ",
              "equation LOCATES the problem: a single turbulent variable is not handled like ",
              "general turbulence.")
)
MSG$econ_h_mv_arch_uni_msg <- list(
  fr = "Hétéroscédasticité localisée sur : %s.",
  en = "Heteroscedasticity located on: %s."
)

MSG$econ_h_mv_equation <- list(fr = "équation", en = "equation")
MSG$econ_h_mv_cusum_label <- list(
  fr = "OLS-CUSUM par équation (stabilité des coefficients)",
  en = "OLS-CUSUM by equation (stability of the coefficients)"
)
MSG$econ_h_mv_cusum_h0 <- list(
  fr = "Les coefficients de chaque équation restent stables sur la période.",
  en = "The coefficients of every equation stay stable over the period."
)
MSG$econ_h_mv_cusum_h1 <- list(
  fr = "Au moins une équation voit ses coefficients changer.",
  en = "At least one equation sees its coefficients change."
)
MSG$econ_h_mv_cusum_stat <- list(
  fr = "statistique (équation la plus instable)",
  en = "statistic (most unstable equation)"
)
MSG$econ_h_mv_cusum_reject <- list(
  fr = paste0("Instabilité détectée sur : %s. Une rupture non traitée en amont est la cause la ",
              "plus fréquente."),
  en = paste0("Instability detected on: %s. An untreated break upstream is the most frequent ",
              "cause.")
)
MSG$econ_h_mv_cusum_ok <- list(
  fr = "Aucune dérive détectée : les coefficients tiennent sur toute la période.",
  en = "No drift detected: the coefficients hold over the whole period."
)

MSG$econ_h_mv_roots_vecm_msg <- list(
  fr = paste0("%d racine(s) sur le cercle unité, pour %d attendue(s) par construction (k - r) ; ",
              "%d à l'intérieur. %s"),
  en = paste0("%d root(s) on the unit circle, against %d expected by construction (k - r); %d ",
              "inside. %s")
)
MSG$econ_h_mv_roots_vecm_ok <- list(
  fr = "Le système se comporte comme un VECM de ce rang doit se comporter.",
  en = "The system behaves as a VECM of this rank should behave."
)
MSG$econ_h_mv_roots_vecm_bad <- list(
  fr = "Une racine est HORS du cercle : le système diverge, ce qu'un VECM ne devrait pas faire.",
  en = "One root is OUTSIDE the circle: the system diverges, which a VECM should not do."
)
MSG$econ_h_mv_roots_vecm_h0 <- list(
  fr = paste0("Un VECM de rang r sur k variables porte exactement k - r = %d racine(s) ",
              "unitaire(s) ; les autres sont à l'intérieur du cercle."),
  en = paste0("A VECM of rank r on k variables carries exactly k - r = %d unit root(s); the ",
              "others are inside the circle.")
)
MSG$econ_h_mv_roots_ok <- list(
  fr = "Les %d racines sont à l'intérieur du cercle unité : le système est stable, donc stationnaire.",
  en = "The %d roots are inside the unit circle: the system is stable, hence stationary."
)
MSG$econ_h_mv_roots_bad <- list(
  fr = paste0("%d racine(s) hors du cercle unité (module maximal %.3f) : le système est instable ",
              "et ses prévisions divergeront."),
  en = paste0("%d root(s) outside the unit circle (maximum modulus %.3f): the system is unstable ",
              "and its forecasts will diverge.")
)
MSG$econ_h_mv_roots_h0 <- list(
  fr = "Toutes les racines inverses sont à l'intérieur du cercle unité.",
  en = "All the inverse roots are inside the unit circle."
)
MSG$econ_h_mv_stability_label <- list(
  fr = "Condition de stabilité (racines inverses)",
  en = "Stability condition (inverse roots)"
)
MSG$econ_h_mv_stability_h1 <- list(
  fr = "Au moins une racine atteint ou dépasse le cercle unité.",
  en = "At least one root reaches or exceeds the unit circle."
)
MSG$econ_h_mv_stability_stat <- list(fr = "module maximal", en = "maximum modulus")
MSG$econ_h_mv_stability_note <- list(
  fr = "Ce n'est pas un test statistique : c'est une condition algébrique, sans p-value.",
  en = "This is not a statistical test: it is an algebraic condition, with no p-value."
)
MSG$econ_h_mv_root_unit <- list(fr = "racine unitaire", en = "unit root")
MSG$econ_h_mv_root <- list(fr = "racine", en = "root")

# ---- Diagnostics UNIVARIÉS ---------------------------------------------------

MSG$econ_h_diag_na_label <- list(fr = "Diagnostics indisponibles", en = "Diagnostics unavailable")
MSG$econ_h_diag_na_msg <- list(
  fr = "Résidus insuffisants pour les tests de diagnostic sur ce modèle.",
  en = "Not enough residuals for the diagnostic tests on this model."
)
MSG$econ_h_diag_na_global <- list(
  fr = "Diagnostics non concluants (résidus insuffisants).",
  en = "Inconclusive diagnostics (not enough residuals)."
)
MSG$econ_h_lb_marker <- list(fr = "Q(%d) repère", en = "Q(%d) reference")
MSG$econ_h_lb_label <- list(
  fr = "Ljung-Box (autocorrélation des résidus)",
  en = "Ljung-Box (autocorrelation of the residuals)"
)
MSG$econ_h_lb_h0 <- list(
  fr = "Résidus non autocorrélés (bruit blanc).",
  en = "Residuals not autocorrelated (white noise)."
)
MSG$econ_h_lb_h1 <- list(
  fr = "Autocorrélation résiduelle présente.",
  en = "Residual autocorrelation present."
)
MSG$econ_h_lb_reject <- list(
  fr = "Autocorrélation résiduelle au retard décisif %d : le modèle laisse de la structure. %s",
  en = "Residual autocorrelation at the deciding lag %d: the model leaves structure behind. %s"
)
MSG$econ_h_lb_ok <- list(
  fr = paste0("Les résidus se comportent comme un bruit blanc jusqu'au retard %d : la structure ",
              "temporelle est captée."),
  en = paste0("The residuals behave like white noise up to lag %d: the temporal structure is ",
              "captured.")
)
MSG$econ_h_bg_na_label <- list(
  fr = "Breusch-Godfrey (confirmation indisponible)",
  en = "Breusch-Godfrey (confirmation unavailable)"
)
MSG$econ_h_bg_na_msg <- list(
  fr = paste0("Le test de confirmation n'a pas pu être calculé (trop peu de résidus exploitables ",
              "pour l'ordre demandé). Le verdict repose donc sur le seul Ljung-Box."),
  en = paste0("The confirmation test could not be computed (too few usable residuals for the ",
              "requested order). The verdict therefore rests on the Ljung-Box alone.")
)
MSG$econ_h_bg_label <- list(
  fr = "Breusch-Godfrey (confirmation de l'autocorrélation)",
  en = "Breusch-Godfrey (autocorrelation confirmation)"
)
MSG$econ_h_bg_h0 <- list(
  fr = "Pas d'autocorrélation des résidus jusqu'à l'ordre %d.",
  en = "No autocorrelation of the residuals up to order %d."
)
MSG$econ_h_bg_h1 <- list(
  fr = "Autocorrélation présente (test du multiplicateur de Lagrange).",
  en = "Autocorrelation present (Lagrange multiplier test)."
)
MSG$econ_h_bg_stat <- list(fr = "n·R² (ordre %d)", en = "n·R² (order %d)")
MSG$econ_h_bg_why <- list(
  fr = paste0("Ljung-Box somme des autocorrélations empiriques ; Breusch-Godfrey est un test LM ",
              "conditionnel, qui régresse les résidus sur leurs propres retards ET sur les ",
              "régresseurs du modèle. Deux chemins différents vers la même question."),
  en = paste0("Ljung-Box sums empirical autocorrelations; Breusch-Godfrey is a conditional LM ",
              "test, which regresses the residuals on their own lags AND on the model's ",
              "regressors. Two different routes to the same question.")
)
MSG$econ_h_bg_confirmed <- list(
  fr = "Les deux tests rejettent : l'autocorrélation résiduelle est CONFIRMÉE, il faut y remédier. %s",
  en = "Both tests reject: the residual autocorrelation is CONFIRMED, it must be dealt with. %s"
)
MSG$econ_h_bg_diverge <- list(
  fr = paste0("Les deux tests divergent : Ljung-Box rejette, Breusch-Godfrey non. Le rejet n'est ",
              "donc pas confirmé : il tient sans doute à un ou deux retards isolés plutôt qu'à ",
              "une structure manquée. Regardez l'amplitude des pics de l'ACF avant d'ajouter un ",
              "paramètre."),
  en = paste0("The two tests disagree: Ljung-Box rejects, Breusch-Godfrey does not. The ",
              "rejection is therefore not confirmed: it probably comes down to one or two ",
              "isolated lags rather than to a missed structure. Look at the size of the ACF ",
              "spikes before adding a parameter.")
)
MSG$econ_h_lbsq_label <- list(
  fr = "Ljung-Box sur résidus standardisés AU CARRÉ",
  en = "Ljung-Box on SQUARED standardized residuals"
)
MSG$econ_h_lbsq_h0 <- list(
  fr = "Plus d'effet ARCH résiduel (variance bien captée).",
  en = "No residual ARCH effect left (variance well captured)."
)
MSG$econ_h_lbsq_h1 <- list(fr = "Effet ARCH résiduel subsistant.", en = "Residual ARCH effect remaining.")
MSG$econ_h_lbsq_reject <- list(
  fr = "Il reste de l'hétéroscédasticité : augmentez l'ordre GARCH.",
  en = "Heteroscedasticity remains: increase the GARCH order."
)
MSG$econ_h_lbsq_ok <- list(
  fr = "La dynamique de variance est bien captée (pas d'ARCH résiduel).",
  en = "The variance dynamics are well captured (no residual ARCH)."
)
MSG$econ_h_signbias_label <- list(fr = "Biais de signe (Engle-Ng)", en = "Sign bias (Engle-Ng)")
MSG$econ_h_signbias_h0 <- list(
  fr = "Pas d'asymétrie : chocs + et − ont le même effet sur la variance.",
  en = "No asymmetry: + and − shocks have the same effect on the variance."
)
MSG$econ_h_signbias_h1 <- list(
  fr = "Asymétrie (effet de levier) : justifie EGARCH/TGARCH.",
  en = "Asymmetry (leverage effect): justifies EGARCH/TGARCH."
)
MSG$econ_h_signbias_reject <- list(
  fr = "Asymétrie significative : un modèle à levier (EGARCH/TGARCH) est justifié.",
  en = "Significant asymmetry: a leverage model (EGARCH/TGARCH) is justified."
)
MSG$econ_h_signbias_ok <- list(
  fr = "Pas d'asymétrie marquée : un GARCH symétrique suffit.",
  en = "No marked asymmetry: a symmetric GARCH is enough."
)
MSG$econ_h_stat_skew <- list(fr = "asymétrie", en = "skewness")
MSG$econ_h_stat_exkurt <- list(fr = "excès d'aplatissement", en = "excess kurtosis")
MSG$econ_h_jb_label <- list(
  fr = "Jarque-Bera (normalité des résidus)",
  en = "Jarque-Bera (normality of the residuals)"
)
MSG$econ_h_jb_h0 <- list(fr = "Résidus gaussiens.", en = "Gaussian residuals.")
MSG$econ_h_jb_h1 <- list(
  fr = "Résidus non gaussiens (asymétrie / aplatissement).",
  en = "Non-Gaussian residuals (skewness / kurtosis)."
)
MSG$econ_h_jb_reject <- list(
  fr = paste0("Jarque-Bera rejette la normalité. Ce test ne regarde que l'asymétrie et ",
              "l'aplatissement, et rejette vite sur des résidus réels : un second test va dire ",
              "si le rejet tient."),
  en = paste0("Jarque-Bera rejects normality. This test only looks at skewness and kurtosis, ",
              "and rejects readily on real residuals: a second test will say whether the ",
              "rejection holds.")
)
MSG$econ_h_jb_ok <- list(
  fr = "Normalité plausible : l'inférence gaussienne est justifiée.",
  en = "Normality plausible: Gaussian inference is justified."
)
MSG$econ_h_norm_na_label <- list(
  fr = "Confirmation de la normalité indisponible",
  en = "Normality confirmation unavailable"
)
MSG$econ_h_norm_na_msg <- list(
  fr = paste0("Aucun test de confirmation approprié n'est disponible sur ce serveur pour %d ",
              "résidus (le paquet R « nortest » est absent). Le verdict repose donc sur le seul ",
              "Jarque-Bera."),
  en = paste0("No suitable confirmation test is available on this server for %d residuals (the ",
              "R package “nortest” is missing). The verdict therefore rests on the Jarque-Bera ",
              "alone.")
)
MSG$econ_h_norm_diverge <- list(
  fr = paste0("Les deux tests divergent : Jarque-Bera rejette, celui-ci non. L'écart à la ",
              "normalité est donc limite, et vraisemblablement dû à quelques valeurs extrêmes ",
              "plutôt qu'à une forme de distribution franchement différente. Les prévisions ",
              "ponctuelles ne sont pas concernées ; gardez seulement à l'esprit que les ",
              "intervalles sont un peu optimistes."),
  en = paste0("The two tests disagree: Jarque-Bera rejects, this one does not. The departure ",
              "from normality is therefore borderline, and most likely due to a few extreme ",
              "values rather than to a genuinely different shape of distribution. The point ",
              "forecasts are unaffected; just bear in mind that the intervals are a little ",
              "optimistic.")
)
MSG$econ_h_archlm_label <- list(
  fr = "ARCH-LM (hétéroscédasticité conditionnelle)",
  en = "ARCH-LM (conditional heteroscedasticity)"
)
MSG$econ_h_archlm_h0 <- list(
  fr = "Variance conditionnelle constante (homoscédasticité).",
  en = "Constant conditional variance (homoscedasticity)."
)
MSG$econ_h_archlm_h1 <- list(
  fr = "Effet ARCH : regroupements de volatilité.",
  en = "ARCH effect: volatility clustering."
)
MSG$econ_h_archlm_reject <- list(
  fr = paste0("Effet ARCH détecté dans les résidus : la variance ne serait pas constante. Un ",
              "second test va dire si le constat tient."),
  en = paste0("ARCH effect detected in the residuals: the variance would not be constant. A ",
              "second test will say whether the finding holds.")
)
MSG$econ_h_archlm_ok <- list(
  fr = "Pas d'effet ARCH : variance résiduelle stable.",
  en = "No ARCH effect: stable residual variance."
)
MSG$econ_h_homosced_na_label <- list(
  fr = "Confirmation de l'homoscédasticité indisponible",
  en = "Homoscedasticity confirmation unavailable"
)
MSG$econ_h_homosced_na_msg <- list(
  fr = paste0("Le test de confirmation n'a pas pu être calculé sur ce modèle. Le verdict repose ",
              "donc sur le seul ARCH-LM."),
  en = paste0("The confirmation test could not be computed on this model. The verdict therefore ",
              "rests on the ARCH-LM alone.")
)
MSG$econ_h_homosced_confirmed <- list(
  fr = paste0("Les deux tests rejettent : l'hétéroscédasticité est CONFIRMÉE. Les prévisions ",
              "ponctuelles restent valides, mais les intervalles sont trop étroits dans les ",
              "périodes agitées et trop larges dans les périodes calmes. Le module Volatilité ",
              "(GARCH) modélise cette variance conditionnelle plutôt que de la subir."),
  en = paste0("Both tests reject: heteroscedasticity is CONFIRMED. The point forecasts remain ",
              "valid, but the intervals are too narrow in turbulent periods and too wide in ",
              "calm ones. The Volatility module (GARCH) models this conditional variance ",
              "instead of suffering it.")
)
MSG$econ_h_homosced_diverge <- list(
  fr = paste0("Les deux tests divergent : ARCH-LM rejette, celui-ci non. Le constat n'est pas ",
              "confirmé : passer à un modèle de volatilité serait prématuré sur cette seule base."),
  en = paste0("The two tests disagree: ARCH-LM rejects, this one does not. The finding is not ",
              "confirmed: moving to a volatility model would be premature on that basis alone.")
)
MSG$econ_h_cusum_label <- list(
  fr = "Stabilité des paramètres (CUSUM)",
  en = "Stability of the parameters (CUSUM)"
)
MSG$econ_h_cusum_h0 <- list(fr = "Paramètres stables sur la période.", en = "Parameters stable over the period.")
MSG$econ_h_cusum_h1 <- list(
  fr = "Instabilité / rupture des paramètres.",
  en = "Instability / break in the parameters."
)
MSG$econ_h_cusum_stat <- list(fr = "excursion max", en = "max excursion")
MSG$econ_h_cusum_reject <- list(
  fr = paste0("Le CUSUM franchit sa bande de confiance : les paramètres ne sont pas stables sur ",
              "toute la période. Le CUSUM est déjà un test de TRAJECTOIRE, qu'un second test ",
              "ponctuel ne confirmerait pas utilement : pour aller plus loin, ce sont les tests ",
              "de rupture des étapes 3 et 4 (sup-F, Bai-Perron, Zivot-Andrews) qui datent la ",
              "rupture et permettent de poser une indicatrice."),
  en = paste0("The CUSUM crosses its confidence band: the parameters are not stable over the ",
              "whole period. The CUSUM is already a PATH test, which a second pointwise test ",
              "would not usefully confirm: to go further, it is the break tests of steps 3 and ",
              "4 (sup-F, Bai-Perron, Zivot-Andrews) that date the break and let you add a dummy.")
)
MSG$econ_h_cusum_ok <- list(
  fr = "Le CUSUM reste dans sa bande : paramètres stables sur la période.",
  en = "The CUSUM stays within its band: parameters stable over the period."
)

# ---- Action déduite d'une non-normalité confirmée ----------------------------

MSG$econ_h_norm_action_head <- list(
  fr = paste0("Les deux tests rejettent : la non-normalité est CONFIRMÉE. Elle n'affecte pas les ",
              "prévisions ponctuelles, mais fausse les intervalles. "),
  en = paste0("Both tests reject: non-normality is CONFIRMED. It does not affect the point ",
              "forecasts, but it distorts the intervals. ")
)
MSG$econ_h_norm_action_skew <- list(
  fr = paste0("L'asymétrie est marquée (%.2f) : c'est la signature d'une variance qui croît avec ",
              "le niveau. Une transformation logarithmique ou Box-Cox à l'étape 3 la corrige le ",
              "plus souvent."),
  en = paste0("The skewness is marked (%.2f): the signature of a variance growing with the ",
              "level. A logarithmic or Box-Cox transformation at step 3 usually corrects it.")
)
MSG$econ_h_norm_action_arch <- list(
  fr = paste0("L'excès d'aplatissement est net (%.2f) ET l'ARCH-LM détecte un regroupement de ",
              "volatilité : les queues épaisses ne sont pas un défaut à corriger, c'est une ",
              "STRUCTURE à modéliser. Le module Volatilité (GARCH) est fait pour cela."),
  en = paste0("The excess kurtosis is clear (%.2f) AND the ARCH-LM detects volatility ",
              "clustering: the heavy tails are not a flaw to correct, they are a STRUCTURE to ",
              "model. The Volatility module (GARCH) is made for that.")
)
MSG$econ_h_norm_action_extremes <- list(
  fr = paste0("L'excès d'aplatissement est net (%.2f) sans regroupement de volatilité : quelques ",
              "observations extrêmes en sont responsables%s. Si elles correspondent à des ",
              "événements réels, traitez-les par une indicatrice à l'étape 3 plutôt qu'en les ",
              "supprimant."),
  en = paste0("The excess kurtosis is clear (%.2f) without volatility clustering: a few extreme ",
              "observations are responsible%s. If they correspond to real events, handle them ",
              "with a dummy at step 3 rather than by removing them.")
)
MSG$econ_h_norm_action_dates <- list(
  fr = " (les plus grands résidus tombent le %s)",
  en = " (the largest residuals fall on %s)"
)
MSG$econ_h_norm_action_diffuse <- list(
  fr = paste0("Ni asymétrie marquée ni queues franchement épaisses : l'écart est diffus. Gardez ",
              "ce modèle, mais tenez ses intervalles de prévision pour optimistes."),
  en = paste0("Neither marked skewness nor genuinely heavy tails: the departure is diffuse. Keep ",
              "this model, but treat its forecast intervals as optimistic.")
)

# ---- Statuts globaux ---------------------------------------------------------

MSG$econ_h_var_global_violated <- list(
  fr = "Hypothèses VIOLÉES : le VAR est instable ; révisez l'ordre ou la stationnarité des séries.",
  en = "Assumptions VIOLATED: the VAR is unstable; revise the order or the stationarity of the series."
)
MSG$econ_h_var_global_reserves <- list(
  fr = paste0("Hypothèses avec RÉSERVES : autocorrélation ou effets ARCH résiduels ; augmentez ",
              "l'ordre p si besoin."),
  en = paste0("Assumptions with RESERVATIONS: residual autocorrelation or ARCH effects; increase ",
              "the order p if needed.")
)
MSG$econ_h_var_global_ok <- list(
  fr = "Hypothèses SATISFAITES : VAR stable, résidus sans autocorrélation notable.",
  en = "Assumptions SATISFIED: stable VAR, residuals with no notable autocorrelation."
)
MSG$econ_h_univ_global_violated <- list(
  fr = paste0("Hypothèses VIOLÉES : l'autocorrélation résiduelle rejette. Le modèle laisse du ",
              "prévisible dans ses erreurs, et c'est le seul défaut qui invalide vraiment une ",
              "prévision."),
  en = paste0("Assumptions VIOLATED: the residual autocorrelation rejects. The model leaves ",
              "something predictable in its errors, and that is the only flaw that really ",
              "invalidates a forecast.")
)
MSG$econ_h_univ_global_reserves <- list(
  fr = paste0("Hypothèses avec RÉSERVES : la structure temporelle est captée, mais au moins une ",
              "hypothèse secondaire (normalité, homoscédasticité, stabilité) montre un écart. ",
              "Ces écarts portent sur les INTERVALLES de prévision, pas sur la moyenne prévue."),
  en = paste0("Assumptions with RESERVATIONS: the temporal structure is captured, but at least ",
              "one secondary assumption (normality, homoscedasticity, stability) shows a ",
              "departure. These bear on the forecast INTERVALS, not on the predicted mean.")
)
MSG$econ_h_univ_global_ok <- list(
  fr = "Hypothèses SATISFAITES : résidus proches d'un bruit blanc gaussien homoscédastique et stable.",
  en = "Assumptions SATISFIED: residuals close to a stable, homoscedastic Gaussian white noise."
)

# ---- Pré-tests ---------------------------------------------------------------

MSG$econ_h_arch_pre_failed <- list(
  fr = "Le test ARCH-LM n'a pas pu être calculé sur les rendements.",
  en = "The ARCH-LM test could not be computed on the returns."
)
MSG$econ_h_arch_pre_label <- list(fr = "ARCH-LM sur les rendements", en = "ARCH-LM on the returns")
MSG$econ_h_arch_pre_h0 <- list(
  fr = "Pas d'effet ARCH (variance conditionnelle constante).",
  en = "No ARCH effect (constant conditional variance)."
)
MSG$econ_h_arch_pre_h1 <- list(
  fr = "Effet ARCH : la volatilité se regroupe.",
  en = "ARCH effect: volatility clusters."
)
MSG$econ_h_arch_pre_yes <- list(
  fr = "Effet ARCH significatif : un modèle de volatilité (GARCH…) est justifié.",
  en = "Significant ARCH effect: a volatility model (GARCH…) is justified."
)
MSG$econ_h_arch_pre_no <- list(
  fr = paste0("Pas d'effet ARCH net : un modèle de volatilité n'est pas nécessairement justifié ",
              "(vous pouvez tout de même estimer, à titre exploratoire)."),
  en = paste0("No clear ARCH effect: a volatility model is not necessarily justified (you can ",
              "still estimate one, for exploration).")
)
MSG$econ_h_arch_pre_head_yes <- list(
  fr = "L'effet ARCH est plausible : les modèles de volatilité sont activés.",
  en = "The ARCH effect is plausible: the volatility models are enabled."
)
MSG$econ_h_arch_pre_head_no <- list(
  fr = "Effet ARCH peu marqué : les modèles restent accessibles, mais leur intérêt est limité ici.",
  en = "Weak ARCH effect: the models remain available, but they are of limited interest here."
)
MSG$econ_h_select_two_series <- list(
  fr = "Sélectionnez au moins 2 séries.",
  en = "Select at least 2 series."
)
MSG$econ_h_lag_headline <- list(
  fr = "Retard suggéré : p = %s (AIC). Comparez AIC/HQ/SC/FPE dans le tableau avant d'estimer le VAR.",
  en = "Suggested lag: p = %s (AIC). Compare AIC/HQ/SC/FPE in the table before estimating the VAR."
)
MSG$econ_h_johansen_failed <- list(
  fr = "Le test de Johansen n'a pas pu être calculé.",
  en = "The Johansen test could not be computed."
)
MSG$econ_h_johansen_h0 <- list(
  fr = "Au plus i relations de cointégration.",
  en = "At most i cointegration relations."
)
MSG$econ_h_johansen_h1 <- list(
  fr = "Davantage de relations de cointégration.",
  en = "More cointegration relations."
)
MSG$econ_h_johansen_reject <- list(
  fr = "La statistique de trace dépasse la valeur critique à 5 % : on rejette cette borne.",
  # Le « 5% » est placé en FIN de proposition, suivi de « : » et non d'une lettre :
  # un « % c » serait lu comme une conversion sprintf le jour où cette clé prendrait
  # un argument. Le contrôle de cohérence des marqueurs FR/EN le signalerait, mais
  # autant écrire la phrase de façon qu'il n'y ait rien à signaler.
  en = "The trace statistic exceeds the critical value at 5%: this bound is rejected."
)
MSG$econ_h_johansen_no_reject <- list(
  fr = "La trace ne dépasse pas la valeur critique : on ne rejette pas.",
  en = "The trace does not exceed the critical value: no rejection."
)
MSG$econ_h_johansen_headline <- list(
  fr = "Test de Johansen : rang de cointégration estimé r = %d. %s",
  en = "Johansen test: estimated cointegration rank r = %d. %s"
)
MSG$econ_h_johansen_vecm <- list(
  fr = "Une relation d'équilibre de long terme existe → VECM justifié.",
  en = "A long-run equilibrium relation exists → VECM justified."
)
MSG$econ_h_johansen_var <- list(
  fr = "Aucune cointégration détectée → préférez un VAR en différences.",
  en = "No cointegration detected → prefer a VAR in differences."
)
MSG$econ_h_bounds_failed <- list(
  fr = "Le test aux bornes n'a pas pu être calculé.",
  en = "The bounds test could not be computed."
)
MSG$econ_h_bounds_h0 <- list(
  fr = "Pas de relation de niveau (coefficients de long terme nuls).",
  en = "No level relation (long-run coefficients all zero)."
)
MSG$econ_h_bounds_h1 <- list(
  fr = "Relation de niveau (cointégration) existante.",
  en = "A level relation (cointegration) exists."
)
MSG$econ_h_sample_label <- list(fr = "Taille d'échantillon", en = "Sample size")
MSG$econ_h_sample_short <- list(
  fr = "Échantillon court (< 30) : les estimations et les tests sont peu fiables ; interprétez avec prudence.",
  en = "Short sample (< 30): the estimates and tests are unreliable; interpret with care."
)
MSG$econ_h_sample_ok <- list(
  fr = "Taille d'échantillon suffisante pour une estimation raisonnable.",
  en = "Sample size sufficient for a reasonable estimation."
)
MSG$econ_h_no_pretest <- list(
  fr = "Aucun pré-test spécifique pour ce modèle ; l'estimation peut se lancer directement.",
  en = "No specific pre-test for this model; the estimation can start directly."
)
MSG$econ_h_bounds_coint <- list(
  fr = paste0("F = %.2f > borne I(1) (%.2f) : on rejette l'absence de relation de niveau → ",
              "cointégration, ARDL/ECM justifié."),
  en = paste0("F = %.2f > I(1) bound (%.2f): the absence of a level relation is rejected → ",
              "cointegration, ARDL/ECM justified.")
)
MSG$econ_h_bounds_no_coint <- list(
  fr = "F = %.2f < borne I(0) (%.2f) : pas de relation de niveau.",
  en = "F = %.2f < I(0) bound (%.2f): no level relation."
)
MSG$econ_h_bounds_inconclusive <- list(
  fr = paste0("F = %.2f tombe ENTRE les bornes I(0)=%.2f et I(1)=%.2f : test non concluant ",
              "(dépend de l'ordre d'intégration exact)."),
  en = paste0("F = %.2f falls BETWEEN the I(0)=%.2f and I(1)=%.2f bounds: inconclusive test ",
              "(it depends on the exact integration order).")
)
MSG$econ_h_bounds_headline <- list(
  fr = "Test aux bornes (k=%d régresseur(s)) : %s",
  en = "Bounds test (k=%d regressor(s)): %s"
)
MSG$econ_h_bounds_yes <- list(
  fr = "relation de long terme confirmée.",
  en = "long-run relation confirmed."
)
MSG$econ_h_bounds_no <- list(
  fr = "pas de relation de long terme.",
  en = "no long-run relation."
)
MSG$econ_h_bounds_unclear <- list(
  fr = "résultat non concluant.",
  en = "inconclusive result."
)

MSG$econ_h_first_equation <- list(fr = "1re équation", en = "1st equation")
MSG$econ_h_vecm_info_label <- list(fr = "Validation du VECM", en = "VECM validation")
MSG$econ_h_vecm_na <- list(fr = "Sans objet", en = "Not applicable")
MSG$econ_h_vecm_no_var <- list(
  fr = paste0("La représentation VAR équivalente n'a pas pu être construite : les tests ",
              "d'hypothèses du système ne sont pas calculables sur ce modèle."),
  en = paste0("The equivalent VAR representation could not be built: the system's assumption ",
              "tests cannot be computed on this model.")
)
MSG$econ_h_vecm_global_na <- list(
  fr = "Diagnostics du système indisponibles sur ce VECM.",
  en = "System diagnostics unavailable on this VECM."
)

MSG$econ_h_johansen_label <- list(fr = "Johansen (trace) : %s", en = "Johansen (trace): %s")

MSG$econ_h_spec_var <- list(fr = "VAR(%d), termes : %s%s", en = "VAR(%d), terms: %s%s")

# Deux clés au lieu d'une : l'accord ne se fait pas au même endroit dans les deux
# langues. Le français met la marque du pluriel sur le nom ET sur le verbe
# (« 3 tests primaires rejettent »), l'anglais met le -s du singulier sur le
# VERBE (« 1 primary test rejects » / « 3 primary tests reject »). Passer des
# fragments « s »/« nt » à un gabarit commun donnait « tests rejectsnt ».
MSG$econ_h_univ_pending_one <- list(
  fr = paste0(" 1 test primaire rejette : lancez les tests de confirmation sous les ",
              "graphiques pour savoir si le rejet tient."),
  en = paste0(" 1 primary test rejects: run the confirmation tests below the charts to find ",
              "out whether the rejection holds.")
)
MSG$econ_h_univ_pending_many <- list(
  fr = paste0(" %d tests primaires rejettent : lancez les tests de confirmation sous les ",
              "graphiques pour savoir si le rejet tient."),
  en = paste0(" %d primary tests reject: run the confirmation tests below the charts to find ",
              "out whether the rejection holds.")
)

# Le guillemet suit la langue : « … » en français, “…” en anglais.
MSG$econ_quoted <- list(fr = "« %s »", en = "“%s”")
