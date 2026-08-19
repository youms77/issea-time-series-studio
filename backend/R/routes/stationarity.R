# ==============================================================================
# ISSEA Time Series Studio — Endpoints Stationnarisation (P4 / TS-050 · V2)
# ------------------------------------------------------------------------------
# « Quelle est la nature de cette série ? » — travaille SUR LA VERSION PRÉPARÉE
# FIGÉE (clé de session « prepared », écrite au finish de P3). Sous-parcours de
# 6 volets, un seul à l'écran :
#   ① Forme de tendance → ② Nature de la saisonnalité → ③ Racine unitaire &
#   verdict des ruptures → ④ Mise en stationnarité → ⑤ Validation → ⑥ Moments +
#   ACF/PACF d'identification.
#
# Aides sourcées avant (globalement) : stationarity_helpers.R (.stat_guard,
# trend_fit, sequential_adf, final_tests…), stationarity_plots.R, explore_plots.R
# (plot_acf_pacf), explore_helpers.R (.exp_mode/.exp_dim/make_ts…), context.R
# (ctx_set/ctx_replace/ctx_log_decision), gg_theme.R.
# ==============================================================================

# ==============================================================================
# Statut de résolution (pastilles du sous-parcours + activation « Continuer »)
# ==============================================================================

#* Statut de résolution des volets ①→⑤ par série active.
#* @post /api/stationarity/status
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .stat_guard(body, res, need_series = FALSE); if (!is.null(g$err)) return(g$err)
  reso <- stationarity_resolution(g$sid, g$sp)
  clean_for_json(list(
    all_resolved = reso$all_resolved,
    # Condition RÉELLE de `finish` (verdict stationnaire, ou assumé), distincte de
    # `all_resolved` qui se contente d'un verdict quelconque : c'est elle que le
    # bouton de finalisation doit lire, sinon il autorise un clic voué au 400.
    ready_to_finish = reso$ready_to_finish,
    per_series = reso$per_series,
    series = lapply(names(g$sp$values), function(s) list(name = s, label = sp_label(g$sp, s)))))
}

# ==============================================================================
# VOLET ① — Forme de la tendance
# ==============================================================================

#* Ajuste les tendances polynomiales (linéaire/quadratique/cubique) par MCO sur la
#* série préparée ; propose la meilleure (AIC). Si `confirm_degree` est fourni,
#* écrit context.stationarity[series].trend_form (choix de l'utilisateur).
#* @post /api/stationarity/trend-fit
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .stat_guard(body, res); if (!is.null(g$err)) return(g$err)
  sp <- g$sp; sid <- g$sid; s <- g$series
  mode <- .exp_mode(body$theme)
  w <- .exp_dim(body$width_in, 8); h <- .exp_dim(body$height_in, 4.4)

  # Une transformation stabilisatrice appliquée en Préparation rend les formes
  # exponentielle et logarithmique redondantes (elles y deviennent des droites) :
  # trend_fit ne les propose alors pas, et le dit.
  applied <- sp$transform[[s]]$method %||% "none"
  transform_applied <- !identical(applied, "none") && !is.null(applied)
  tf <- trend_fit(sp, s, transform_applied = transform_applied)

  # Graphique : série (gris) + 3 ajustements superposés.
  df_series <- data.frame(date = sp$dates, value = sp_vector(sp, s), stringsAsFactors = FALSE)
  df_fits <- do.call(rbind, lapply(tf$candidates, function(c)
    data.frame(date = sp$dates, value = c$fitted, forme = c$form_fr, stringsAsFactors = FALSE)))
  df_fits$forme <- factor(df_fits$forme, levels = vapply(tf$candidates, function(c) c$form_fr, character(1)))
  svg <- gg_render(plot_trend_fits(df_series, df_fits, mode), w, h, mode = mode)

  confirmed <- NULL
  cd <- suppressWarnings(as.integer(body$confirm_degree %||% NA))
  # Les degrés 4 et 5 désignent les formes exponentielle et logarithmique : on
  # retrouve la candidate par son `degree`, et non par sa position dans la liste.
  idx <- if (!is.na(cd)) which(vapply(tf$candidates, function(c) c$degree, integer(1)) == cd) else integer(0)
  if (length(idx) == 1L) {
    form_fr <- tf$candidates[[idx]]$form_fr
    ctx_set(sid, c("stationarity", s, "trend_form"),
            list(degree = cd, form_fr = form_fr,
                 source = if (cd == tf$recommended_degree) "recommandé" else "choix utilisateur"))
    ctx_log_decision(sid, "stationarity",
      sprintf("Forme de tendance (série « %s ») : %s (degré %d).", sp_label(sp, s), form_fr, cd))
    confirmed <- list(degree = cd, form_fr = form_fr)
  }

  out <- list(available = TRUE, series = s, label = sp_label(sp, s),
    candidates = tf$candidates, recommended_degree = tf$recommended_degree,
    recommended_fr = tf$recommended_fr,
    extra_forms_available = tf$extra_forms_available,
    svg = svg, width = w, height = h,
    verdict_fr = sprintf("Meilleur AIC : forme %s.", tolower(tf$recommended_fr)))
  # Clés OMISES quand vides : un NULL R devient `{}` côté JSON, qui est truthy
  # et casse le rendu React (leçon P3, revue de finition).
  if (!is.null(confirmed)) out$confirmed <- confirmed
  if (!is.null(tf$excluded_fr)) out$excluded_fr <- tf$excluded_fr
  clean_for_json(out)
}

