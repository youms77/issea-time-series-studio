# ==============================================================================
# ISSEA Time Series Studio — Aides Stationnarisation (P4 / TS-050 · VERSION 2)
# ------------------------------------------------------------------------------
# La Stationnarisation travaille sur la VERSION PRÉPARÉE FIGÉE (clé de session
# « prepared », écrite au finish de P3) — jamais sur la série brute ni sur la
# copie de travail. La série y arrive déjà sur la bonne échelle (log/Box-Cox
# décidés à l'exploration, appliqués en tête de préparation) : il ne reste qu'à
# trancher la NATURE (TS / DS / stationnaire), la saisonnalité (déterministe /
# stochastique) et le verdict des ruptures candidates laissées « en attente ».
#
# Ordre des volets : ① forme de tendance → ② nature de la saisonnalité →
# ③ racine unitaire & verdict des ruptures → ④ mise en stationnarité →
# ⑤ validation croisée → ⑥ moments + ACF/PACF d'identification.
#
# Dépendances sourcées avant (globalement) : session_store.R, context.R,
# serialization.R, gg_theme.R, import_helpers.R (%||%, FREQ_*), explore_helpers.R
# (make_ts, fill_internal_na, cycle_positions, series_label). Packages : urca
# (ADF/KPSS/PP/Zivot-Andrews), uroot (HEGY, repli OCSB si absent), forecast
# (ndiffs/nsdiffs), moments (asymétrie/aplatissement), strucchange (déjà en P3).
# ==============================================================================

# ---- Garde commune : session + version préparée (+ série) ---------------------

#' Lit la version préparée figée d'une session (clé « prepared »), ou NULL.
#' Structure : dates, values (data.frame), freq, period, ppy, seasonal, labels,
#' transform[[s]], break_indicators[[s]], outlier_indicators[[s]].
stationarity_prepared <- function(sid) {
  store_get(sid, "prepared")
}

#' Garde des endpoints de stationnarisation. Miroir de .prep_guard, mais sur la
#' version préparée figée : refuse proprement si la Préparation n'a pas été
#' finalisée (aucune clé « prepared »).
.stat_guard <- function(body, res, need_series = TRUE) {
  sid <- body$sid
  if (is.null(sid) || !session_exists(sid)) {
    res$status <- 404
    return(list(err = list(error = TRUE,
      message_fr = "Session introuvable ou expirée. Importez de nouveau vos données.")))
  }
  sp <- stationarity_prepared(sid)
  if (is.null(sp)) {
    res$status <- 400
    return(list(err = list(error = TRUE,
      message_fr = "Aucune série préparée : terminez d'abord l'étape Préparation (le bouton « Terminer la préparation » fige la série qui sert de base ici).")))
  }
  s <- NULL
  if (need_series) {
    s <- as.character(body$series %||% "")[1]
    if (!(s %in% names(sp$values))) {
      res$status <- 400
      return(list(err = list(error = TRUE, message_fr = "Série invalide ou absente.")))
    }
  }
  list(sid = sid, sp = sp, series = s)
}

#' Vecteur numérique d'une série préparée.
sp_vector <- function(sp, name) as.numeric(sp$values[[name]])

#' Libellé lisible d'une série préparée.
sp_label <- function(sp, name) {
  lbl <- sp$labels[[name]]
  if (is.null(lbl) || !nzchar(as.character(lbl))) name else as.character(lbl)
}

#' Objet ts d'une série préparée (réutilise make_ts / ts_start_of d'explore).
sp_ts <- function(v, sp) make_ts(v, sp)

#' Nombre de retards ADF par défaut (règle de Schwert), borné.
adf_default_lags <- function(n) {
  as.integer(min(12L, max(1L, floor(12 * (n / 100)^0.25))))
}

#' Formatage court d'une p-value pour les messages français.
fmt_p_fr <- function(p) {
  if (is.null(p) || !is.finite(p)) return("indisponible")
  if (p < 0.001) return(formatC(p, format = "e", digits = 2))
  formatC(p, format = "f", digits = 3)
}

# ==============================================================================
# VOLET ① — Forme de la tendance en moyenne (linéaire / quadratique / cubique)
# ==============================================================================

#' Ajuste par MCO les tendances candidates sur le temps mis à l'échelle [0,1]
#' (conditionnement numérique du cubique). Renvoie, pour chaque forme :
#' coefficients + p-values, R² ajusté, AIC/BIC, valeurs ajustées ; + la forme
#' recommandée (AIC minimal).
#'
#' FORMES EXPONENTIELLE ET LOGARITHMIQUE — pourquoi conditionnelles.
#' Elles ne sont proposées QUE si aucune transformation stabilisatrice n'a été
#' appliquée en Préparation. La raison n'est pas un oubli : sur une série déjà
#' passée au logarithme, une tendance exponentielle EST une droite. La proposer
#' reviendrait à ajuster exp() sur log(y), c'est-à-dire à défaire le travail du
#' volet précédent. Quand l'utilisateur a explicitement choisi « aucune
#' transformation », en revanche, une croissance exponentielle reste une forme
#' parfaitement plausible qu'il serait faux de lui refuser.
#'
#' COMPARABILITÉ DES AIC — le piège qui rend cette fonction délicate.
#' La forme exponentielle s'ajuste sur log(v), pas sur v. L'AIC renvoyé par
#' `lm(log(v) ~ t)` se rapporte donc à une AUTRE variable de réponse et n'est
#' PAS comparable aux autres : il est systématiquement bien plus petit, et
#' l'exponentielle « gagnerait » toujours. On ramène sa vraisemblance dans
#' l'échelle d'origine par le terme jacobien de la transformation
#' (d log(v)/dv = 1/v), soit −Σ log(v). Sans cette correction, la comparaison
#' serait un artefact d'unités.
trend_fit <- function(sp, name, transform_applied = FALSE) {
  v <- fill_internal_na(sp_vector(sp, name))
  n <- length(v)
  s <- (seq_len(n) - 1) / max(1L, n - 1L)      # temps normalisé sur [0,1]
  term_fr <- c("(Intercept)" = "constante", s1 = "t", s2 = "t²", s3 = "t³",
               ls = "log(t)", s = "t")

  mk_coefs <- function(fit) {
    co <- summary(fit)$coefficients
    lapply(seq_len(nrow(co)), function(i) {
      nm <- rownames(co)[i]
      list(term = nm, term_fr = unname(term_fr[nm]) %||% nm,
           estimate = unname(co[i, 1]), p_value = unname(co[i, 4]))
    })
  }

  form_fr <- c("Linéaire", "Quadratique", "Cubique")
  fits <- lapply(1:3, function(d) {
    df <- data.frame(v = v)
    for (p in seq_len(d)) df[[paste0("s", p)]] <- s^p
    fml <- stats::as.formula(paste("v ~", paste0("s", seq_len(d), collapse = " + ")))
    fit <- stats::lm(fml, data = df)
    list(degree = d, form = paste0("poly", d), form_fr = form_fr[d],
         coefs = mk_coefs(fit), adj_r2 = summary(fit)$adj.r.squared,
         aic = stats::AIC(fit), bic = stats::BIC(fit),
         fitted = as.numeric(stats::predict(fit)))
  })

  positive <- all(is.finite(v)) && all(v > 0)
  extra_available <- !isTRUE(transform_applied) && positive
  excluded_fr <- if (isTRUE(transform_applied))
    paste0("Formes exponentielle et logarithmique non proposées : une transformation ",
           "stabilisatrice a été appliquée en Préparation, qui les ramène déjà à une droite.")
  else if (!positive)
    paste0("Formes exponentielle et logarithmique non proposées : elles exigent des valeurs ",
           "strictement positives, or la série n'en a pas.")
  else NULL

  if (extra_available) {
    # --- Exponentielle : v = a·exp(b·t), ajustée sur log(v) ---
    df_e <- data.frame(lv = log(v), s = s)
    fit_e <- stats::lm(lv ~ s, data = df_e)
    # Correction jacobienne : ramène la log-vraisemblance dans l'échelle de v.
    ll_e <- as.numeric(stats::logLik(fit_e)) - sum(log(v))
    k_e <- length(stats::coef(fit_e)) + 1L          # + la variance
    fitted_e <- exp(as.numeric(stats::predict(fit_e)))
    ss_res <- sum((v - fitted_e)^2); ss_tot <- sum((v - mean(v))^2)
    adj_r2_e <- 1 - (ss_res / (n - 2)) / (ss_tot / (n - 1))
    fits[[length(fits) + 1L]] <- list(
      degree = 4L, form = "exponential", form_fr = "Exponentielle",
      coefs = mk_coefs(fit_e), adj_r2 = adj_r2_e,
      aic = -2 * ll_e + 2 * k_e, bic = -2 * ll_e + log(n) * k_e,
      fitted = fitted_e,
      note_fr = "Ajustée sur log(v) ; AIC ramené à l'échelle d'origine pour rester comparable.")

    # --- Logarithmique : v = a + b·log(t), sur le temps BRUT t = 1..n. La réponse
    #     reste v : AIC directement comparable, aucune correction nécessaire.
    #
    #     CORRIGÉ. La régression portait sur log(s + 1) où s est le temps normalisé
    #     sur [0, 1] : le logarithme n'était donc évalué que sur [1, 2], intervalle
    #     où il est quasi linéaire. Mesuré : corrélation de 0,996 avec la forme
    #     linéaire, et sur une série pourtant EXACTEMENT logarithmique
    #     (v = 10 + 5·log t), l'AIC de cette écriture valait 838 contre 105 pour
    #     log(t) — elle perdait même face au linéaire (897) comme au cubique (565).
    #     La candidate « logarithmique » ne pouvait donc jamais être retenue pour
    #     la bonne raison. Sur t = 1..n, log(1) = 0 : le décalage qui motivait
    #     `s + 1` (éviter log(0)) n'a plus lieu d'être.
    df_l <- data.frame(v = v, ls = log(seq_len(n)))
    fit_l <- stats::lm(v ~ ls, data = df_l)
    fits[[length(fits) + 1L]] <- list(
      degree = 5L, form = "logarithmic", form_fr = "Logarithmique",
      coefs = mk_coefs(fit_l), adj_r2 = summary(fit_l)$adj.r.squared,
      aic = stats::AIC(fit_l), bic = stats::BIC(fit_l),
      fitted = as.numeric(stats::predict(fit_l)))
  }

  aics <- vapply(fits, function(f) f$aic, numeric(1))
  best <- which.min(aics)
  for (i in seq_along(fits)) fits[[i]]$is_best <- (i == best)
  list(candidates = fits,
       recommended_degree = as.integer(fits[[best]]$degree),
       recommended_fr = fits[[best]]$form_fr,
       extra_forms_available = extra_available,
       excluded_fr = excluded_fr, n = n)
}

