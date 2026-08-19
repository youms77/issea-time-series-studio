# ==============================================================================
# ISSEA Time Series Studio — Sérialisation JSON sûre
# ------------------------------------------------------------------------------
# to_json_safe() : NA/NaN/±Inf → null, dates ISO-8601, arrondi contrôlé.
# À utiliser par tous les endpoints qui renvoient des résultats numériques.
# ==============================================================================

#' Nettoie récursivement un objet R avant sérialisation.
#'  - numériques : NaN / ±Inf → NA (que jsonlite rend en null), arrondi à
#'    `digits` décimales ;
#'  - dates / heures : chaînes ISO-8601 ;
#'  - data.frames et listes : traitement récursif.
clean_for_json <- function(x, digits = 6) {
  if (is.data.frame(x)) {
    x[] <- lapply(x, clean_for_json, digits = digits)
    return(x)
  }
  if (is.list(x)) {
    return(lapply(x, clean_for_json, digits = digits))
  }
  if (inherits(x, "Date")) {
    return(format(x, "%Y-%m-%d"))
  }
  if (inherits(x, "POSIXt")) {
    return(format(x, "%Y-%m-%dT%H:%M:%S%z"))
  }
  if (is.numeric(x)) {
    x[is.nan(x) | is.infinite(x)] <- NA_real_
    return(round(x, digits))
  }
  x
}

#' Sérialise en JSON avec les conventions du projet.
to_json_safe <- function(x, digits = 6, auto_unbox = TRUE) {
  jsonlite::toJSON(
    clean_for_json(x, digits = digits),
    auto_unbox = auto_unbox,
    na = "null",
    null = "null",
    dataframe = "rows",
    POSIXt = "ISO8601",
    Date = "ISO8601"
  )
}
