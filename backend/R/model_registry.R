# ==============================================================================
# ISSEA Time Series Studio — Registre de modèles (P5 / TS-060 · Phase 1)
# ------------------------------------------------------------------------------
# Clé de voûte de la Modélisation : UNE entrée par modèle, portant ses hypothèses,
# ses prérequis (règles lisibles), son schéma de paramètres (défauts + bornes) et
# le paquet R qui l'estime. La disponibilité (`available`) est calculée À CHAUD
# par vérification paresseuse du/des paquet(s) requis — un moteur absent ne fait
# jamais planter l'app : il ressort `available:false` avec une raison en français.
#
# Cinq modules (navbar horizontale, décision figée TS-002) :
#   lissage · univarie · multivarie · volatilite · avance
#
# Dépendances sourcées avant : import_helpers.R (%||%). Aucun objet R lourd n'est
# stocké ici — le registre est de la métadonnée pure, sérialisable telle quelle.
# ==============================================================================

# ---- Disponibilité paresseuse des paquets ------------------------------------

#' Un paquet est-il installé ? (sans le charger). Mémoïsé pour éviter de rescanner
#' la bibliothèque à chaque sérialisation du registre.
.PKG_CACHE <- new.env(parent = emptyenv())
pkg_available <- function(pkg) {
  if (is.null(pkg) || !nzchar(pkg)) return(TRUE)   # "base"/stats : toujours là
  if (pkg %in% c("base", "stats", "utils", "grDevices")) return(TRUE)
  hit <- .PKG_CACHE[[pkg]]
  if (!is.null(hit)) return(hit)
  ok <- requireNamespace(pkg, quietly = TRUE)
  .PKG_CACHE[[pkg]] <- ok
  ok
}

# ---- Constructeurs compacts d'entrées ----------------------------------------

#' Construit une définition de paramètre pour le schéma d'un modèle.
#'  type ∈ {int, number, bool, select}. `advanced` replie le champ côté frontend.
.p <- function(name, label_fr, type = "int", default = NULL, min = NULL, max = NULL,
               step = NULL, options = NULL, advanced = FALSE, help_fr = NULL) {
  out <- list(name = name, label_fr = label_fr, type = type,
              default = default, advanced = isTRUE(advanced))
  if (!is.null(min)) out$min <- min
  if (!is.null(max)) out$max <- max
  if (!is.null(step)) out$step <- step
  if (!is.null(options)) out$options <- options   # list of {value, label_fr}
  if (!is.null(help_fr)) out$help_fr <- help_fr
  out
}
.opt <- function(value, label_fr) list(value = value, label_fr = label_fr)

#' Construit une entrée du registre.
#'  requires_pkgs : vecteur de paquets qui doivent TOUS être présents pour que le
#'  modèle soit estimable (ex. VECM = urca + vars).
# `min_series` : nombre MINIMAL de séries que le modèle exige. Il n'existait pas,
# et seul `module == "multivarie"` distinguait un modèle de système : l'interface
# ne pouvait donc pas expliquer pourquoi un modèle était indisponible, ni le
# moteur de recommandation savoir ce qu'un jeu à k séries autorise. Le défaut, 1,
# laisse tous les modèles univariés inchangés.
.m <- function(id, label_fr, module, engine, requires_pkgs = character(0),
               hypotheses_fr = character(0), prerequisites_fr = character(0),
               params = list(), notes_fr = "", uses_xreg = FALSE, scale_fr = "",
               min_series = 1L) {
  list(id = id, label_fr = label_fr, module = module, engine = engine,
       requires_pkgs = requires_pkgs, hypotheses_fr = hypotheses_fr,
       prerequisites_fr = prerequisites_fr, params = params, notes_fr = notes_fr,
       uses_xreg = isTRUE(uses_xreg), scale_fr = scale_fr,
       min_series = as.integer(min_series),
       multivariate = identical(module, "multivarie") || as.integer(min_series) > 1L)
}

# ==============================================================================
# LE REGISTRE
# ==============================================================================

