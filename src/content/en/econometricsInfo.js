/* =============================================================================
   ISSEA Time Series Studio — Econometric modelling ⓘ texts (English)
   -----------------------------------------------------------------------------
   Terminology-accurate translation of src/content/fr/econometricsInfo.js.
   ========================================================================== */

export const econometricsInfo = {
  portmanteau_mv: {
    title: 'The multivariate Portmanteau: is there dynamics left in the system’s residuals?',
    body:
      `On a system model (VAR or VECM), autocorrelation cannot be read equation by equation: a residual from the first equation may correlate with the past of the third. The multivariate Portmanteau test therefore examines the whole set of autocorrelations and cross-correlations of the residuals up to a certain number of lags, and summarizes them in a single statistic. Under the null hypothesis, the system's dynamics have been fully captured by the retained lags; a rejection means some remains, and the usual remedy is to increase the lag order. The adjusted version is used here, as it corrects the test's small-sample bias. The number of lags examined is not fixed once and for all: it adapts to the sample size and the number of variables, otherwise a four-variable system on sixty observations would consume more degrees of freedom than the sample offers. (Ref.: Lütkepohl, New Introduction to Multiple Time Series Analysis.)`,
  },

  edgerton_shukur: {
    title: 'The Edgerton-Shukur counter-test: does the rejection hold in small samples?',
    body:
      `This test only runs if the Portmanteau rejected, and it does not serve to overturn that rejection: it measures how solid it is. It is a Lagrange-multiplier test, of the Breusch-Godfrey family, but in the F-version proposed by Edgerton and Shukur (1999). The distinction matters: the usual chi-squared version rejects far too often when the sample is short and the variables numerous, which is exactly the situation of an annual macroeconomic analysis. If both tests reject, the residual autocorrelation is real and the lag order should be increased. If they diverge, the Portmanteau's rejection may have been due to sample size, and a caveat is kept rather than a verdict. (Ref.: Edgerton & Shukur, 1999; Breusch, 1978; Godfrey, 1978.)`,
  },

  jarque_bera_mv: {
    title: 'Multivariate Jarque-Bera: the shape of the system’s residual distribution',
    body:
      `The multivariate version of the test compares the skewness and kurtosis of the system's residuals to those of a normal distribution, after orthogonalizing them. A rejection does not invalidate the model: the coefficients remain unbiasedly estimated, and it is the quality of the forecast intervals that degrades, since they are built on the Gaussian assumption. When the test rejects, its decomposition is computed: it separates the two possible causes, a skewed distribution or tails that are too thick. The distinction is not cosmetic, since the remedy differs — a transformation in one case, accounting for extreme events in the other. (Ref.: Lütkepohl; Jarque & Bera, 1980.)`,
  },

  arch_mv: {
    title: 'Multivariate ARCH: is the variance of the system’s residuals stable?',
    body:
      `The test examines whether the variance of the residuals, and their covariances, depend on the past. A rejection signals conditional heteroskedasticity: calm periods and turbulent periods alternate. As with normality, this does not call the estimated coefficients into question, but makes the intervals too narrow in turbulent periods and too wide in calm ones. When the multivariate test rejects, it is broken down equation by equation: locating the problem changes the reading, since a single turbulent variable is not treated like a general turbulence of the system. (Ref.: Engle, 1982; Lütkepohl.)`,
  },

  inverse_roots_mv: {
    title: 'Inverse roots and the unit circle: a condition, not a test',
    body:
      `A system model is stable if all the inverse roots of its characteristic polynomial lie strictly inside the unit circle. Stable here means that the effect of a shock eventually fades; if a root falls outside the circle, the effect amplifies instead of dying out, and forecasts diverge. Note what this chart is, and what it is not: it is not a statistical test. There is no null hypothesis and no p-value, only an algebraic condition on the estimated coefficients, checked by reading the position of the points. The VECM case is special and worth dwelling on: a system of k variables with r cointegrating relations carries exactly k minus r unit roots, by construction. Seeing them on the circle is therefore not a flaw, it is the very signature of the model. (Ref.: Lütkepohl; Johansen, 1995.)`,
  },

  vecm_roots: {
    title: 'Why a VECM carries unit roots, and why that is normal',
    body:
      `The VECM describes series that are not stationary taken individually, but some combinations of which are: these are the cointegrating relations, r of them. The remaining k minus r directions carry common stochastic trends, and that is exactly what the k minus r unit roots of its autoregressive representation reflect. Applying the VAR criterion to a VECM — all roots strictly inside the circle — would therefore wrongly declare a perfectly specified model unstable. What is checked here is something else: that the number of roots on the circle matches the retained rank, and that no root falls outside the circle. The hypothesis tests shown below apply to the equivalent VAR representation of the VECM, which is the form on which those tests are defined. (Ref.: Johansen, 1995; Lütkepohl.)`,
  },

  recommendations: {
    title: 'Why these models are recommended to you',
    body:
      `This banner invents nothing: it applies decision rules to what the previous steps have already established and logged in the analysis memory. The stationarity verdict (TS or DS), the nature of seasonality (deterministic or stochastic), the integration orders d and D, the ACF/PACF identification (p, q) and confirmed breaks each point toward a specific family of models. This is the application's guiding principle: the analysis guides the model, not the other way around. Clicking a recommendation opens the right module with the model preselected and its parameters pre-filled; you remain free to adjust them.`,
  },

  arima_family: {
    title: 'ARIMA / SARIMA: the Box-Jenkins approach',
    body:
      `An ARIMA(p, d, q) model combines an autoregressive part (AR: the value depends on its p past values), a differencing d (which removes the stochastic trend), and a moving-average part (MA: the value depends on the q past shocks). The seasonal version SARIMA(p, d, q)(P, D, Q)ₛ adds the same mechanics at the seasonal frequencies. The orders d and D come directly from the stationarization verdict; p and q are suggested by reading the ACF and PACF (Box & Jenkins, 1970). The parsimony principle favors small orders: a simpler model that leaves "white noise" residuals is better than an overloaded one.`,
  },

  inverse_roots: {
    title: 'Inverse roots and the unit circle',
    body:
      `An AR process is stationary, and an MA process invertible, if and only if the inverse roots of their characteristic polynomials all lie STRICTLY inside the unit circle. This chart places each inverse root in the complex plane: as long as the points stay inside the circle, the model is well posed. A point approaching the edge (modulus close to 1) signals strong persistence: the model is "brushing against" non-stationarity, and an additional differencing may be worth considering.`,
  },

  half_life: {
    title: 'The half-life of a shock',
    body:
      `In an autoregressive process, the effect of a shock does not vanish all at once: it fades geometrically at the rate of the dominant root ρ. The half-life is the number of periods after which half of the initial effect has dissipated: it equals log(0.5) / log(ρ). A long half-life reflects strong persistence (shocks take time to wear off); a short half-life, a fast return to equilibrium. It is only defined for a stationary process (ρ in ]0, 1[).`,
  },

  ljung_box: {
    title: 'Ljung-Box: are the residuals white noise?',
    body:
      `A good model has "used up" the temporal structure: what it leaves behind (the residuals) should contain no exploitable autocorrelation. The Ljung-Box test (1978) jointly examines the residuals' autocorrelations up to a given horizon. The null hypothesis is NOT rejected when the residuals behave like white noise, and that is the desired outcome. A rejection instead signals that structure remains: the model is incomplete, and increasing p or q (ordinary or seasonal) is indicated. The test's degrees of freedom are reduced by the number of estimated parameters, exogenous regressors included. A SINGLE lag decides, chosen by the usual rule (twice the period when seasonal, 10 otherwise, and never more than a fifth of the sample): testing several horizons and then keeping the least favorable no longer tests at the announced level, and makes correct models fail roughly twice too often.`,
  },

  cascade_confirmation: {
    title: 'Why a second test when the first rejects',
    body:
      `A statistical test answers a precise question through a single path, with its blind spots. Jarque-Bera only looks at skewness and kurtosis, and rejects quickly on real residuals; Ljung-Box sums empirical autocorrelations without conditioning on the model's regressors. When one of them rejects, this application computes a second one, from a DIFFERENT family, chosen for the context: Breusch-Godfrey (Lagrange-multiplier test) for autocorrelation; Shapiro-Wilk, Anderson-Darling or Lilliefors for normality, depending on sample size; McLeod-Li or Breusch-Pagan for homoskedasticity, depending on whether the model carries regressors. This second test does not contradict the first: it tells whether the rejection HOLDS. If both reject, the problem is real and needs addressing. If they diverge, the rejection is borderline and only calls for a caveat. If the primary test does not reject, no second computation is run: hunting for a test until one rejects would be exactly the opposite mistake. The counter-test is run on demand, below the charts, never by default: a rejection deserves first to be looked at on the residual ACF and the QQ-plot, which show the SIZE of the deviation where a p-value only shows its existence.`,
  },

  jarque_bera: {
    title: 'Jarque-Bera: normality of the residuals',
    body:
      `The Jarque-Bera test (1980) compares the skewness and kurtosis of the residuals to those of a normal distribution. Normality is not required for the estimates to be valid, but it justifies exact inference (Student tests, Gaussian confidence intervals). A rejection therefore does not invalidate the model: it mainly calls for widening the forecast intervals and interpreting p-values with caution, especially since residual non-normality is common on real data (thick tails, a few extreme points).`,
  },

  arch_lm: {
    title: 'ARCH-LM: is the variance constant?',
    body:
      `Engle's (1982) Lagrange-multiplier test looks for "volatility clustering": calm periods and turbulent periods that follow each other, a sign that the conditional variance is not constant. On the residuals of a mean model, a significant ARCH effect does not call the estimated mean into question, but indicates that some information (the variance's dynamics) remains to be modelled: this is precisely the role of the GARCH models in the Volatility module, toward which the application then automatically directs you.`,
  },

  cusum: {
    title: 'CUSUM: are the parameters stable over time?',
    body:
      `The CUSUM test (Brown, Durbin & Evans, 1975) cumulates the residuals over time and compares this running sum to a confidence band. If the model's parameters are stable over the whole period, the path stays inside the band. A crossing signals instability, often a structural break the model did not account for. It is a visual complement to break tests: where those date a break, CUSUM shows HOW the deviation accumulates.`,
  },

  garch_persistence: {
    title: 'GARCH: persistence α + β and long-term variance',
    body:
      `In a GARCH(1,1), tomorrow's conditional variance depends on today's shock (coefficient α, ARCH effect) and today's variance (coefficient β, GARCH effect). Their sum α + β measures the PERSISTENCE of volatility: the closer it is to 1, the longer a volatility spike takes to wear off. As long as α + β < 1, the unconditional (long-term) variance is finite and well defined; when α + β = 1, this is the IGARCH case, where volatility shocks never fully fade (Bollerslev, 1986; Engle & Bollerslev, 1986).`,
  },

  sign_bias: {
    title: 'Sign bias (Engle-Ng): is a leverage model needed?',
    body:
      `On financial markets, bad news (a negative shock) often pushes volatility up more than good news of the same size: this is the leverage effect. The Engle and Ng (1993) sign-bias test detects this asymmetry in the residuals of a symmetric GARCH. If it is significant, an asymmetric model, EGARCH (Nelson, 1991) or TGARCH/GJR (Glosten-Jagannathan-Runkle, 1993), is justified: these models let positive and negative shocks affect the variance differently.`,
  },

  var_model: {
    title: 'VAR: joint dynamics of several series',
    body:
      `A vector autoregressive model (Sims, 1980) treats several series symmetrically: each depends on its own lags AND on the lags of the others, without imposing a priori who causes what. It requires stationary series (differenced if needed) and a careful choice of the number of lags p, decided by information criteria (AIC, HQ, SC/BIC, FPE). The VAR is the gateway to the dynamic analysis of step 8 (impulse response functions, variance decomposition, Granger causality). Its stability is checked through the moduli of the roots, which must all be below 1.`,
  },

  johansen: {
    title: 'Johansen: cointegration and the VAR / VECM choice',
    body:
      `Two non-stationary series can share a long-term equilibrium relationship: each drifts on its own, yet stays linked — they are cointegrated. The Johansen test (1988, 1991) determines the number of such relations (the cointegration rank) from the trace statistic and the maximum eigenvalue. If at least one cointegrating relation exists, a VECM (error-correction model) is the right specification: it separates short-term dynamics from the pull back toward equilibrium. In the absence of cointegration, a VAR on differenced series is estimated instead.`,
  },

  pesaran_bounds: {
    title: 'Pesaran bounds test: the long-term relationship',
    body:
      `When the variables do not share the same integration order (some I(0), others I(1)), the Johansen framework does not apply. The Pesaran, Shin and Smith (2001) bounds test allows this mix: it tests for the existence of a level relationship (cointegration) through an F-test, compared against TWO critical bounds. If the F statistic exceeds the upper I(1) bound, the long-term relationship is confirmed (the ARDL/ECM model is justified); if it is below the lower I(0) bound, there is no relationship; in between, the test is inconclusive.`,
  },

  markov_switching: {
    title: 'Markov-Switching: regimes that recur',
    body:
      `Some series alternate between distinct regimes (expansion and recession, low and high volatility) without the transition being a single, definitive break. Hamilton's (1989) regime-switching model assumes a hidden state that follows a Markov chain: the parameters (mean, variance, dynamics) change with the regime, and the model estimates both those parameters, the transition-probability matrix, and the "smoothed" probability of being in each regime at each date. To be distinguished from an isolated structural break, which is better handled with an indicator in a standard model.`,
  },

  hypotheses_validation: {
    title: 'Why assumptions are validated HERE, after estimation',
    body:
      `A model is only credible if its assumptions hold. Yet many can only be checked AFTER estimation, on the residuals: no autocorrelation (Ljung-Box), normality (Jarque-Bera), constant variance (ARCH-LM), stability (CUSUM). That is why validation lives on this page, as close as possible to each estimated model. A warning never prevents you from continuing: it highlights a limitation to keep in mind. The overall status (assumptions satisfied, with caveats, or violated) is stored and will be recalled when models are honestly compared, at step 7.`,
  },
}

export default econometricsInfo