# ==============================================================================
# VOLET ② — Nature de la saisonnalité : déterministe vs stochastique
# ==============================================================================

#' ACF aux retards saisonniers (s, 2s, 3s…), lue APRÈS retrait de la tendance.
#'
#' LA TENDANCE D'ABORD, LA SAISONNALITÉ ENSUITE. Sur une série tendancielle, la
#' fonction d'autocorrélation reste élevée à TOUS les retards, saisonniers
#' compris : ce n'est pas de la persistance saisonnière, c'est la tendance qui
#' se lit partout. Mesurée sur la série brute, cette ACF concluait donc à une
#' saisonnalité « stochastique » quelle que soit la vraie nature du motif, et
#' contredisait en apparence le test HEGY.
#'
#' Mesure sur la production de bière australienne (452 obs), qui a une tendance
#' marquée :
#'     série brute                   r(12)=0,898  r(24)=0,830  r(36)=0,763
#'     après différenciation (1-B)   r(12)=0,550  r(24)=0,421  r(36)=0,335
#' Les quatre dixièmes d'écart étaient de la tendance, pas de la saison.
#'
#' On différencie donc une fois avant de lire les retards saisonniers. Les deux
#' séries d'autocorrélations sont renvoyées : la brute pour l'affichage (c'est
#' celle que l'utilisateur reconnaît), la détrendée pour le DIAGNOSTIC.
seasonal_acf <- function(v, period, n_seas = 3L) {
  v <- fill_internal_na(v)
  lag_max <- period * n_seas

  acf_at <- function(x) {
    ac <- stats::acf(x, lag.max = lag_max, plot = FALSE, na.action = stats::na.pass)
    stats::setNames(as.numeric(ac$acf)[-1], seq_len(lag_max))
  }
  seas_lags <- period * seq_len(n_seas)
  seas_lags <- seas_lags[seas_lags <= lag_max]

  acf_raw <- acf_at(v)
  acf_detr <- if (length(v) > lag_max + 2L) acf_at(diff(v)) else acf_raw

  pick <- function(a) vapply(seas_lags, function(l) a[[as.character(l)]], numeric(1))
  vals_raw <- pick(acf_raw)
  vals_detr <- pick(acf_detr)

  # « Décroissance lente » jugée sur la série DÉTRENDÉE : encore forte au 2e
  # retard saisonnier une fois la tendance retirée.
  #
  # CE QUE CET INDICATEUR MESURE VRAIMENT (vérifié, 60 séries simulées de 180
  # points) : la PRÉSENCE d'un motif saisonnier, et non sa nature.
  #     saison déterministe pure     r(12) = 0,65   r(24) = 0,61   -> TRUE
  #     saison stochastique (racine) r(12) = 0,85   r(24) = 0,72   -> TRUE
  #     aucune saison                r(12) = -0,01  r(24) = -0,00  -> FALSE
  # Un motif déterministe se répète à l'identique indéfiniment : son ACF reste
  # donc élevée aux retards saisonniers, exactement comme celle d'une racine
  # unitaire saisonnière. Seul HEGY sépare les deux (mesuré : 60/60 correct).
  # Cet indicateur ne doit donc jamais servir d'argument sur la NATURE.
  slow <- length(vals_detr) >= 2 && all(is.finite(vals_detr[1:2])) &&
          vals_detr[1] > 0.4 && vals_detr[min(length(vals_detr), 2)] > 0.25

  list(lags = as.integer(seas_lags),
       values = as.numeric(vals_raw),
       values_detrended = as.numeric(vals_detr),
       slow_decay = isTRUE(slow),
       acf_by_lag = acf_raw, lag_max = lag_max)
}

#' Test HEGY (Hylleberg-Engle-Granger-Yoo) via uroot : racine unitaire à la
#' fréquence zéro ET aux fréquences saisonnières. Repli honnête sur OCSB
#' (forecast::nsdiffs) si uroot est absent.
hegy_diagnose <- function(x_ts, period) {
  if (requireNamespace("uroot", quietly = TRUE) && period %in% c(4L, 12L)) {
    res <- tryCatch(
      # deterministic = c(intercept, tendance, indicatrices saisonnières).
      # Les INDICATRICES SAISONNIÈRES sont incluses (3e composante à 1) : sans
      # elles, l'alternative « saisonnalité déterministe » n'est pas
      # représentée dans le modèle de test, et le test perd de la puissance
      # contre elle. C'est la spécification canonique pour la question posée
      # ici, à savoir distinguer une saison déterministe d'une saison
      # stochastique.
      uroot::hegy.test(x_ts, deterministic = c(1, 1, 1),
                       lag.method = "AIC", pvalue = "RS"),
      error = function(e) NULL)
    if (!is.null(res)) {
      st <- res$statistics; pv <- res$pvalues
      # Noms uroot : t_1 = fréquence zéro (racine unitaire ordinaire) ; t_2 =
      # fréquence de Nyquist (π) ; F_a:b = paires de fréquences complexes ;
      # F_2:<période> = test JOINT de toutes les fréquences saisonnières (c'est
      # LUI qui tranche l'existence d'une racine unitaire saisonnière).
      #
      # BUG CORRIGÉ : ce nom DÉPEND DE LA PÉRIODE. En mensuel c'est « F_2:12 »,
      # en trimestriel « F_2:4 » (vérifié en exécutant uroot::hegy.test : les
      # noms trimestriels sont t_1, t_2, F_3:4, F_2:4, F_1:4). Le nom mensuel
      # était codé en dur : sur une série TRIMESTRIELLE, pickp() renvoyait NA,
      # `seasonal_ur` tombait à FALSE, et le test concluait SYSTÉMATIQUEMENT
      # « saisonnalité déterministe », sans le moindre message d'erreur.
      pickp <- function(nm) if (nm %in% names(pv)) unname(pv[[nm]]) else NA_real_
      joint_name <- sprintf("F_2:%d", as.integer(period))
      p_seas <- pickp(joint_name)
      seasonal_ur <- is.finite(p_seas) && p_seas > 0.05   # non-rejet → racine saisonnière
      return(list(available = TRUE, method = "hegy",
        statistics = lapply(names(st), function(k) list(name = k, value = unname(st[[k]]),
                            p_value = if (k %in% names(pv)) unname(pv[[k]]) else NA_real_)),
        p_zero = pickp("t_1"), p_seasonal = p_seas,
        seasonal_unit_root = seasonal_ur))
    }
  }
  # --- Repli OCSB (Osborn-Chui-Smith-Birchenhall via forecast::nsdiffs) --------
  D <- tryCatch(forecast::nsdiffs(x_ts, test = "ocsb"), error = function(e) NA_integer_)
  list(available = FALSE, method = "ocsb_fallback",
       ocsb_D = if (is.finite(D)) as.integer(D) else NA_integer_,
       seasonal_unit_root = is.finite(D) && D >= 1,
       note_fr = paste0("Le test HEGY (paquet uroot) n'a pas pu être exécuté ; ",
         "repli sur le test OCSB via forecast::nsdiffs, qui tranche la même ",
         "question (racine unitaire saisonnière) par une autre voie."))
}