MODEL_REGISTRY <- list(

  # ---- Module 1 — Lissage & tendance -----------------------------------------
  .m("moyenne_mobile", "Moyenne mobile", "lissage", "stats::filter",
     requires_pkgs = character(0),
     hypotheses_fr = c(
       "Aucune hypothèse distributionnelle : lissage purement descriptif.",
       "Suppose une tendance localement régulière (fenêtre assez étroite pour la suivre)."),
     prerequisites_fr = c("Aucun (s'applique à la série de niveau)."),
     params = list(.p("order", "Ordre de la fenêtre", "int", 12, 2, 48,
                      help_fr = "Nombre de points de la moyenne glissante (centrée).")),
     notes_fr = "Repère visuel de tendance-cycle, pas un modèle prédictif à proprement parler.",
     scale_fr = "Série de niveau (préparée)."),

  .m("ses", "Lissage exponentiel simple (SES)", "lissage", "forecast::ses",
     requires_pkgs = "forecast",
     hypotheses_fr = c(
       "Série sans tendance ni saisonnalité marquées (niveau localement constant).",
       "Innovations non autocorrélées après lissage."),
     prerequisites_fr = c("Série sans tendance forte (sinon préférer Holt)."),
     params = list(.p("alpha", "α (lissage du niveau)", "number", NULL, 0, 1, 0.05,
                      advanced = TRUE,
                      help_fr = "Laisser vide pour une estimation automatique par vraisemblance.")),
     notes_fr = "Cas ETS(A,N,N). Le niveau est une moyenne pondérée à décroissance géométrique.",
     scale_fr = "Série de niveau (le modèle gère lui-même la structure)."),

  .m("holt", "Lissage de Holt (tendance)", "lissage", "forecast::holt",
     requires_pkgs = "forecast",
     hypotheses_fr = c(
       "Tendance localement linéaire, pas de saisonnalité.",
       "Innovations non autocorrélées."),
     prerequisites_fr = c("Série à tendance, sans saisonnalité (sinon Holt-Winters)."),
     params = list(
       .p("damped", "Tendance amortie", "bool", FALSE, advanced = TRUE,
          help_fr = "Amortit la pente à long terme (prévisions moins explosives)."),
       .p("alpha", "α (niveau)", "number", NULL, 0, 1, 0.05, advanced = TRUE),
       .p("beta", "β (pente)", "number", NULL, 0, 1, 0.05, advanced = TRUE)),
     notes_fr = "Cas ETS(A,A,N), ou ETS(A,Ad,N) si tendance amortie.",
     scale_fr = "Série de niveau."),

  .m("holt_winters", "Holt-Winters (tendance + saisonnalité)", "lissage", "forecast::hw",
     requires_pkgs = "forecast",
     hypotheses_fr = c(
       "Tendance ET saisonnalité présentes, de période connue.",
       "Saisonnalité additive OU multiplicative (à choisir selon la nature diagnostiquée).",
       "Innovations non autocorrélées."),
     prerequisites_fr = c("Série saisonnière (période ≥ 2)."),
     params = list(
       .p("seasonal", "Type de saisonnalité", "select", "additive",
          options = list(.opt("additive", "Additive"), .opt("multiplicative", "Multiplicative")),
          help_fr = "Multiplicative si l'amplitude saisonnière croît avec le niveau (diagnostic d'exploration)."),
       .p("damped", "Tendance amortie", "bool", FALSE, advanced = TRUE)),
     notes_fr = "Cas ETS(A,A,A) ou (A,A,M). La saisonnalité multiplicative exige une série strictement positive.",
     scale_fr = "Série de niveau (le lissage absorbe tendance et saison)."),

  .m("ets", "ETS (sélection automatique)", "lissage", "forecast::ets",
     requires_pkgs = "forecast",
     hypotheses_fr = c(
       "Cadre espace-état à innovations ; erreur/tendance/saison additives ou multiplicatives.",
       "Le meilleur triplet (E,T,S) est choisi par AICc."),
     prerequisites_fr = c("Aucun a priori : la structure est sélectionnée automatiquement."),
     params = list(.p("model", "Spécification (E,T,S)", "select", "ZZZ",
       options = list(.opt("ZZZ", "Automatique (AICc)"), .opt("AAA", "Additif complet"),
                      .opt("MAM", "Erreur/saison multipl., tendance add."), .opt("ANN", "Niveau seul (=SES)")),
       help_fr = "Z = laisser AICc décider pour cette composante.")),
     notes_fr = "Famille exponentielle unifiée (Hyndman et al.). Gère lui-même tendance et saison.",
     scale_fr = "Série de niveau."),

  .m("reg_tendance_dummies", "Régression tendance + dummies saisonniers", "lissage", "stats::lm",
     requires_pkgs = character(0), uses_xreg = TRUE,
     hypotheses_fr = c(
       "Le « modèle déterministe » : la série est stationnaire AUTOUR d'une tendance et d'un motif saisonnier fixes.",
       "Résidus i.i.d., homoscédastiques, non autocorrélés (à vérifier après estimation).",
       "Suppose un verdict TS (stationnaire autour d'une tendance déterministe)."),
     prerequisites_fr = c("Verdict de stationnarité de type TS (déterministe) recommandé."),
     params = list(
       .p("trend_degree", "Degré de la tendance", "int", 1, 0, 3,
          help_fr = "0 = pas de tendance, 1 = linéaire, 2 = quadratique, 3 = cubique. Pré-rempli depuis la forme retenue en stationnarisation."),
       .p("seasonal_dummies", "Indicatrices saisonnières", "bool", TRUE,
          help_fr = "Une indicatrice par position du cycle (déterministe).")),
     notes_fr = "Estimé par MCO. Les indicatrices de ruptures/atypiques confirmées peuvent être ajoutées en xreg.",
     scale_fr = "Série préparée (niveau) : la tendance est retirée par le modèle."),

  # ---- Module 2 — Univarié stochastique --------------------------------------
  .m("ar", "AR(p), autorégressif", "univarie", "forecast::Arima",
     requires_pkgs = "forecast", uses_xreg = TRUE,
     hypotheses_fr = c(
       "Série STATIONNAIRE.", "Processus autorégressif pur d'ordre p (PACF tronquée à p).",
       "Résidus = bruit blanc."),
     prerequisites_fr = c("Série stationnaire (ou d/D d'intégration fournis)."),
     params = list(.p("p", "Ordre AR (p)", "int", 1, 0, 10,
                      help_fr = "Pré-rempli depuis l'identification ACF/PACF de la stationnarisation.")),
     notes_fr = "Cas ARIMA(p,0,0). La demi-vie du choc est déduite de la racine dominante.",
     scale_fr = "Série stationnarisée (étape 4)."),

  .m("ma", "MA(q), moyenne mobile", "univarie", "forecast::Arima",
     requires_pkgs = "forecast", uses_xreg = TRUE,
     hypotheses_fr = c(
       "Série STATIONNAIRE.", "Processus moyenne mobile pur d'ordre q (ACF tronquée à q).",
       "Résidus = bruit blanc."),
     prerequisites_fr = c("Série stationnaire (ou d/D fournis)."),
     params = list(.p("q", "Ordre MA (q)", "int", 1, 0, 10,
                      help_fr = "Pré-rempli depuis l'identification ACF/PACF.")),
     notes_fr = "Cas ARIMA(0,0,q). Toujours inversible/stationnaire par construction.",
     scale_fr = "Série stationnarisée."),

  .m("arma", "ARMA(p,q)", "univarie", "forecast::Arima",
     requires_pkgs = "forecast", uses_xreg = TRUE,
     hypotheses_fr = c(
       "Série STATIONNAIRE.", "Mélange AR(p) + MA(q).", "Résidus = bruit blanc."),
     prerequisites_fr = c("Série stationnaire (ou d/D fournis)."),
     params = list(.p("p", "Ordre AR (p)", "int", 1, 0, 10),
                   .p("q", "Ordre MA (q)", "int", 1, 0, 10)),
     notes_fr = "Cas ARIMA(p,0,q). Parcimonie : privilégier de petits ordres.",
     scale_fr = "Série stationnarisée."),

  .m("arima", "ARIMA(p,d,q)", "univarie", "forecast::Arima",
     requires_pkgs = "forecast", uses_xreg = TRUE,
     hypotheses_fr = c(
       "Série INTÉGRÉE d'ordre d (DS) : d différences la rendent stationnaire.",
       "Structure ARMA(p,q) sur la série différenciée.", "Résidus = bruit blanc."),
     prerequisites_fr = c("Verdict DS (d ≥ 1) recommandé ; d pré-rempli depuis la stationnarisation."),
     params = list(
       .p("p", "Ordre AR (p)", "int", 0, 0, 10),
       .p("d", "Différenciation (d)", "int", 1, 0, 3,
          help_fr = "Pré-rempli depuis l'ordre d'intégration retenu."),
       .p("q", "Ordre MA (q)", "int", 1, 0, 10),
       .p("include_mean", "Inclure une constante", "bool", FALSE, advanced = TRUE,
          help_fr = "Dérive ; ignorée si d = 0 est faux et d ≥ 2.")),
     notes_fr = "Box-Jenkins. Estimé directement sur la série de niveau, la différenciation étant interne.",
     scale_fr = "Série préparée de niveau (la différenciation d est appliquée par le modèle)."),

  .m("sarima", "SARIMA(p,d,q)(P,D,Q)ₛ", "univarie", "forecast::Arima",
     requires_pkgs = "forecast", uses_xreg = TRUE,
     hypotheses_fr = c(
       "Série intégrée aux fréquences ordinaire (d) ET saisonnière (D).",
       "Structure ARMA ordinaire (p,q) ET saisonnière (P,Q) de période s.",
       "Résidus = bruit blanc, y compris aux retards saisonniers."),
     prerequisites_fr = c("Verdict DS avec saisonnalité STOCHASTIQUE (D ≥ 1) ; d/D pré-remplis."),
     params = list(
       .p("p", "AR ordinaire (p)", "int", 0, 0, 5), .p("d", "Diff. ordinaire (d)", "int", 1, 0, 2),
       .p("q", "MA ordinaire (q)", "int", 1, 0, 5),
       .p("P", "AR saisonnier (P)", "int", 0, 0, 2), .p("D", "Diff. saisonnière (D)", "int", 1, 0, 1),
       .p("Q", "MA saisonnier (Q)", "int", 1, 0, 2)),
     notes_fr = "Modèle « airline » (0,1,1)(0,1,1) par défaut pour une série mensuelle stochastique.",
     scale_fr = "Série préparée de niveau (différenciations d et D internes au modèle)."),

  .m("auto_arima", "Auto-ARIMA (sélection automatique)", "univarie", "forecast::auto.arima",
     requires_pkgs = "forecast", uses_xreg = TRUE,
     hypotheses_fr = c(
       "Mêmes hypothèses qu'ARIMA/SARIMA ; ordres (p,d,q)(P,D,Q) choisis par AICc.",
       "Les ordres d'intégration sont testés automatiquement (KPSS / OCSB)."),
     prerequisites_fr = c("Aucun a priori : la recherche est automatique (mais restreinte par d/D du contexte si fournis)."),
     params = list(
       .p("seasonal", "Autoriser une composante saisonnière", "bool", TRUE),
       .p("stepwise", "Recherche pas-à-pas (rapide)", "bool", TRUE, advanced = TRUE,
          help_fr = "Désactiver pour une recherche exhaustive (plus lente, parfois meilleure).")),
     notes_fr = "Utile comme référence automatique à confronter à l'identification manuelle.",
     scale_fr = "Série préparée de niveau."),

  .m("prophet", "Prophet (tendance + saisonnalités)", "univarie", "prophet::prophet",
     requires_pkgs = "prophet", uses_xreg = FALSE,
     hypotheses_fr = c(
       "Modèle additif décomposable : tendance par morceaux + saisonnalités de Fourier + effets calendaires.",
       "Robuste aux valeurs manquantes et aux points de rupture de tendance."),
     prerequisites_fr = c("Série datée à fréquence régulière ; particulièrement adapté aux séries longues à saisonnalités multiples."),
     params = list(
       .p("yearly", "Saisonnalité annuelle", "bool", TRUE),
       .p("weekly", "Saisonnalité hebdomadaire", "bool", FALSE),
       .p("changepoint_prior", "Souplesse de la tendance", "number", 0.05, 0.001, 0.5, 0.005, advanced = TRUE)),
     notes_fr = "Approche « analyste » de Facebook. Complémentaire, pas un modèle stochastique classique.",
     scale_fr = "Série de niveau (le modèle gère tendance et saison)."),

  # ---- Module 3 — Multivarié -------------------------------------------------
  .m("var", "VAR(p), vecteur autorégressif", "multivarie", "vars::VAR",
     requires_pkgs = "vars", uses_xreg = FALSE, min_series = 2L,
     hypotheses_fr = c(
       "Au moins 2 séries STATIONNAIRES (ou déjà différenciées).",
       "Chaque variable dépend de ses propres retards ET de ceux des autres.",
       "Résidus multivariés non autocorrélés (Portmanteau)."),
     prerequisites_fr = c("≥ 2 séries.", "Séries stationnaires : sinon différencier, ou passer au VECM si cointégration."),
     params = list(
       .p("p", "Nombre de retards (p)", "int", 1, 1, 12,
          help_fr = "À choisir par AIC/BIC/HQ (voir les pré-tests)."),
       .p("type", "Termes déterministes", "select", "const",
          options = list(.opt("const", "Constante"), .opt("trend", "Tendance"),
                         .opt("both", "Constante + tendance"), .opt("none", "Aucun")), advanced = TRUE)),
     notes_fr = "Base de l'analyse dynamique (IRF, FEVD, Granger) à l'étape 8.",
     scale_fr = "Séries stationnaires (différenciées si I(1) non cointégrées)."),

  .m("vecm", "VECM, modèle à correction d'erreur (Johansen)", "multivarie", "urca::ca.jo",
     requires_pkgs = c("urca", "vars"), uses_xreg = FALSE, min_series = 2L,
     hypotheses_fr = c(
       "≥ 2 séries intégrées de même ordre, I(1).",
       "Au moins une relation de COINTÉGRATION (équilibre de long terme).",
       "Rang de cointégration r déterminé par le test de Johansen (trace / valeur propre max)."),
     prerequisites_fr = c("≥ 2 séries I(1).", "Cointégration confirmée par Johansen (pré-test)."),
     params = list(
       .p("K", "Retards en niveau (K)", "int", 2, 2, 12,
          help_fr = "Retards du VAR sous-jacent ; le VECM en a K−1 en différences."),
       .p("ecdet", "Terme déterministe", "select", "const",
          options = list(.opt("const", "Constante dans la cointégration"),
                         .opt("trend", "Tendance"), .opt("none", "Aucun")), advanced = TRUE),
       .p("r", "Rang de cointégration (r)", "int", 1, 1, 3,
          help_fr = "Nombre de relations de cointégration retenues d'après Johansen.")),
     notes_fr = "Reparamétrisation d'un VAR cointégré : dynamique de court terme + force de rappel vers l'équilibre.",
     scale_fr = "Séries de niveau I(1) (le VECM travaille sur niveaux + différences)."),

  .m("ardl_ecm", "ARDL / ECM (bornes de Pesaran)", "multivarie", "dynlm::dynlm",
     requires_pkgs = "dynlm", uses_xreg = FALSE, min_series = 2L,
     hypotheses_fr = c(
       "Une variable dépendante, des régresseurs d'ordres d'intégration MIXTES I(0)/I(1) (mais aucun I(2)).",
       "Relation de long terme testée par le test aux bornes de Pesaran-Shin-Smith.",
       "Résidus non autocorrélés."),
     prerequisites_fr = c("Ordres d'intégration mixtes I(0)/I(1).", "Test aux bornes concluant à une relation de niveau."),
     params = list(
       .p("p", "Retards de la variable dépendante", "int", 1, 1, 6),
       .p("q", "Retards des régresseurs", "int", 1, 0, 6)),
     notes_fr = "Autorise le mélange I(0)/I(1) que le VECM interdit. La forme ECM sépare court et long terme.",
     scale_fr = "Séries de niveau (retards distribués)."),

  # ---- Module 4 — Volatilité (séries financières univariées) -----------------
  .m("arch", "ARCH(q)", "volatilite", "rugarch::ugarchfit",
     requires_pkgs = "rugarch", uses_xreg = FALSE,
     hypotheses_fr = c(
       "Rendements de moyenne ~ constante, mais VARIANCE conditionnelle changeante (regroupements de volatilité).",
       "σ²ₜ dépend des q chocs passés au carré.", "Effet ARCH significatif (pré-test ARCH-LM)."),
     prerequisites_fr = c("Effet ARCH significatif (ARCH-LM sur les rendements ou les résidus d'un modèle de moyenne)."),
     params = list(.p("q", "Ordre ARCH (q)", "int", 1, 1, 5),
                   .p("dist", "Loi des innovations", "select", "norm",
                      options = list(.opt("norm", "Normale"), .opt("std", "Student"),
                                     .opt("sstd", "Student asymétrique")), advanced = TRUE)),
     notes_fr = "Engle (1982). Cas GARCH(0,q). Rarement suffisant seul : souvent q élevé.",
     scale_fr = "Rendements (log-différences) de la série préparée."),

  .m("garch", "GARCH(p,q)", "volatilite", "rugarch::ugarchfit",
     requires_pkgs = "rugarch", uses_xreg = FALSE,
     hypotheses_fr = c(
       "Variance conditionnelle fonction des chocs² passés (q) ET des variances passées (p).",
       "Persistance α+β < 1 (variance non conditionnelle finie).", "Effet ARCH significatif."),
     prerequisites_fr = c("Effet ARCH significatif (pré-test ARCH-LM)."),
     params = list(.p("p", "Ordre GARCH (p)", "int", 1, 0, 3), .p("q", "Ordre ARCH (q)", "int", 1, 1, 3),
                   .p("dist", "Loi des innovations", "select", "norm",
                      options = list(.opt("norm", "Normale"), .opt("std", "Student"),
                                     .opt("sstd", "Student asymétrique")), advanced = TRUE)),
     notes_fr = "Bollerslev (1986). GARCH(1,1) suffit le plus souvent. α+β mesure la persistance.",
     scale_fr = "Rendements (log-différences)."),

  .m("egarch", "EGARCH(p,q), effet de levier", "volatilite", "rugarch::ugarchfit",
     requires_pkgs = "rugarch", uses_xreg = FALSE,
     hypotheses_fr = c(
       "log(σ²ₜ) modélisé : la variance reste positive sans contrainte sur les paramètres.",
       "ASYMÉTRIE : un choc négatif et un choc positif de même taille n'ont pas le même effet (levier).",
       "Justifié par un biais de signe significatif (test d'Engle-Ng)."),
     prerequisites_fr = c("Effet ARCH significatif.", "Asymétrie suspectée (biais de signe / levier)."),
     params = list(.p("p", "Ordre (p)", "int", 1, 1, 3), .p("q", "Ordre (q)", "int", 1, 1, 3),
                   .p("dist", "Loi des innovations", "select", "std",
                      options = list(.opt("norm", "Normale"), .opt("std", "Student"),
                                     .opt("sstd", "Student asymétrique")), advanced = TRUE)),
     notes_fr = "Nelson (1991). Le paramètre γ capte l'effet de levier (γ < 0 typique en actions).",
     scale_fr = "Rendements (log-différences)."),

  .m("tgarch", "TGARCH / GJR-GARCH, seuil de levier", "volatilite", "rugarch::ugarchfit",
     requires_pkgs = "rugarch", uses_xreg = FALSE,
     hypotheses_fr = c(
       "Variance à SEUIL : les chocs négatifs (mauvaises nouvelles) amplifient davantage la volatilité.",
       "Terme d'indicatrice γ·1(εₜ₋₁<0)·ε²ₜ₋₁.", "Asymétrie significative."),
     prerequisites_fr = c("Effet ARCH significatif.", "Asymétrie / effet de levier suspecté."),
     params = list(.p("p", "Ordre (p)", "int", 1, 1, 3), .p("q", "Ordre (q)", "int", 1, 1, 3),
                   .p("dist", "Loi des innovations", "select", "std",
                      options = list(.opt("norm", "Normale"), .opt("std", "Student"),
                                     .opt("sstd", "Student asymétrique")), advanced = TRUE)),
     notes_fr = "Glosten-Jagannathan-Runkle (1993), implémenté « gjrGARCH » dans rugarch. γ > 0 = levier.",
     scale_fr = "Rendements (log-différences)."),

  .m("igarch", "IGARCH, persistance intégrée", "volatilite", "rugarch::ugarchfit",
     requires_pkgs = "rugarch", uses_xreg = FALSE,
     hypotheses_fr = c(
       "Persistance UNITAIRE : α+β = 1 (un choc de volatilité ne s'estompe jamais complètement).",
       "Variance non conditionnelle non définie (mémoire longue de la volatilité)."),
     prerequisites_fr = c("Effet ARCH significatif.", "Persistance GARCH proche de 1 constatée."),
     params = list(.p("p", "Ordre (p)", "int", 1, 1, 3), .p("q", "Ordre (q)", "int", 1, 1, 3),
                   .p("dist", "Loi des innovations", "select", "norm",
                      options = list(.opt("norm", "Normale"), .opt("std", "Student")), advanced = TRUE)),
     notes_fr = "Contrainte α+β = 1 imposée. Proche de l'EWMA de RiskMetrics.",
     scale_fr = "Rendements (log-différences)."),

  # ---- Module 5 — Avancé -----------------------------------------------------
  .m("markov_switching", "Markov-Switching (changements de régime)", "avance", "MSwM::msmFit",
     requires_pkgs = "MSwM", uses_xreg = FALSE,
     hypotheses_fr = c(
       "Les paramètres changent selon un ÉTAT caché (régime) suivant une chaîne de Markov.",
       "Probabilités de transition constantes ; régimes récurrents (ex. expansion / récession).",
       "Résidus conditionnels à l'état = bruit blanc."),
     prerequisites_fr = c("Régimes récurrents suspectés (plutôt qu'une rupture unique et définitive)."),
     params = list(
       .p("k", "Nombre de régimes (k)", "int", 2, 2, 4),
       .p("p", "Ordre autorégressif par régime", "int", 1, 0, 4),
       .p("sw_var", "Variance changeante selon le régime", "bool", TRUE, advanced = TRUE)),
     notes_fr = "Hamilton (1989). Fournit la matrice de transition et les probabilités lissées d'être dans chaque régime.",
     scale_fr = "Série stationnarisée (modèle AR par régime)."),

  .m("reg_dynamique", "Régression dynamique (erreurs ARIMA)", "avance", "forecast::Arima",
     requires_pkgs = "forecast", uses_xreg = TRUE,
     hypotheses_fr = c(
       "Régression sur des variables explicatives (xreg) dont les ERREURS suivent un processus ARIMA.",
       "Corrige l'autocorrélation résiduelle d'une régression classique (sinon écarts-types biaisés).",
       "Régresseurs exogènes."),
     prerequisites_fr = c("Au moins une variable explicative (indicatrices de rupture/atypiques, calendrier, autre série)."),
     params = list(
       .p("p", "AR des erreurs (p)", "int", 1, 0, 5), .p("d", "Diff. (d)", "int", 0, 0, 2),
       .p("q", "MA des erreurs (q)", "int", 0, 0, 5)),
     notes_fr = "forecast::Arima avec xreg. Sépare l'effet des régresseurs de la dynamique du bruit.",
     scale_fr = "Série préparée + régresseurs (indicatrices du contexte)."),

  .m("espace_etat", "Modèle structurel espace-état", "avance", "KFAS::SSModel",
     requires_pkgs = "KFAS", uses_xreg = FALSE,
     hypotheses_fr = c(
       "Décomposition en composantes INOBSERVÉES : niveau local + tendance + saison, chacune bruitée.",
       "Estimation par filtre de Kalman (maximum de vraisemblance des variances).",
       "Perturbations gaussiennes indépendantes."),
     prerequisites_fr = c("Aucun a priori : les composantes sont estimées ; utile pour extraire une tendance/saison lisse."),
     params = list(
       .p("level", "Composante de niveau", "select", "trend",
          options = list(.opt("local", "Niveau local"), .opt("trend", "Tendance locale linéaire")),
          help_fr = "Marche aléatoire (niveau) ou marche aléatoire avec dérive changeante (tendance)."),
       .p("seasonal", "Composante saisonnière", "bool", TRUE)),
     notes_fr = "Modèle structurel de base (Harvey). Le filtre de Kalman fournit états lissés et intervalles.",
     scale_fr = "Série préparée de niveau (les composantes absorbent tendance et saison).")
)

