# ISSEA Time Series Studio

Plateforme pédagogique **guidée** d'analyse et de prévision de séries temporelles, développée pour l'ISSEA (Institut Sous-Régional de Statistique et d'Économie Appliquée). Application sœur d'ISSEA Data Management (modulaire), mais bâtie sur une philosophie opposée : ici, l'analyse suit un **parcours ordonné en 9 étapes**, où chaque étape s'appuie sur les conclusions des précédentes.

**Le parcours est complet : les 9 étapes (P0 → P10) sont livrées et vérifiées.**

## Présentation

Le credo du projet, hérité de l'enseignement de l'économétrie des séries temporelles : *« tous les modèles sont faux »* — l'essentiel de l'information se gagne dans l'analyse descriptive, avant tout modèle. Le logiciel ne se contente donc pas de produire des prévisions : il **explique, justifie, questionne et enseigne** la démarche à chaque étape (résumé automatique, justification méthodologique, questions socratiques et banque de questions générées par un assistant IA, rapport final qui retrace aussi les limites de l'analyse).

Ce n'est **pas un wizard bloquant** : à l'intérieur d'une étape, l'utilisateur reste libre ; c'est la *séquence des étapes* qui est guidée, parce que la méthodologie l'exige. Une étape se déverrouille quand ses prérequis amont sont remplis, et modifier une étape amont invalide en cascade les étapes aval.

