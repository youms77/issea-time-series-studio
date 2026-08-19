# ==============================================================================
# ISSEA Time Series Studio — Couche TRANSVERSALE (k séries analysées ensemble)
# ------------------------------------------------------------------------------
# Le parcours a été bâti série par série : chaque étape traite une chronique, et
# le multivarié n'apparaissait qu'au module de l'étape 5. Retenir quatre séries
# ensemble est pourtant un choix, et rien ne posait la question du SYSTÈME avant
# la modélisation.
#
# Trois pièces, dans l'ordre du parcours :
#   ① Exploration    : co-mouvement (base 100) et couverture commune.
#   ② Préparation ⑤  : ruptures communes à plusieurs séries.
#   ③ Stationnarisation ⑥ : carte de décision du système + corrélations.
#
# RÈGLE MÉTHODOLOGIQUE QUI COMMANDE TOUT CE FICHIER. Aucune corrélation n'est
# calculée sur des séries de NIVEAU non stationnaires : deux séries qui montent
# ensemble sont corrélées même sans lien aucun, c'est la régression fallacieuse
# de Granger et Newbold (1974). Les corrélations vivent donc à la
# Stationnarisation, où les séries sont enfin stationnaires, et l'Exploration
# n'y montre que des trajectoires superposées, sans un seul chiffre de liaison.
# ==============================================================================

# ---- ① Exploration : co-mouvement et couverture -------------------------------

#' Séries ramenées à une base commune (100 à la première date où TOUTES sont
#' observées). C'est la seule façon de superposer un PIB en milliers de milliards
#' et un taux en pourcentage sans que l'un écrase l'autre.
mv_comovement <- function(tr, series) {
  series <- series[series %in% names(tr$values)]
  if (length(series) < 2L) {
    return(list(available = FALSE, message_fr = paste0(
      "Ce volet compare plusieurs séries entre elles : sélectionnez-en au moins deux.")))
  }
  M <- as.matrix(tr$values[, series, drop = FALSE])
  complete <- stats::complete.cases(M)
  if (!any(complete)) {
    return(list(available = FALSE, message_fr = paste0(
      "Aucune date ne porte une valeur pour toutes les séries retenues : leur ",
      "échantillon commun est vide, et rien ne peut être comparé.")))
  }
  first <- which(complete)[1]
  base_vals <- M[first, ]
  if (any(!is.finite(base_vals)) || any(base_vals == 0)) {
    return(list(available = FALSE, message_fr = paste0(
      "La mise en base 100 exige une valeur non nulle à la date de référence pour ",
      "chaque série. Ce n'est pas le cas ici.")))
  }
  idx <- sweep(M, 2, base_vals, "/") * 100
  df <- do.call(rbind, lapply(seq_along(series), function(j) data.frame(
    date = tr$dates, value = as.numeric(idx[, j]),
    serie = sp_label_of(tr, series[j]), stringsAsFactors = FALSE)))
  df <- df[is.finite(df$value), , drop = FALSE]

  # Couverture : ce que chaque série apporte, et sur quelle fenêtre le système
  # est réellement observable. Une seule série trouée ampute tout le système.
  coverage <- lapply(series, function(s) {
    v <- as.numeric(tr$values[[s]])
    obs <- which(is.finite(v))
    list(series = s, label = sp_label_of(tr, s),
         n_obs = length(obs), n_missing = sum(!is.finite(v)),
         start = if (length(obs)) format(tr$dates[min(obs)], "%Y-%m-%d") else NA_character_,
         end = if (length(obs)) format(tr$dates[max(obs)], "%Y-%m-%d") else NA_character_)
  })
  n_common <- sum(complete)
  list(available = TRUE, df = df, base_date = format(tr$dates[first], "%Y-%m-%d"),
       coverage = coverage, n_common = n_common, n_total = length(tr$dates),
       series = as.list(unname(series)),
       message_fr = sprintf(paste0(
         "Séries ramenées à une base 100 au %s, la première date où toutes sont ",
         "observées. L'échantillon commun compte %d observations sur %d. Aucun ",
         "coefficient de liaison n'est calculé ici : sur des séries de niveau non ",
         "stationnaires, une corrélation forte peut n'être que le reflet de deux ",
         "tendances parallèles (régression fallacieuse, Granger et Newbold, 1974). ",
         "Les corrélations sont calculées à la Stationnarisation, une fois les ",
         "séries rendues stationnaires."),
         format(tr$dates[first], "%Y-%m-%d"), n_common, length(tr$dates)))
}

