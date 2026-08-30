/* =============================================================================
   ISSEA Time Series Studio — Stationarization ⓘ texts (English)
   -----------------------------------------------------------------------------
   Terminology-accurate translation of src/content/fr/stationarityInfo.js.
   ========================================================================== */

export const stationarityInfo = {
  system_decision: {
    title: 'What integration orders allow as a system model',
    body:
      `Choosing a multivariate model is not a matter of taste: it follows from the series' integration order, and from that alone. Three cases arise. If all series are integrated of order 1, they may share one or more common stochastic trends: the Johansen test settles it, and if it finds cointegration, the VECM separates short-term adjustment from the long-term equilibrium; if it finds none, a VAR on differenced series remains valid. If the orders are mixed, some series I(0) and others I(1), the VECM is ruled out because it requires a common order, and the ARDL model is the fit, with the Pesaran, Shin and Smith bounds test to settle the existence of a long-term relationship. If all series are stationary in levels, there is no stochastic trend to remove nor cointegration to look for: the VAR is estimated directly on levels. One last case calls for caution: a series integrated of order 2 falls outside the standard framework, and it must be differenced once more or removed from the system. (Ref.: Johansen, 1995; Pesaran, Shin & Smith, 2001; Sims, 1980.)`,
  },

  correlations_stationary: {
    title: 'Why correlations only appear here',
    body:
      `Correlations between series are not computed anywhere before this step, and that is not an oversight. Two series that both trend upward over time are strongly correlated even if nothing links them: the correlation then measures their trends, not their relationship. Granger and Newbold (1974) showed how common this trap is, and it has a name, spurious regression. Once the series are stationarized, the difficulty disappears: what remains is variation around a stable level, and correlations regain their usual meaning. The computation uses the dates common to the stationarized series, which are not the same as those of the original series since differencing consumes some. Cross-correlations add information the matrix does not give: the lag at which the link is strongest. A non-zero lag suggests one series leads the other, which is a lead, not proof of causality; the dynamic analysis of step 8 will examine it with the appropriate tools. (Ref.: Granger & Newbold, 1974.)`,
  },

  trend_form_selection: {
    title: 'Why only linear, quadratic, cubic?',
    body:
      `Stabilizing the variance (logarithm or Box-Cox) was already decided at the Exploration step and applied at the start of Preparation: the series you are working with here is already on the right scale. Only one question remains to be settled, that of the shape of its average evolution, rather than two questions mixed together as often happens in an improvised analysis. Candidate polynomial shapes (linear, quadratic, cubic) are compared by least squares, and the one that minimizes the AIC is kept. A separate "exponential" shape no longer has a reason to exist as a distinct candidate: growth that used to be exponential, once in logs, becomes precisely a linear or slightly curved trend — exactly what this table compares.`,
  },

  seasonal_deterministic_stochastic: {
    title: 'A stable seasonality, or one that evolves? The HEGY test',
    body:
      `The existence of seasonality was already established at exploration by the Kruskal-Wallis test. The question asked here is different: is this seasonality stable over time, that is, a fixed pattern repeating identically every year, then handled with simple period indicators (deterministic seasonality), or does it evolve gradually, to the point of needing to be removed by differencing (stochastic seasonality, a unit root at the seasonal frequency)? The Hylleberg, Engle, Granger and Yoo (1990) test, known as the HEGY test, answers precisely that question: it looks for unit roots not only at the zero frequency (the ordinary trend) but also at the seasonal frequencies. A slow decay of the autocorrelation at seasonal lags (12, 24, 36 monthly, for instance) is the visual sign that typically accompanies this diagnostic.`,
  },

  sequential_adf_strategy: {
    title: 'The sequential strategy: why test in this precise order',
    body:
      `To decide whether to include a constant and/or a trend in the unit-root test, one runs into a circular problem: the right test to use depends on whether a deterministic trend is present, but that trend can only be confirmed after having already taken a stance on the unit root. The solution, proposed by Dolado, Jenkinson and Sosvilla-Rivero (1990) and adopted by Enders, is to test in a precise order, from the most general model (constant and trend) down to the most restricted (neither), only moving from one model to the next when the previous one justifies it. An important technical point: when testing the significance of the trend inside the model that still assumes a unit root, the usual Student critical values do not apply — the specific critical values established by Dickey and Fuller for this case must be used instead. That is why every step of this decision tree displays its own verdict, with its own thresholds.`,
  },

  lag_criterion: {
    title: 'AIC or BIC to choose the number of lags?',
    body:
      `The usual instinct in econometrics is to prefer the BIC, more parsimonious: it penalizes extra parameters more heavily and thus leads to sparser models. In the specific case of unit-root tests, however, this instinct backfires. Ng and Perron (1995) showed that the BIC selects too few lags, which leaves autocorrelation in the test's residuals; yet it is precisely the absence of residual autocorrelation that the augmented part of the Dickey-Fuller test is meant to guarantee. The test then loses control of its size and rejects the unit-root hypothesis more often than it should, that is, it wrongly concludes stationarity. The AIC, less parsimonious, keeps more lags and better protects this property: that is why it is proposed by default here. The BIC remains available, and comparing the two is legitimate: if the stationarity verdict changes with the criterion, that is not a technical detail but a signal that the conclusion is fragile and deserves discussion.`,
  },

  trend_form_extra: {
    title: 'Why exponential and logarithmic trends are not always offered',
    body:
      `An exponential trend describes growth at a constant rate, very common on economic series. Yet it only appears in the list of candidate shapes if no variance-stabilizing transformation was applied at the Preparation step. The reason is simple: taking the logarithm of a series turns exactly this exponential growth into a straight line. On a series already transformed, offering to fit an exponential would undo the previous panel's work and stack two corrections of the same nature. A second point is worth knowing: the exponential shape is fitted on the logarithm of the series, not on the series itself. Its AIC therefore concerns a different response variable and is not directly comparable to that of the polynomial shapes, which it would mechanically win against. The computation used here brings its likelihood back to the original scale before any comparison, otherwise the exponential would be declared best regardless of the series.`,
  },

  break_verdict_resolution: {
    title: 'Settling it at last: is the break real?',
    body:
      `The candidate dates identified at the Preparation step were left pending, because break tests and unit-root tests trap each other. They are now settled by comparing two readings of the same series: the standard Dickey-Fuller test, which ignores the break, and a test that accounts for it: Zivot and Andrews (1992) when the date is not known with certainty, or Perron (1989) when it corresponds to an identified event. If accounting for the break changes the conclusion (the test rejects the unit root while the standard test did not), that is proof the break is real and that it explained the apparent non-stationarity: the verdict becomes "confirmed". If both tests reach the same conclusion, the break adds nothing more: the verdict becomes "discarded", and one is reminded that an integrated series can, by the sheer chance of its path, look like it has breaks that do not exist (Nunes, Kuan & Newbold, 1995).`,
  },

  multi_break_unit_root: {
    title: 'Several breaks at once: the fixed-break unit-root test',
    body:
      `Zivot and Andrews only look for ONE break. As soon as Preparation has located several (via the Bai-Perron procedure), a test is needed that accounts for ALL of them at once. An augmented Dickey-Fuller regression is then estimated with, at the dates already found, one indicator per break, either a level shift (a jump in the mean) or a trend shift (a change in slope): this is Perron's (1989) logic, generalized to several known breaks. The statistic on the level lag settles the unit root; its critical values are not those of the ordinary Dickey-Fuller test (they depend on the position of the breaks), so they are obtained by Monte-Carlo simulation: thousands of random walks WITHOUT any break, of the same length and with the same break dates, whose distribution is then read off. A key point: this same simulation is also used to confirm each break individually. A break is "confirmed" if the coefficient of its indicator is more significant than what a plain integrated series with no break would produce at that date, which directly neutralizes the Nunes, Kuan and Newbold (1995) trap, where a unit-root series mimics breaks that do not exist. That is why a break is not "confirmed" by a separately applied Chow test: a Chow test assumes an already stationary series and, on a potentially I(1) series, it wrongly rejects. Here the confirmation is done in the right place, inside the unit-root test itself.`,
  },

  detrend_vs_diff: {
    title: 'Removing the trend, or differencing: two treatments, not one',
    body:
      `The method for achieving stationarity depends directly on the preceding verdict. If the series is TS (deterministic trend), that trend is removed by estimating its shape via least squares, including, where applicable, the indicators of confirmed breaks, since a confirmed break is part of the series' deterministic description. If the series is DS (unit root), it is differenced: first at the seasonal level if seasonality turned out to be stochastic, then at the ordinary difference; this order is not arbitrary, it avoids introducing excessive ordinary differencing before the seasonal component has been dealt with. The two treatments are not combined on the same component: a trend already removed by regression is not differenced on top of that.`,
  },

  adf_kpss_pp_concordance: {
    title: 'Reading ADF, KPSS and Phillips-Perron together',
    body:
      [
        'These tests do not share the same null hypothesis, which makes them complementary rather than redundant. ADF and Phillips-Perron have as null hypothesis the presence of a unit root (one wishes to reject it to conclude stationarity); KPSS has the opposite hypothesis, stationarity (one wishes not to reject it). Phillips-Perron corrects ADF for heteroskedasticity and autocorrelation through a non-parametric method rather than by adding lags.',
        '**Why two blocks of tests, and not just one.** A unit-root test only has power against the alternative that its deterministic part can represent. An ADF with a constant only, applied to a series stationary around a trend, almost never rejects: the trend it did not model is absorbed by the lag term. Each test is therefore read against the KPSS test that examines the SAME deterministic form, as prescribed by Kwiatkowski, Phillips, Schmidt and Shin (1992): constant only against level KPSS, constant and trend against trend KPSS. Crossing the two pairings tests nothing well-defined.',
        '**The rule.** The series is stationary IN LEVEL if, in the first block, ADF and Phillips-Perron reject the unit root and the level KPSS does not reject. It is stationary AROUND A TREND if, in the second block, both reject, the level KPSS rejects (a trend indeed remains), and the trend KPSS does not reject. This second case is not a contradiction: the tests all say the same thing there, namely that no unit root remains but a deterministic trend that the modelling will have to carry.',
        'Genuinely contradictory verdicts do not invalidate the approach; they indicate that a break was probably left untreated, that the choice of lags should be revisited, or that the sample is too short to decide clearly.',
      ].join('\n\n'),
  },

  moments_revealed: {
    title: 'Why the mean and variance can finally be computed',
    body:
      `At the Exploration step, this same card was deliberately absent: for a non-stationary series, the expectation and the variance depend on time, and computing them over the whole sample estimated no stable parameter. That is no longer the case here. After the transformation applied at this step, the series is stationary: by definition, its moments no longer depend on the date at which they are evaluated. The mean shown is therefore now a genuine estimate of a parameter of the process, not the accidental mean of a path that was evolving over time.`,
  },

  acf_pacf_identification: {
    title: 'A new reading of the ACF and PACF: identifying the model',
    body: [
      "At exploration, the ACF and PACF were read as symptoms, on a series that was not yet stationary. Here, on the now-stationary series, they serve a different, more precise purpose: identifying the order of an ARMA model, following the Box-Jenkins methodology.",
      '- An autocorrelation function that cuts off sharply after a certain lag q is the signature of an **MA(q)** process.',
      '- A partial autocorrelation function that cuts off sharply after a lag p is the signature of an **AR(p)** process.',
      '- If both decay gradually with no sharp cutoff, a mixed ARMA model is likely.',
      'These suggested orders will be offered as a starting point at the Modelling step. A starting point to adjust, not an automatic conclusion.',
    ].join('\n'),
  },
}

export default stationarityInfo