#' Suggestion de différenciation saisonnière D (forecast::nsdiffs, mesure de
#' Wang-Smith-Hyndman par défaut).
suggest_nsdiffs <- function(x_ts) {
  d <- tryCatch(forecast::nsdiffs(x_ts), error = function(e) NA_integer_)
  if (is.finite(d)) as.integer(d) else NA_integer_
}

# ==============================================================================
# VOLET ③ — Racine unitaire (stratégie séquentielle) & verdict des ruptures
# ==============================================================================

#' Table des coefficients de la régression de test d'un objet `ur.df`.
#'
#' Piège d'API corrigé ici : `urca` range dans le slot `@testreg` un objet DÉJÀ
#' résumé (classe `summary.lm`), pas un `lm`. Appeler `summary()` par-dessus
#' lève « $ operator is invalid for atomic vectors ». Comme l'appel d'origine
#' était enveloppé dans un tryCatch silencieux, l'erreur passait inaperçue : la
#' p-value de la tendance ressortait toujours NA, et la stratégie séquentielle
#' ne pouvait donc JAMAIS conclure « TS ». Toute série stationnaire autour d'une
#' tendance déterministe était annoncée « stationnaire de niveau », ce qui
#' supprime ensuite le détrendage. On accepte ici les deux formes, par sûreté
#' si une version d'urca changeait d'avis.
.urdf_coefs <- function(r) {
  tr <- tryCatch(r@testreg, error = function(e) NULL)
  if (is.null(tr)) return(NULL)
  co <- tryCatch(
    if (inherits(tr, "summary.lm")) tr$coefficients else stats::coef(summary(tr)),
    error = function(e) NULL)
  if (is.null(co) || !is.matrix(co) || ncol(co) < 4) return(NULL)
  co
}

#' Extrait proprement d'un objet ur.df une statistique et ses valeurs critiques.
.urdf_stat <- function(r, key) {
  ts_ <- tryCatch(r@teststat, error = function(e) NULL)
  cv  <- tryCatch(r@cval, error = function(e) NULL)
  if (is.null(ts_) || is.null(cv) || !(key %in% colnames(ts_)) || !(key %in% rownames(cv)))
    return(list(stat = NA_real_, cv5 = NA_real_, cv1 = NA_real_, cv10 = NA_real_))
  list(stat = unname(ts_[1, key]),
       cv1 = unname(cv[key, "1pct"]), cv5 = unname(cv[key, "5pct"]),
       cv10 = unname(cv[key, "10pct"]))
}

#' Construit un « nœud » de test (structure TestCard) pour la stratégie ADF.
#' `f_type = FALSE` → statistique τ (rejet si stat ≤ cv) ; `TRUE` → statistique φ
#' de type Fisher (rejet si stat ≥ cv).
.adf_node <- function(id, name_fr, h0_fr, h1_fr, st, f_type = FALSE) {
  reject <- if (f_type) is.finite(st$stat) && is.finite(st$cv5) && st$stat >= st$cv5
            else        is.finite(st$stat) && is.finite(st$cv5) && st$stat <= st$cv5
  list(id = id, name_fr = name_fr, h0_fr = h0_fr, h1_fr = h1_fr,
       stat = st$stat, cv1 = st$cv1, cv5 = st$cv5, cv10 = st$cv10,
       f_type = f_type, reject = reject)
}