#' Libellé lisible, quelle que soit la structure passée (train, copie de travail,
#' version préparée) : toutes portent `labels`.
sp_label_of <- function(obj, name) {
  lbl <- (obj$labels %||% list())[[name]]
  if (is.null(lbl) || !nzchar(as.character(lbl))) name else as.character(lbl)
}

# ---- ② Préparation : ruptures communes ----------------------------------------

#' Aligne les dates de rupture candidates de TOUTES les séries sur une frise, et
#' signale celles qui reviennent sur plusieurs séries à une période près.
#'
#' Ce n'est PAS un test de rupture en système (Bai 2000, Qu et Perron 2007) : ces
#' procédures estiment conjointement des dates communes et exigent leur propre
#' machinerie. Ici on rapproche des résultats obtenus série par série, ce qui est
#' une LECTURE, et le message le dit.
mv_common_breaks <- function(sid, pw, tolerance = 1L) {
  ctx <- ctx_get(sid)
  brk <- ctx$anomalies$breaks %||% list()
  series <- names(pw$values)
  rows <- Filter(function(b) !is.null(b$date) && !is.na(b$date) &&
                   identical(b$decision, "conserver_candidat"), brk)
  if (length(rows) == 0) {
    return(list(available = TRUE, n_common = 0L, groups = list(),
                message_fr = paste0(
                  "Aucune rupture candidate n'a encore été conservée. Testez les ",
                  "ruptures série par série, puis revenez : les dates proches d'une ",
                  "série à l'autre seront rapprochées ici.")))
  }
  dts <- as.Date(vapply(rows, function(b) as.character(b$date), character(1)))
  srs <- vapply(rows, function(b) as.character(b$series %||% ""), character(1))
  ord <- order(dts)
  dts <- dts[ord]; srs <- srs[ord]; rows <- rows[ord]

  # Regroupement glouton : une date rejoint le groupe courant tant qu'elle reste
  # à moins de `tolerance` périodes de son ouverture.
  step_days <- switch(pw$freq %||% "annual",
                      annual = 366, quarterly = 95, monthly = 32, weekly = 8, daily = 1.5)
  span <- tolerance * step_days
  groups <- list(); cur <- c(1L)
  if (length(dts) > 1L) {
    for (i in 2:length(dts)) {
      if (as.numeric(dts[i] - dts[cur[1]]) <= span) cur <- c(cur, i)
      else { groups[[length(groups) + 1L]] <- cur; cur <- c(i) }
    }
  }
  groups[[length(groups) + 1L]] <- cur

  out <- lapply(groups, function(g) {
    # `unname` : vapply garde les noms de `srs[g]`, et un vecteur nomme devient un
    # OBJET JSON au lieu d'un tableau. Meme piege que pour les correlations.
    lbls <- unique(unname(vapply(srs[g], function(s) sp_label_of(pw, s), character(1))))
    list(date_min = format(min(dts[g]), "%Y-%m-%d"),
         date_max = format(max(dts[g]), "%Y-%m-%d"),
         n_series = length(lbls), series = as.list(lbls),
         common = length(lbls) >= 2L,
         kinds = as.list(unique(unname(vapply(rows[g], function(b) as.character(b$kind %||% "level"), character(1))))),
         origins = as.list(unique(unname(vapply(rows[g], function(b) as.character(b$origin %||% "manual"), character(1))))))
  })
  n_common <- sum(vapply(out, function(x) isTRUE(x$common), logical(1)))
  list(available = TRUE, n_common = n_common, n_groups = length(out), groups = out,
       n_series = length(series), tolerance = tolerance,
       message_fr = if (n_common == 0)
         paste0("Aucune date de rupture n'est partagée par plusieurs séries. Chaque ",
                "rupture semble propre à sa série. Ce rapprochement lit des résultats ",
                "obtenus série par série ; il ne remplace pas un test de rupture en ",
                "système (Bai, 2000 ; Qu et Perron, 2007), hors du périmètre de l'application.")
       else
         sprintf(paste0(
           "%d date(s) de rupture reviennent sur au moins deux séries : c'est le ",
           "signe d'un choc commun plutôt que d'accidents indépendants. Ce ",
           "rapprochement lit des résultats obtenus série par série ; il ne remplace ",
           "pas un test de rupture en système (Bai, 2000 ; Qu et Perron, 2007), hors ",
           "du périmètre de l'application."), n_common))
}

