# ==============================================================================
# ISSEA Time Series Studio — Catalogue i18n : Assistant IA (P10 / T6)
# ------------------------------------------------------------------------------
# Complète MSG (backend/R/i18n.R). Couvre ai_client.R, ai_helpers.R,
# routes/ai.R (messages d'orchestration : disponibilité, quota, erreurs réseau).
# La banque de questions elle-même (ai_question_bank.R, ai_bank_models.R,
# ai_bank_results.R) porte ses propres champs note_en/sources_en, résolus par
# .aq_note_text()/.aq_sources_text() (ai_helpers.R) — pas ce catalogue.
# ==============================================================================

MSG$ai_unconfigured <- list(
  fr = "L'assistant IA n'est pas configuré sur ce serveur (aucune clé d'accès). Les faits de votre analyse et la fiche méthodologique restent affichés : seule la rédaction automatique est indisponible.",
  en = "The AI assistant is not configured on this server (no access key). The facts from your analysis and the methodological note remain displayed: only the automatic write-up is unavailable."
)
MSG$ai_no_network <- list(
  fr = "Le composant réseau nécessaire à l'assistant IA est absent du serveur.",
  en = "The network component required by the AI assistant is missing from the server."
)
MSG$ai_rate_limited <- list(
  fr = "Limite d'utilisation atteinte (%d demandes par heure et par session). Les faits et la fiche méthodologique restent consultables sans limite.",
  en = "Usage limit reached (%d requests per hour and per session). The facts and the methodological note remain available without limit."
)
MSG$ai_key_rejected <- list(
  fr = "L'assistant IA a refusé la clé d'accès du serveur. Les faits et la fiche méthodologique restent affichés.",
  en = "The AI assistant rejected the server's access key. The facts and the methodological note remain displayed."
)
MSG$ai_provider_saturated <- list(
  fr = "L'assistant IA est momentanément saturé (quota du fournisseur). Réessayez dans un instant : les faits et la fiche méthodologique restent affichés.",
  en = "The AI assistant is momentarily overloaded (provider quota). Try again shortly: the facts and the methodological note remain displayed."
)
MSG$ai_model_not_found <- list(
  fr = "Le modèle « %s » est introuvable chez ce fournisseur (retiré, renommé, ou identifiant erroné)%s. Corrigez LLM_MODEL dans backend/.env. Les faits et la fiche méthodologique restent affichés.",
  en = "The model “%s” could not be found with this provider (retired, renamed, or wrong id)%s. Fix LLM_MODEL in backend/.env. The facts and the methodological note remain displayed."
)
MSG$ai_provider_error <- list(
  fr = "L'assistant IA est indisponible pour le moment (erreur %d%s).",
  en = "The AI assistant is unavailable right now (error %d%s)."
)
MSG$ai_reasoning_exhausted <- list(
  fr = "L'assistant IA a épuisé son budget de jetons en raisonnement avant d'écrire sa réponse. Les faits et la fiche méthodologique restent affichés.",
  en = "The AI assistant used up its token budget on reasoning before writing its answer. The facts and the methodological note remain displayed."
)
MSG$ai_no_text <- list(
  fr = "L'assistant IA n'a renvoyé aucun texte.",
  en = "The AI assistant returned no text."
)
MSG$ai_unreachable <- list(
  fr = "L'assistant IA est injoignable (réseau ou délai dépassé). Les faits et la fiche méthodologique restent affichés.",
  en = "The AI assistant could not be reached (network issue or timeout). The facts and the methodological note remain displayed."
)
MSG$ai_unknown_question <- list(
  fr = "Question inconnue.",
  en = "Unknown question."
)
MSG$ai_not_applicable <- list(
  fr = "Cette question ne s'applique pas (encore) à votre analyse : les éléments sur lesquels elle porte n'ont pas été établis.",
  en = "This question does not (yet) apply to your analysis: the elements it concerns have not been established."
)
MSG$ai_no_question_asked <- list(
  fr = "Aucune question n'a été posée.",
  en = "No question was asked."
)

# ---- Libellés d'étape pour les prompts (ai_prompts.R) -------------------------
# Distincts de rp_step_* (T5) : forme grammaticale différente, insérée dans une
# phrase ("Étape du parcours : l'importation des données.").

