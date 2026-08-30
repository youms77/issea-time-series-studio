/* =============================================================================
   ISSEA Time Series Studio — Preparation ⓘ texts (English)
   -----------------------------------------------------------------------------
   Terminology-accurate translation of src/content/fr/prepareInfo.js.
   ========================================================================== */

export const prepareInfo = {
  calendar_hygiene: {
    title: 'Why clean up the calendar before everything else?',
    body:
      `A duplicate date or a gap in the calendar is not an anomaly of the series itself: it is an anomaly of how it is shaped. Until it is fixed, no downstream statistical analysis is reliable: a duplicate distorts the apparent frequency, a gap makes it impossible to know whether the next observation is immediately consecutive. That is why this correction comes first: filled gaps become ordinary missing values, handled at the next step by methods designed for that purpose.`,
  },

  missing_imputation: {
    title: 'How to choose an imputation method?',
    body:
      `Imputation replaces missing values with a plausible estimate, to obtain the complete series needed for the following steps (transformation, outlier detection, decomposition). Linear or spline interpolation suits short missing stretches on a series without strong structure. State-space methods (Kalman filter) exploit the full dynamics of the series and suit longer stretches. When the series is strongly seasonal, it is preferable to deseasonalize, impute the remaining part, then reintegrate seasonality (the so-called decomposition method), so as not to artificially smooth the seasonal pattern at the gaps.`,
  },

  transform_reapply: {
    title: 'Why is this recommendation already pre-filled?',
    body:
      `The variance diagnostic was established at the Exploration step (mean–standard-deviation chart by cycle and Box-Cox λ estimated by the Guerrero method). It is recomputed here on the now-complete series, since imputing missing values can slightly shift the estimate. This precise point in the journey is where the transformation is actually applied, before outliers and breaks, for four reasons validated by the Box-Jenkins methodology: Box-Cox requires positive values (impossible after differencing), a multiplicative pattern must be linearized before any decomposition, an uncorrected non-linear trend can mimic spurious breaks, and unit-root tests assume a stable error variance. If the series contains zeros or negative values, the ordinary logarithm is undefined: a shifted version (log(x + c)) or the two-parameter Box-Cox form is used instead.`,
  },

  outliers_chenliu: {
    title: 'The Chen and Liu (1993) method: why it resolves the circularity',
    body:
      `Judging a point aberrant on the level series makes no sense: a point may be extreme simply because the trend carried it there. The solution, proposed by Chen and Liu (1993) and adopted by the reference software TRAMO-SEATS and X-13ARIMA-SEATS, is to jointly estimate an ARIMA model (which itself handles non-stationarity through its differencing filter) and the outlier effects, iteratively: the model is fit, residuals are examined, significant effects are detected, then the model is re-estimated accounting for those effects, until it stabilizes. Four types are distinguished: additive (AO, an isolated shock on a single observation), level shift (LS, a permanent shift — a genuine structural break), temporary change (TC, a shock that fades progressively) and innovational (IO, a shock that propagates according to the model's dynamics). The usual significance threshold for this procedure is set at 3.5.`,
  },

  breaks_chow: {
    title: 'The Chow test: a date known in advance',
    body:
      `The Chow test (1960) compares the fit of a single regression over the whole period to the fit of two separate regressions, before and after a chosen date. Its null hypothesis is the absence of a break at that specific date. It requires knowing the candidate date before running the test, which fits well when a dated event (a reform, an identified shock) or a level shift already flagged by outlier detection suggests that date. Using a date chosen after looking at the data, with no other justification, weakens the interpretation of the test: this is exactly what the following tests are for.`,
  },

  breaks_supF: {
    title: 'The sup-F test (Quandt-Andrews): an unknown date',
    body:
      `When the date of a possible break is not known in advance, the Chow statistic is computed at every candidate date in the sample (excluding the extremities, typically 10 to 15%, where estimation becomes unreliable), and the maximum is kept: this is the sup-F test, proposed by Quandt (1960). Since this maximum is the largest result among many tests, the usual critical values of the F test no longer apply; Andrews (1993) established the correct distribution of this maximum and provided the appropriate critical values. The test signals the existence of a break and its most likely date, without presuming its number.`,
  },

  breaks_bairperron: {
    title: 'The Bai-Perron procedure: several breaks, a number to choose',
    body:
      `When several breaks are plausible, the Bai and Perron (1998, 2003) procedure searches, through a dynamic-programming algorithm, for the split into regimes that minimizes the sum of squared residuals, for every possible number of breaks. What remains is choosing that number, and this is the delicate point. The criterion used here is the LWZ, the modified Schwarz criterion of Liu, Wu and Zidek (1997), rather than the ordinary BIC. Two reasons. First, the BIC computed by the strucchange library does not count break dates among the estimated parameters: each added break therefore costs it less than it should. Second, Bai and Perron showed that the BIC overestimates the number of breaks as soon as the errors are autocorrelated, which is the rule on macroeconomic series. On three simulated annual series of 65 points, the BIC picks 4 breaks where there are none, while the LWZ picks 2. Both criteria and the relative gain in sum of squares are shown side by side: you can impose your own number of breaks. A minimum length is imposed on each segment, which mechanically caps the explorable number; when the chosen number reaches that cap, the application flags it, since it is then not identified but merely constrained. (Ref.: Bai & Perron, 1998, 2003; Liu, Wu & Zidek, 1997.)`,
  },

  breaks_verdict_deferred: {
    title: 'Why these breaks remain candidates',
    body:
      `Break tests and unit-root tests trap each other, which rules out settling one without the other at this stage. On one hand, an integrated series with no real break mimics the behavior of a series full of breaks: applied to such a series, information criteria like the BIC tend to detect spurious ones — the "spurious break" phenomenon documented by Nunes, Kuan and Newbold (1995). On the other, a real break that is ignored leads the Dickey-Fuller test to wrongly conclude there is a unit root (Perron, 1989). That is why the dates identified here are kept as candidates: their verdict will be delivered at the Stationarization step, using tests that jointly handle both hypotheses (Zivot-Andrews, Perron).`,
  },

  calendar_effects: {
    title: 'Calendar effects: trading days, leap years, Easter',
    body:
      `A monthly or quarterly series can vary simply because months do not have the same number of trading days, because a year is a leap year, or because a moving holiday like Easter falls in March some years and April others. These purely calendar-driven effects have nothing to do with the series' economic dynamics and can blur the analysis of its seasonality or trend if they are not isolated. The correction consists of estimating their contribution by regression on variables representing these calendar elements, then removing it from the series if it is significant.`,
  },
}

export default prepareInfo
