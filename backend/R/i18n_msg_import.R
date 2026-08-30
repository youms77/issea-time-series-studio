# ==============================================================================
# ISSEA Time Series Studio — Catalogue i18n : module Import (T2)
# ------------------------------------------------------------------------------
# Complète MSG (backend/R/i18n.R). Couvre backend/R/import_helpers.R et
# backend/R/routes/import.R.
# ==============================================================================

MSG$import_no_file <- list(fr = "Aucun fichier reçu.", en = "No file received.")

MSG$import_file_too_large <- list(
  fr = "Le fichier dépasse la taille maximale autorisée (50 Mo).",
  en = "The file exceeds the maximum allowed size (50 MB)."
)

MSG$import_unrecognized_format <- list(
  fr = "Format non reconnu. Formats acceptés : CSV, Excel (.xlsx/.xls).",
  en = "Unrecognized format. Accepted formats: CSV, Excel (.xlsx/.xls)."
)

MSG$import_csv_read_failed <- list(
  fr = "Lecture du CSV impossible : %s",
  en = "Could not read the CSV file: %s"
)

MSG$import_excel_read_failed <- list(
  fr = "Lecture du fichier Excel impossible : %s",
  en = "Could not read the Excel file: %s"
)

MSG$import_session_expired <- list(
  fr = "Session introuvable ou expirée. Importez de nouveau votre fichier.",
  en = "Session not found or expired. Import your file again."
)

MSG$import_no_data <- list(
  fr = "Aucune donnée importée pour cette session.",
  en = "No data imported for this session."
)

MSG$import_select_id_period_cols <- list(
  fr = "Sélectionnez au moins une colonne d'identification et une colonne de période.",
  en = "Select at least one identifier column and one period column."
)

MSG$import_pivot_failed <- list(fr = "Pivot impossible : %s", en = "Pivot failed: %s")

MSG$import_invalid_date_col <- list(fr = "Colonne de date invalide.", en = "Invalid date column.")

MSG$import_select_series <- list(
  fr = "Sélectionnez au moins une série à analyser.",
  en = "Select at least one series to analyze."
)

MSG$import_series_cols_not_found <- list(
  fr = "Colonnes de série introuvables : %s",
  en = "Series columns not found: %s"
)

MSG$import_no_date_recognized <- list(
  fr = "Aucune date n'a pu être reconnue dans cette colonne.",
  en = "No date could be recognized in this column."
)

MSG$import_frequency_not_detected <- list(
  fr = "La fréquence n'a pas pu être détectée automatiquement : indiquez-la manuellement.",
  en = "The frequency could not be detected automatically: enter it manually."
)

MSG$import_configure_calendar_first <- list(
  fr = "Configurez d'abord le calendrier et les séries avant de réserver le jeu de test.",
  en = "Configure the calendar and series first before reserving the test set."
)

MSG$import_invalid_reserve_mode <- list(
  fr = "Mode de réservation invalide.",
  en = "Invalid reservation mode."
)

MSG$import_invalid_obs_count <- list(
  fr = "Indiquez un nombre d'observations valide.",
  en = "Enter a valid number of observations."
)

MSG$import_invalid_percent <- list(
  fr = "Indiquez un pourcentage valide (entre 0 et 100).",
  en = "Enter a valid percentage (between 0 and 100)."
)

MSG$import_test_set_too_large <- list(
  fr = "Le jeu de test ne peut pas couvrir (ou dépasser) toute la série : réduisez sa taille.",
  en = "The test set cannot cover (or exceed) the whole series: reduce its size."
)

# ---- import_helpers.R (stop()) ------------------------------------------------

MSG$import_csv_no_columns <- list(
  fr = paste0("le fichier n'a pas pu être découpé en colonnes. Séparateur retenu : ",
              "« %s », encodage : %s. Vérifiez que le fichier est bien un tableau ",
              "(une ligne d'en-tête, puis une ligne par période) et qu'il ne commence ",
              "pas par des lignes de commentaire."),
  en = paste0("the file could not be split into columns. Separator used: ",
              "“%s”, encoding: %s. Check that the file is really a table ",
              "(one header row, then one row per period) and that it does not start ",
              "with comment lines.")
)

MSG$import_csv_one_column <- list(
  fr = paste0("une seule colonne a été trouvée avec le séparateur « %s ». Le vrai ",
              "séparateur est probablement différent, ou le fichier commence par des ",
              "lignes de commentaire."),
  en = paste0("only one column was found with the separator “%s”. The actual ",
              "separator is probably different, or the file starts with comment lines.")
)

MSG$import_no_sheet_readable <- list(
  fr = "aucune feuille n'a pu être lue dans ce classeur.",
  en = "no sheet could be read in this workbook."
)

MSG$import_sheet_not_found <- list(
  fr = "feuille « %s » introuvable (feuilles disponibles : %s).",
  en = "sheet “%s” not found (available sheets: %s)."
)