> Documentation de référence : [`Prompts/TS-000_Product_Vision.md`](./Prompts/TS-000_Product_Vision.md) (vision produit) · [`Prompts/TS-002_Master_Plan.md`](./Prompts/TS-002_Master_Plan.md) (plan maître, **source de vérité de l'avancement**, à relire en début de session).

- **Frontend** : React 18 + Vite + Tailwind CSS + Framer Motion + Recharts — réutilise le design system d'ISSEA Data Management, adapté à l'ADN guidé (stepper vertical, états d'étapes, bandeau de contexte).
- **Backend** : **R** + **plumber** (API REST, port 8000, préfixe `/api`), choisi pour sa richesse en séries temporelles : `forecast`, `urca`, `tseries`, `strucchange`, `tsoutliers`, `imputeTS`, `uroot`, `vars`, `rugarch`, `MSwM`, `KFAS`, `xgboost`, `lightgbm`, `ranger`…
- **Graphiques** : **ggplot2** rendus côté backend en SVG, thème centralisé clair/sombre.
- **Rapport** : document dérivé de la mémoire d'analyse, sans recalcul — HTML natif autoporteur, Word (`officer`), PDF (impression headless d'Edge/Chrome). Aucune dépendance à pandoc/Quarto.
- **Assistant IA** : fournisseur compatible OpenAI (Groq par défaut), clé strictement côté backend. Banque de 40 questions pré-rédigées et sourcées + questions socratiques + interprétation de résultats déjà calculés.
- **Comptes** : SQLite (`RSQLite`) pour utilisateurs, avis, historique léger — pas de sauvegarde des analyses elles-mêmes (données de session en mémoire, TTL 4h).

## Le parcours (9 étapes)

| # | Étape | Route | Question scientifique | État |
|---|---|---|---|---|
| 1 | Importation | `/import` | Quelles données ? | ✅ |
| 2 | Exploration | `/explore` | Que raconte cette série ? | ✅ |
| 3 | Préparation | `/prepare` | Quels problèmes corriger ? | ✅ |
| 4 | Stationnarisation | `/stationarity` | Nature de la série, mise en conformité | ✅ |
| 5 | Modélisation économétrique | `/econometrics` | Quel modèle est adapté ? | ✅ |
| 6 | Machine Learning | `/ml` | Un modèle algorithmique fait-il mieux ? | ✅ |
| 7 | Prévision & Comparaison | `/forecast` | Confiance et futur probable | ✅ |
| 8 | Analyse dynamique | `/dynamics` | Interactions entre variables | ✅ |
| 9 | Rapport | `/report` | Restituer honnêtement | ✅ |

Pages hors parcours : Accueil vitrine (`/`), Connexion/Inscription, À propos (avec formulaire d'avis).

**Décisions transverses figées** (voir [Master Plan](./Prompts/TS-002_Master_Plan.md) pour le détail) :
- Jeu de test réservé **dès l'import** (découpage temporel, jamais aléatoire) et invisible jusqu'à l'étape 7, où l'évaluer est une action irréversible.
- Prévision et Comparaison **fusionnées** : comparaison honnête sur le test, AIC/BIC (train) en complément, test de Diebold-Mariano.
- Modélisation économétrique organisée en 5 modules : Lissage & tendance · Univarié stochastique · Multivarié · Volatilité (ARCH/GARCH/EGARCH/TGARCH) · Avancé (Markov-Switching, régression dynamique, espace-état).
- **Analysis Context** : mémoire centrale JSON qui retient métadonnées, anomalies, transformations, tests, décisions, évaluation et prévision — c'est elle qui pilote les recommandations de modèles, le rapport final et l'assistant IA (voir section dédiée ci-dessous).

## Démarrage rapide

### Backend R/plumber (port 8000)

```bash
cd backend
Rscript install_packages.R
Rscript ../run.R
```

Health check : http://localhost:8000/api/health

Pour activer l'assistant IA, définissez `TS_LLM_API_KEY` (et, au besoin, `TS_LLM_PROVIDER`/`TS_LLM_MODEL`) dans `backend/.env` — jamais dans le dépôt. Sans clé, l'application reste pleinement fonctionnelle : les questions socratiques et l'interprétation générée deviennent indisponibles avec un message honnête, mais la banque de questions continue de répondre avec les faits de l'analyse et sa fiche méthodologique.

### Frontend (port 5173)

```bash
npm install
cp .env.example .env              # personnalisable si le backend tourne ailleurs
npm run dev
```

Puis http://localhost:5173

### Build de production

```bash
npm run build                     # génère dist/
npm run preview                   # prévisualise sur :4173
```

## Architecture

```
issea-ts-studio/
├── backend/
│   ├── plumber.R                     # point d'entrée : monte les routeurs, CORS, auth filter
│   ├── install_packages.R
│   ├── R/
│   │   ├── session_store.R           # sessions mémoire (TTL 4h)
│   │   ├── serialization.R           # jsonlite + nettoyage NA/Inf
│   │   ├── context.R                 # Analysis Context : ctx_get/set/append/replace/invalidate_downstream
│   │   ├── gg_theme.R                # theme_issea() + palettes clair/sombre
│   │   ├── db.R                      # SQLite : users, reviews, historique
│   │   ├── auth.R                    # hachage, JWT, filtre plumber
│   │   ├── import_helpers.R                                # ✅ Importation
│   │   ├── explore_helpers.R / explore_plots.R              # ✅ Exploration — 6 volets
│   │   ├── prepare_helpers.R / prepare_plots.R               # ✅ Préparation — 6 volets, copie de travail
│   │   ├── stationarity_helpers.R / stationarity_plots.R      # ✅ Stationnarisation — 6 volets
│   │   ├── model_registry.R / recommend.R                     # ✅ Registre de modèles + moteur de recommandations
│   │   ├── econometrics_helpers.R / econometrics_plots.R      # ✅ Modélisation économétrique — 5 modules
│   │   ├── ml_registry.R / ml_helpers.R / ml_plots.R          # ✅ Machine Learning — features, rolling origin
│   │   ├── forecast_helpers.R / forecast_plots.R              # ✅ Prévision & Comparaison — inversion des transfos
│   │   ├── dynamics_helpers.R / dynamics_plots.R              # ✅ Analyse dynamique — IRF/FEVD/Granger/scénarios
│   │   ├── report_model.R                                     # ✅ Rapport — modèle dérivé du Context (aucun recalcul)
│   │   ├── report_render_html.R / _docx.R / _pdf.R            # ✅ Rapport — 3 rendus depuis le même modèle
│   │   ├── ai_client.R                                        # ✅ Assistant IA — client LLM (Groq/compatible OpenAI)
│   │   ├── ai_prompts.R                                       # ✅ Assistant IA — gabarits de prompts (3 fonctions)
│   │   ├── ai_question_bank.R / ai_bank_models.R / ai_bank_results.R  # ✅ Assistant IA — banque de 40 questions
│   │   ├── ai_helpers.R                                        # ✅ Assistant IA — résolution + réponse en 3 couches
│   │   └── routes/
│   │       ├── core.R                # santé, auth, avis, historique
│   │       ├── import.R              # ✅ /api/import
│   │       ├── explore.R             # ✅ /api/explore
│   │       ├── prepare.R             # ✅ /api/prepare
│   │       ├── stationarity.R        # ✅ /api/stationarity
│   │       ├── econometrics.R        # ✅ /api/econometrics
│   │       ├── ml.R                  # ✅ /api/ml
│   │       ├── forecast.R            # ✅ /api/forecast
│   │       ├── dynamics.R            # ✅ /api/dynamics
│   │       ├── report.R              # ✅ /api/report (preview, build, download)
│   │       └── ai.R                  # ✅ /api/ai (status, questions, answer, socratic, interpret)
│
├── src/
│   ├── main.jsx · App.jsx · index.css
│   ├── context/
│   │   ├── ThemeContext.jsx          # clair / sombre, persistance localStorage
│   │   ├── SessionContext.jsx        # session_id, auth
│   │   └── JourneyContext.jsx        # état des 9 étapes (verrouillée/disponible/en cours/terminée)
│   ├── lib/
│   │   ├── api.js                    # wrapper fetch par surface (une par étape, + report, + ai)
│   │   ├── journey.js                # règles de déverrouillage du parcours
│   │   ├── confidenceEllipse.js
│   │   └── seriesColors.js
│   ├── content/                      # textes ⓘ sourcés (Hyndman, Box-Jenkins, Chen & Liu, Bai-Perron, Sims, Granger…)
│   │   ├── exploreInfo.js · prepareInfo.js · stationarityInfo.js · econometricsInfo.js
│   │   └── mlInfo.js · forecastInfo.js · dynamicsInfo.js · reportInfo.js
│   ├── components/
│   │   ├── landing/                  # vitrine (Navbar, Hero, Modules, Stats, Features, CTA, Footer)
│   │   ├── shell/                    # AppLayout, AppTopbar, JourneyStepper (sidebar du parcours), PageShell
│   │   ├── shared/                   # ui.jsx, SubJourney.jsx, InfoPopover, TestCard (H0/H1/verdict, ⓘ✨ intégré),
│   │   │                             # StepSummary, ContextBanner, DataGrid, SvgFrame (injecteur SVG ggplot),
│   │   │                             # AiQuestionsCard (2 fonctions), AiAnswer (réponse en 3 couches),
│   │   │                             # AiInterpretButton (bouton ⓘ✨ d'interprétation, posé sur les TestCards)
│   │   ├── import/                   # ✅ composants de l'étape Importation
│   │   ├── explore/                  # ✅ 6 Volet*.jsx + composants (Gauge, SeriesOverviewCard…)
│   │   ├── prepare/                  # ✅ 6 Volet*.jsx (Structure, Manquants, Transformation, Atypiques, Ruptures, Finalisation)
│   │   ├── stationarity/             # ✅ 6 Volet*.jsx (Trend, Saisonnalité, RacineUnitaire, MiseEnStationnarite, Validation, SerieStationnaire)
│   │   ├── econometrics/             # ✅ ModulePanel (patron des 5 modules), ResultsSection, DiagnosticsSection, RunsPanel
│   │   ├── ml/                       # ✅ FeaturesPanel, ModelPicker, RollingOriginSchema, ResultsSection, DiagnosticsSection
│   │   ├── forecast/                 # ✅ EvaluateSection, LeaderboardSection (classement + Diebold-Mariano), FutureSection
│   │   ├── dynamics/                 # ✅ LocalToc, OrderEditor, IrfSection, FevdSection, GrangerSection, ScenarioSection, InterpretationSection
│   │   └── report/                   # ✅ PlanPanel (sommaire + complétude + inclure/exclure), FormatsPanel (HTML/Word/PDF)
│   └── pages/
│       ├── Home.jsx · Login.jsx · Register.jsx · About.jsx
│       └── journey/                  # ✅ les 9 pages du parcours (Import, Explore, Prepare, Stationarity,
│                                      #    Econometrics, MachineLearning, Forecast, Dynamics, Report)
```

## L'Analysis Context

Chaque session accumule une mémoire d'analyse JSON (`context.R`) qui retient, série par série :
métadonnées (fréquence, période, jeu de test réservé), anomalies (manquants, atypiques typés, ruptures avec dates et verdict), transformations appliquées (log, Box-Cox λ, différenciations d/D), nature diagnostiquée (TS/DS, ordre d'intégration, saisonnalité déterministe/stochastique), résultats des tests (ADF, KPSS, PP, HEGY, Zivot-Andrews…), modèles estimés (spécification, paramètres, AIC/BIC, statut des diagnostics), évaluation sur le test (classement, tests de Diebold-Mariano), prévision retenue, résultats de l'analyse dynamique, et décisions horodatées de l'utilisateur.

C'est cette mémoire — pas les modèles — qui organise le logiciel : elle pilote les recommandations de modèles en amont, la génération du rapport final (aucun chiffre n'y est recalculé), et les réponses de l'assistant IA (qui ne cite jamais un chiffre absent du Context). Une modification en amont **invalide en cascade** les sections qui en dépendent, jusqu'à l'évaluation et la prévision.

## Le rapport (étape 9)

Le rapport est **dérivé** de l'Analysis Context : un modèle unique (`report_model.R`) construit une représentation structurée du document, que trois rendus traduisent sans jamais recalculer un résultat :
- **HTML** natif, autoporteur (graphiques SVG intégrés) — format recommandé.
- **Word** (`officer`), graphiques rastérisés en haute résolution.
- **PDF**, obtenu en imprimant le HTML via un navigateur headless (Edge ou Chrome) — mise en page strictement identique au HTML.

Aucune dépendance à pandoc ou Quarto (indisponibles depuis le serveur, et de toute façon insuffisants pour intégrer du SVG dans un `.docx`). Chaque section porte un état de complétude — **couverte**, **partielle**, **non couverte**, ou **sans objet** (une analyse dynamique n'a pas de sens sur une série unique : ce n'est pas une lacune, et le rapport le dit). La section « Limites et honnêteté méthodologique » est générée automatiquement par des règles qui lisent le Context : test non ouvert, échantillon court, hypothèses de résidus violées, stationnarité assumée plutôt qu'établie, modèle estimé après l'ouverture du test, ruptures confirmées, valeurs imputées…

## L'assistant IA (étape 10)

L'assistant a trois fonctions, toutes facultatives et sans déclenchement automatique :

1. **Banque de questions pré-rédigées** — 40 questions sourcées (Box-Jenkins, Hyndman & Athanasopoulos, Enders, Lütkepohl, Perron, Granger, Sims…), réparties sur les 9 étapes. Chaque question porte un **prédicat** sur le Context : elle n'apparaît que si elle a du sens pour l'analyse en cours, et son libellé est rempli avec les vraies valeurs (« Pourquoi p = 0 et q = 1 pour ce modèle ? »). La réponse se construit en **trois couches** : ① les faits de l'analyse (déterministes, jamais générés) → ② une rédaction qui les applique à la fiche → ③ la fiche méthodologique elle-même, affichée en clair. **Cette fonction reste utilisable sans clé API** : seule la couche ② (rédaction) devient alors indisponible.
2. **Questions socratiques** de fin d'étape — l'assistant interroge l'utilisateur sur ses propres constats, pour préparer l'étape suivante.
3. **Interprétation d'un résultat déjà affiché** — un bouton ⓘ✨ (`AiInterpretButton`) posé sur les `TestCard` explique un test statistique (ce qu'il dit, ce qu'il ne dit pas, la prudence d'usage), à partir des mêmes valeurs que celles déjà visibles à l'écran. Le résultat calculé reste toujours affiché en premier et indépendamment du texte généré.

La clé d'API (Groq par défaut, tout fournisseur compatible OpenAI) **ne quitte jamais le backend** et n'apparaît dans aucune réponse ni message d'erreur.

## Garde-fous méthodologiques (non négociables)

1. Le jeu de test est réservé **dès l'import**, jamais aléatoire, invisible jusqu'à l'étape 7.
2. Comparaisons de modèles honnêtes **sur le test** (AIC/BIC train en complément, jamais seuls).
3. Validation ML par **rolling origin**, jamais de K-fold aléatoire sur série temporelle.
4. Les ruptures et atypiques détectés en amont sont **réinjectés** dans les tests de stationnarité et les modèles — une rupture ignorée fausse un test de racine unitaire.
5. **Aucune interprétation IA inventée** : le modèle de langue ne reçoit que des faits extraits du Context et ne peut donc citer aucun chiffre absent de ceux-ci ; sans clé configurée, l'état « indisponible » est affiché honnêtement plutôt que comblé.
6. Le rapport ne recalcule rien : chaque chiffre qu'il affiche provient d'un calcul déjà effectué et déjà validé au fil du parcours.

## Direction visuelle

Réutilise le design system d'ISSEA Data Management (thème clair inspiré Vercel, thème sombre inspiré Linear, accent bleu unique, Lucide pour les icônes), adapté à l'ADN guidé : stepper vertical (`JourneyStepper`), bandeau de contexte (`ContextBanner`), sous-parcours à volet unique (`SubJourney`) plutôt que navbar/onglets pour les étapes séquentielles — les onglets restent réservés aux vrais modules indépendants (ex. les 5 modules de la Modélisation économétrique). Les cartes générées par l'assistant IA sont visuellement distinctes (teinte d'accent, mention « Généré automatiquement ») et n'apparaissent jamais avant le résultat calculé qu'elles commentent.