#' Stratégie séquentielle de Dolado, Jenkinson & Sosvilla-Rivero (1990) / Enders :
#' du modèle le plus général (constante + tendance) au plus restreint, en ne
#' descendant que lorsque le nœud le justifie. Valeurs critiques de Dickey-Fuller
#' partout — y compris pour la significativité de la tendance/constante sous H0
#' racine unitaire (φ), où les valeurs de Student ne s'appliquent pas.
#'
#' CE QUI EST VOLONTAIREMENT OMIS, et pourquoi (le commentaire précédent parlait
#' de « stabilisation de variance déjà faite en P3 », ce qui est vrai mais ne
#' décrit pas l'écart réel à la procédure).
#' Enders (fig. 4.7) prévoit, quand τ n'a pas rejeté MAIS que φ est significatif,
#' de RE-TESTER γ = 0 avec la loi normale standard. Cette branche n'est pas
#' implémentée. Mesuré sur 250 réplications par processus, séries de 150 points :
#'   · la branche n'est atteinte que dans 0 à 3 cas sur 250 (≈ 1 %) ;
#'   · quand elle l'est, le re-test normal rejette systématiquement — y compris
#'     sur des marches aléatoires VRAIES, qu'il classerait donc à tort en TS.
#' L'omission est donc conservatrice ici : elle protège contre un faux « TS » sur
#' une série réellement intégrée, au prix d'une puissance légèrement moindre dans
#' un cas rare. C'est un arbitrage assumé, pas un oubli.
#' Renvoie : nodes[] (TestCards ordonnées), conclusion ∈ {TS, DS, stationnaire},
#' method_fr, drift/trend retenus, lags.
#' `criterion` : critère de sélection du nombre de retards, "AIC" (défaut) ou
#' "BIC", transmis tel quel à `urca::ur.df(selectlags=)`.
#'
#' Pourquoi l'AIC par défaut, alors que la parcimonie recommande d'ordinaire le
#' BIC : dans les tests de racine unitaire précisément, Ng & Perron (1995)
#' montrent que le BIC sous-sélectionne le nombre de retards, laisse de
#' l'autocorrélation dans les résidus et biaise le test vers un rejet excessif
#' de H0. L'AIC, moins parcimonieux, protège mieux la taille du test. Le choix
#' reste néanmoins offert à l'utilisateur, et affiché : le figer sans le dire
#' serait une faute pédagogique dans une application qui enseigne la démarche.
sequential_adf <- function(sp, name, lags = NULL, criterion = "AIC") {
  v <- fill_internal_na(sp_vector(sp, name))
  n <- length(v)
  if (is.null(lags) || !is.finite(lags) || lags < 0) lags <- adf_default_lags(n)
  lags <- as.integer(min(lags, max(1L, floor(n / 3) - 2L)))
  criterion <- if (identical(toupper(as.character(criterion)), "BIC")) "BIC" else "AIC"

  nodes <- list(); concl <- NULL; method_fr <- NULL; note_fr <- NULL

  m3 <- urca::ur.df(v, type = "trend", lags = lags, selectlags = criterion)
  tau3 <- .urdf_stat(m3, "tau3")
  n_tau3 <- .adf_node("m3_tau3", "Modèle 3 (constante + tendance) : racine unitaire",
    "La série a une racine unitaire (γ = 0).",
    "La série est stationnaire autour d'une tendance déterministe.",
    tau3, f_type = FALSE)
  nodes[[length(nodes) + 1L]] <- n_tau3

  if (isTRUE(n_tau3$reject)) {
    # Stationnaire autour du modèle 3. La tendance est-elle utile ? (t de Student
    # licite ICI, puisque la stationnarité est acquise.)
    co <- .urdf_coefs(m3)
    trend_p <- if (!is.null(co) && "tt" %in% rownames(co)) unname(co["tt", 4]) else NA_real_
    if (is.finite(trend_p) && trend_p < 0.05) {
      concl <- "TS"
      method_fr <- "retirer la tendance déterministe estimée (détrendage par MCO)."
      note_fr <- sprintf("Racine unitaire rejetée dans le modèle 3 ; la tendance est significative (p = %s) : série TS (stationnaire autour d'une tendance).", fmt_p_fr(trend_p))
    } else {
      concl <- "stationnaire"
      method_fr <- "aucune transformation : la série est déjà stationnaire (tout au plus la centrer)."
      note_fr <- sprintf("Racine unitaire rejetée dès le modèle 3, tendance non significative (p = %s) : série stationnaire de niveau.", fmt_p_fr(trend_p))
    }
    return(list(nodes = nodes, conclusion = concl, method_fr = method_fr,
                note_fr = note_fr, lags = lags, criterion = criterion, adf_rejects = TRUE))
  }

  # Racine unitaire non rejetée : la tendance est-elle présente ? (φ3, valeurs DF)
  phi3 <- .urdf_stat(m3, "phi3")
  n_phi3 <- .adf_node("m3_phi3", "Modèle 3 : présence d'une tendance sous racine unitaire (φ₃)",
    "Ni tendance ni dérive au-delà de la racine unitaire (γ = a₂ = 0).",
    "Une tendance déterministe est présente.",
    phi3, f_type = TRUE)
  nodes[[length(nodes) + 1L]] <- n_phi3

  if (isTRUE(n_phi3$reject)) {
    concl <- "DS"
    method_fr <- "différencier la série (racine unitaire avec tendance ; une différence ordinaire retire les deux)."
    note_fr <- "Racine unitaire non rejetée et tendance présente (φ₃ significatif) : série DS avec tendance."
    return(list(nodes = nodes, conclusion = concl, method_fr = method_fr,
                note_fr = note_fr, lags = lags, criterion = criterion, adf_rejects = FALSE))
  }

  # Descente au modèle 2 (constante seule).
  m2 <- urca::ur.df(v, type = "drift", lags = lags, selectlags = criterion)
  tau2 <- .urdf_stat(m2, "tau2")
  n_tau2 <- .adf_node("m2_tau2", "Modèle 2 (constante) : racine unitaire",
    "La série a une racine unitaire (γ = 0).",
    "La série est stationnaire autour d'une moyenne non nulle.",
    tau2, f_type = FALSE)
  nodes[[length(nodes) + 1L]] <- n_tau2

  if (isTRUE(n_tau2$reject)) {
    concl <- "stationnaire"
    method_fr <- "aucune différenciation : la série est stationnaire autour d'une moyenne (la centrer suffit)."
    note_fr <- "Racine unitaire rejetée dans le modèle 2 : série stationnaire de niveau."
    return(list(nodes = nodes, conclusion = concl, method_fr = method_fr,
                note_fr = note_fr, lags = lags, criterion = criterion, adf_rejects = TRUE))
  }

  # La dérive (constante) est-elle présente sous racine unitaire ? (φ1, valeurs DF)
  phi1 <- .urdf_stat(m2, "phi1")
  n_phi1 <- .adf_node("m2_phi1", "Modèle 2 : présence d'une dérive sous racine unitaire (φ₁)",
    "Pas de dérive au-delà de la racine unitaire (a₀ = γ = 0).",
    "Une dérive (constante) est présente.",
    phi1, f_type = TRUE)
  nodes[[length(nodes) + 1L]] <- n_phi1

  if (isTRUE(n_phi1$reject)) {
    concl <- "DS"
    method_fr <- "différencier la série (marche aléatoire avec dérive)."
    note_fr <- "Racine unitaire non rejetée mais dérive présente (φ₁ significatif) : série DS avec dérive."
    return(list(nodes = nodes, conclusion = concl, method_fr = method_fr,
                note_fr = note_fr, lags = lags, criterion = criterion, adf_rejects = FALSE))
  }

  # Modèle 1 (ni constante ni tendance).
  m1 <- urca::ur.df(v, type = "none", lags = lags, selectlags = criterion)
  tau1 <- .urdf_stat(m1, "tau1")
  n_tau1 <- .adf_node("m1_tau1", "Modèle 1 (sans constante ni tendance) : racine unitaire",
    "La série a une racine unitaire (γ = 0).",
    "La série est stationnaire de moyenne nulle.",
    tau1, f_type = FALSE)
  nodes[[length(nodes) + 1L]] <- n_tau1

  if (isTRUE(n_tau1$reject)) {
    concl <- "stationnaire"
    method_fr <- "aucune différenciation : la série est stationnaire de moyenne nulle."
    note_fr <- "Racine unitaire rejetée dans le modèle 1 : série stationnaire (moyenne nulle)."
  } else {
    concl <- "DS"
    method_fr <- "différencier la série (marche aléatoire pure, sans dérive)."
    note_fr <- "Racine unitaire non rejetée jusqu'au modèle 1 : série DS (marche aléatoire pure)."
  }
  list(nodes = nodes, conclusion = concl, method_fr = method_fr,
       note_fr = note_fr, lags = lags, criterion = criterion, adf_rejects = isTRUE(n_tau1$reject))
}

#' Zivot-Andrews (rupture endogène) sur une série : cherche la date de rupture qui
#' maximise le rejet de la racine unitaire. Renvoie stat, cv5, rejet, date de
#' rupture identifiée.
zivot_andrews <- function(v, sp, model = "both", lags = NULL) {
  v <- fill_internal_na(v); n <- length(v)
  if (is.null(lags)) lags <- adf_default_lags(n)
  za <- tryCatch(urca::ur.za(v, model = model, lag = lags), error = function(e) NULL)
  if (is.null(za)) return(NULL)
  stat <- tryCatch(unname(za@teststat)[1], error = function(e) NA_real_)
  # ur.za@cval : vecteur NON nommé c(1%, 5%, 10%) → 5 % en 2e position.
  cval <- tryCatch(za@cval, error = function(e) NULL)
  cv5 <- if (!is.null(cval) && length(cval) >= 2) unname(cval[2]) else NA_real_
  bpoint <- tryCatch(as.integer(za@bpoint), error = function(e) NA_integer_)
  bdate <- if (!is.na(bpoint) && bpoint >= 1 && bpoint <= length(sp$dates))
             format(sp$dates[bpoint], "%Y-%m-%d") else NA_character_
  list(stat = stat, cv5 = cv5, reject = is.finite(stat) && is.finite(cv5) && stat <= cv5,
       break_date = bdate, break_index = bpoint, model = model)
}

#' Ajuste (MCO, sans formule, pour la vitesse en boucle Monte-Carlo) la régression
#' ADF augmentée des colonnes déterministes `det` (constante + tendance +
#' indicatrices de rupture) et de `p` retards de Δy. Échantillon d'estimation FIGÉ
#' à t = (pmax+2)..n pour que l'AIC soit comparable entre p et que les tirages
#' Monte-Carlo partagent exactement le même alignement de lignes que la série
#' observée. Renvoie t_α (racine unitaire), l'AIC, et le t de chaque indicatrice.
.adf_fixed_fit <- function(y, det, p, pmax, primary_cols = NULL) {
  n <- length(y)
  dy <- diff(y)                 # index 1..(n-1) ↔ t = 2..n
  N <- n - 1L
  keep <- (pmax + 1L):N         # échantillon commun (indépendant de p)
  yresp <- dy[keep]
  ylag <- y[keep]               # y_{t-1} aligné (dy[k] = y[k+1]-y[k])
  X <- cbind(det[keep + 1L, , drop = FALSE], ylag = ylag)
  if (p > 0) {
    lagm <- matrix(0, nrow = length(keep), ncol = p)
    for (i in seq_len(p)) lagm[, i] <- dy[keep - i]
    colnames(lagm) <- paste0("dlag", seq_len(p))
    X <- cbind(X, lagm)
  }
  k <- ncol(X); nobs <- length(yresp)
  if (nobs - k <= 1L) return(NULL)
  XtXinv <- tryCatch(chol2inv(chol(crossprod(X))), error = function(e) NULL)
  if (is.null(XtXinv)) return(NULL)          # rang déficient (ruptures trop proches)
  beta <- as.numeric(XtXinv %*% crossprod(X, yresp))
  resid <- yresp - as.numeric(X %*% beta)
  rss <- sum(resid^2); df <- nobs - k
  se <- sqrt((rss / df) * diag(XtXinv))
  cn <- colnames(X)
  ia <- match("ylag", cn)
  t_alpha <- if (is.na(beta[ia]) || se[ia] == 0) NA_real_ else beta[ia] / se[ia]
  aic <- nobs * log(rss / nobs) + 2 * k
  out <- list(t_alpha = t_alpha, aic = aic)
  if (!is.null(primary_cols)) {
    out$brk_t <- vapply(primary_cols, function(cc) {
      ii <- match(cc, cn)
      if (is.na(ii) || is.na(beta[ii]) || se[ii] == 0) NA_real_ else beta[ii] / se[ii]
    }, numeric(1))
  }
  out
}