# ==============================================================================
# VOLET ② — Nature de la saisonnalité (déterministe / stochastique)
# ==============================================================================

#* Diagnostic déterministe vs stochastique : rappel de l'exploration (KW, nature),
#* ACF saisonnière, test HEGY (uroot ; repli OCSB), nsdiffs → D suggéré. Si
#* `confirm_nature` est fourni, écrit seasonality_nature_temporal.
#* @post /api/stationarity/seasonality-diagnose
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .stat_guard(body, res); if (!is.null(g$err)) return(g$err)
  sp <- g$sp; sid <- g$sid; s <- g$series
  mode <- .exp_mode(body$theme)
  w <- .exp_dim(body$width_in, 8); h <- .exp_dim(body$height_in, 3.4)

  ctx <- ctx_get(sid)
  se <- ctx$exploration[[s]]$seasonality_exists
  exists_seas <- isTRUE(se$value)

  # Deux causes bien distinctes, qui étaient confondues dans un seul message :
  # une fréquence infra-annuelle sans saisonnalité DÉTECTÉE, et une fréquence qui
  # n'en permet aucune. Dire « aucune saisonnalité détectée à l'exploration » sur
  # une série annuelle est faux : la question n'y a jamais été posée.
  if (sp$period < 2L) {
    return(clean_for_json(list(available = TRUE, skip = TRUE, reason = "frequency",
      series = s, label = sp_label(sp, s),
      message_fr = paste0(
        "Fréquence annuelle : une seule observation par an, donc aucun cycle ",
        "intra-annuel. Il n'y a pas de racine unitaire saisonnière à tester ",
        "(le test HEGY suppose une fréquence infra-annuelle). Ce volet est sans ",
        "objet par construction, et non faute de résultat."))))
  }
  if (!exists_seas) {
    return(clean_for_json(list(available = TRUE, skip = TRUE, reason = "no_seasonality",
      series = s, label = sp_label(sp, s),
      message_fr = paste0(
        "Aucune saisonnalité détectée à l'exploration : ce volet est sans objet ",
        "pour cette série."))))
  }

  # Rappel exploration (aucun recalcul).
  nat <- ctx$exploration[[s]]$seasonality_nature
  reminder <- list(
    kw_p_value = se$p_value %||% NA_real_,
    nature_add_mult = nat$nature %||% NA_character_)

  v <- sp_vector(sp, s)
  sac <- seasonal_acf(v, sp$period)
  x_ts <- sp_ts(v, sp)
  hegy <- hegy_diagnose(x_ts, sp$period)
  D_suggest <- suggest_nsdiffs(x_ts)

  # Synthèse. HEGY fait AUTORITÉ quand il est disponible (c'est LE test qui
  # tranche déterministe/stochastique) ; ACF lente et nsdiffs ne sont que des
  # appuis descriptifs — une saisonnalité déterministe forte produit elle aussi
  # une ACF lente, donc on ne s'y fie pas pour décider. Repli OCSB/nsdiffs
  # seulement si HEGY n'a pas pu tourner.
  stochastic <- if (isTRUE(hegy$available)) isTRUE(hegy$seasonal_unit_root)
                else (isTRUE(hegy$seasonal_unit_root) || (is.finite(D_suggest) && D_suggest >= 1))
  nature_temporal <- if (stochastic) "stochastique" else "déterministe"
  hegy_clause <- if (isTRUE(hegy$available))
    sprintf("le test HEGY %s la racine unitaire saisonnière (p = %s)",
            if (stochastic) "ne rejette pas" else "rejette", fmt_p_fr(hegy$p_seasonal))
  else sprintf("le test OCSB (repli, HEGY indisponible) %s une différenciation saisonnière",
               if (stochastic) "suggère" else "ne suggère pas")
  # CE QUE L'ACF SAISONNIÈRE DIT, ET CE QU'ELLE NE DIT PAS.
  # Mesuré sur 60 séries simulées de 180 points, ACF prise après différenciation :
  #     saison déterministe pure     r(12) = 0,65   r(24) = 0,61
  #     saison stochastique (racine) r(12) = 0,85   r(24) = 0,72
  #     aucune saison                r(12) = -0,01  r(24) = -0,00
  # Les seuils du code (0,40 et 0,25) séparent donc « il y a une saison » de « il
  # n'y en a pas » — et RIEN de plus : `slow_decay` valait TRUE dans 100 % des cas
  # pour les DEUX natures. Une ACF persistante n'est pas un argument en faveur du
  # caractère stochastique, et la présenter comme un second indice qui confirme
  # HEGY (« … et l'ACF reste forte ») laissait croire à deux preuves là où il n'y
  # en a qu'une. Elle est donc rapportée pour ce qu'elle est : la confirmation que
  # le motif saisonnier existe bel et bien.
  acf_clause <- if (isTRUE(sac$slow_decay))
    "l'autocorrélation confirme par ailleurs qu'un motif saisonnier subsiste après retrait de la tendance (sans pouvoir, elle, en dire la nature)"
  else "l'autocorrélation saisonnière décroît nettement une fois la tendance retirée"

  justification_fr <- if (stochastic)
    sprintf("Saisonnalité STOCHASTIQUE : %s ; %s. On la traitera par différenciation saisonnière (D = %s).",
            hegy_clause, acf_clause, if (is.finite(D_suggest)) D_suggest else 1L)
  else
    sprintf("Saisonnalité DÉTERMINISTE : %s ; %s. On la traitera par indicatrices de période, sans différenciation saisonnière (D = 0).",
            hegy_clause, acf_clause)

  # DÉSACCORD ENTRE DIAGNOSTICS : il est dit, pas masqué.
  # Le test formel garde le dernier mot (c'est lui qui est construit pour cette
  # question), mais annoncer un verdict net pendant qu'un graphique visible à
  # l'écran raconte l'inverse détruit la confiance et n'apprend rien. On nomme
  # donc la divergence, on explique laquelle des deux lectures est la plus
  # fragile, et on invite à la prudence.
  # UNE SEULE BRANCHE DE DÉSACCORD, et elle est informative.
  # La branche symétrique (HEGY dit « déterministe » pendant que l'ACF reste
  # élevée) a été RETIRÉE : mesuré, elle se déclenchait dans 100 % des cas où
  # HEGY tranchait correctement « déterministe », puisque `slow_decay` vaut
  # toujours TRUE dès qu'une saison existe. Elle annonçait donc une divergence
  # là où il n'y en avait aucune, et jetait un doute systématique sur un verdict
  # juste — alors que son propre texte expliquait que l'ACF ne sait pas trancher.
  # Un avertissement qui s'allume toujours ne renseigne sur rien.
  #
  # Le cas inverse, lui, reste un vrai signal : une ACF saisonnière qui décroît
  # nettement alors que HEGY ne rejette pas la racine saisonnière évoque un
  # manque de puissance sur échantillon court, et mérite d'être dit.
  disagreement_fr <- NULL
  if (isTRUE(hegy$available) && !isTRUE(sac$slow_decay) && stochastic) {
    disagreement_fr <- paste0(
      "Les deux lectures divergent. Le test HEGY ne rejette pas la racine unitaire ",
      "saisonnière, alors que l'autocorrélation saisonnière décroît nettement. Le test ",
      "manque parfois de puissance sur les séries courtes. Une différenciation saisonnière ",
      "reste le choix prudent, mais surveillez qu'elle ne sur-différencie pas la série ",
      "(autocorrélation d'ordre 1 fortement négative après traitement).")
  }

  # ACF saisonnière (graphique).
  df_acf <- data.frame(lag = as.integer(names(sac$acf_by_lag)),
                       value = as.numeric(sac$acf_by_lag), stringsAsFactors = FALSE)
  ci <- stats::qnorm(0.975) / sqrt(length(v))
  svg <- gg_render(plot_seasonal_acf(df_acf, ci, sac$lags, mode), w, h, mode = mode)

  confirmed <- NULL
  cn <- as.character(body$confirm_nature %||% "")[1]
  if (cn %in% c("déterministe", "stochastique")) {
    ctx_set(sid, c("stationarity", s, "seasonality_nature_temporal"),
            list(value = cn, D_suggest = if (is.finite(D_suggest)) D_suggest else NA_integer_))
    ctx_log_decision(sid, "stationarity",
      sprintf("Nature de la saisonnalité (série « %s ») : %s.", sp_label(sp, s), cn))
    confirmed <- list(value = cn)
  }

  out <- list(available = TRUE, skip = FALSE, series = s, label = sp_label(sp, s),
    reminder = reminder, hegy = hegy,
    seasonal_acf = list(lags = sac$lags, values = sac$values,
                        values_detrended = sac$values_detrended,
                        slow_decay = sac$slow_decay),
    nsdiffs_D = if (is.finite(D_suggest)) D_suggest else NA_integer_,
    proposed_nature = nature_temporal, justification_fr = justification_fr,
    svg = svg, width = w, height = h,
    h0_fr = "Racine unitaire à la fréquence saisonnière (saisonnalité stochastique).",
    h1_fr = "Saisonnalité stable (déterministe).")
  # Clés omises si vides (un NULL R devient `{}` en JSON, qui est truthy).
  if (!is.null(confirmed)) out$confirmed <- confirmed
  if (!is.null(disagreement_fr)) out$disagreement_fr <- disagreement_fr
  clean_for_json(out)
}

