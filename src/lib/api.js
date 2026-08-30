/* =============================================================================
   ISSEA Time Series Studio — Client API (wrapper fetch)
   -----------------------------------------------------------------------------
   Fine couche au-dessus du backend R / plumber (REST, préfixe /api).
   - Base URL vide par défaut → même origine, via le proxy Vite (vite.config.js).
     Surchargeable avec VITE_API_URL (backend sur un autre hôte).
   - Injection automatique du jeton d'authentification (Bearer) : SessionContext
     appelle setAuthToken() à la connexion / déconnexion.
   - Gestion d'erreur alignée sur la convention backend :
     { error: true, message_fr: "..." } → on relance une Error(message_fr).
     NOM HÉRITÉ : le champ s'appelle encore message_fr pour ne rien casser côté
     lecture (une centaine de sites dans le frontend), mais depuis l'i18n il
     contient le message dans la langue demandée par Accept-Language, pas
     forcément du français. Voir setApiLang() ci-dessous.

   NOTE : le backend R n'est pas encore construit (phases P0-2 → P0-4). Les
   appels échoueront donc proprement (message clair) tant qu'il n'est pas lancé.
   Aucune donnée n'est inventée côté frontend.
   ========================================================================== */

const API_BASE = (import.meta.env && import.meta.env.VITE_API_URL) || ''

/* -------- Langue de l'interface (mémoire du module) ------------------------
   LanguageContext appelle setApiLang() à chaque bascule (et une première fois
   au montage). Hydratation paresseuse depuis localStorage pour le même motif
   que le jeton juste en dessous : un appel réseau émis avant le premier effet
   de LanguageProvider ne doit pas repartir en français par défaut si
   l'utilisateur avait choisi l'anglais lors d'une visite précédente. */
const LANG_KEY = 'issea-lang'
let apiLang = null
let langHydrated = false

export function setApiLang(lang) {
  apiLang = lang === 'en' ? 'en' : 'fr'
  langHydrated = true
}

function currentLang() {
  if (!langHydrated) {
    langHydrated = true
    try {
      const saved = localStorage.getItem(LANG_KEY)
      apiLang = saved === 'en' ? 'en' : 'fr'
    } catch {
      apiLang = 'fr'
    }
  }
  return apiLang || 'fr'
}

/* -------- Jeton d'authentification (mémoire du module) --------------------
   SessionContext appelle setAuthToken() à la connexion/déconnexion, mais il le
   fait dans un useEffect : or React exécute les effets des ENFANTS avant ceux
   des parents. Au chargement à froid d'une page protégée (rafraîchissement du
   navigateur sur /dynamics, /forecast…), les effets de la page partaient donc
   AVANT setAuthToken() et recevaient un 401 « Authentification requise » alors
   que le jeton était bien en localStorage. En développement, le double-montage
   de StrictMode rejouait l'appel après coup et masquait le défaut ; en
   production, il n'y a pas de seconde chance.
   D'où l'hydratation PARESSEUSE depuis localStorage à la première requête : la
   source de vérité reste setAuthToken() (une déconnexion pose bien null sans
   relire le stockage, grâce au drapeau `tokenHydrated`). */
const TOKEN_KEY = 'issea-ts-token'
export const AUTH_EXPIRED_EVENT = 'issea-auth-expired'
let authToken = null
let tokenHydrated = false

function notifyAuthExpired() {
  if (typeof window !== 'undefined') {
    window.dispatchEvent(new Event(AUTH_EXPIRED_EVENT))
  }
}

export function setAuthToken(token) {
  authToken = token || null
  tokenHydrated = true
}

function currentToken() {
  if (!tokenHydrated && authToken == null) {
    tokenHydrated = true
    try {
      authToken = localStorage.getItem(TOKEN_KEY) || null
    } catch {
      /* stockage indisponible : on reste sans jeton */
    }
  }
  return authToken
}

function buildHeaders(json = true) {
  const h = {}
  if (json) h['Content-Type'] = 'application/json'
  h['Accept-Language'] = currentLang()
  const t = currentToken()
  if (t) h['Authorization'] = `Bearer ${t}`
  return h
}