#' TEST DE RACINE UNITAIRE À RUPTURES MULTIPLES (ADF de Perron à ruptures FIXÉES).
#' Intègre PLUSIEURS ruptures simultanément, aux dates déjà localisées en P3
#' (Bai-Perron). Régression :
#'   Δy_t = μ + β t + Σ_j δ_j D_{j,t} + α y_{t-1} + Σ_i c_i Δy_{t-i} + ε_t
#' où D_{j} = 1(t>k_j) pour une rupture de NIVEAU (DU) et D_{j} = (t-k_j)·1(t>k_j)
#' pour une rupture de TENDANCE (DT, changement de pente). La statistique t_α teste
#' la racine unitaire ; ses valeurs critiques ET la loi nulle de la significativité
#' de CHAQUE rupture sont obtenues par le MÊME Monte-Carlo : B marches aléatoires
#' SANS rupture, de même longueur, avec le MÊME design (mêmes fractions λ_j = k_j/n
#' et même p). La p-value d'une rupture = fréquence, sous ce nul I(1)-sans-rupture,
#' d'un |t| d'indicatrice aussi extrême — elle mesure donc si la rupture « charge »
#' plus qu'une simple trajectoire intégrée ne le ferait à cette date (contrôle
#' direct des ruptures fictives, Nunes-Kuan-Newbold 1995). Renvoie NULL si < 2
#' ruptures exploitables (ce test n'a pas de raison d'être en deçà).
adf_breaks_fixed <- function(v, sp, breaks, lags = NULL, B = 999L, seed = 20260713L) {
  v <- fill_internal_na(as.numeric(v)); n <- length(v)
  ks <- integer(0); kinds <- character(0); dates <- character(0)
  for (b in breaks) {
    k <- b$k
    if (is.null(k) || is.na(k)) k <- match(as.Date(b$date), sp$dates)
    if (is.null(k) || is.na(k)) next
    k <- as.integer(k)
    if (k < 3L || k > n - 2L) next          # trop près d'un bord : rupture non testable
    ks <- c(ks, k); kinds <- c(kinds, b$kind %||% "level"); dates <- c(dates, b$date %||% NA_character_)
  }
  ord <- order(ks); ks <- ks[ord]; kinds <- kinds[ord]; dates <- dates[ord]
  m <- length(ks)
  if (m < 2L) return(NULL)

  tt <- seq_len(n)
  det <- cbind(const = 1, trend = tt)
  primary_cols <- character(m)
  for (j in seq_len(m)) {
    if (identical(kinds[j], "trend")) {
      col <- paste0("DT", j); det <- cbind(det, pmax(0, tt - ks[j]))
    } else {
      col <- paste0("DU", j); det <- cbind(det, as.numeric(tt > ks[j]))
    }
    colnames(det)[ncol(det)] <- col; primary_cols[j] <- col
  }

  pmax <- adf_default_lags(n)
  if (!is.null(lags) && is.finite(lags) && lags >= 0) {
    p <- as.integer(min(lags, pmax))
  } else {
    aics <- vapply(0:pmax, function(pp) {
      f <- .adf_fixed_fit(v, det, pp, pmax); if (is.null(f)) Inf else f$aic
    }, numeric(1))
    p <- (0:pmax)[which.min(aics)]
  }

  obs <- .adf_fixed_fit(v, det, p, pmax, primary_cols = primary_cols)
  if (is.null(obs) || !is.finite(obs$t_alpha)) return(NULL)

  # GÉNÉRATEUR ALÉATOIRE — sauvegardé puis restauré.
  # `set.seed()` agit sur le générateur GLOBAL du processus, et le backend plumber
  # vit aussi longtemps que le serveur. Sans restauration, tout tirage aléatoire
  # ULTÉRIEUR de la session repartait d'un flux figé et connu : deux lancements
  # successifs d'un même bootstrap, d'une simulation de prévision ou d'un mélange
  # de machine learning rendaient exactement le même « hasard ». Mesuré : après
  # deux appels à cette fonction, `rnorm(2)` renvoyait deux fois la même paire.
  # Le tirage reste reproductible ICI (c'est voulu : un test doit rendre le même
  # verdict deux fois), sans confisquer l'aléa du reste de l'application.
  old_seed <- if (exists(".Random.seed", envir = globalenv(), inherits = FALSE))
                get(".Random.seed", envir = globalenv()) else NULL
  on.exit({
    if (is.null(old_seed)) suppressWarnings(rm(".Random.seed", envir = globalenv()))
    else assign(".Random.seed", old_seed, envir = globalenv())
  }, add = TRUE)
  set.seed(seed)

  # NA et non 0 : `numeric(B)` initialise à zéro, et `is.finite(0)` vaut TRUE. Un
  # tirage dont l'ajustement échoue (rang déficient) laissait donc un t_α = 0 dans
  # la loi nulle — valeur très à droite d'une distribution centrée vers −2,5, qui
  # déplace les quantiles et donc les valeurs critiques.
  t_null <- rep(NA_real_, B); brk_null <- matrix(NA_real_, nrow = B, ncol = m)
  for (b in seq_len(B)) {
    f <- .adf_fixed_fit(cumsum(stats::rnorm(n)), det, p, pmax, primary_cols = primary_cols)
    if (is.null(f)) next
    t_null[b] <- f$t_alpha; brk_null[b, ] <- f$brk_t
  }
  t_null <- t_null[is.finite(t_null)]
  if (length(t_null) < 50L) return(NULL)
  cv <- stats::quantile(t_null, c(0.01, 0.05, 0.10), names = FALSE, na.rm = TRUE)
  reject_ur <- is.finite(obs$t_alpha) && obs$t_alpha <= cv[2]

  per_break <- lapply(seq_len(m), function(j) {
    tj <- obs$brk_t[j]; nj <- brk_null[, j]; nj <- nj[is.finite(nj)]
    pj <- if (!is.finite(tj) || length(nj) < 50L) NA_real_ else mean(abs(nj) >= abs(tj))
    list(date = dates[j], kind = kinds[j], k = ks[j], t_stat = tj, p_value = pj,
         confirmed = is.finite(pj) && pj < 0.05)
  })

  list(method = "adf_breaks_fixed", n = n, lags = as.integer(p), n_breaks = m,
       mc_reps = length(t_null), t_alpha = obs$t_alpha,
       cv1 = cv[1], cv5 = cv[2], cv10 = cv[3], reject_unit_root = reject_ur,
       break_fractions = as.numeric(ks / n), per_break = per_break)
}

# ==============================================================================
# VOLET ④ — Mise en stationnarité (détrendage MCO ou différenciation)
# ==============================================================================

#' Différencie une série (saisonnière D puis ordinaire d — ordre pédagogique) et
#' renvoie la série résultante alignée sur ses dates.
difference_series <- function(v, dates, period, d = 0L, D = 0L) {
  x <- v; dt <- dates
  if (D > 0L && period >= 2L) {
    for (i in seq_len(D)) { x <- diff(x, lag = period); dt <- dt[-seq_len(period)] }
  }
  if (d > 0L) {
    for (i in seq_len(d)) { x <- diff(x); dt <- dt[-1L] }
  }
  list(values = as.numeric(x), dates = dt)
}

