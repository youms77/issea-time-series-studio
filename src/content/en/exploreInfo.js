/* =============================================================================
   ISSEA Time Series Studio — Exploration ⓘ texts (English)
   -----------------------------------------------------------------------------
   Terminology-accurate translation of src/content/fr/exploreInfo.js. Same
   discipline: neutral tone, no package names, displayed as-is by InfoPopover
   next to the corresponding method's title.
   ========================================================================== */

export const exploreInfo = {
  identity_card: {
    title: 'Why no mean or variance here?',
    body:
      'For a non-stationary series, the expectation and the variance depend on time: the "mean" computed over the whole sample mixes different regimes and estimates no stable parameter — it has no interpretation. That is why this card only shows landmarks that assume nothing: size, period covered, frequency, extremes, missing values. The moments (mean, variance, skewness, kurtosis) will be shown at the end of the Stationarization step, once the series has been made stationary: only then will they be meaningful.',
  },

  log_transform: {
    title: 'Why transform (log / Box-Cox), and why before everything else?',
    body:
      'A transformation is justified when the dispersion of the series grows with its level: the cloud "fans open," typical of growing economic series. The logarithm stabilizes this variance and makes variations interpretable as percentages. It is decided early, before treating anomalies and stationarizing, for four reasons: (1) the Box-Cox transform requires positive values, yet a differenced series contains negative values, and transforming after differencing is impossible; (2) additive decomposition assumes an additive pattern: if seasonality is multiplicative, one must move to logs before decomposing; (3) steady exponential growth can look like spurious breaks in slope; in logs, it becomes a straight line; (4) unit-root tests assume a stable error variance. This is the canonical order of the Box-Jenkins methodology: stabilize the variance, then handle the mean (differencing), then identify the model. Caution: the transformation does not "treat" outliers — those are handled by intervention indicators. Two problems, two tools. (Ref.: Box & Jenkins; Hyndman & Athanasopoulos, Forecasting: Principles and Practice.)',
  },

  buys_ballot: {
    title: 'The mean–standard-deviation chart',
    body:
      "The series is split into complete cycles (by year for a monthly or quarterly series), and for each cycle its mean and standard deviation are computed. If the standard deviation grows roughly linearly with the mean (a significant slope of the fitted line), dispersion is proportional to the level: the pattern is multiplicative and a log transform is indicated. If the cloud is flat, the pattern is additive and no transformation is needed. This method, associated with the Buys-Ballot table in the francophone tradition, is the classic diagnostic for the additive/multiplicative choice.",
  },

  guerrero: {
    title: 'The estimated Box-Cox λ (Guerrero method)',
    body:
      'The Box-Cox family generalizes the usual transformations through a parameter λ: λ = 1 means no transformation, λ = 0.5 the square root, λ = 0 the logarithm. The Guerrero method chooses the λ that makes the variability of sub-periods as homogeneous as possible. Reading it: λ close to 0 → logarithm; λ close to 1 → no transformation; an intermediate value → a Box-Cox transform with that λ. This numeric diagnostic should agree with the mean–standard-deviation chart: when the two concur, the decision is solid. (Ref.: Box & Cox, 1964; Guerrero, 1993.)',
  },

  decomposition: {
    title: 'Decomposing to see: trend, seasonality, remainder',
    body:
      'Decomposition splits the series into three components: the trend (the underlying movement), the seasonal component (the pattern repeating each cycle), and the remainder (what is left over). The STL method, based on local regressions, is robust and flexible. It is additive: if the series pattern is multiplicative, its logarithm is decomposed instead. Strength gauges summarize the importance of each component between 0 and 1: trend strength compares the residual variance to that of the seasonally adjusted series, seasonal strength does the same against the detrended series. These strengths are descriptive: formal verdicts (tests) come at later steps. (Ref.: Cleveland et al., 1990; Hyndman & Athanasopoulos.)',
  },

  comovement: {
    title: 'Looking at several series together, without correlating them yet',
    body:
      "Keeping several series is a choice: it signals that you are looking for interactions, not just k parallel analyses. This panel is the first place where they are viewed together. Trajectories are rebased to 100 at the first date where all are observed, otherwise a series expressed in trillions would dwarf any other on the same axis. The coverage table then shows over which window the system is actually observable: a single series with gaps truncates the whole set, because a multivariate model can only be estimated on common dates. What this panel deliberately does NOT do is compute any correlation coefficient. On non-stationary level series, two parallel trends are enough to produce a correlation close to 1 with no link at all: this is the spurious regression exposed by Granger and Newbold (1974), and it has produced many false results. Correlations are therefore computed at the Stationarization step, once the series have been made stationary, where they finally make sense. (Ref.: Granger & Newbold, 1974.)",
  },

  trend_cycle: {
    title: 'Separating trend and cycle when there is no season: the Hodrick-Prescott filter',
    body:
      "On an annual series, there is only one observation per year: no seasonal component can be extracted, and decomposing into trend, season and remainder is moot. The useful question becomes the one macroeconomists ask: what is the underlying trend, and how far does the series deviate from it? The Hodrick-Prescott filter answers by looking for the path that stays as close as possible to the series while being as smooth as possible; the parameter λ arbitrates between these two requirements. The larger λ is, the more rigid the trend and the more the deviation (the cycle) absorbs movement; in the limit, the trend becomes a straight line. The default value follows the Ravn and Uhlig (2002) rule, λ = 6.25 × (observations per year)⁴, which recovers the usual values of 1600 quarterly and 129600 monthly. Two limits are worth keeping in mind, and they are real: the filter is unreliable at both ends of the sample, where there is not enough past or future to smooth over, so the cycle of the most recent years is the least certain; and Hamilton (2018) showed that this filter can generate cycles that are in none of the data, purely produced by the smoothing. This panel is therefore a READING, not a verdict: nothing is applied to your data here. (Ref.: Hodrick & Prescott, 1997; Ravn & Uhlig, 2002; Hamilton, 2018.)",
  },

  seasonality_existence: {
    title: 'Does seasonality exist? The Kruskal-Wallis test',
    body:
      "To find out whether seasonality exists, the series' levels are compared across the periods of the cycle (the twelve months, the four quarters). The chart shows, for each period, the box plot of detrended values and the profile of the means. The Kruskal-Wallis test formalizes the comparison: under H0, the distributions of the periods are identical (no seasonality); rejecting it indicates that at least one period differs systematically from the others. The test is non-parametric: it assumes neither normality nor a common variance. It is applied to the detrended series: without this prior removal of the trend, comparing periods would be contaminated by the series' underlying movement.",
  },

  seasonality_nature: {
    title: 'What is the nature of the seasonality? The overlapping seasonal plot',
    body:
      "Once the existence of seasonality is established, this chart (one curve per year, overlaid on the cycle) answers the question of its nature. If the amplitude of the seasonal pattern stays stable from one year to the next regardless of the series' level, the pattern is additive. If the amplitude grows with the level (high years have wider cycles), the pattern is multiplicative: this is the same phenomenon detected by the mean–standard-deviation chart, and the two diagnostics should confirm each other. The nature of the pattern determines what follows: a multiplicative pattern calls for a log transform, which makes it additive.",
  },

  acf_pacf: {
    title: 'Reading the autocorrelations of a non-stationary series: a diagnostic, not an identification',
    body:
      "The autocorrelation function (ACF) measures the correlation of the series with its own lags; the partial version (PACF) removes the effect of intermediate lags. Strictly speaking, the theoretical ACF is only defined for a stationary process; on a series that is not yet stationary, the shape of the empirical ACF is read as a symptom: a slow, nearly linear decay signals strong persistence, the mark of a trend; peaks at seasonal lags (12, 24, 36 monthly) that do not die out signal persistent seasonality. Using the ACF/PACF to identify the p and q orders of an ARMA model comes later, on the stationarized series only: this is the order of the Box-Jenkins methodology — difference first, identify next.",
  },

  outlier_candidates: {
    title: 'Why merely "candidates"?',
    body:
      "A point cannot be judged aberrant by looking at the level series: a point may be extreme simply because the trend or the season carried it there. The flagging shown here is therefore preliminary: it marks points whose decomposition residual (what is left once trend and seasonality are removed) is abnormally large. The rigorous verdict will be delivered at the Preparation step by the Chen and Liu (1993) procedure, which jointly estimates an ARIMA model and the outlier effects: the anomaly is judged there against what the series' dynamics predicted, and classified by type: additive outlier (AO), level shift (LS), temporary change (TC), innovational outlier (IO). This is the method used by the reference systems TRAMO-SEATS and X-13ARIMA-SEATS.",
  },

  break_candidates: {
    title: 'Breaks: why the verdict waits for the stationarity analysis',
    body:
      `Break tests and unit-root tests trap each other. On one hand, a random walk with no break at all looks like a series full of breaks: applied to an integrated series, break tests and criteria for selecting the number of breaks detect spurious ones (the "spurious break" problem, Nunes, Kuan & Newbold, 1995). On the other, a real break that is ignored pushes the Dickey-Fuller test to wrongly conclude there is a unit root (Perron, 1989). The breaks flagged here are therefore candidates: the verdict will be delivered at the Stationarization step, jointly with the unit-root test, using tests that handle both hypotheses together (Zivot-Andrews, Perron).`,
  },
}

export default exploreInfo