/* -------- Traitement de réponse (JSON + messages dans la langue active) --- */
async function handle(res) {
  const ct = res.headers.get('content-type') || ''
  const isJson = ct.includes('application/json')
  const payload = isJson ? await res.json().catch(() => null) : null

  if (!res.ok) {
    const networkErrorMsg =
      currentLang() === 'en' ? `Network error (HTTP ${res.status}).` : `Erreur réseau (HTTP ${res.status}).`
    const msg =
      (payload && (payload.message_fr || payload.message || payload.detail)) || networkErrorMsg
    const err = new Error(msg)
    err.status = res.status
    if (res.status === 401) notifyAuthExpired()
    throw err
  }
  return payload
}

function get(path) {
  return fetch(`${API_BASE}${path}`, { headers: buildHeaders(false) }).then(handle)
}

function post(path, body) {
  return fetch(`${API_BASE}${path}`, {
    method: 'POST',
    headers: buildHeaders(true),
    body: JSON.stringify(body || {}),
  }).then(handle)
}

/* multipart/form-data : ne PAS fixer Content-Type (le navigateur pose la
   boundary lui-même) — seul Authorization reste utile ici. */
function postForm(path, formData) {
  return fetch(`${API_BASE}${path}`, {
    method: 'POST',
    headers: buildHeaders(false),
    body: formData,
  }).then(handle)
}

/* Téléchargement d'un fichier binaire (rapport). Passe par fetch() et NON par
   un <a href> ou window.open() : ceux-ci n'envoient pas l'en-tête Authorization,
   et le filtre d'auth du backend rejetterait la requête. On récupère donc les
   octets ici, puis l'appelant fabrique un lien blob. */
async function getBlob(path) {
  const res = await fetch(`${API_BASE}${path}`, { headers: buildHeaders(false) })
  if (!res.ok) {
    /* Une erreur reste servie en JSON (ou en texte) : on en extrait le message. */
    const ct = res.headers.get('content-type') || ''
    let msg = currentLang() === 'en' ? `Network error (HTTP ${res.status}).` : `Erreur réseau (HTTP ${res.status}).`
    try {
      msg = ct.includes('application/json')
        ? (await res.json()).message_fr || msg
        : (await res.text()) || msg
    } catch {
      /* corps illisible : on garde le message générique */
    }
    const err = new Error(msg)
    err.status = res.status
    if (res.status === 401) notifyAuthExpired()
    throw err
  }
  return res.blob()
}

/* =============================================================================
   Surface API — regroupée par domaine (miroir des routeurs plumber).
   Seules les routes utiles au socle (P0) sont exposées ; les étapes d'analyse
   ajouteront leurs méthodes au fil des phases.
   ========================================================================== */