# ---- ③ Stationnarisation : la carte de décision du système --------------------

#' Ce que les ordres d'intégration des k séries autorisent comme modèle.
#'
#' C'est le chaînon qui manquait entre la Stationnarisation et la Modélisation :
#' le moteur de recommandation lisait déjà ces ordres, mais l'utilisateur ne les
#' voyait jamais réunis, ni ce qu'ils impliquaient.
mv_system_decision <- function(sid, sp) {
  ctx <- ctx_get(sid)
  st <- ctx$stationarity %||% list()
  series <- names(sp$values)
  rows <- lapply(series, function(s) {
    row <- st[[s]] %||% list()
    io <- row$integration_order %||% list()
    d <- suppressWarnings(as.integer(io$d %||% row$transform_plan$d %||% NA))
    D <- suppressWarnings(as.integer(io$D %||% row$transform_plan$D %||% NA))
    list(series = s, label = sp_label_of(sp, s),
         verdict = row$verdict %||% NA_character_,
         conclusion = row$unitroot$conclusion %||% NA_character_,
         d = if (is.na(d)) NA_integer_ else d, D = if (is.na(D)) NA_integer_ else D,
         nature = row$seasonality_nature_temporal$value %||% NA_character_,
         assumed = isTRUE(row$assumed))
  })
  ds <- vapply(rows, function(r) if (is.na(r$d)) NA_integer_ else r$d, integer(1))
  known <- sum(!is.na(ds))
  n_i1 <- sum(ds >= 1L, na.rm = TRUE)
  n_i0 <- sum(ds == 0L, na.rm = TRUE)
  n_i2 <- sum(ds >= 2L, na.rm = TRUE)

  reco <- if (known < length(series)) {
    list(model = NA_character_, title_fr = "Ordres d'intégration incomplets",
         body_fr = sprintf(paste0(
           "%d série(s) sur %d ont un ordre d'intégration posé. Terminez la ",
           "validation pour les autres : c'est lui qui décide du modèle de système ",
           "possible."), known, length(series)))
  } else if (n_i2 > 0) {
    list(model = NA_character_, title_fr = "Une série est intégrée d'ordre 2",
         body_fr = paste0(
           "Le cadre habituel ne s'applique plus : ni le VECM ni le test aux bornes ",
           "de Pesaran n'admettent une série I(2). Différenciez-la une fois de plus, ",
           "ou retirez-la du système."))
  } else if (n_i1 >= 2 && n_i0 == 0) {
    list(model = "vecm", title_fr = "Toutes les séries sont I(1) : testez la cointégration",
         body_fr = paste0(
           "Des séries toutes intégrées d'ordre 1 peuvent partager une tendance ",
           "stochastique commune. Le test de Johansen tranche : s'il trouve au moins ",
           "une relation de cointégration, le VECM sépare l'ajustement de court terme ",
           "de l'équilibre de long terme. S'il n'en trouve aucune, un VAR sur séries ",
           "différenciées reste valable."))
  } else if (n_i1 >= 1 && n_i0 >= 1) {
    list(model = "ardl_ecm", title_fr = "Ordres d'intégration mixtes : ARDL et bornes de Pesaran",
         body_fr = sprintf(paste0(
           "%d série(s) I(1) et %d série(s) I(0) : le VECM exige un ordre commun et ne ",
           "s'applique donc pas. Le modèle ARDL admet ce mélange, et le test aux bornes ",
           "de Pesaran, Shin et Smith y tranche l'existence d'une relation de long terme."),
           n_i1, n_i0))
  } else if (n_i0 >= 2) {
    list(model = "var", title_fr = "Toutes les séries sont stationnaires : VAR en niveau",
         body_fr = paste0(
           "Aucune tendance stochastique à éliminer, donc aucune cointégration à ",
           "chercher : le VAR s'estime directement sur les niveaux. C'est le cas le ",
           "plus simple, et il ne demande aucune transformation supplémentaire."))
  } else {
    list(model = NA_character_, title_fr = "Une seule série exploitable",
         body_fr = "Un modèle de système demande au moins deux séries résolues.")
  }

  # CORRÉLATIONS, et seulement ici : les séries sont stationnarisées, donc les
  # moments existent et se comparent. C'est la même règle que le volet ⑥, qui ne
  # révèle les moments qu'après le verdict.
  corr <- mv_correlations(sid, series, sp)

  list(available = TRUE, n_series = length(series), rows = rows,
       n_i0 = n_i0, n_i1 = n_i1, n_i2 = n_i2, n_known = known,
       recommendation = reco, correlations = corr)
}