# ==============================================================================
# VOLET ③ — Racine unitaire (stratégie séquentielle) & verdict des ruptures
# ==============================================================================

#* Stratégie séquentielle ADF (Dolado-Jenkinson-Sosvilla-Rivero / Enders),
#* simplifiée. Écrit context.stationarity[series].unitroot.
#* @post /api/stationarity/sequential-adf
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .stat_guard(body, res); if (!is.null(g$err)) return(g$err)
  sp <- g$sp; sid <- g$sid; s <- g$series
  lags <- suppressWarnings(as.integer(body$lags %||% NA))

  criterion <- toupper(as.character(body$criterion %||% "AIC"))
  r <- sequential_adf(sp, s, lags = if (is.na(lags)) NULL else lags, criterion = criterion)

  ctx_set(sid, c("stationarity", s, "unitroot"),
          list(conclusion = r$conclusion, method_fr = r$method_fr,
               lags = r$lags, criterion = r$criterion, adf_rejects = r$adf_rejects))
  ctx_log_decision(sid, "stationarity",
    sprintf("Racine unitaire, série « %s » : %s (retards choisis par %s). %s",
            sp_label(sp, s), r$conclusion, r$criterion, r$note_fr))

  clean_for_json(list(available = TRUE, series = s, label = sp_label(sp, s),
    nodes = r$nodes, conclusion = r$conclusion, method_fr = r$method_fr,
    note_fr = r$note_fr, lags = r$lags, criterion = r$criterion))
}

