/* =============================================================================
   ISSEA Time Series Studio — Textes ⓘ de l'exploration (TS-030 · VERSION 2)
   -----------------------------------------------------------------------------
   Les 10 textes d'information de l'étape Exploration, COPIÉS TELS QUELS depuis
   le prompt TS-030 (§ Textes ⓘ). Ils résument la justification méthodologique
   vérifiée (Box-Jenkins/Hyndman, Chen & Liu 1993, Nunes-Kuan-Newbold 1995,
   Perron 1989). Ne pas reformuler : chaque texte est affiché tel quel par
   InfoPopover à côté du titre de la méthode correspondante.
   ========================================================================== */

export const exploreInfo = {
  identity_card: {
    title: 'Pourquoi pas de moyenne ni de variance ici ?',
    body:
      "Pour une série non stationnaire, l'espérance et la variance dépendent du temps : la « moyenne » calculée sur tout l'échantillon mélange des régimes différents et n'estime aucun paramètre stable : elle n'a pas d'interprétation. C'est pourquoi cette carte ne présente que des repères qui ne supposent rien : taille, période couverte, fréquence, extrêmes, valeurs manquantes. Les moments (moyenne, variance, asymétrie, aplatissement) seront affichés à la fin de l'étape Stationnarisation, une fois la série rendue stationnaire : ils auront alors un sens.",
  },

  log_transform: {
    title: 'Pourquoi transformer (log / Box-Cox), et pourquoi avant tout le reste ?',
    body:
      "Une transformation se justifie quand la dispersion de la série croît avec son niveau : le nuage qui « s'ouvre en éventail », typique des séries économiques en croissance. Le logarithme stabilise cette variance et rend les variations interprétables en pourcentages. Elle se décide tôt, avant le traitement des anomalies et la stationnarisation, pour quatre raisons : (1) la transformation de Box-Cox exige des valeurs positives, or une série différenciée contient des valeurs négatives, et transformer après avoir différencié est impossible ; (2) la décomposition additive suppose un schéma additif : si la saisonnalité est multiplicative, il faut passer en log avant de décomposer ; (3) une croissance exponentielle régulière peut faire croire à des ruptures de pente fictives ; en log, elle devient une droite ; (4) les tests de racine unitaire supposent une variance d'erreur stable. C'est l'ordre canonique de la méthodologie de Box et Jenkins : stabiliser la variance, puis traiter la moyenne (différenciation), puis identifier le modèle. Attention : la transformation ne « traite » pas les valeurs atypiques : celles-ci relèvent des indicatrices d'intervention. Deux problèmes, deux outils. (Réf. : Box & Jenkins ; Hyndman & Athanasopoulos, Forecasting: Principles and Practice.)",
  },

  buys_ballot: {
    title: 'Le graphique moyenne–écart-type',
    body:
      "On découpe la série par cycle complet (par année pour une série mensuelle ou trimestrielle) et l'on calcule, pour chaque cycle, sa moyenne et son écart-type. Si l'écart-type croît à peu près linéairement avec la moyenne (pente significative de la droite ajustée), la dispersion est proportionnelle au niveau : le schéma est multiplicatif et la transformation logarithmique est indiquée. Si le nuage est plat, le schéma est additif et aucune transformation n'est nécessaire. Cette méthode, associée au tableau de Buys-Ballot dans la tradition francophone, est le diagnostic classique du choix additif/multiplicatif.",
  },

  guerrero: {
    title: 'Le λ de Box-Cox estimé (méthode de Guerrero)',
    body:
      "La famille de Box-Cox généralise les transformations usuelles par un paramètre λ : λ = 1 revient à ne rien transformer, λ = 0,5 à la racine carrée, λ = 0 au logarithme. La méthode de Guerrero choisit le λ qui rend la variabilité des sous-périodes la plus homogène possible. Lecture : λ proche de 0 → logarithme ; λ proche de 1 → aucune transformation ; valeur intermédiaire → transformation de Box-Cox avec ce λ. Ce diagnostic chiffré doit converger avec le diagnostic graphique moyenne–écart-type : quand les deux concordent, la décision est solide. (Réf. : Box & Cox, 1964 ; Guerrero, 1993.)",
  },

  decomposition: {
    title: 'Décomposer pour voir : tendance, saisonnalité, résidu',
    body:
      "La décomposition sépare la série en trois composantes : la tendance (le mouvement de fond), la composante saisonnière (le motif qui se répète à chaque cycle) et le résidu (ce qui reste). La méthode STL, fondée sur des régressions locales, est robuste et flexible. Elle est additive : si le schéma de la série est multiplicatif, on décompose son logarithme. Les jauges de force résument l'importance de chaque composante entre 0 et 1 : la force de tendance compare la variance du résidu à celle de la série désaisonnalisée, la force saisonnière fait de même avec la série détrendée. Ces forces sont descriptives : les verdicts formels (tests) viennent aux volets et étapes suivants. (Réf. : Cleveland et al., 1990 ; Hyndman & Athanasopoulos.)",
  },

  comovement: {
    title: 'Regarder plusieurs séries ensemble, sans encore les corréler',
    body:
      "Retenir plusieurs séries est un choix : il annonce que l'on cherche des interactions, pas seulement k analyses parallèles. Ce volet est le premier endroit où elles se regardent. Les trajectoires sont ramenées à une base 100 à la première date où toutes sont observées, faute de quoi une série exprimée en milliers de milliards écraserait toute autre sur le même axe. Le tableau de couverture dit ensuite sur quelle fenêtre le système est réellement observable : une seule série trouée ampute l'ensemble, car un modèle multivarié ne s'estime que sur les dates communes. Ce que ce volet ne fait délibérément PAS, c'est calculer le moindre coefficient de corrélation. Sur des séries de niveau non stationnaires, deux tendances parallèles suffisent à produire une corrélation proche de 1 sans qu'aucun lien n'existe : c'est la régression fallacieuse mise en évidence par Granger et Newbold (1974), et elle a fait écrire beaucoup de résultats faux. Les corrélations sont donc calculées à l'étape Stationnarisation, une fois les séries rendues stationnaires, où elles ont enfin un sens. (Réf. : Granger & Newbold, 1974.)",
  },

  trend_cycle: {
    title: 'Séparer tendance et cycle quand il n’y a pas de saison : le filtre de Hodrick-Prescott',
    body:
      "Sur une série annuelle, il n'y a qu'une observation par an : aucune composante saisonnière ne peut être extraite, et la décomposition en tendance, saison et résidu est sans objet. La question utile devient celle que se posent les macroéconomistes : quelle est la tendance de fond, et de combien la série s'en écarte-t-elle ? Le filtre de Hodrick-Prescott répond en cherchant la trajectoire qui reste au plus près de la série tout en étant la plus régulière possible ; le paramètre λ règle l'arbitrage entre ces deux exigences. Plus λ est grand, plus la tendance est rigide et plus l'écart (le cycle) absorbe de mouvement ; à la limite, la tendance devient une droite. La valeur par défaut suit la règle de Ravn et Uhlig (2002), λ = 6,25 × (observations par an)⁴, qui redonne les valeurs usuelles de 1600 en trimestriel et 129600 en mensuel. Deux limites à garder en tête, et elles sont réelles : le filtre est peu fiable aux deux extrémités de l'échantillon, là où il manque du passé ou du futur pour lisser, si bien que le cycle des dernières années est le moins sûr ; et Hamilton (2018) a montré que ce filtre peut engendrer des cycles qui ne sont dans aucune des données, purement produits par le lissage. Ce volet est donc une LECTURE, pas un verdict : rien n'est appliqué à vos données ici. (Réf. : Hodrick & Prescott, 1997 ; Ravn & Uhlig, 2002 ; Hamilton, 2018.)",
  },

  seasonality_existence: {
    title: 'Existe-t-il une saisonnalité ? Le test de Kruskal-Wallis',
    body:
      "Pour savoir si la saisonnalité existe, on compare les niveaux de la série entre les périodes du cycle (les douze mois, les quatre trimestres). Le graphique montre, pour chaque période, la boîte à moustaches des valeurs détrendées et le profil des moyennes. Le test de Kruskal-Wallis formalise la comparaison : sous H0, les distributions des périodes sont identiques (pas de saisonnalité) ; son rejet indique qu'au moins une période diffère systématiquement des autres. Le test est non paramétrique : il ne suppose ni normalité ni variance commune. Il s'applique sur la série détrendée : sans ce retrait préalable de la tendance, la comparaison des périodes serait contaminée par le mouvement de fond de la série.",
  },

  seasonality_nature: {
    title: 'De quelle nature est la saisonnalité ? Le graphique saisonnier superposé',
    body:
      "Une fois l'existence de la saisonnalité établie, ce graphique (une courbe par année, superposées sur le cycle) répond à la question de sa nature. Si l'amplitude du motif saisonnier reste stable d'une année à l'autre quel que soit le niveau de la série, le schéma est additif. Si l'amplitude grandit avec le niveau (les années hautes ont des cycles plus amples), le schéma est multiplicatif : c'est le même phénomène que détecte le graphique moyenne–écart-type, et les deux diagnostics doivent se confirmer mutuellement. La nature du schéma conditionne la suite : un schéma multiplicatif appelle le passage en logarithme, qui le rend additif.",
  },

  acf_pacf: {
    title: "Lire les autocorrélations d'une série non stationnaire : un diagnostic, pas une identification",
    body:
      "La fonction d'autocorrélation (ACF) mesure la corrélation de la série avec ses propres retards ; la version partielle (PACF) retire l'effet des retards intermédiaires. En toute rigueur, l'ACF théorique n'est définie que pour un processus stationnaire ; sur une série qui ne l'est pas encore, on lit la forme de l'ACF empirique comme un symptôme : une décroissance lente et quasi linéaire signale une forte persistance, la marque d'une tendance ; des pics aux retards saisonniers (12, 24, 36 en mensuel) qui ne s'éteignent pas signalent une saisonnalité persistante. L'usage de l'ACF/PACF pour identifier les ordres p et q d'un modèle ARMA viendra plus tard, sur la série stationnarisée uniquement : c'est l'ordre de la méthodologie de Box et Jenkins : différencier d'abord, identifier ensuite.",
  },

  outlier_candidates: {
    title: 'Pourquoi de simples « candidats » ?',
    body:
      "On ne peut pas juger qu'un point est aberrant en regardant la série en niveau : un point peut être extrême simplement parce que la tendance ou la saison l'ont porté là. Le repérage présenté ici est donc préliminaire : il marque les points dont le résidu de décomposition (ce qui reste une fois tendance et saisonnalité retirées) est anormalement grand. Le verdict rigoureux sera rendu à l'étape Préparation par la procédure de Chen et Liu (1993), qui estime conjointement un modèle ARIMA et les effets atypiques : l'anomalie y est jugée par rapport à ce que la dynamique de la série laissait prévoir, et classée par type : choc ponctuel (AO), changement de niveau (LS), changement transitoire (TC), choc innovationnel (IO). C'est la méthode qu'utilisent les systèmes de référence TRAMO-SEATS et X-13ARIMA-SEATS.",
  },

  break_candidates: {
    title: 'Ruptures : pourquoi le verdict attend l’analyse de stationnarité',
    body:
      "Les tests de rupture et les tests de racine unitaire se piègent mutuellement. D'un côté, une marche aléatoire sans aucune rupture ressemble à une série pleine de ruptures : appliqués à une série intégrée, les tests de rupture et les critères de sélection du nombre de ruptures en détectent de fictives (le problème du « spurious break », Nunes, Kuan & Newbold, 1995). De l'autre, une vraie rupture ignorée pousse le test de Dickey-Fuller à conclure à tort à la racine unitaire (Perron, 1989). Les ruptures repérées ici sont donc des candidates : le verdict sera rendu à l'étape Stationnarisation, conjointement avec le test de racine unitaire, grâce aux tests qui traitent les deux hypothèses ensemble (Zivot-Andrews, Perron).",
  },
}

export default exploreInfo