# ==============================================================================
# Accès & sérialisation
# ==============================================================================

MODULES_ORDER <- c("lissage", "univarie", "multivarie", "volatilite", "avance")

#' Intitulé d'un module dans la langue de la requête. NOM HÉRITÉ mis à la retraite :
#' `MODULE_LABELS_FR` était une constante, donc figée au démarrage du serveur.
module_label <- function(mod) {
  if (mod %in% MODULES_ORDER) tr_(paste0("econ_module_", mod)) else mod
}

#' Retrouve une entrée du registre par id (NULL si absente).
registry_find <- function(id) {
  for (m in MODEL_REGISTRY) if (identical(m$id, id)) return(m)
  NULL
}

#' Disponibilité d'un modèle : tous ses paquets requis sont-ils installés ?
#' Renvoie list(available, unavailable_reason_fr).
model_availability <- function(m) {
  reqs <- m$requires_pkgs %||% character(0)
  missing <- reqs[!vapply(reqs, pkg_available, logical(1))]
  if (length(missing) == 0) {
    list(available = TRUE, unavailable_reason_fr = NA_character_)
  } else {
    list(available = FALSE, unavailable_reason_fr = tr_(
      "econ_model_unavailable",
      paste(vapply(missing, function(p) tr_("econ_quoted", p), character(1)), collapse = ", ")))
  }
}