#* Ferme la boucle « en attente » de P3 : Zivot-Andrews (rupture endogène) vs ADF
#* standard. Réécrit context.anomalies.breaks[].verdict (confirmée/écartée).
#* @post /api/stationarity/resolve-break-verdicts
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .stat_guard(body, res); if (!is.null(g$err)) return(g$err)
  sp <- g$sp; sid <- g$sid; s <- g$series

  ctx <- ctx_get(sid)
  brk <- ctx$anomalies$breaks %||% list()
  idx_pending <- which(vapply(brk, function(b)
    identical(b$series, s) && identical(b$decision, "conserver_candidat") &&
    identical(b$verdict, "en_attente"), logical(1)))

  if (length(idx_pending) == 0) {
    return(clean_for_json(list(available = TRUE, skip = TRUE, series = s, label = sp_label(sp, s),
      message_fr = "Aucune rupture candidate à trancher pour cette série.")))
  }

  # Conclusion de l'ADF standard (volet ③) : a-t-il rejeté la racine unitaire ?
  ur_ctx <- ctx$stationarity[[s]]$unitroot
  adf_rejects <- if (!is.null(ur_ctx$adf_rejects)) isTRUE(ur_ctx$adf_rejects)
                 else isTRUE(sequential_adf(sp, s)$adf_rejects)

  v <- sp_vector(sp, s)
  m_pending <- length(idx_pending)
  # Index calendaire d'une rupture (le champ k n'est pas stocké dans le contexte).
  k_of <- function(b) { k <- b$k; if (is.null(k) || is.na(k)) k <- match(as.Date(b$date), sp$dates)
                        if (is.null(k) || is.na(k)) NA_integer_ else as.integer(k) }

  multi <- NULL; za <- NULL; results <- list()

  # === Cas RUPTURES MULTIPLES (≥ 2 candidates) : ADF de Perron à ruptures fixées ===
  # + Monte-Carlo. Chaque rupture est confirmée SÉPARÉMENT par la significativité de
  # son indicatrice dans la MÊME régression de racine unitaire (« Chow » fait au bon
  # endroit), contre une loi nulle I(1)-sans-rupture simulée.
  if (m_pending >= 2L) {
    brk_input <- lapply(idx_pending, function(i) {
      b <- brk[[i]]; list(date = b$date, kind = b$kind %||% "level", k = k_of(b)) })
    mc_reps <- suppressWarnings(as.integer(body$mc_reps %||% NA))
    multi <- adf_breaks_fixed(v, sp, brk_input, B = if (is.na(mc_reps)) 999L else mc_reps)
  }

  if (!is.null(multi)) {
    pv_by_date <- stats::setNames(multi$per_break,
      vapply(multi$per_break, function(x) x$date %||% NA_character_, character(1)))
    for (i in idx_pending) {
      b <- brk[[i]]; pb <- pv_by_date[[b$date %||% ""]]
      if (is.null(pb)) {
        verdict <- "écartée"
        jf <- "Rupture non exploitable par le test à ruptures multiples (trop proche d'un bord ou colinéaire avec une autre) : écartée par prudence."
      } else if (isTRUE(pb$confirmed)) {
        verdict <- "confirmée"
        jf <- sprintf("Test de racine unitaire à %d ruptures fixées : l'indicatrice de cette rupture est significative (t = %.2f, p = %.3f contre la loi nulle I(1)-sans-rupture, %d tirages Monte-Carlo)%s. Rupture réelle, intégrée au détrendage.",
                      multi$n_breaks, pb$t_stat, pb$p_value, multi$mc_reps,
                      if (isTRUE(multi$reject_unit_root))
                        sprintf(" ; le test rejette par ailleurs la racine unitaire (t_α = %.2f < seuil 5%% = %.2f) : série TS à ruptures", multi$t_alpha, multi$cv5)
                      else "")
      } else {
        verdict <- "écartée"
        jf <- sprintf("Test de racine unitaire à %d ruptures fixées : l'indicatrice de cette rupture n'est pas significative (t = %.2f, p = %.3f). Elle ne « charge » pas plus qu'une trajectoire intégrée sans rupture ne le ferait à cette date (Nunes-Kuan-Newbold, 1995). Écartée.",
                      multi$n_breaks, pb$t_stat %||% NA_real_, pb$p_value %||% NA_real_)
      }
      brk[[i]]$verdict <- verdict; brk[[i]]$justification_fr <- jf
      brk[[i]]$resolved_at <- format(Sys.time(), "%Y-%m-%dT%H:%M:%S")
      results[[length(results) + 1L]] <- list(date = b$date, kind = b$kind %||% "level",
        verdict = verdict, justification_fr = jf)
      ctx_log_decision(sid, "stationarity",
        sprintf("Verdict de rupture multiple (série « %s », %s) : %s.", sp_label(sp, s), b$date %||% "?", verdict))
    }
  } else {
    # === Cas 1 rupture (ou repli si le test multi n'aboutit pas) : Zivot-Andrews ===
    # APPARIÉ : ZA ne localise qu'UNE rupture ; seule la candidate qui coïncide avec
    # sa date estimée peut être confirmée, les autres sont écartées nommément.
    za <- zivot_andrews(v, sp, model = "both")
    za_k <- if (!is.null(za)) za$break_index else NA_integer_
    tol <- max(as.integer(ceiling(0.05 * length(v))), as.integer(sp$period %||% 1L))
    for (i in idx_pending) {
      b <- brk[[i]]; bk <- k_of(b)
      is_za_break <- !is.null(za) && is.finite(za_k) && is.finite(bk) && abs(bk - za_k) <= tol
      if (is.null(za)) {
        verdict <- "écartée"
        jf <- "Le test de Zivot-Andrews n'a pas pu être estimé ; la rupture est écartée par prudence (aucune preuve qu'elle change la conclusion)."
      } else if (isTRUE(za$reject) && !adf_rejects && is_za_break) {
        verdict <- "confirmée"
        jf <- sprintf("Zivot-Andrews rejette la racine unitaire (stat = %.3f < seuil 5%% = %.3f) en datant LA rupture décisive au %s, qui coïncide avec cette candidate. Rupture réelle : série TS à rupture, non DS.",
                      za$stat, za$cv5, za$break_date %||% "n.d.")
      } else if (isTRUE(za$reject) && !adf_rejects && !is_za_break) {
        verdict <- "écartée"
        jf <- sprintf("Zivot-Andrews localise LA rupture décisive au %s, à l'écart de cette candidate : ce n'est pas elle qui expliquait l'apparente non-stationnarité. Écartée.",
                      za$break_date %||% "n.d.")
      } else if (adf_rejects) {
        verdict <- "écartée"
        jf <- sprintf("L'ADF standard rejetait déjà la racine unitaire : la rupture n'était pas nécessaire pour conclure à la stationnarité. Écartée (Zivot-Andrews stat = %.3f).", za$stat %||% NA_real_)
      } else {
        verdict <- "écartée"
        jf <- sprintf("Zivot-Andrews ne rejette pas non plus la racine unitaire (stat = %.3f ≥ seuil 5%% = %.3f) : la rupture n'apporte rien. Écartée : une série intégrée peut, par sa seule trajectoire, simuler des ruptures inexistantes (Nunes-Kuan-Newbold, 1995).",
                      za$stat, za$cv5)
      }
      brk[[i]]$verdict <- verdict; brk[[i]]$justification_fr <- jf
      brk[[i]]$resolved_at <- format(Sys.time(), "%Y-%m-%dT%H:%M:%S")
      results[[length(results) + 1L]] <- list(date = b$date, kind = b$kind %||% "level",
        verdict = verdict, justification_fr = jf)
      ctx_log_decision(sid, "stationarity",
        sprintf("Verdict de rupture (série « %s », %s) : %s.", sp_label(sp, s), b$date %||% "?", verdict))
    }
  }

  ctx_replace(sid, c("anomalies", "breaks"), brk)

  clean_for_json(list(available = TRUE, skip = FALSE, series = s, label = sp_label(sp, s),
    adf_standard_rejects = adf_rejects,
    method = if (!is.null(multi)) "adf_breaks_fixed" else "zivot_andrews",
    zivot_andrews = if (is.null(za)) NULL else list(stat = za$stat, cv5 = za$cv5,
      reject = za$reject, break_date = za$break_date),
    multi_break = if (is.null(multi)) NULL else list(
      t_alpha = multi$t_alpha, cv1 = multi$cv1, cv5 = multi$cv5, cv10 = multi$cv10,
      reject_unit_root = multi$reject_unit_root, n_breaks = multi$n_breaks,
      lags = multi$lags, mc_reps = multi$mc_reps, per_break = multi$per_break),
    results = results,
    verdict_fr = sprintf("%d rupture(s) tranchée(s) : %d confirmée(s), %d écartée(s).",
      length(results), sum(vapply(results, function(x) x$verdict == "confirmée", logical(1))),
      sum(vapply(results, function(x) x$verdict == "écartée", logical(1))))))
}

