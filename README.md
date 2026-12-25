[Version française](README.fr.md)

# ISSEA Time Series Studio

A **guided** teaching platform for time series analysis and forecasting, built for ISSEA (Institut Sous-Régional de Statistique et d'Économie Appliquée). Where a typical analytics tool hands you a box of independent modules, this one walks you through an **ordered 9-step journey** in which every step builds on the conclusions of the ones before it.

The full journey is implemented and verified.

## Why guided

The project's credo comes from the practice of time series econometrics: *"all models are wrong"*, and most of the information is won in the descriptive analysis, before any model is fitted. So the software does not just produce forecasts. At every step it **explains, justifies, questions and teaches** the method: an automatic summary, a methodological rationale, Socratic questions, an AI-generated question bank, and a final report that also records the limits of the analysis.

It is **not a blocking wizard**. Inside any step you are free to work however you like. It is the *sequence of steps* that is guided, because the methodology requires it. A step unlocks when its upstream prerequisites are met, and changing an upstream step invalidates the downstream steps that depend on it.

## The 9-step journey

| # | Step | Route | Scientific question |
|---|---|---|---|
| 1 | Import | `/import` | Which data? |
| 2 | Explore | `/explore` | What does this series tell us? |
| 3 | Prepare | `/prepare` | Which problems to fix? |
| 4 | Stationarity | `/stationarity` | Nature of the series, bringing it into conformity |
| 5 | Econometric modelling | `/econometrics` | Which model fits? |
| 6 | Machine learning | `/ml` | Does an algorithmic model do better? |
| 7 | Forecast & comparison | `/forecast` | Confidence, and a probable future |
| 8 | Dynamic analysis | `/dynamics` | Interactions between variables |
| 9 | Report | `/report` | An honest write-up |

Pages outside the journey: landing page (`/`), sign in / sign up, and an About page with a feedback form.

## Key ideas

- **The test set is held out from the import step**, by a time-based split (never random), and stays invisible until step 7 where evaluating it is an irreversible action.
- **Forecast and comparison are merged**: an honest comparison on the held-out test set, with AIC/BIC (on the training set) as a complement and a Diebold-Mariano test.
- **Econometric modelling is organised into 5 modules**: smoothing & trend, univariate stochastic, multivariate, volatility (ARCH / GARCH / EGARCH / TGARCH), and advanced (Markov-switching, dynamic regression, state space).
- **The Analysis Context** is a central JSON memory that records metadata, anomalies, transformations, tests, decisions, evaluation and forecast. It drives the model recommendations, the final report and the AI assistant (see below).

## The Analysis Context

Each session accumulates a JSON analysis memory (`backend/R/context.R`) that records, series by series: metadata (frequency, period, held-out test set), anomalies (missing values, typed outliers, breaks with dates and verdict), applied transformations (log, Box-Cox lambda, differencing d / D), diagnosed nature (TS / DS, order of integration, deterministic / stochastic seasonality), test results (ADF, KPSS, PP, HEGY, Zivot-Andrews, and more), estimated models (specification, parameters, AIC/BIC, diagnostic status), evaluation on the test set (ranking, Diebold-Mariano tests), the retained forecast, dynamic analysis results, and the user's timestamped decisions.

It is this memory, not the models, that organises the software: it drives the upstream model recommendations, the generation of the final report (no figure is ever recomputed there), and the answers of the AI assistant (which never cites a figure absent from the Context). A change upstream **cascades an invalidation** through the sections that depend on it, down to the evaluation and the forecast.

## The report (step 9)

The report is **derived** from the Analysis Context: a single model (`backend/R/report_model.R`) builds a structured representation of the document, which three renderers translate without ever recomputing a result:

- **HTML**, native and self-contained (SVG charts embedded). Recommended format.
- **Word** (`officer`), with charts rasterised at high resolution.
- **PDF**, obtained by printing the HTML through a headless browser (Edge or Chrome), so the layout is identical to the HTML.

There is no dependency on pandoc or Quarto. Every section carries a completeness status: covered, partial, not covered, or not applicable (a dynamic analysis makes no sense for a single series: that is not a gap, and the report says so). The "Limits and methodological honesty" section is generated automatically by rules that read the Context: test set not opened, short sample, violated residual assumptions, stationarity assumed rather than established, model estimated after the test was opened, confirmed breaks, imputed values, and so on.

## The AI assistant (step 10)

The assistant has three functions, all optional and never triggered automatically:

1. **Pre-written question bank**: 40 sourced questions (Box-Jenkins, Hyndman & Athanasopoulos, Enders, Lütkepohl, Perron, Granger, Sims, and others) spread across the 9 steps. Each question carries a **predicate** on the Context: it only appears when it makes sense for the current analysis, and its wording is filled with the real values ("Why p = 0 and q = 1 for this model?"). The answer is built in **three layers**: (1) the facts of the analysis (deterministic, never generated), (2) a piece of writing that applies them to the methodological note, (3) the methodological note itself, shown in full. **This function works without an API key**: only layer (2) becomes unavailable.
2. **End-of-step Socratic questions**: the assistant asks the user about their own findings, to prepare the next step.
3. **Interpretation of a result already on screen**: a button on the test cards explains a statistical test (what it says, what it does not say, how to use it with care), from the same values already visible on screen. The computed result is always shown first and independently of the generated text.

The API key never leaves the backend and appears in no response or error message. Any OpenAI-compatible provider works; Groq is the default.

## Methodological guardrails (non-negotiable)

1. The test set is held out **from the import step**, never random, invisible until step 7.
2. Honest model comparison **on the test set** (training AIC/BIC as a complement, never alone).
3. ML validation by **rolling origin**, never random K-fold on a time series.
4. Breaks and outliers detected upstream are **fed back** into the stationarity tests and the models: an ignored break biases a unit root test.
5. **No invented AI interpretation**: the language model only receives facts extracted from the Context and cannot cite any figure absent from it. With no key configured, the "unavailable" state is shown honestly rather than filled in.
6. The report recomputes nothing: every figure it shows comes from a computation already done and already validated during the journey.

## Tech stack

- **Frontend**: React 18, Vite, Tailwind CSS, Framer Motion, Recharts. Vertical stepper, step states, context banner. English and French UI (`react-i18next`).
- **Backend**: **R** + **plumber** (REST API, port 8000, prefix `/api`), chosen for its depth in time series: `forecast`, `urca`, `tseries`, `strucchange`, `tsoutliers`, `imputeTS`, `uroot`, `vars`, `rugarch`, `MSwM`, `KFAS`, `xgboost`, `lightgbm`, `ranger`, and more.
- **Charts**: **ggplot2**, rendered on the backend as SVG, with a centralised light / dark theme.
- **Accounts**: SQLite (`RSQLite`) for users, feedback and a light history. The analyses themselves are not saved: session data lives in memory with a 4-hour TTL.

## Quick start

### Backend (R / plumber, port 8000)

```bash
Rscript backend/install_packages.R
Rscript run.R
```

Health check: `http://localhost:8000/api/health`

To enable the AI assistant, set `LLM_PROVIDER`, `LLM_API_KEY` and `LLM_MODEL` in `backend/.env` (copy `backend/.env.example` first, and never commit `.env`). Without a key the app stays fully usable: the Socratic questions and the generated interpretation become unavailable with an honest message, while the question bank keeps answering with the facts of the analysis.

### Frontend (port 5173)

```bash
npm install
cp .env.example .env
npm run dev
```

Then open `http://localhost:5173`.

### Production build

```bash
npm run build      # produces dist/
npm run preview    # serves it on :4173
```

## Environment variables

| Variable | Where | Purpose |
|---|---|---|
| `VITE_API_URL` | frontend `.env` | Backend base URL (default `http://localhost:8000`) |
| `TS_JWT_SECRET` | `backend/.env` | Secret for signing auth tokens |
| `LLM_PROVIDER` | `backend/.env` | `groq`, `huggingface`, or `openai_compatible` |
| `LLM_API_KEY` | `backend/.env` | Provider API key (never exposed to the frontend) |
| `LLM_MODEL` | `backend/.env` | Exact model id at the provider |
| `LLM_BASE_URL` | `backend/.env` | API base URL (required for `openai_compatible`) |

## Project layout

```
issea-ts-studio/
├── backend/
│   ├── plumber.R            # entry point: mounts routers, CORS, auth filter
│   ├── install_packages.R
│   └── R/
│       ├── context.R        # Analysis Context: get / set / append / replace / invalidate_downstream
│       ├── gg_theme.R       # theme_issea() + light / dark palettes
│       ├── auth.R           # hashing, JWT, plumber filter
│       ├── *_helpers.R / *_plots.R   # one pair per journey step
│       ├── report_model.R + report_render_{html,docx,pdf}.R
│       ├── ai_*.R           # AI assistant: LLM client, prompts, 40-question bank, 3-layer answers
│       └── routes/          # one file per API surface
├── src/
│   ├── context/             # ThemeContext, SessionContext, JourneyContext
│   ├── lib/                 # api.js, journey.js (unlock rules)
│   ├── content/             # sourced info texts (Hyndman, Box-Jenkins, Sims, Granger, ...)
│   ├── components/          # landing, shell, shared, and one folder per step
│   ├── i18n/                # en / fr locales
│   └── pages/journey/       # the 9 journey pages
└── run.R                    # launcher: sets TS_BACKEND_DIR and sources plumber.R
```

## Deployment

The app is two processes: an R/plumber API and a static frontend bundle. A typical deployment builds the frontend with `npm run build`, serves `dist/` from any static host or from the R process, and points `VITE_API_URL` at the public API URL. The backend needs an R runtime with the packages from `backend/install_packages.R`; on a container host, install them at image build time.

## License

MIT. See [LICENSE](./LICENSE).