#' Détrendage MCO : construit la matrice de conception (tendance polynomiale,
#' indicatrices de rupture CONFIRMÉES, dummies saisonniers si déterministe) et
#' renvoie les résidus (série stationnarisée) + la description du modèle.
detrend_series <- function(sp, name, degree, breaks = list(), seasonal_dummies = FALSE) {
  v <- fill_internal_na(sp_vector(sp, name))
  n <- length(v)
  s <- (seq_len(n) - 1) / max(1L, n - 1L)
  df <- data.frame(v = v)
  terms <- character(0)
  for (p in seq_len(max(1L, degree))) { df[[paste0("s", p)]] <- s^p; terms <- c(terms, paste0("s", p)) }

  included <- list()
  for (b in breaks) {
    k <- b$k
    if (is.null(k) || is.na(k)) next
    # CONVENTION DE `k`, vérifiée et non supposée : `strucchange::breakpoints()`
    # (et `ur.za@bpoint`) renvoient l'indice de la DERNIÈRE observation de
    # l'ancien régime — mesuré sur un saut construit entre t = 60 et t = 61, la
    # fonction renvoie 60. L'indicatrice de niveau vaut donc 1 à partir de k + 1,
    # d'où `> k`. Elle était écrite `>= k` ici, ce qui rattachait la dernière
    # observation de l'ancien régime au nouveau — et contredisait
    # `adf_breaks_fixed()`, qui construit la MÊME indicatrice avec `> k`. Deux
    # écritures d'une même rupture, dont une seule pouvait être juste.
    if (identical(b$kind, "trend")) {
      col <- paste0("brk_tr_", k); df[[col]] <- pmax(0, seq_len(n) - k)
    } else {
      col <- paste0("brk_lv_", k); df[[col]] <- as.numeric(seq_len(n) > k)
    }
    terms <- c(terms, col)
    included[[length(included) + 1L]] <- list(date = b$date, kind = b$kind, k = k)
  }

  if (isTRUE(seasonal_dummies) && sp$period >= 2L) {
    cyc <- factor(cycle_positions(sp))
    if (nlevels(cyc) >= 2) { df$season <- cyc; terms <- c(terms, "season") }
  }

  fml <- stats::as.formula(paste("v ~", paste(terms, collapse = " + ")))
  fit <- stats::lm(fml, data = df)
  list(values = as.numeric(stats::residuals(fit)), dates = sp$dates,
       fitted = as.numeric(stats::fitted(fit)),
       included_breaks = included, degree = as.integer(max(1L, degree)),
       seasonal_dummies = isTRUE(seasonal_dummies) && sp$period >= 2L,
       fit = fit)
}

#' Enregistre la série stationnarisée en cache de session (base des volets ⑤/⑥).
stationary_set <- function(sid, name, rec) store_set(sid, paste0("stationary::", name), rec)
stationary_get <- function(sid, name) store_get(sid, paste0("stationary::", name))

#' Données du graphique avant/après de la mise en stationnarité, relues depuis
#' l'état stocké : série préparée d'un côté, série stationnarisée de l'autre.
#'
#' Appelée par l'action ET par le redessin à une autre largeur — voir
#' `transform_plot_df` dans prepare_helpers.R, même discipline. Les deux séries
#' n'ont pas la même longueur ni les mêmes dates (la différenciation en consomme
#' au début) : chaque panneau porte donc ses propres dates.
stationarize_plot_df <- function(sp, sid, series) {
  stat <- stationary_get(sid, series)
  if (is.null(stat) || is.null(stat$values)) return(NULL)
  rbind(
    data.frame(date = sp$dates, value = sp_vector(sp, series),
               panel = "Avant (préparée)", stringsAsFactors = FALSE),
    data.frame(date = stat$dates, value = as.numeric(stat$values),
               panel = "Après (stationnarisée)", stringsAsFactors = FALSE))
}

# ==============================================================================
# VOLET ⑤ — Batterie de tests sur la série stationnarisée (ADF + KPSS + PP)
# ==============================================================================