# ==============================================================================
# VOLET ④ — Mise en stationnarité (détrendage ou différenciation)
# ==============================================================================

#* Applique le plan de mise en stationnarité (dérivé du verdict, surchargeable) :
#* TS → détrendage MCO (+ indicatrices confirmées, dummies si déterministe) ;
#* DS → différenciation saisonnière D puis ordinaire d. Cache la série
#* stationnarisée, écrit context.stationarity[series].transform_plan.
#* @post /api/stationarity/transform
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .stat_guard(body, res); if (!is.null(g$err)) return(g$err)
  sp <- g$sp; sid <- g$sid; s <- g$series
  mode <- .exp_mode(body$theme)
  w <- .exp_dim(body$width_in, 8); h <- .exp_dim(body$height_in, 4.6)

  # REDESSIN à une autre largeur : on relit la série stationnarisée déjà en
  # cache et on retrace. Rejouer la transformation donnerait le même résultat
  # (elle repart toujours de la série préparée), mais journaliserait une
  # deuxième décision dans le contexte — d'où cette porte, avant toute écriture.
  if (isTRUE(body$replot)) {
    df <- stationarize_plot_df(sp, sid, s)
    if (is.null(df)) return(clean_for_json(list(ok = FALSE, replot = TRUE,
      message_fr = "Rien à redessiner : la mise en stationnarité n'a pas encore été appliquée.")))
    return(clean_for_json(list(available = TRUE, ok = TRUE, replot = TRUE, series = s,
      svg = gg_render(plot_stationarize_before_after(df, mode), w, h, mode = mode),
      width = w, height = h)))
  }

  ctx <- ctx_get(sid)
  row <- ctx$stationarity[[s]] %||% list()
  conclusion <- row$unitroot$conclusion %||% "DS"
  degree <- row$trend_form$degree %||% 1L
  seas_nat <- row$seasonality_nature_temporal$value %||% "déterministe"
  seas_exists <- isTRUE(ctx$exploration[[s]]$seasonality_exists$value)

  # Plan par défaut dérivé du verdict, surchargé par le corps de la requête.
  method <- as.character(body$method %||% (if (conclusion == "DS") "difference" else if (conclusion == "TS") "detrend" else "none"))[1]
  D_default <- if (seas_exists && identical(seas_nat, "stochastique"))
                 (row$seasonality_nature_temporal$D_suggest %||% 1L) else 0L
  if (is.na(D_default)) D_default <- 1L
  d_default <- if (method == "difference") 1L else 0L
  D <- suppressWarnings(as.integer(body$D %||% D_default)); if (is.na(D)) D <- D_default
  d <- suppressWarnings(as.integer(body$d %||% d_default)); if (is.na(d)) d <- d_default
  degree <- suppressWarnings(as.integer(body$degree %||% degree)); if (is.na(degree)) degree <- 1L
  use_dummies <- if (!is.null(body$seasonal_dummies)) isTRUE(body$seasonal_dummies)
                 else (seas_exists && identical(seas_nat, "déterministe"))

  before <- sp_vector(sp, s)
  breaks <- confirmed_break_indicators(sid, sp, s)

  if (method == "difference") {
    dr <- difference_series(before, sp$dates, sp$period, d = d, D = D)
    after <- dr$values; after_dates <- dr$dates
    plan <- list(method = "difference", d = d, D = D, degree = NA_integer_,
                 seasonal_dummies = FALSE,
                 included_breaks = list(), excluded_breaks = list())
    desc_fr <- sprintf("Différenciation : D = %d (saisonnière) puis d = %d (ordinaire).", D, d)
  } else if (method == "detrend") {
    det <- detrend_series(sp, s, degree, breaks = breaks, seasonal_dummies = use_dummies)
    after <- det$values; after_dates <- det$dates
    plan <- list(method = "detrend", d = 0L, D = 0L, degree = det$degree,
                 seasonal_dummies = det$seasonal_dummies,
                 included_breaks = det$included_breaks)
    desc_fr <- sprintf("Détrendage MCO (forme de degré %d)%s%s.", det$degree,
                       if (length(det$included_breaks) > 0) sprintf(", %d indicatrice(s) de rupture confirmée(s)", length(det$included_breaks)) else "",
                       if (det$seasonal_dummies) ", dummies saisonniers (saisonnalité déterministe)" else "")
  } else {
    after <- before - mean(before[is.finite(before)]); after_dates <- sp$dates
    plan <- list(method = "none", d = 0L, D = 0L, degree = NA_integer_,
                 seasonal_dummies = FALSE, included_breaks = list())
    desc_fr <- "Série déjà stationnaire : simple centrage (aucune différenciation ni détrendage)."
  }

  stationary_set(sid, s, list(values = after, dates = after_dates,
    method = plan$method, d = plan$d, D = plan$D, at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S")))

  ctx_set(sid, c("stationarity", s, "transform_plan"), plan)
  ctx_append(sid, "transformations", list(type = "stationarize", series = s,
    method = plan$method, d = plan$d, D = plan$D, degree = plan$degree,
    at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S")))
  ctx_log_decision(sid, "stationarity",
    sprintf("Mise en stationnarité (série « %s ») : %s", sp_label(sp, s), desc_fr))

  # Même constructeur que le redessin : le cache vient d'être écrit ci-dessus.
  svg <- gg_render(plot_stationarize_before_after(stationarize_plot_df(sp, sid, s), mode),
                   w, h, mode = mode)

  # Ruptures écartées (pour l'affichage en grisé).
  brk_all <- ctx$anomalies$breaks %||% list()
  excluded_breaks <- lapply(Filter(function(b) identical(b$series, s) &&
      identical(b$verdict, "écartée"), brk_all), function(b) list(date = b$date, kind = b$kind %||% "level"))

  clean_for_json(list(available = TRUE, ok = TRUE, series = s, label = sp_label(sp, s),
    method = plan$method, d = plan$d, D = plan$D, degree = plan$degree,
    included_breaks = plan$included_breaks %||% list(), excluded_breaks = excluded_breaks,
    n_before = length(before), n_after = length(after),
    svg = svg, width = w, height = h, verdict_fr = desc_fr))
}

# ==============================================================================
# VOLET ⑤ — Validation croisée (ADF + KPSS + Phillips-Perron)
# ==============================================================================

#* Batterie ADF/KPSS/PP sur la série STATIONNARISÉE (volet ④) + concordance.
#* Écrit context.stationarity[series].verdict et .integration_order.
#* @post /api/stationarity/final-tests
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .stat_guard(body, res); if (!is.null(g$err)) return(g$err)
  sp <- g$sp; sid <- g$sid; s <- g$series

  stat <- stationary_get(sid, s)
  if (is.null(stat)) {
    res$status <- 400
    return(list(error = TRUE, message_fr = "Appliquez d'abord la mise en stationnarité (volet ④) avant de valider."))
  }

  # Même critère de retards qu'au volet ③ : valider dans d'autres conditions que
  # celles qui ont rendu le verdict n'aurait pas de sens.
  crit <- ctx_get(sid)$stationarity[[s]]$unitroot$criterion %||% "AIC"
  ft <- final_tests(stat$values, criterion = crit)
  plan <- ctx_get(sid)$stationarity[[s]]$transform_plan %||% list(d = 0L, D = 0L)

  ctx_set(sid, c("stationarity", s, "verdict"), ft$verdict)
  ctx_set(sid, c("stationarity", s, "stationarity_kind"), ft$stationarity_kind)
  ctx_set(sid, c("stationarity", s, "integration_order"),
          list(d = plan$d %||% 0L, D = plan$D %||% 0L))

  verdict_fr <- switch(ft$verdict,
    stationnaire = "Les trois tests convergent : ADF et Phillips-Perron rejettent la racine unitaire, le KPSS de niveau ne rejette pas la stationnarité. La série est stationnaire de niveau, conclusion solide.",
    stationnaire_tendance = paste(
      "Les trois tests convergent, mais vers une stationnarité AUTOUR D'UNE TENDANCE :",
      "ADF et Phillips-Perron rejettent la racine unitaire, le KPSS de niveau rejette la",
      "stationnarité de niveau (il subsiste une tendance), et le KPSS de tendance ne la",
      "rejette pas. Il ne reste donc aucune racine unitaire, mais une tendance déterministe",
      "que la modélisation devra porter explicitement (terme de tendance), ou que le volet ④",
      "peut retirer par détrendage si vous préférez travailler sur une série centrée."),
    non_stationnaire = "Les tests indiquent une série encore non stationnaire : revenez au volet ③ (racine unitaire) pour ajuster le traitement.",
    "Verdicts partiellement contradictoires : prudence. Causes possibles : rupture résiduelle non traitée, choix des retards, ou échantillon trop court.")
  ctx_log_decision(sid, "stationarity",
    sprintf("Validation (série « %s ») : %s (d=%s, D=%s).", sp_label(sp, s), ft$verdict,
            plan$d %||% 0L, plan$D %||% 0L))

  clean_for_json(list(available = TRUE, series = s, label = sp_label(sp, s),
    tests = list(adf = ft$adf, pp = ft$pp, kpss_mu = ft$kpss_mu,
                 adf_trend = ft$adf_trend, pp_trend = ft$pp_trend, kpss_tau = ft$kpss_tau),
    verdict = ft$verdict, confirmed = ft$confirmed, contradictory = ft$contradictory,
    stationarity_kind = ft$stationarity_kind, rule_fr = ft$rule_fr,
    contradiction_fr = ft$contradiction_fr, lags = ft$lags,
    integration_order = list(d = plan$d %||% 0L, D = plan$D %||% 0L),
    transform_method = plan$method %||% NA_character_,
    verdict_fr = verdict_fr))
}

# ==============================================================================
# VOLET ⑥ — Série stationnarisée : moments & identification ARMA
# ==============================================================================

#* Révèle les moments (refuse si le verdict n'est pas « stationnaire »).
#* @post /api/stationarity/reveal-moments
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .stat_guard(body, res); if (!is.null(g$err)) return(g$err)
  sp <- g$sp; sid <- g$sid; s <- g$series

  row <- ctx_get(sid)$stationarity[[s]] %||% list()
  verdict <- row$verdict %||% NA_character_
  # REFUS PAR SÉRIE, et le message doit le dire. L'ancien texte (« validez d'abord
  # le volet ⑤ ») était faux dès que la validation AVAIT été lancée sans conclure,
  # et ne nommait pas la série : sur un jeu multivarié, il se lisait comme un
  # constat global alors qu'il ne parlait que de la série sélectionnée.
  if (!stat_is_stationary(row)) {
    res$status <- 400
    lbl <- sp_label(sp, s)
    return(clean_for_json(list(error = TRUE, refused = TRUE,
      series = s, label = lbl, verdict = verdict,
      message_fr = if (is.null(row$verdict))
        sprintf(paste0("La validation croisée n'a pas encore été lancée pour « %s » : ",
                       "revenez au volet ⑤ et lancez-la. Sur une série dont la stationnarité ",
                       "n'est pas établie, moyenne et variance dépendent du temps et n'estiment ",
                       "aucun paramètre stable."), lbl)
      else
        sprintf(paste0("Le verdict de « %s » est « %s » : la stationnarité n'est pas établie, ",
                       "les moments restent donc sans objet (sur une telle série, moyenne et ",
                       "variance dépendent du temps). Deux issues au volet ⑤ : ajuster la mise ",
                       "en stationnarité puis revalider, ou déclarer explicitement la série ",
                       "« assumée stationnaire »."), lbl, stat_verdict_fr(verdict)))))
  }

  stat <- stationary_get(sid, s)
  if (is.null(stat)) {
    res$status <- 400
    return(list(error = TRUE, message_fr = "Série stationnarisée introuvable : réappliquez le volet ④."))
  }
  m <- series_moments(stat$values)
  clean_for_json(list(available = TRUE, series = s, label = sp_label(sp, s), moments = m))
}

#* ACF/PACF sur la série STATIONNARISÉE + ordres (p, q) suggérés (Box-Jenkins).
#* @post /api/stationarity/acf-pacf-identification
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .stat_guard(body, res); if (!is.null(g$err)) return(g$err)
  sp <- g$sp; sid <- g$sid; s <- g$series
  mode <- .exp_mode(body$theme)
  w <- .exp_dim(body$width_in, 8); h <- .exp_dim(body$height_in, 3.4)

  stat <- stationary_get(sid, s)
  if (is.null(stat)) {
    res$status <- 400
    return(list(error = TRUE, message_fr = "Série stationnarisée introuvable : appliquez d'abord le volet ④."))
  }

  idf <- acf_pacf_identification(stat$values, period = sp$period)
  # DEUX corrélogrammes séparés, sans annotation incrustée : les ordres suggérés
  # (p, q) sont déjà affichés en badges au-dessus des graphiques, les répéter
  # DANS le panneau recouvrait les barres sans rien apprendre de plus.
  d_acf <- data.frame(lag = seq_along(idf$acf), value = idf$acf)
  d_pacf <- data.frame(lag = seq_along(idf$pacf), value = idf$pacf)
  per <- if (isTRUE(sp$seasonal)) sp$period else NULL

  ctx_set(sid, c("stationarity", s, "identification"), list(p = idf$p, q = idf$q))

  clean_for_json(list(available = TRUE, series = s, label = sp_label(sp, s),
    p = idf$p, q = idf$q, readings_fr = as.list(idf$readings_fr),
    svg_acf = gg_render(plot_correlogram(d_acf, idf$ci, mode, "ACF", per), w, h, mode = mode),
    svg_pacf = gg_render(plot_correlogram(d_pacf, idf$ci, mode, "PACF", per), w, h, mode = mode),
    period = per, width = w, height = h))
}