#' Applique la surcouche anglaise (MODEL_EN, catalogue i18n_msg_econometrics.R)
#' à UNE entrée du registre. En français, l'entrée ressort telle quelle.
#'
#' Pourquoi ici, et pas dans MODEL_REGISTRY : ce registre est une constante
#' évaluée au source du fichier, donc AVANT toute requête. Y écrire des tr_()
#' figerait la langue au démarrage du serveur. registry_public(), elle, est
#' appelée à chaque appel — c'est le seul endroit où la langue est connue.
#' Un modèle sans entrée MODEL_EN reste en français : dégradation visible.
model_localize <- function(m) {
  if (!identical(lang_get(), "en")) return(m)
  en <- MODEL_EN[[m$id]]
  if (is.null(en)) return(m)
  if (!is.null(en$label)) m$label_fr <- en$label
  if (!is.null(en$notes)) m$notes_fr <- en$notes
  if (!is.null(en$scale)) m$scale_fr <- en$scale
  # Les vecteurs ne sont remplacés que s'ils ont la MÊME longueur : une traduction
  # incomplète laisserait sinon disparaître des hypothèses ou des prérequis.
  if (!is.null(en$hyp) && length(en$hyp) == length(m$hypotheses_fr %||% character(0)))
    m$hypotheses_fr <- en$hyp
  if (!is.null(en$pre) && length(en$pre) == length(m$prerequisites_fr %||% character(0)))
    m$prerequisites_fr <- en$pre
  if (!is.null(en$params) && length(m$params) > 0) {
    m$params <- lapply(m$params, function(p) {
      tp <- en$params[[p$name]]
      if (is.null(tp)) return(p)
      if (!is.null(tp$label)) p$label_fr <- tp$label
      if (!is.null(tp$help)) p$help_fr <- tp$help
      if (!is.null(tp$options) && !is.null(p$options)) {
        p$options <- lapply(p$options, function(o) {
          lbl <- tp$options[[as.character(o$value)]]
          if (!is.null(lbl)) o$label_fr <- lbl
          o
        })
      }
      p
    })
  }
  m
}

#' Registre PUBLIC (sérialisable) : métadonnée + disponibilité calculée à chaud,
#' groupé par module dans l'ordre figé de la navbar.
registry_public <- function() {
  entries <- lapply(MODEL_REGISTRY, function(m0) {
    m <- model_localize(m0)
    av <- model_availability(m)
    # `min_series` et `multivariate` font partie du contrat public : sans eux,
    # l'interface ne peut pas expliquer pourquoi un modèle exige plusieurs séries.
    c(m[c("id", "label_fr", "module", "engine", "hypotheses_fr",
          "prerequisites_fr", "params", "notes_fr", "uses_xreg", "scale_fr",
          "min_series", "multivariate")],
      list(available = av$available, unavailable_reason_fr = av$unavailable_reason_fr,
           requires_pkgs = as.list(m$requires_pkgs %||% character(0))))
  })
  modules <- lapply(MODULES_ORDER, function(mod) {
    mods <- Filter(function(e) identical(e$module, mod), entries)
    list(id = mod, label_fr = module_label(mod), models = mods)
  })
  list(modules = modules,
       n_models = length(entries),
       n_available = sum(vapply(entries, function(e) isTRUE(e$available), logical(1))))
}
