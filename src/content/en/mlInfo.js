/* =============================================================================
   ISSEA Time Series Studio — Machine Learning ⓘ texts (English)
   -----------------------------------------------------------------------------
   Terminology-accurate translation of src/content/fr/mlInfo.js.
   ========================================================================== */

export const mlInfo = {
  overview: {
    title: 'What Machine Learning brings, and what it costs',
    body:
      `An ensemble-of-trees model (XGBoost, LightGBM, random forest) captures NON-LINEARITIES and INTERACTIONS between variables without having to specify them beforehand, unlike an econometric model that imposes a functional form. The price to pay: INTERPRETABILITY (an econometric coefficient has a direct meaning; a variable importance does not) and above all EXTRAPOLATION: a tree predicts the average of a leaf, always bounded by the values seen during training, which makes it structurally poor at extending a trend beyond the observed range. This step is optional and serves to answer a precise question: does an algorithmic model do better than an econometric one on THIS series, once compared honestly on the same validation origins?`,
  },

  rolling_origin_cv: {
    title: 'Rolling-origin validation: why never a random K-fold',
    body:
      `On a time series, shuffling observations (classic random K-fold) would break the chronological order: the model would sometimes train on dates AFTER the ones it must predict, an information leak that artificially inflates performance. Rolling-origin validation (Hyndman & Athanasopoulos; "rolling origin" / "time series cross-validation") repeats the real protocol: at each origin, the model uses ONLY the past, forecasts h steps ahead, then the origin moves forward. The reported performance is the average (± standard deviation) across all these origins, a far more honest estimate than a single train/test split.`,
  },

  feature_leakage: {
    title: 'Anti-leakage: strictly causal features',
    body:
      `A feature that used, even indirectly, information unavailable at forecast time (a mis-shifted lag, a centered rather than trailing moving average) makes a model look far better than it really is, and collapses in production. Here, each lag "lag_k" at instant t equals strictly y(t−k), and each rolling mean/standard deviation only looks at the PAST window [t−w, t−1], never t itself. When forecasting several steps ahead, only the true values known at the origin and the predictions already emitted by the model feed the subsequent lags, never the true future value, even if it exists in the training set.`,
  },

  baselines: {
    title: 'Why always compare against a naive baseline',
    body:
      `A sophisticated model that does not beat a naive forecast (repeat the last value) or a seasonal-naive one (repeat the value from the same month last year) adds nothing, and these baselines are surprisingly hard to beat on strongly seasonal series or ones close to a random walk. Showing them systematically, evaluated on the SAME origins as the model, avoids the illusion of sophistication: the bar for comparison is explicit, never implicit.`,
  },

  variable_importance: {
    title: 'Variable importance: predictive usefulness, not causality',
    body:
      `Importance (gain for boosting, permutation for random forest) measures how much a variable HELPS the model reduce its forecast error, nothing more. A variable can be very important without having any economic meaning, and conversely an economically central variable may look unimportant if another correlated variable "absorbs" its effect. Do not confuse this with an econometric coefficient, which quantifies an effect (under assumptions): here there is neither an interpretable sign nor a causal magnitude, only a ranking of usefulness.`,
  },

  extrapolation_trap: {
    title: 'The extrapolation trap',
    body:
      `A decision tree splits the feature space into regions and predicts the average (or a constant) of each region: it can therefore never predict a value above the maximum, nor below the minimum, observed during training. On a strongly trending series, an econometric model (regression, ETS, ARIMA with drift) extends the trend, while a tree-based model silently "caps" it, often with no visible warning other than a chart of per-origin forecasts flattening out while the series keeps growing. This is the single most important limitation to keep in mind before choosing Machine Learning to forecast a trending series.`,
  },

  xgboost: {
    title: 'XGBoost: gradient boosting',
    body:
      `Builds a sequence of trees, each correcting the errors of the previous one (Chen & Guestrin, 2016). The learning rate (η) controls each tree's contribution: the smaller it is, the more trees are needed, but generalization is often better. Subsampling rows and variables for each tree limits overfitting. Like any tree-based model, it does not extrapolate a trend beyond the observed range.`,
  },

  lightgbm: {
    title: 'LightGBM: histogram-based boosting',
    body:
      `Same principle as XGBoost (gradient boosting), but trees grow LEAF-WISE rather than level-wise, and continuous variables are discretized into histograms to speed up the search for split points (Ke et al., 2017). Faster on large datasets; more prone to overfitting on small samples, hence the value of a moderate number of leaves and a low learning rate on short series.`,
  },

  random_forest: {
    title: 'Random forest: averaging decorrelated trees',
    body:
      `Each tree is trained on a random draw of the observations (bagging) and, at each split, on a random subset of the variables (Breiman, 2001). Averaging many weakly correlated trees reduces variance compared with a single tree. PERMUTATION importance measures the loss of predictive quality when a variable is randomly shuffled: the greater the degradation, the more that variable mattered. Averaging makes trend extrapolation even more limited than with boosting.`,
  },

  lstm: {
    title: 'LSTM: long short-term memory recurrent network',
    body:
      `Designed to learn temporal dependencies directly from a sequence, without hard-coding them as lagged variables (Hochreiter & Schmidhuber, 1997). Here, it is applied to the SAME table of lagged features as the other three models (a sequence degenerated to a single step) to keep the comparison consistent, which forgoes its true sequential memory. Optional: requires the R "torch" package, deliberately not installed by default (a heavy dependency).`,
  },

  cv_diagnostics: {
    title: 'Rolling-validation diagnostics',
    body:
      `Three complementary readings of the one-step forecast errors, pooled across all origins: the ACF looks for uncaptured temporal structure (a signal that more lags might be needed); the error by origin, over time, reveals possible DEGRADATION (does the model drift as the series moves away from the training domain?); the predicted-vs-observed scatter visualizes the overall bias. As with econometric assumption checks, a warning never prevents you from continuing: it highlights a limitation to keep in mind.`,
  },
}

export default mlInfo