export const api = {
  /* Santé du backend */
  health: () => get('/api/health'),

  /* Authentification (P0-3) */
  auth: {
    register: (email, password) => post('/api/auth/register', { email, password }),
    login: (email, password) => post('/api/auth/login', { email, password }),
    me: () => get('/api/auth/me'),
  },

  /* Parcours : états des 9 étapes calculés depuis le contexte (P0-2) */
  journey: {
    get: (sid) => get(`/api/journey/${sid}`),
    invalidate: (sid, fromStep) =>
      post('/api/journey/invalidate', { sid, from_step: fromStep }),
    /* Volets sans objet pour ce jeu (ex. saisonnalité en fréquence annuelle).
       Source UNIQUE de la règle : les pages y filtrent leur sous-parcours au
       lieu de redériver chacune un test de fréquence. */
    applicability: (sid) => get(`/api/journey/applicability/${sid}`),
  },

  /* Mémoire d'analyse (Analysis Context) (P0-2) */
  context: {
    get: (sid) => get(`/api/context/${sid}`),
  },

  /* Avis / retours utilisateurs (P0-4) */
  reviews: {
    list: (limit = 10) => get(`/api/reviews?limit=${encodeURIComponent(limit)}`),
    create: (rating, comment) => post('/api/reviews', { rating, comment }),
  },

  /* Graphique de démonstration ggplot → SVG (P0-2) */
  demoPlot: (theme = 'light') => get(`/api/demo-plot?theme=${theme}`),

  /* Importation (P1) : upload (CSV/Excel), pivot large→long, calendrier &
     fréquence, réservation du jeu de test. */
  import: {
    upload: (file, { sid, sheet } = {}) => {
      const form = new FormData()
      form.append('file', file)
      if (sid) form.append('sid', sid)
      if (sheet) form.append('sheet', sheet)
      return postForm('/api/import/upload', form)
    },
    /* Jeux de démonstration : le fichier reste sur le serveur, mais la réponse a
       EXACTEMENT la même forme que celle de upload() (même fonction d'ingestion
       côté R). Les gestionnaires du dépôt manuel sont donc réutilisés tels quels. */
    demoList: () => get('/api/import/demo-list'),
    demo: (sid, datasetId) => post('/api/import/demo', { sid, dataset_id: datasetId }),
    pivot: (sid, idCols, periodCols) =>
      post('/api/import/pivot', { sid, id_cols: idCols, period_cols: periodCols }),
    /* frequency omis -> aperçu de détection seul (rien n'est persisté). */
    configure: ({ sid, dateCol, dateFormat, frequency, valueCols, seriesLabels }) =>
      post('/api/import/configure', {
        sid,
        date_col: dateCol,
        date_format: dateFormat,
        frequency,
        value_cols: valueCols,
        series_labels: seriesLabels,
      }),
    reserveTest: (sid, mode, value) => post('/api/import/reserve-test', { sid, mode, value }),
  },

  /* Exploration (P2 · VERSION 2) : sous-parcours de 6 volets. L'exploration
     OBSERVE et DIAGNOSTIQUE, elle ne modifie rien. Tous les endpoints de
     graphique renvoient du SVG + métadonnées ; les diagnostics écrivent leurs
     verdicts dans context.exploration[series]. */
  explore: {
    /* ① Lecture graphique — params : {sid, series[], theme, width_in, height_in,
       colors, log_y, show_points, ma_order, range:{start,end}} */
    seriesPlot: (params) => post('/api/explore/series-plot', params),
    /* ① Carte d'identité (aucun moment) : {sid, series?[]} */
    identityCard: (sid, series) => post('/api/explore/identity-card', { sid, series }),
    /* ③ Variance & transformation : {sid, series, theme, width_in, height_in} */
    varianceDiagnosis: (params) => post('/api/explore/variance-diagnosis', params),
    /* ② Décomposition : {sid, series, on_log?, scheme?, theme, width_in, height_in}
       `scheme` : "additive" | "multiplicative". */
    decomposition: (params) => post('/api/explore/decomposition', params),
    /* Co-mouvement de k series (base 100) : lecture du SYSTEME, sans le
       moindre coefficient de liaison (voir VoletRelations). */
    coMovement: (params) => post('/api/explore/co-movement', params),
    /* ④ Saisonnalité — existence (Kruskal-Wallis) & nature (additive/multipl.) */
    seasonalityExistence: (params) => post('/api/explore/seasonality-existence', params),
    seasonalityNature: (params) => post('/api/explore/seasonality-nature', params),
    /* ⑤ Autocorrélations : {sid, series, lag_max?, theme, width_in, height_in} */
    acfPacf: (params) => post('/api/explore/acf-pacf', params),
    /* ⑥ Synthèse : reprise AU CONDITIONNEL des diagnostics ②→⑤ ; ne recalcule
       rien, lit ce que chaque volet a écrit dans le contexte. {sid, series?[]} */
    synthesis: (sid, series) => post('/api/explore/synthesis', { sid, series }),
    /* ⑥ Anomalies (balayage explicite, sur action) : {sid, series?[]} */
    scanAnomalies: (sid, series) => post('/api/explore/scan-anomalies', { sid, series }),
    complete: (sid) => post('/api/explore/complete', { sid }),
  },

  /* Préparation (P3 · VERSION 2) : sous-parcours de 6 volets, dans l'ordre
     méthodologique contraint. Contrairement à l'exploration, la préparation
     MODIFIE les séries — sur une copie de travail figée au « finish ». Tous les
     traitements sont journalisés dans le contexte (transformations / anomalies). */
  prepare: {
    /* Résolution des volets ①→⑤ par série (pastilles + activation « Continuer »). */
    status: (sid) => post('/api/prepare/status', { sid }),
    /* ① Structure temporelle */
    calendarCheck: (params) => post('/api/prepare/calendar-check', params),
    calendarFix: (params) => post('/api/prepare/calendar-fix', params),
    /* ② Valeurs manquantes */
    missingDetect: (params) => post('/api/prepare/missing-detect', params),
    missingImpute: (params) => post('/api/prepare/missing-impute', params),
    /* ③ Transformation */
    transformSuggest: (params) => post('/api/prepare/transform-suggest', params),
    transformApply: (params) => post('/api/prepare/transform-apply', params),
    /* ④ Points atypiques (Chen-Liu) */
    outliersDetect: (params) => post('/api/prepare/outliers-detect', params),
    outliersTreat: (params) => post('/api/prepare/outliers-treat', params),
    /* ⑤ Ruptures (candidates) */
    breaksCandidates: (params) => post('/api/prepare/breaks-candidates', params),
    breaksChow: (params) => post('/api/prepare/breaks-chow', params),
    breaksSupF: (params) => post('/api/prepare/breaks-supF', params),
    breaksBaiPerron: (params) => post('/api/prepare/breaks-bairperron', params),
    breaksDecide: (params) => post('/api/prepare/breaks-decide', params),
    /* Lecture TRANSVERSALE : les dates de rupture partagees par plusieurs series. */
    commonBreaks: (params) => post('/api/prepare/common-breaks', params),
    /* ⑥ Effets de calendrier (optionnel) + finalisation */
    calendarEffectsDetect: (params) => post('/api/prepare/calendar-effects-detect', params),
    calendarEffectsApply: (params) => post('/api/prepare/calendar-effects-apply', params),
    finish: (sid) => post('/api/prepare/finish', { sid }),
  },

  /* Stationnarisation (P4 · VERSION 2) : sous-parcours de 6 volets, travaillant
     sur la VERSION PRÉPARÉE FIGÉE (P3). Tranche la nature de la série (TS/DS/
     stationnaire), la saisonnalité (déterministe/stochastique) et le verdict des
     ruptures candidates ; révèle enfin les moments. Écrit context.stationarity. */
  stationarity: {
    /* Résolution des volets ①→⑤ par série (pastilles + activation « Continuer »). */
    status: (sid) => post('/api/stationarity/status', { sid }),
    /* ① Forme de tendance (confirm_degree pour persister le choix) */
    trendFit: (params) => post('/api/stationarity/trend-fit', params),
    /* ② Nature de la saisonnalité (confirm_nature pour persister) */
    seasonalityDiagnose: (params) => post('/api/stationarity/seasonality-diagnose', params),
    /* ③ Racine unitaire (stratégie séquentielle) + verdict des ruptures */
    sequentialAdf: (params) => post('/api/stationarity/sequential-adf', params),
    resolveBreakVerdicts: (params) => post('/api/stationarity/resolve-break-verdicts', params),
    /* ④ Mise en stationnarité (plan surchargeable) */
    transform: (params) => post('/api/stationarity/transform', params),
    /* ⑤ Validation croisée (ADF + KPSS + PP) */
    finalTests: (params) => post('/api/stationarity/final-tests', params),
    /* ⑥ Moments (refuse si non stationnaire) + identification ARMA */
    revealMoments: (params) => post('/api/stationarity/reveal-moments', params),
    acfPacfIdentification: (params) => post('/api/stationarity/acf-pacf-identification', params),
    /* Décision « assumé stationnaire » + finalisation (déverrouille la Modélisation) */
    assumeStationary: (params) => post('/api/stationarity/assume-stationary', params),
    /* Carte de decision du SYSTEME : ce que les ordres d'integration autorisent. */
    systemSummary: (params) => post('/api/stationarity/system-summary', params),
    finish: (sid) => post('/api/stationarity/finish', { sid }),
  },

  /* Modélisation économétrique (P5 · TS-060) : navbar de 5 modules (lissage ·
     univarié · multivarié · volatilité · avancé). Un REGISTRE de modèles + un
     moteur de RECOMMANDATION lisant le contexte matérialisent « l'analyse guide
     le modèle ». Estimation SUR LE TRAIN uniquement ; validation des hypothèses
     par diagnostics des résidus (aucune métrique de test à cette étape). */
  econometrics: {
    /* Registre (métadonnée + disponibilité des moteurs), groupé par module. */
    registry: () => get('/api/econometrics/registry'),
    /* Modèles recommandés (ordonnés, raisons FR, pré-remplissage) pour la session. */
    recommendations: (sid) => get(`/api/econometrics/recommendations/${sid}`),
    /* Indicatrices (xreg candidates) d'une série : {sid, series} */
    indicators: (sid, series) => post('/api/econometrics/indicators', { sid, series: [series] }),
    /* Pré-tests selon le modèle (ARCH-LM, retard VAR, Johansen, bornes) :
       {sid, model_id, series[]} */
    pretests: (params) => post('/api/econometrics/pretests', params),
    /* Estimation : {sid, model_id, series[], params, include_dummies[], theme,
       width_in, height_in} → run_id + coefficients + critères + graphiques. */
    train: (params) => post('/api/econometrics/train', params),
    /* Diagnostics des résidus d'un run : {sid, run_id, theme, width_in, height_in} */
    diagnostics: (params) => post('/api/econometrics/diagnostics', params),
    /* Liste des runs estimés dans la session (panneau latéral). */
    runs: (sid) => post('/api/econometrics/runs', { sid }),
  },

  /* Machine Learning (P6 · TS-070) : « un modèle algorithmique fait-il mieux ? »
     Page à 4 blocs (features · choix du modèle · validation glissante ·
     résultats). Validation à ORIGINE GLISSANTE uniquement (jamais de K-fold
     aléatoire) ; baselines naïve/naïve saisonnière systématiques ; aucune
     métrique de test ici (réservée à l'étape 7, qui lira aussi ces runs —
     context.models est partagé avec l'économétrie). */
  ml: {
    /* Registre (4 modèles : xgboost, lightgbm, random_forest, lstm) + 3 préréglages chacun. */
    registry: () => get('/api/ml/registry'),
    /* Fabrique de features : {sid, series, config} → aperçu + explications FR. */
    features: (params) => post('/api/ml/features', params),
    /* Entraînement : {sid, model_id, series, config, preset?, params?, cv:{initial,horizon,step},
       theme, width_in, height_in} → run_id + métriques (modèle vs baselines) + graphiques. */
    train: (params) => post('/api/ml/train', params),
    /* Diagnostics de la validation glissante d'un run : {sid, run_id, theme, width_in, height_in} */
    diagnostics: (params) => post('/api/ml/diagnostics', params),
    /* Liste des runs (partagée avec l'économétrie). */
    runs: (sid) => post('/api/ml/runs', { sid }),
  },

  /* Prévision & Comparaison (P7 · TS-080) : « Puis-je faire confiance à ces
     modèles, et que va-t-il probablement se passer ? » Trois actions :
     - evaluate-test : ACTION IRRÉVERSIBLE — évalue les runs sur le jeu de test
       réservé à l'import (inversion des transformations vers l'échelle
       d'origine), fige les runs, calcule RMSE/MAE/MAPE/SMAPE/Theil, les
       baselines naïves, Diebold-Mariano par paires, un classement, un
       graphique, et écrit une ligne d'historique léger ;
     - future : prévision AU-DELÀ de l'échantillon (intervalles 80/95 %,
       éventail, table exportable, panneau volatilité pour GARCH, scénario
       optionnel VAR/VECM/ARDL) ;
     - improve-hints : recommandations FR par règles une fois le classement
       disponible. */
  forecast: {
    /* {sid, run_ids[], metric?, theme, width_in, height_in} — irréversible. */
    evaluateTest: (params) => post('/api/forecast/evaluate-test', params),
    /* {sid, run_id, h, level?, scenario?, theme, width_in, height_in} */
    future: (params) => post('/api/forecast/future', params),
    /* {sid} — recommandations recalculées depuis l'évaluation. */
    improveHints: (sid) => post('/api/forecast/improve-hints', { sid }),
  },

  /* Analyse dynamique (P8 · TS-090) : « Comment les variables interagissent-
     elles ? » Tous les calculs partent d'un run VAR/VECM de l'étape 5 ; un VECM
     est converti en représentation VAR (signalé dans la réponse). Le paramètre
     `order[]` change l'ORDRE DE CHOLESKY, ce qui ré-estime le modèle : c'est une
     hypothèse d'identification, pas un réglage d'affichage. */
  dynamics: {
    /* {sid} → runs VAR/VECM éligibles (+ séries et libellés) ou raison FR du
       verrouillage. À appeler avant tout calcul. */
    status: (sid) => post('/api/dynamics/status', { sid }),
    /* {sid, run_id, impulse?, response?, n_ahead?, ortho?, cumulative?, runs?,
       order?, theme, width_in, height_in} */
    irf: (params) => post('/api/dynamics/irf', params),
    /* {sid, run_id, n_ahead?, order?, theme, width_in, height_in} */
    fevd: (params) => post('/api/dynamics/fevd', params),
    /* {sid, run_id, cause, effect, order?} → TestCard d'une paire. */
    granger: (params) => post('/api/dynamics/granger', params),
    /* {sid, run_id, order?} → tableau croisé complet. */
    grangerAll: (params) => post('/api/dynamics/granger-all', params),
    /* {sid, run_id, shocks:[{variable, date_future, size, unit}], h, order?,
       theme, width_in, height_in} */
    scenario: (params) => post('/api/dynamics/scenario', params),
    /* {sid} → synthèse structurée relue du contexte (aucun recalcul). */
    interpretationScaffold: (sid) => get(`/api/dynamics/interpretation-scaffold/${sid}`),
  },

  /* Rapport (P9 · TS-100) : « Comment restituer honnêtement ce que j'ai
     trouvé ? » Le document est DÉRIVÉ de la mémoire d'analyse — rien n'y est
     recalculé, et une étape non parcourue est signalée comme non couverte
     plutôt que comblée. La section « Limites » est produite par des règles qui
     lisent le contexte (hypothèses violées, test non ouvert, échantillon
     court…). */
  report: {
    /* {sid} → sommaire, complétude par section, formats disponibles. Ne rend
       aucune figure : cet appel pilote l'UI et reste instantané. */
    preview: (sid) => get(`/api/report/preview/${sid}`),
    /* {sid, format:"html"|"docx"|"pdf", sections?:[ids], title?, author?}
       → {token, filename, size_bytes} — la génération peut prendre du temps
       (les figures sont rendues à cet instant, en thème clair). */
    build: (params) => post('/api/report/build', params),
    /* Octets du fichier généré (Blob) — voir getBlob() pour l'auth. */
    download: (sid, token) => getBlob(`/api/report/download/${token}?sid=${encodeURIComponent(sid)}`),
  },

  /* Assistant IA (P10 · TS-110). Trois fonctions distinctes :
     - `questions` + `answer` : l'UTILISATEUR interroge l'assistant, via une
       banque de questions pré-rédigées dont chacune porte un prédicat sur la
       mémoire d'analyse (elle n'apparaît que si elle a du sens ici) et une fiche
       méthodologique sourcée. La réponse a TROIS couches : les faits de
       l'analyse, la fiche, puis une rédaction qui applique la seconde aux
       premiers. Les deux premières ne dépendent d'aucun service externe : sans
       clé, `answer` répond quand même et le signale.
     - `socratic` : l'ASSISTANT interroge l'utilisateur (questions de fin
       d'étape). Dépend réellement du modèle → 503 honnête sans clé.
     - `interpret` : explication d'un résultat déjà calculé et déjà affiché.
     La clé d'API reste côté backend (TS-001 §11). Aucun appel n'est automatique. */
  ai: {
    /* → {available, provider, model, reason_fr, bank_available, n_questions} */
    status: () => get('/api/ai/status'),
    /* {sid, step?} → questions applicables, libellés remplis des vraies valeurs */
    questions: (sid, step) =>
      get(`/api/ai/questions/${sid}${step ? `?step=${encodeURIComponent(step)}` : ''}`),
    /* {sid, question_id, use_llm?} → {facts, note_fr, sources_fr, answer_fr, llm_used} */
    answer: (params) => post('/api/ai/answer', params),
    /* {sid, question, step?} → {facts, answer_fr} — question LIBRE ; 503 sans clé */
    ask: (params) => post('/api/ai/ask', params),
    /* {sid, step} → {questions:[...]} ou 503 + message_fr */
    socratic: (sid, step) => post('/api/ai/socratic', { sid, step }),
    /* {sid, target:{kind, id}, facts?} → {text_fr} ; kind ∈ test|model_run|irf|fevd|comparison */
    interpret: (params) => post('/api/ai/interpret', params),
  },
}

export default api