#' ADF, KPSS et Phillips-Perron sur la série stationnarisée, en DEUX
#' spécifications appariées, plus un verdict de concordance.
#'
#' POURQUOI DEUX SPÉCIFICATIONS, ET NON UNE.
#' Un test de racine unitaire n'a de puissance que contre l'alternative que sa
#' partie déterministe sait représenter. Un ADF avec constante SEULE, appliqué à
#' une série stationnaire autour d'une tendance, ne rejette pratiquement jamais :
#' la tendance qu'il n'a pas modélisée est absorbée par le terme de retard et
#' pousse le coefficient vers l'unité. Mesuré ici même sur 200 points simulés
#' (y = 0,20·t + bruit, série stationnaire par construction) :
#'     ADF constante seule  → non-rejet      ADF constante + tendance → REJET
#'     PP  constante seule  → non-rejet      PP  constante + tendance → REJET
#' Le verdict rendu avec la seule spécification de niveau était donc
#' « non stationnaire » sur une série qui ne porte AUCUNE racine unitaire.
#'
#' L'appariement suit Kwiatkowski, Phillips, Schmidt et Shin (1992) : chaque test
#' de racine unitaire se lit contre le KPSS qui teste LA MÊME forme déterministe.
#'     · constante seule        ↔ KPSS de niveau   (stationnarité de niveau)
#'     · constante + tendance   ↔ KPSS de tendance (stationnarité autour d'une tendance)
#' Croiser les deux appariements (ADF sans tendance contre KPSS de tendance, par
#' exemple) ne teste rien de défini.
#'
#' `criterion` : même critère de retards que la stratégie séquentielle du volet
#' ③, transmis explicitement pour que la validation soit menée dans les mêmes
#' conditions que le test qui a rendu le verdict.
final_tests <- function(x, criterion = "AIC") {
  x <- fill_internal_na(as.numeric(x)); n <- length(x)
  lags <- adf_default_lags(n)
  criterion <- if (identical(toupper(as.character(criterion)), "BIC")) "BIC" else "AIC"

  # ---- ADF, dans les deux spécifications déterministes ------------------------
  adf_of <- function(type, key) {
    r <- tryCatch(urca::ur.df(x, type = type, lags = lags, selectlags = criterion),
                  error = function(e) NULL)
    st <- if (!is.null(r)) .urdf_stat(r, key) else list(stat = NA_real_, cv5 = NA_real_)
    list(stat = st$stat, cv5 = st$cv5,
         reject = is.finite(st$stat) && is.finite(st$cv5) && st$stat <= st$cv5)
  }
  a_mu <- adf_of("drift", "tau2")     # constante seule
  a_tau <- adf_of("trend", "tau3")    # constante + tendance

  # ---- Phillips-Perron, mêmes deux spécifications -----------------------------
  pp_of <- function(model) {
    r <- tryCatch(urca::ur.pp(x, type = "Z-tau", model = model, lags = "short"),
                  error = function(e) NULL)
    st <- if (!is.null(r)) unname(r@teststat[1]) else NA_real_
    cv5 <- if (!is.null(r)) unname(r@cval[1, "5pct"]) else NA_real_
    list(stat = st, cv5 = cv5, reject = is.finite(st) && is.finite(cv5) && st <= cv5)
  }
  p_mu <- pp_of("constant")
  p_tau <- pp_of("trend")

  # ---- KPSS, les deux formes ---------------------------------------------------
  kget <- function(type) {
    k <- tryCatch(urca::ur.kpss(x, type = type), error = function(e) NULL)
    if (is.null(k)) return(list(stat = NA_real_, cv5 = NA_real_, reject = NA))
    st <- unname(k@teststat[1]); cv5 <- unname(k@cval[1, "5pct"])
    list(stat = st, cv5 = cv5, reject = is.finite(st) && is.finite(cv5) && st > cv5)
  }
  km <- kget("mu"); kt <- kget("tau")

  # ---- CONCORDANCE, appariement par appariement --------------------------------
  #
  #  · Stationnarité DE NIVEAU : ADF et PP avec constante rejettent la racine
  #    unitaire, et le KPSS de niveau ne rejette pas la stationnarité de niveau.
  #
  #  · Stationnarité AUTOUR D'UNE TENDANCE : ADF et PP avec tendance rejettent, le
  #    KPSS de niveau REJETTE (il subsiste bien une tendance dans la série), mais
  #    le KPSS de tendance ne la rejette pas. Les tests disent alors tous la MÊME
  #    chose — « pas de racine unitaire, mais une tendance déterministe » — et ce
  #    n'est donc pas une contradiction. Ce cas tombait auparavant dans
  #    « a_revoir » : l'utilisateur lisait « verdicts partiellement contradictoires »
  #    devant un diagnostic pourtant net, sans issue proposée. Le KPSS de tendance
  #    était calculé, affiché, et jamais lu.
  #
  # L'ordre compte : le niveau est examiné d'abord. Quand les deux lectures
  # tiennent, la plus simple l'emporte (aucune tendance à porter ensuite).
  level_ur <- isTRUE(a_mu$reject) && isTRUE(p_mu$reject)
  trend_ur <- isTRUE(a_tau$reject) && isTRUE(p_tau$reject)
  level_ok <- identical(km$reject, FALSE)   # identical() : un NA n'est pas un succès
  trend_ok <- identical(kt$reject, FALSE)

  confirmed_level <- level_ur && level_ok
  confirmed_trend <- trend_ur && isTRUE(km$reject) && trend_ok
  confirmed <- confirmed_level || confirmed_trend

  any_ur_reject <- isTRUE(a_mu$reject) || isTRUE(p_mu$reject) ||
                   isTRUE(a_tau$reject) || isTRUE(p_tau$reject)

  # CONTRADICTION, dans les DEUX sens. L'ancienne définition ne nommait que le
  # premier ; le second (aucun rejet de racine unitaire alors qu'un KPSS ne
  # rejette pas la stationnarité) est le cas classique de faible puissance, et il
  # laissait l'utilisateur devant un « a_revoir » muet.
  contra_ur_vs_kpss <- any_ur_reject && isTRUE(km$reject) && isTRUE(kt$reject)
  contra_kpss_vs_ur <- !any_ur_reject && (level_ok || trend_ok)
  contradictory <- !confirmed && (contra_ur_vs_kpss || contra_kpss_vs_ur)

  verdict <- if (confirmed_level) "stationnaire"
             else if (confirmed_trend) "stationnaire_tendance"
             else if (!any_ur_reject && isTRUE(km$reject)) "non_stationnaire"
             else "a_revoir"

  kind <- if (confirmed_level) "niveau" else if (confirmed_trend) "tendance" else NA_character_

  contradiction_fr <- if (!isTRUE(contradictory)) NA_character_
    else if (contra_ur_vs_kpss) paste(
      "Un test au moins rejette la racine unitaire, mais les deux KPSS rejettent la",
      "stationnarité, de niveau comme autour d'une tendance. Aucune des deux formes",
      "de stationnarité ne tient : il reste vraisemblablement une rupture non traitée,",
      "ou un retard mal choisi.")
    else paste(
      "Aucun test ne rejette la racine unitaire, alors que le KPSS ne rejette pas la",
      "stationnarité. C'est la situation classique de faible puissance : sur un",
      "échantillon court, ni l'un ni l'autre ne tranche. Allonger l'échantillon, ou",
      "décider explicitement de ce que vous retenez.")

  rule_fr <- paste(
    "Règle appliquée : chaque test de racine unitaire est lu contre le KPSS qui teste",
    "la même forme déterministe. Stationnaire DE NIVEAU si ADF et Phillips-Perron avec",
    "constante rejettent la racine unitaire et que le KPSS de niveau ne rejette pas ;",
    "stationnaire AUTOUR D'UNE TENDANCE si, avec constante et tendance, ils rejettent",
    "tandis que le KPSS de niveau rejette et que le KPSS de tendance, lui, ne rejette pas.")

  # `good_when_reject` dit à l'interface le SENS de chaque test : rejeter est un bon
  # signe pour ADF et PP (H0 = racine unitaire), un mauvais pour les KPSS
  # (H0 = stationnarité). Sans lui, l'interface peignait tout rejet en vert.
  # `spec` regroupe les lignes par appariement à l'affichage.
  row <- function(z, good, spec, h0, h1) list(
    stat = z$stat, cv5 = z$cv5, reject = z$reject,
    good_when_reject = good, spec = spec, h0_fr = h0, h1_fr = h1)

  ur_h0 <- "Racine unitaire (non stationnaire)."
  list(
    adf       = row(a_mu,  TRUE,  "niveau",   ur_h0, "Stationnaire autour d'une moyenne."),
    pp        = row(p_mu,  TRUE,  "niveau",   ur_h0, "Stationnaire autour d'une moyenne."),
    kpss_mu   = row(km,    FALSE, "niveau",   "Stationnaire de niveau.", "Non stationnaire."),
    adf_trend = row(a_tau, TRUE,  "tendance", ur_h0, "Stationnaire autour d'une tendance."),
    pp_trend  = row(p_tau, TRUE,  "tendance", ur_h0, "Stationnaire autour d'une tendance."),
    kpss_tau  = row(kt,    FALSE, "tendance", "Stationnaire autour d'une tendance.", "Non stationnaire."),
    verdict = verdict, confirmed = confirmed, contradictory = contradictory,
    contradiction_fr = contradiction_fr,
    stationarity_kind = kind, rule_fr = rule_fr, lags = lags, n = n)
}

# ------------------------------------------------------------------------------
# Verdicts qui valent « stationnaire » pour la SUITE du parcours.
#
# Une seule liste, lue par quatre endroits : la révélation des moments, la
# finalisation de l'étape, le statut du sous-parcours et le moteur de
# recommandation. Ces quatre lectures étaient jusqu'ici écrites séparément ; une
# divergence entre elles serait restée invisible jusqu'au blocage de
# l'utilisateur devant un bouton qui refuse sans dire pourquoi.
# ------------------------------------------------------------------------------
STAT_VERDICTS_OK <- c("stationnaire", "stationnaire_tendance", "assumé stationnaire")

#' Libellé français d'un verdict. L'ENUM ne doit jamais atteindre l'utilisateur :
#' « a_revoir », tiret bas compris, se lisait tel quel dans les messages.
#' Miroir de `VERDICT_FR` côté frontend (src/lib/verdicts.js).
STAT_VERDICT_FR <- c(
  stationnaire            = "stationnaire",
  stationnaire_tendance   = "stationnaire autour d'une tendance",
  `assumé stationnaire`   = "assumée stationnaire",
  a_revoir                = "à revoir",
  non_stationnaire        = "encore non stationnaire")

stat_verdict_fr <- function(v) {
  if (is.null(v) || length(v) != 1L || is.na(v)) return("non posé")
  unname(STAT_VERDICT_FR[as.character(v)]) %||% as.character(v)
}

#' La série porte-t-elle un verdict qui autorise la suite ?
#' @param row la ligne `context$stationarity[[serie]]`.
stat_is_stationary <- function(row) {
  if (isTRUE(row$assumed)) return(TRUE)
  v <- row$verdict
  !is.null(v) && length(v) == 1L && !is.na(v) && as.character(v) %in% STAT_VERDICTS_OK
}

# ==============================================================================
# VOLET ⑥ — Moments (enfin interprétables) & identification ARMA (Box-Jenkins)
# ==============================================================================

#' Moments d'une série stationnarisée : moyenne, variance, écart-type, asymétrie,
#' aplatissement.
#' `moments::kurtosis()` renvoie l'aplatissement BRUT, pas l'excès : une loi
#' normale y vaut 3, et non 0 (vérifié sur 200 000 tirages N(0,1) : 3,012). Sans
#' ce repère affiché, « Aplatissement = 3,01 » se lit comme une queue très
#' épaisse alors qu'il décrit une série parfaitement normale. On renvoie donc
#' AUSSI l'excès, et la convention est nommée.
series_moments <- function(x) {
  x <- as.numeric(x); x <- x[is.finite(x)]
  k <- tryCatch(moments::kurtosis(x), error = function(e) NA_real_)
  list(n = length(x), mean = mean(x), variance = stats::var(x), sd = stats::sd(x),
       skewness = tryCatch(moments::skewness(x), error = function(e) NA_real_),
       kurtosis = k, kurtosis_excess = if (is.finite(k)) k - 3 else NA_real_,
       kurtosis_convention_fr = "Aplatissement brut : une loi normale vaut 3 (et non 0).")
}