# ==============================================================================
# Décision « assumé stationnaire » & finalisation
# ==============================================================================

#* Déclare une série « assumée stationnaire » (décision journalisée) — échappatoire
#* explicite quand la validation reste ambiguë.
#* @post /api/stationarity/assume-stationary
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .stat_guard(body, res); if (!is.null(g$err)) return(g$err)
  sp <- g$sp; sid <- g$sid; s <- g$series
  # MOTIF facultatif. Sans lui, le rapport final ne peut dire QUE la stationnarité
  # a été assumée, jamais pourquoi : or la raison (tests contradictoires, rupture
  # confirmée, connaissance a priori de la série) est précisément ce qu'un lecteur
  # doit pouvoir juger.
  motif <- trimws(as.character(body$motif_fr %||% "")[1])
  if (nchar(motif) > 400) motif <- substr(motif, 1, 400)
  ctx_set(sid, c("stationarity", s, "assumed"), TRUE)
  ctx_set(sid, c("stationarity", s, "verdict"), "assumé stationnaire")
  if (nzchar(motif)) ctx_set(sid, c("stationarity", s, "assumed_motif_fr"), motif)
  ctx_log_decision(sid, "stationarity",
    if (nzchar(motif))
      sprintf("Série « %s » déclarée ASSUMÉE stationnaire (décision explicite de l'utilisateur) : %s",
              sp_label(sp, s), motif)
    else
      sprintf("Série « %s » déclarée ASSUMÉE stationnaire (décision explicite de l'utilisateur).",
              sp_label(sp, s)))
  clean_for_json(list(ok = TRUE, series = s, label = sp_label(sp, s), assumed = TRUE,
                      motif_fr = if (nzchar(motif)) motif else NULL))
}