MSG$aip_step_import <- list(fr = "l'importation des données", en = "data import")
MSG$aip_step_explore <- list(fr = "l'exploration", en = "exploration")
MSG$aip_step_prepare <- list(fr = "la préparation", en = "preparation")
MSG$aip_step_stationarity <- list(fr = "la stationnarisation", en = "stationarization")
MSG$aip_step_econometrics <- list(fr = "la modélisation économétrique", en = "econometric modelling")
MSG$aip_step_ml <- list(fr = "le machine learning", en = "machine learning")
MSG$aip_step_forecast <- list(fr = "la prévision et la comparaison", en = "forecasting and comparison")
MSG$aip_step_dynamics <- list(fr = "l'analyse dynamique", en = "dynamic analysis")
MSG$aip_step_report <- list(fr = "le rapport", en = "the report")

MSG$aip_kind_test <- list(fr = "un test statistique", en = "a statistical test")
MSG$aip_kind_model_run <- list(fr = "un modèle estimé", en = "an estimated model")
MSG$aip_kind_irf <- list(fr = "une réponse aux impulsions", en = "an impulse response")
MSG$aip_kind_fevd <- list(fr = "une décomposition de la variance", en = "a variance decomposition")
MSG$aip_kind_comparison <- list(fr = "une comparaison de modèles", en = "a model comparison")

# ---- Route /api/ai -------------------------------------------------------------

MSG$ai_session_expired <- list(
  fr = "Session introuvable ou expirée. Importez de nouveau vos données.",
  en = "Session not found or expired. Import your data again."
)
MSG$ai_no_question_requested <- list(
  fr = "Aucune question demandée.",
  en = "No question requested."
)
MSG$ai_write_question_first <- list(
  fr = "Écrivez d'abord votre question.",
  en = "Write your question first."
)
MSG$ai_temporarily_unavailable <- list(
  fr = "Assistant IA indisponible pour le moment.",
  en = "AI assistant temporarily unavailable."
)
MSG$ai_unknown_step <- list(
  fr = "Étape inconnue.",
  en = "Unknown step."
)
MSG$ai_unknown_result_kind <- list(
  fr = "Type de résultat inconnu.",
  en = "Unknown result type."
)
MSG$ai_result_not_found <- list(
  fr = "Ce résultat n'a pas été trouvé dans la mémoire d'analyse : il a peut-être expiré, ou n'a pas encore été calculé.",
  en = "This result was not found in the analysis memory: it may have expired, or may not have been computed yet."
)

# ---- Libellés de faits (routes/ai.R : .ai_target_facts) -----------------------

MSG$ai_f_model <- list(fr = "Modèle", en = "Model")
MSG$ai_f_spec <- list(fr = "Spécification", en = "Specification")
MSG$ai_f_series <- list(fr = "Série(s)", en = "Series")
MSG$ai_f_residual_diag <- list(fr = "Diagnostics des résidus", en = "Residual diagnostics")
MSG$ai_f_not_consulted <- list(fr = "non consultés", en = "not consulted")
MSG$ai_f_ranking_metric <- list(fr = "Métrique de classement", en = "Ranking metric")
MSG$ai_f_test_size <- list(fr = "Taille du test", en = "Test set size")
MSG$ai_f_n_obs <- list(fr = "%s observations", en = "%s observations")
MSG$ai_f_naive_ref <- list(fr = " (référence naïve)", en = " (naive benchmark)")
MSG$ai_f_shock_type <- list(fr = "Type de choc", en = "Shock type")
MSG$ai_f_id_order <- list(fr = "Ordre d'identification", en = "Identification order")
MSG$ai_f_sig_cross_resp <- list(fr = "Réponses croisées significatives", en = "Significant cross-responses")
MSG$ai_f_none <- list(fr = "aucune", en = "none")
MSG$ai_f_kept_response <- list(fr = "Réponse retenue", en = "Response kept")
MSG$ai_f_horizon <- list(fr = "Horizon", en = "Horizon")
MSG$ai_f_reading <- list(fr = "Lecture", en = "Reading")