## Documentation du projet

| Fichier | Contenu |
|---|---|
| `Prompts/TS-000_Product_Vision.md` | Vision produit, ADN guidé, Analysis Context, garde-fous |
| `Prompts/TS-001_Claude_Code_Rules.md` | Règles permanentes pour Claude Code (`CLAUDE.md`) |
| `Prompts/TS-002_Master_Plan.md` | **Plan maître à jour** : architecture, phases, journal des décisions — à relire en début de session |
| `Prompts/TS-010_Socle_Prompt.md` | Cahier des charges P0 |
| `Prompts/TS-020_Import_Prompt.md` | Cahier des charges P1 |
| `Prompts/TS-030_Exploration_Prompt.md` | Cahier des charges P2 (v2) |
| `Prompts/TS-040_Preparation_Prompt.md` | Cahier des charges P3 (v2) |
| `Prompts/TS-050_Stationnarisation_Prompt.md` | Cahier des charges P4 (v2) |
| `Prompts/TS-060_Modelisation_Econometrique_Prompt.md` | Cahier des charges P5 |
| `Prompts/TS-070_Machine_Learning_Prompt.md` | Cahier des charges P6 |
| `Prompts/TS-080_Prevision_Comparaison_Prompt.md` | Cahier des charges P7 |
| `Prompts/TS-090_Analyse_Dynamique_Prompt.md` | Cahier des charges P8 |
| `Prompts/TS-100_Rapports_Prompt.md` | Cahier des charges P9 |
| `Prompts/TS-110_Assistant_IA_Prompt.md` | Cahier des charges P10 |