#* Finalise la stationnarisation : exige un verdict « stationnaire » ou « assumé »
#* pour chaque série active ; déverrouille la Modélisation (étapes 5 et 6).
#* @post /api/stationarity/finish
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .stat_guard(body, res, need_series = FALSE); if (!is.null(g$err)) return(g$err)
  sp <- g$sp; sid <- g$sid

  ctx <- ctx_get(sid)
  st <- ctx$stationarity %||% list()
  series <- names(sp$values)
  blockers <- Filter(function(s) !stat_is_stationary(st[[s]] %||% list()), series)

  if (length(blockers) > 0) {
    labels <- vapply(blockers, function(s) sp_label(sp, s), character(1))
    res$status <- 400
    return(clean_for_json(list(error = TRUE, all_resolved = FALSE,
      unresolved = as.list(labels),
      message_fr = sprintf("Certaines séries n'ont pas de verdict de stationnarité (valider le volet ⑤, ou cocher « assumé stationnaire ») : %s.",
                           paste(labels, collapse = ", ")))))
  }

  # Résumé + verdict d'ensemble (déverrouille la Modélisation via journey_states).
  summ <- lapply(series, function(s) {
    row <- st[[s]] %||% list()
    list(series = s, label = sp_label(sp, s), verdict = row$verdict %||% NA_character_,
         d = row$integration_order$d %||% 0L, D = row$integration_order$D %||% 0L,
         trend_form = row$trend_form$form_fr %||% NA_character_,
         seasonality = row$seasonality_nature_temporal$value %||% NA_character_,
         p = row$identification$p %||% NA_integer_, q = row$identification$q %||% NA_integer_)
  })
  n_conf <- length(Filter(function(b) identical(b$series %in% series, TRUE) &&
    identical(b$verdict, "confirmée"), ctx$anomalies$breaks %||% list()))

  ctx_set(sid, c("stationarity", "done"), TRUE)
  ctx_set(sid, c("stationarity", "verdict"), "posé")
  ctx_set(sid, c("stationarity", "summary"), summ)
  ctx_mark_visited(sid, "stationarity")
  ctx_log_decision(sid, "stationarity",
    sprintf("Stationnarisation terminée : %d série(s), %d rupture(s) confirmée(s). Modélisation déverrouillée.",
            length(series), n_conf))

  clean_for_json(list(ok = TRUE, all_resolved = TRUE, summary = summ,
    verdict_fr = "Stationnarisation posée. Les ordres d'intégration et les ruptures confirmées pré-rempliront la Modélisation, désormais déverrouillée.",
    journey = journey_states(sid)))
}

#* Carte de décision du SYSTÈME : ce que les ordres d'intégration autorisent
#* @post /api/stationarity/system-summary
#* @serializer unboxedJSON
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  g <- .stat_guard(body, res, need_series = FALSE); if (!is.null(g$err)) return(g$err)
  if (length(names(g$sp$values)) < 2L) {
    return(clean_for_json(list(available = FALSE, message_fr = paste0(
      "Une seule série retenue : il n'y a pas de système à décrire. Cette carte ",
      "compare les ordres d'intégration de plusieurs séries pour dire quel modèle ",
      "multivarié elles autorisent."))))
  }
  clean_for_json(mv_system_decision(g$sid, g$sp))
}
