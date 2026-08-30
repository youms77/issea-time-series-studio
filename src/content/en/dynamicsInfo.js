/* =============================================================================
   ISSEA Time Series Studio — Dynamic analysis ⓘ texts (English)
   -----------------------------------------------------------------------------
   Terminology-accurate translation of src/content/fr/dynamicsInfo.js.
   ========================================================================== */

export const dynamicsInfo = {
  irf: {
    title: 'Impulse response function: reading the system’s dynamics',
    body:
      `Once a VAR is estimated, its coefficients are too many and too intertwined to be read one by one: it is the SYSTEM that has meaning, not each equation. The impulse response function (Sims, 1980) answers the question that really matters: if an unexpected shock hits variable X today, what happens to Y in 1, 2, … h periods, all else equal? The curve is read in three stages: the SIGN (does the response move in the direction theory expects?), the SIZE and TIMING of the peak (does the system react fast or slowly?), and the PERSISTENCE (does the response return toward zero, a sign of a stable system, or does it settle in?). The confidence interval is obtained by bootstrap (resampling the estimated residuals): wherever the band contains the zero line, the response is NOT distinguishable from zero and should not be commented on.`,
  },

  cholesky_order: {
    title: 'The order of the variables is an assumption, not a setting',
    body:
      `The shocks of an estimated VAR are correlated with one another: "a shock on X alone" does not exist in the raw data. To speak of an isolated shock, the model must be IDENTIFIED, that is, an assumption the data does not contain must be added. Cholesky orthogonalization (Sims, 1980) imposes a CONTEMPORANEOUS CAUSAL hierarchy: the first variable in the order is not affected within the period by any other, the second only by the first, and so on. This assumption is a choice made by the analyst, to be justified by economic theory (e.g., a variable slow to react, such as output, is placed before a market variable, which reacts instantly), never by the data. Practical consequence: changing the order changes the responses. That is why the order is displayed at all times and editable here: if your conclusions flip when you change it, they rest on the identification assumption, not on the data, and that must be stated in the report. The "no orthogonalization" variant makes no ordering assumption, but the shock it simulates ignores the correlation with the other shocks: it is less interpretable as an isolated event.`,
  },

  cumulative_irf: {
    title: 'Cumulative response: when to read it',
    body:
      `The cumulative response adds up the responses over all horizons up to h. It is especially useful when the model is built on DIFFERENCED series (growth rates, changes): the cumulative response then gives back the effect on the LEVEL of the variable, which is generally the quantity economists care about. On level series, it represents the total accumulated effect, whose convergence tells you about long-term stability.`,
  },

  fevd: {
    title: 'Variance decomposition: where does the unpredictability come from?',
    body:
      `The IRF says HOW a variable reacts; the forecast-error variance decomposition (FEVD) says HOW MUCH that matters. For each horizon, it splits the forecast uncertainty of a variable among the shocks of every variable in the system: "at 12 months, 34% of what I cannot predict about X comes from shocks to Y." The typical reading: at short horizons, a variable is dominated by its own shocks (it is "exogenous"); if the share of the others grows with the horizon, the system takes time to transmit. Since a variance share only makes sense between UNCORRELATED shocks, the FEVD is always orthogonalized: it therefore depends on the same Cholesky order as the IRFs, with the same caveats.`,
  },

  granger: {
    title: 'Granger causality: a precedence, not a causality',
    body:
      `The Granger test (1969) asks: does knowing the PAST of X improve the forecast of Y, beyond what the past of Y already gives? H0: the coefficients of X's lags are all zero in Y's equation: "X does not Granger-cause Y." Rejecting H0 establishes PREDICTIVE PRECEDENCE, and nothing more. The name is misleading: Granger himself pointed this out. Three classic traps. (1) Omitted variable: if a third variable Z drives X and then Y with a lag, X "causes" Y in the Granger sense with no direct link at all. (2) Anticipation: if agents anticipate Y, X can move BEFORE Y while still being its consequence: the temporal precedence is reversed. (3) The test depends on the number of lags and the variables included: it is not a property of the world, but of the estimated model. Conversely, failing to reject H0 does not prove the absence of a link: it may simply reflect a lack of power.`,
  },

  toda_yamamoto: {
    title: 'Non-stationary variables: why the procedure changes',
    body:
      `When the variables are non-stationary and cointegrated (the VECM case), the Wald statistic of the Granger test applied to level lags does NOT follow the usual χ² distribution: the usual thresholds are wrong and the test rejects too often (Toda & Phillips, 1993). The Toda & Yamamoto (1995) procedure works around the problem without having to settle the number of cointegrating relations beforehand: a level VAR is estimated with d_max EXTRA lags (d_max = the maximum integration order, here 1), then the nullity of ONLY the original lags is tested, ignoring the excess lags. The statistic then recovers its asymptotic χ² distribution. This is applied automatically here as soon as the model is a VECM, and the table flags it.`,
  },

  scenario: {
    title: 'Shock simulation: baseline versus scenario',
    body:
      `A scenario compares two paths from the SAME estimated model: the BASELINE forecast, where no shock occurs (future shocks are set to their expectation, zero), and the SHOCKED forecast, where a chosen-size shock is imposed at a future date. The gap between the two isolates the shock's own effect, stripped of the trend and dynamics already forecast. Since the model is linear, that gap is exactly the impulse response shifted to the shock date, and several shocks add up. Two units are offered: in STANDARD DEVIATIONS (a "typical" structural shock given the variable's historical volatility; depends on the Cholesky order), or in UNITS of the variable (a shock of a chosen size, with no ordering assumption, but which ignores the correlation between shocks). A limitation to keep in mind: the model is estimated on the past and assumes the relationships stay stable; a shock of a size never observed falls outside the domain where the model was validated (the Lucas critique).`,
  },

  var_representation: {
    title: 'Why a VECM becomes a VAR here',
    body:
      `A VECM describes the short-term dynamics of non-stationary variables linked by a long-term equilibrium relationship (cointegration): it is written in differences, with an error-correction term that pulls the system back toward equilibrium. But impulses propagate through the LEVELS: to read the responses, one switches back to the equivalent level VAR representation, mathematically contained within the VECM. Nothing is lost: the cointegrating relation keeps acting, and it is precisely what makes the responses converge: after a shock, the system is pulled back toward its long-term equilibrium instead of drifting indefinitely.`,
  },
}

export default dynamicsInfo