#' Matrice de corrélation et corrélations croisées sur les séries STATIONNARISÉES.
mv_correlations <- function(sid, series, sp, max_lag = 4L) {
  vs <- lapply(series, function(s) {
    rec <- stationary_get(sid, s)
    if (is.null(rec)) NULL else list(name = s, v = as.numeric(rec$values), d = rec$dates)
  })
  names(vs) <- series
  vs <- Filter(Negate(is.null), vs)
  if (length(vs) < 2L) {
    return(list(available = FALSE, message_fr = paste0(
      "Les corrélations sont calculées sur les séries STATIONNARISÉES : appliquez ",
      "la mise en stationnarité à au moins deux séries pour les obtenir. Sur des ",
      "séries de niveau, une corrélation forte peut n'être qu'un artefact de deux ",
      "tendances parallèles.")))
  }
  # Les séries n'ont pas toutes la même longueur après différenciation : on les
  # aligne sur leurs DATES communes, jamais sur leurs positions.
  common <- Reduce(intersect, lapply(vs, function(x) as.character(x$d)))
  if (length(common) < 8L) {
    return(list(available = FALSE, message_fr = sprintf(paste0(
      "Seules %d dates sont communes aux séries stationnarisées : trop peu pour une ",
      "corrélation lisible."), length(common))))
  }
  M <- do.call(cbind, lapply(vs, function(x) x$v[match(common, as.character(x$d))]))
  # `unname` INDISPENSABLE : vapply conserve les noms de `vs`, et un vecteur nommé
  # se sérialise en OBJET JSON, pas en tableau. Côté React, `names.map` recevait
  # alors un objet et la matrice ne s'affichait pas. Même piège que les autres
  # champs de forme incertaine.
  colnames(M) <- unname(vapply(vs, function(x) sp_label_of(sp, x$name), character(1)))
  cm <- suppressWarnings(stats::cor(M, use = "complete.obs"))
  cells <- list()
  for (i in seq_len(ncol(M))) for (j in seq_len(ncol(M))) {
    cells[[length(cells) + 1L]] <- list(row = colnames(M)[i], col = colnames(M)[j],
                                        value = unname(cm[i, j]))
  }
  # Corrélations croisées : à quel décalage la liaison est-elle la plus forte ?
  # C'est ce qui distingue « elles bougent ensemble » de « l'une précède l'autre ».
  pairs <- list()
  if (ncol(M) >= 2L) {
    for (i in 1:(ncol(M) - 1L)) for (j in (i + 1L):ncol(M)) {
      cc <- tryCatch(stats::ccf(M[, i], M[, j], lag.max = max_lag, plot = FALSE),
                     error = function(e) NULL)
      if (is.null(cc)) next
      lags <- as.numeric(cc$lag); vals <- as.numeric(cc$acf)
      k <- which.max(abs(vals))
      pairs[[length(pairs) + 1L]] <- list(
        a = colnames(M)[i], b = colnames(M)[j],
        best_lag = as.integer(round(lags[k])), best_value = vals[k],
        contemporaneous = vals[which(lags == 0)][1])
    }
  }
  list(available = TRUE, n_obs = nrow(M), names = as.list(unname(colnames(M))),
       matrix = cells, cross = pairs, max_lag = max_lag,
       message_fr = sprintf(paste0(
         "Corrélations calculées sur %d dates communes des séries STATIONNARISÉES. ",
         "C'est le seul endroit du parcours où elles sont licites : sur des séries de ",
         "niveau non stationnaires, elles mesureraient surtout des tendances ",
         "parallèles. Un décalage optimal non nul suggère qu'une série précède ",
         "l'autre, ce que l'analyse dynamique (étape 8) permettra d'examiner."),
         nrow(M)))
}
