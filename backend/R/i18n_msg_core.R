# ==============================================================================
# ISSEA Time Series Studio — Catalogue i18n : messages transversaux (core)
# ------------------------------------------------------------------------------
# Complète MSG (backend/R/i18n.R). Un fichier i18n_msg_<module>.R par module
# ajouté au fil des lots (T1, T2, ...) ; celui-ci porte les messages qui ne
# sont propres à aucune étape du parcours (gestionnaire d'erreur global,
# authentification).
# ==============================================================================

MSG$internal_error <- list(
  fr = "Une erreur interne est survenue : %s",
  en = "An internal error occurred: %s"
)

MSG$auth_required <- list(
  fr = "Authentification requise. Connectez-vous pour continuer.",
  en = "Authentication required. Please sign in to continue."
)

MSG$auth_expired <- list(
  fr = "Session expirée ou jeton invalide. Reconnectez-vous.",
  en = "Session expired or invalid token. Please sign in again."
)

# ---- Invalidation en cascade (context.R) --------------------------------------
# Ces phrases remontent au frontend après une action qui périme l'aval du
# parcours : elles doivent suivre la langue de la requête qui a déclenché
# l'effacement.

MSG$ctx_inv_explore <- list(
  fr = "Exploration : diagnostics par série effacés",
  en = "Exploration: per-series diagnostics cleared"
)
MSG$ctx_inv_prepare <- list(
  fr = "Préparation : anomalies et transformations effacées",
  en = "Preparation: anomalies and transformations cleared"
)
MSG$ctx_inv_stationarity <- list(
  fr = "Stationnarisation : verdict et tests effacés",
  en = "Stationarization: verdict and tests cleared"
)
MSG$ctx_inv_models <- list(
  fr = "Modélisation : modèles estimés effacés",
  en = "Modelling: estimated models cleared"
)
MSG$ctx_inv_forecast <- list(
  fr = "Prévision : évaluation sur le test et prévision du futur effacées",
  en = "Forecasting: test-set evaluation and future forecast cleared"
)
MSG$ctx_inv_dynamics <- list(
  fr = "Analyse dynamique : réponses aux impulsions, décomposition de la variance, causalités et scénarios effacés",
  en = "Dynamic analysis: impulse responses, variance decomposition, causality tests and scenarios cleared"
)
MSG$ctx_inv_dataset <- list(
  fr = "Jeu de données : séries retenues et métadonnées de l'import précédent effacées",
  en = "Dataset: selected series and metadata from the previous import cleared"
)

# ---- Volets sans objet (journey_applicability) --------------------------------

MSG$ctx_na_seasonality <- list(
  fr = "Fréquence %s : une seule observation par an, donc aucun cycle intra-annuel à observer. La saisonnalité n'est pas indétectable ici, elle n'existe pas par construction.",
  en = "%s frequency: a single observation per year, so there is no within-year cycle to observe. Seasonality is not merely undetectable here, it does not exist by construction."
)
MSG$ctx_na_seasonal_unitroot <- list(
  fr = "%s Il n'y a donc pas de racine unitaire saisonnière à tester (HEGY suppose une fréquence infra-annuelle).",
  en = "%s There is therefore no seasonal unit root to test (HEGY assumes a within-year frequency)."
)
MSG$ctx_na_calendar <- list(
  fr = "Fréquence %s : les effets de calendrier (jours ouvrables, année bissextile) se mesurent à l'intérieur d'une année. Ils sont sans objet sur des données annuelles.",
  en = "%s frequency: calendar effects (trading days, leap years) are measured within a year. They are moot on annual data."
)
MSG$ctx_freq_annual <- list(
  fr = "annuelle",
  en = "annual"
)

MSG$core_session_expired <- list(
  fr = "Session introuvable ou expirée. Importez de nouvelles données.",
  en = "Session not found or expired. Import your data again."
)
MSG$core_session_expired_short <- list(
  fr = "Session introuvable ou expirée.",
  en = "Session not found or expired."
)
MSG$core_invalid_step <- list(
  fr = "Étape d'origine invalide.",
  en = "Invalid origin step."
)
MSG$core_demo_title <- list(fr = "Série de démonstration", en = "Demo series")
MSG$core_demo_subtitle <- list(
  fr = "Marche aléatoire + saisonnalité simulées",
  en = "Simulated random walk + seasonality"
)

# ---- Authentification (routes/core.R) -----------------------------------------

MSG$core_invalid_email <- list(fr = "Adresse e-mail invalide.", en = "Invalid email address.")
MSG$core_password_too_short <- list(
  fr = "Le mot de passe doit contenir au moins 8 caractères.",
  en = "The password must be at least 8 characters long."
)
MSG$core_email_taken <- list(
  fr = "Cette adresse e-mail est déjà utilisée.",
  en = "This email address is already in use."
)
MSG$core_login_failed <- list(fr = "E-mail ou mot de passe incorrect.", en = "Incorrect email or password.")

# ---- Avis (routes/core.R) ------------------------------------------------------

MSG$core_review_rating_range <- list(
  fr = "La note doit être comprise entre 1 et 5.",
  en = "The rating must be between 1 and 5."
)
MSG$core_review_comment_too_long <- list(
  fr = "Le commentaire ne doit pas dépasser 1000 caractères.",
  en = "The comment must not exceed 1000 characters."
)
MSG$core_review_rate_limited <- list(
  fr = "Un seul avis toutes les 5 minutes. Merci de patienter.",
  en = "Only one review every 5 minutes. Please wait."
)
MSG$core_anonymous <- list(fr = "Anonyme", en = "Anonymous")