MSG$import_id_cols_not_found <- list(
  fr = "colonnes d'identification introuvables : %s",
  en = "identifier columns not found: %s"
)

MSG$import_period_cols_not_found <- list(
  fr = "colonnes de période introuvables : %s",
  en = "period columns not found: %s"
)

MSG$import_select_period_col <- list(
  fr = "sélectionnez au moins une colonne de période.",
  en = "select at least one period column."
)

MSG$import_select_id_col <- list(
  fr = "sélectionnez au moins une colonne d'identification.",
  en = "select at least one identifier column."
)

MSG$import_no_usable_row <- list(
  fr = "aucune ligne exploitable après filtrage des colonnes d'identification.",
  en = "no usable row after filtering the identifier columns."
)

# ---- Journal des décisions (context.R / ctx_log_decision) --------------------
# NOTE : rendu dans la langue de la requête au moment de l'écriture (pas encore
# stocké dans les deux langues à la fois — refinement prévu au lot Rapport, T5,
# qui touche déjà context.R et les 3 rendus).

MSG$import_decision_pivot <- list(
  fr = "Pivot du format large vers le format long : %d série(s) identifiée(s) par %s.",
  en = "Pivot from wide to long format: %d series identified by %s."
)

MSG$import_decision_configured <- list(
  fr = "Import configuré : %d série(s), fréquence %s, %d observations (%s → %s).",
  en = "Import configured: %d series, %s frequency, %d observations (%s → %s)."
)

MSG$import_decision_test_reserved <- list(
  fr = "Jeu de test réservé : %d observation(s) (%s), à partir du %s.",
  en = "Test set reserved: %d observation(s) (%s), starting %s."
)

MSG$import_decision_test_none <- list(
  fr = "Aucun jeu de test réservé (choix explicite).",
  en = "No test set reserved (explicit choice)."
)

# ---- Jeux de démonstration ----------------------------------------------------
# Les libellés vivent ICI et non dans DEMO_DATASETS (import_helpers.R) : le
# catalogue est une constante évaluée au source(), donc avant toute requête ; un
# tr() à l'intérieur figerait la langue au démarrage du serveur.

MSG$import_demo_unknown <- list(
  fr = "Jeu de démonstration inconnu ou absent du serveur.",
  en = "Demo dataset unknown or missing on the server."
)
MSG$import_demo_read_failed <- list(
  fr = "Le jeu de démonstration n'a pas pu être lu sur le serveur.",
  en = "The demo dataset could not be read on the server."
)

MSG$import_demo_euro_label <- list(
  fr = "Politique monétaire en zone euro",
  en = "Euro area monetary policy"
)
MSG$import_demo_euro_desc <- list(
  fr = paste0("Cinq séries mensuelles de 2000 à 2025 : prix, taux Euribor 3 mois, production ",
              "industrielle, chômage et masse monétaire M3. Saisonnalité, racines unitaires, ",
              "cointégration et réponses aux impulsions : le parcours entier a de la matière."),
  en = paste0("Five monthly series from 2000 to 2025: prices, 3-month Euribor, industrial ",
              "production, unemployment and the M3 money stock. Seasonality, unit roots, ",
              "cointegration and impulse responses: the whole journey has something to work on.")
)

MSG$import_demo_air_label <- list(
  fr = "Trafic aérien (AirPassengers)",
  en = "Air traffic (AirPassengers)"
)
MSG$import_demo_air_desc <- list(
  fr = paste0("La série d'école : 144 mois de passagers aériens, tendance nette et saisonnalité ",
              "multiplicative. Une seule série, donc l'analyse dynamique reste hors de portée."),
  en = paste0("The textbook series: 144 months of airline passengers, a clear trend and ",
              "multiplicative seasonality. A single series, so the dynamic analysis stays out of reach.")
)

# ---- Avertissements de calendrier (calendar_warnings) --------------------------

MSG$import_boundary_start_month <- list(
  fr = "Première année incomplète (la série ne démarre pas en janvier).",
  en = "Incomplete first year (the series does not start in January)."
)
MSG$import_boundary_end_month <- list(
  fr = "Dernière année incomplète (la série ne se termine pas en décembre).",
  en = "Incomplete last year (the series does not end in December)."
)
MSG$import_boundary_start_quarter <- list(
  fr = "Première année incomplète (la série ne démarre pas au 1er trimestre).",
  en = "Incomplete first year (the series does not start in the 1st quarter)."
)
MSG$import_boundary_end_quarter <- list(
  fr = "Dernière année incomplète (la série ne se termine pas au 4e trimestre).",
  en = "Incomplete last year (the series does not end in the 4th quarter)."
)
MSG$import_series_fallback_label <- list(fr = "Série", en = "Series")
MSG$import_dataset_fallback_label <- list(fr = "Jeu de données", en = "Dataset")