#' Identification ARMA à la Box-Jenkins sur la série STATIONNARISÉE : ordres (p, q)
#' suggérés par le nombre de retards initiaux significatifs de la PACF (p) et de
#' l'ACF (q), avec lecture française.
acf_pacf_identification <- function(x, period = 1L, lag_max = NULL) {
  x <- fill_internal_na(as.numeric(x)); n <- length(x)
  if (is.null(lag_max)) lag_max <- as.integer(min(max(10L, 2L * period), max(1L, floor(n / 3))))
  ci <- stats::qnorm(0.975) / sqrt(n)
  ac <- stats::acf(x, lag.max = lag_max, plot = FALSE, na.action = stats::na.pass)$acf[-1]
  pc <- stats::pacf(x, lag.max = lag_max, plot = FALSE, na.action = stats::na.pass)$acf
  ac <- as.numeric(ac); pc <- as.numeric(pc)

  # Retard de la DERNIÈRE corrélation de la salve initiale significative (là où la
  # fonction « se coupe »). Pour un AR(p), la PACF se coupe net à p tandis que
  # l'ACF DÉCROÎT (salve plus longue) ; pour un MA(q), c'est l'inverse. On compare
  # donc les deux points de coupure plutôt que de compter chacun isolément
  # (compter seul confondrait décroissance et coupure — une ACF d'AR(1) reste
  # significative sur plusieurs retards sans pour autant être un MA).
  lead_sig <- function(z) { k <- 0L; for (i in seq_along(z)) { if (is.finite(z[i]) && abs(z[i]) > ci) k <- i else break }; k }
  q_cut <- lead_sig(ac); p_cut <- lead_sig(pc)

  # PRUDENCE DES LIBELLÉS, mesurée et non supposée. La lecture par « point de
  # coupure » est la méthode de Box et Jenkins, et elle se trompe : sur 400 points
  # simulés, elle identifie correctement AR(1), AR(2), MA(1) et le bruit blanc,
  # mais rend « AR(1) » sur un MA(2) et « AR(3) » sur un ARMA(1,1) — les deux cas
  # où les deux fonctions décroissent ensemble. Écrire « signature d'un AR(p) »
  # affirmait donc, quatre fois sur six, quelque chose que le corrélogramme ne
  # démontre pas. Les ordres restent proposés (ils ouvrent la modélisation), mais
  # au conditionnel, et la comparaison par critère d'information est nommée comme
  # ce qui tranche vraiment.
  readings <- character(0)
  if (p_cut == 0 && q_cut == 0) {
    p <- 0L; q <- 0L
    readings <- c(readings, "Ni l'ACF ni la PACF ne montrent de structure marquée : un bruit blanc (ARMA(0,0)) est plausible, à confirmer à la modélisation.")
  } else if (q_cut == 0 || (p_cut > 0 && p_cut < q_cut)) {
    p <- min(p_cut, 3L); q <- 0L
    readings <- c(readings, sprintf("La PACF se coupe après le retard %d alors que l'ACF décroît progressivement : lecture compatible avec un AR(%d). Un MA d'ordre supérieur produit parfois le même dessin : la comparaison des critères d'information, à la modélisation, tranchera.", p, p))
  } else if (p_cut == 0 || q_cut < p_cut) {
    p <- 0L; q <- min(q_cut, 3L)
    readings <- c(readings, sprintf("L'ACF se coupe après le retard %d alors que la PACF décroît progressivement : lecture compatible avec un MA(%d). À confirmer par les critères d'information à la modélisation.", q, q))
  } else {
    p <- min(p_cut, 3L); q <- min(q_cut, 3L)
    readings <- c(readings, sprintf("ACF et PACF décroissent toutes deux sans coupure franche : un modèle ARMA mixte (p≈%d, q≈%d) est probable. C'est le cas où la lecture graphique est la moins sûre : ne retenez ces ordres que comme point de départ.", p, q))
  }

  if (period >= 2L && lag_max >= period) {
    if (is.finite(ac[period]) && abs(ac[period]) > ci)
      readings <- c(readings, sprintf("Un pic subsiste au retard saisonnier %d : une composante saisonnière (P/Q) pourra être ajoutée au modèle.", period))
  }

  list(p = as.integer(p), q = as.integer(q), ci = ci, lag_max = as.integer(lag_max),
       acf = ac, pacf = pc, readings_fr = readings)
}

# ==============================================================================
# Contexte : ruptures candidates & résolution des volets (statut du sous-parcours)
# ==============================================================================

#' Ruptures « conservées comme candidates » et encore « en attente » pour une
#' série (celles qui portent une indicatrice et attendent un verdict).
pending_breaks_for <- function(ctx, series) {
  brk <- ctx$anomalies$breaks %||% list()
  keep <- Filter(function(b) identical(b$series, series) &&
                   identical(b$decision, "conserver_candidat"), brk)
  keep
}

#' Indicatrices de rupture CONFIRMÉES d'une série (avec leur index k), à partir du
#' contexte (verdict) croisé avec les indicatrices figées dans « prepared ».
confirmed_break_indicators <- function(sid, sp, series) {
  ctx <- ctx_get(sid)
  brk <- ctx$anomalies$breaks %||% list()
  confirmed_dates <- vapply(Filter(function(b) identical(b$series, series) &&
      identical(b$verdict, "confirmée"), brk),
    function(b) b$date %||% NA_character_, character(1))
  inds <- sp$break_indicators[[series]] %||% list()
  out <- list()
  for (bi in inds) {
    if (!is.null(bi$date) && bi$date %in% confirmed_dates) {
      k <- bi$k
      if (is.null(k) || is.na(k)) k <- match(as.Date(bi$date), sp$dates)
      out[[length(out) + 1L]] <- list(date = bi$date, kind = bi$kind %||% "level",
                                      k = if (is.na(k)) NA_integer_ else as.integer(k))
    }
  }
  out
}

STAT_VOLET_FR <- c(trend = "Forme de tendance", seasonality = "Nature saisonnière",
                   unitroot = "Racine unitaire", transform = "Mise en stationnarité",
                   validation = "Validation")

#' État de résolution des volets ①→⑤ par série active, pour les pastilles du
#' sous-parcours et l'activation de « Continuer ». Le volet ⑥ n'est pas exigé ici.
stationarity_resolution <- function(sid, sp) {
  ctx <- ctx_get(sid)
  st <- ctx$stationarity %||% list()
  series <- names(sp$values)
  per_series <- lapply(series, function(s) {
    row <- st[[s]] %||% list()
    seas_exists <- isTRUE(ctx$exploration[[s]]$seasonality_exists$value)
    res <- c(
      trend        = !is.null(row$trend_form),
      seasonality  = (!seas_exists) || !is.null(row$seasonality_nature_temporal),
      unitroot     = !is.null(row$unitroot),
      transform    = !is.null(row$transform_plan),
      validation   = !is.null(row$verdict) || isTRUE(row$assumed))
    unresolved <- names(res)[!res]
    # Ce que `finish` exige VRAIMENT (routes/stationarity.R) : un verdict de
    # STAT_VERDICTS_OK. `validation` est plus laxiste : elle est vraie dès qu'un
    # verdict existe, fût-il « a_revoir ». Le bouton de finalisation s'appuyait
    # sur `validation` et laissait donc cliquer pour recevoir un 400 : cul-de-sac
    # sans indication de sortie.
    ready <- stat_is_stationary(row)
    action_fr <- if (ready) NA_character_
      else if (is.null(row$verdict))
        "lancer la validation croisée au volet ⑤"
      else
        paste0("le verdict est « ", row$verdict, " » : ajustez la mise en stationnarité ",
               "au volet ④ puis revalidez, ou assumez explicitement la stationnarité")
    list(series = s, label = sp_label(sp, s), resolved = all(res),
         unresolved_fr = unname(STAT_VOLET_FR[unresolved]), detail = as.list(res),
         verdict = row$verdict %||% NA_character_,
         ready_to_finish = ready, finish_action_fr = action_fr,
         seasonality_required = seas_exists)
  })
  list(all_resolved = all(vapply(per_series, function(x) x$resolved, logical(1))),
       # Distinct de `all_resolved` : c'est la condition que `finish` applique.
       ready_to_finish = all(vapply(per_series, function(x) isTRUE(x$ready_to_finish), logical(1))),
       per_series = per_series)
}
