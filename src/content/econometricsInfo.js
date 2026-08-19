/* =============================================================================
   ISSEA Time Series Studio — Textes ⓘ de la Modélisation économétrique (TS-060)
   -----------------------------------------------------------------------------
   Justifications méthodologiques sourcées, affichées telles quelles par
   InfoPopover à côté du titre de la méthode / du test correspondant. Registre
   pédagogique cohérent avec les étapes 2→4 (un paragraphe, sources entre
   parenthèses). Rédigées pour cette phase (le prompt TS-060 ne fournit pas de
   textes verbatim, contrairement à TS-030/040/050).
   ========================================================================== */

export const econometricsInfo = {
  portmanteau_mv: {
    title: 'Le Portmanteau multivarié : reste-t-il de la dynamique dans les résidus du système ?',
    body:
      "Sur un modèle de système (VAR ou VECM), l'autocorrélation ne se lit pas équation par équation : un résidu de la première équation peut être corrélé au passé de la troisième. Le test de Portmanteau multivarié examine donc l'ensemble des autocorrélations et des corrélations croisées des résidus jusqu'à un certain nombre de retards, et les résume en une seule statistique. Sous l'hypothèse nulle, la dynamique du système a été entièrement capturée par les retards retenus ; un rejet signifie qu'il en reste, et le remède habituel est d'augmenter l'ordre de retard. La version ajustée est utilisée ici, car elle corrige le biais du test en petit échantillon. Le nombre de retards examinés n'est pas fixé une fois pour toutes : il s'adapte à la taille de l'échantillon et au nombre de variables, faute de quoi un système de quatre variables sur soixante observations consommerait plus de degrés de liberté que l'échantillon n'en offre. (Réf. : Lütkepohl, New Introduction to Multiple Time Series Analysis.)",
  },

  edgerton_shukur: {
    title: 'La contre-épreuve d’Edgerton-Shukur : le rejet tient-il en petit échantillon ?',
    body:
      "Ce test n'est lancé que si le Portmanteau a rejeté, et il ne sert pas à annuler ce rejet : il en mesure la solidité. C'est un test du multiplicateur de Lagrange, de la famille de Breusch-Godfrey, mais dans sa version F proposée par Edgerton et Shukur (1999). La distinction compte : la version usuelle, en khi-deux, rejette beaucoup trop souvent quand l'échantillon est court et les variables nombreuses, ce qui est exactement la situation d'une analyse macroéconomique annuelle. Si les deux tests rejettent, l'autocorrélation résiduelle est réelle et il faut augmenter l'ordre de retard. S'ils divergent, le rejet du Portmanteau tenait peut-être à la taille de l'échantillon, et l'on retient une réserve plutôt qu'un verdict. (Réf. : Edgerton & Shukur, 1999 ; Breusch, 1978 ; Godfrey, 1978.)",
  },

  jarque_bera_mv: {
    title: 'Jarque-Bera multivarié : la forme de la distribution des résidus du système',
    body:
      "La version multivariée du test compare l'asymétrie et l'aplatissement des résidus du système à ceux d'une loi normale, après les avoir orthogonalisés. Un rejet n'invalide pas le modèle : les coefficients restent estimés sans biais, et c'est la qualité des intervalles de prévision qui se dégrade, puisqu'ils sont construits sur l'hypothèse gaussienne. Quand le test rejette, sa décomposition est calculée : elle sépare les deux causes possibles, une distribution asymétrique ou des queues trop épaisses. La distinction n'est pas cosmétique, car le remède n'est pas le même, une transformation dans un cas, la prise en compte d'événements extrêmes dans l'autre. (Réf. : Lütkepohl ; Jarque & Bera, 1980.)",
  },

  arch_mv: {
    title: 'ARCH multivarié : la variance des résidus du système est-elle stable ?',
    body:
      "Le test examine si la variance des résidus, et leurs covariances, dépendent du passé. Un rejet signale de l'hétéroscédasticité conditionnelle : des périodes calmes et des périodes agitées se succèdent. Comme pour la normalité, cela ne remet pas en cause les coefficients estimés, mais rend les intervalles trop étroits dans les périodes agitées et trop larges dans les périodes calmes. Quand le test multivarié rejette, il est décliné équation par équation : localiser le problème change la lecture, car une seule variable turbulente ne se traite pas comme une turbulence générale du système. (Réf. : Engle, 1982 ; Lütkepohl.)",
  },

  inverse_roots_mv: {
    title: 'Les racines inverses et le cercle unité : une condition, pas un test',
    body:
      "Un modèle de système est stable si toutes les racines inverses de son polynôme caractéristique sont strictement à l'intérieur du cercle unité. Stable signifie ici que l'effet d'un choc finit par s'estomper ; si une racine sort du cercle, l'effet s'amplifie au lieu de s'éteindre, et les prévisions divergent. Attention à ce que cette carte est, et à ce qu'elle n'est pas : ce n'est pas un test statistique. Il n'y a ni hypothèse nulle ni p-value, seulement une condition algébrique sur les coefficients estimés, que l'on vérifie en lisant la position des points. Le cas du VECM est particulier et mérite qu'on s'y arrête : un système de k variables ayant r relations de cointégration porte exactement k moins r racines unitaires, par construction. Les voir sur le cercle n'y est donc pas un défaut, c'est la signature même du modèle. (Réf. : Lütkepohl ; Johansen, 1995.)",
  },

  vecm_roots: {
    title: 'Pourquoi un VECM porte des racines unitaires, et pourquoi c’est normal',
    body:
      "Le VECM décrit des séries qui ne sont pas stationnaires prises isolément, mais dont certaines combinaisons le sont : ce sont les relations de cointégration, au nombre de r. Les k moins r directions restantes portent, elles, des tendances stochastiques communes, et c'est exactement ce que traduisent les k moins r racines unitaires de sa représentation autorégressive. Appliquer à un VECM le critère du VAR, à savoir toutes les racines strictement à l'intérieur du cercle, conduirait donc à déclarer instable un modèle parfaitement spécifié. Ce que l'on vérifie ici est autre chose : que le nombre de racines sur le cercle correspond bien au rang retenu, et qu'aucune racine ne sort du cercle. Les tests d'hypothèses affichés en dessous portent sur la représentation VAR équivalente du VECM, qui est la forme sur laquelle ces tests sont définis. (Réf. : Johansen, 1995 ; Lütkepohl.)",
  },

  recommendations: {
    title: 'Pourquoi ces modèles vous sont recommandés',
    body:
      `Ce bandeau n'invente rien : il applique des règles de décision à ce que les étapes précédentes ont déjà établi et consigné dans la mémoire d'analyse. Le verdict de stationnarité (TS ou DS), la nature de la saisonnalité (déterministe ou stochastique), les ordres d'intégration d et D, l'identification ACF/PACF (p, q) et les ruptures confirmées orientent chacun vers une famille de modèles précise. C'est le principe directeur de l'application : l'analyse guide le modèle, et non l'inverse. Cliquer sur une recommandation ouvre le bon module avec le modèle présélectionné et ses paramètres pré-remplis ; libre à vous de les ajuster.`,
  },

  arima_family: {
    title: 'ARIMA / SARIMA : la démarche de Box-Jenkins',
    body:
      `Un modèle ARIMA(p, d, q) combine une part autorégressive (AR : la valeur dépend de ses p passés), une différenciation d (qui retire la tendance stochastique), et une part moyenne mobile (MA : la valeur dépend des q chocs passés). La version saisonnière SARIMA(p, d, q)(P, D, Q)ₛ ajoute la même mécanique aux fréquences saisonnières. Les ordres d et D viennent directement du verdict de stationnarisation ; p et q sont suggérés par la lecture de l'ACF et de la PACF (Box & Jenkins, 1970). Le principe de parcimonie invite à préférer les petits ordres : un modèle plus simple qui laisse des résidus « bruit blanc » est meilleur qu'un modèle surchargé.`,
  },

  inverse_roots: {
    title: 'Les racines inverses et le cercle unité',
    body:
      `Un processus AR est stationnaire, et un processus MA inversible, si et seulement si les racines inverses de leurs polynômes caractéristiques se situent toutes STRICTEMENT à l'intérieur du cercle unité. Ce graphique place chaque racine inverse dans le plan complexe : tant que les points restent dans le cercle, le modèle est bien posé. Un point qui s'approche du bord (module proche de 1) signale une forte persistance : le modèle « frôle » la non-stationnarité, et une différenciation supplémentaire mérite peut-être d'être envisagée.`,
  },

  half_life: {
    title: 'La demi-vie d\'un choc',
    body:
      `Dans un processus autorégressif, l'effet d'un choc ne disparaît pas d'un coup : il s'estompe géométriquement au rythme de la racine dominante ρ. La demi-vie est le nombre de périodes au bout duquel la moitié de l'effet initial s'est dissipée : elle vaut log(0,5) / log(ρ). Une demi-vie longue traduit une forte persistance (les chocs mettent du temps à se résorber) ; une demi-vie courte, un retour rapide à l'équilibre. Elle n'est définie que pour un processus stationnaire (ρ dans ]0, 1[).`,
  },

  ljung_box: {
    title: 'Ljung-Box : les résidus sont-ils un bruit blanc ?',
    body:
      `Un bon modèle a « épuisé » la structure temporelle : ce qu'il laisse derrière lui (les résidus) ne doit plus contenir d'autocorrélation exploitable. Le test de Ljung-Box (1978) examine conjointement les autocorrélations des résidus jusqu'à un horizon donné. On ne rejette PAS l'hypothèse nulle quand les résidus se comportent comme un bruit blanc, et c'est le résultat souhaité. Un rejet signale au contraire qu'il reste de la structure : le modèle est incomplet, et augmenter p ou q (ordinaire ou saisonnier) est indiqué. Les degrés de liberté du test sont diminués du nombre de paramètres estimés, régresseurs exogènes compris. Un SEUL retard décide, choisi selon la règle usuelle (2 fois la période en saisonnier, 10 sinon, et jamais plus du cinquième de l'échantillon) : tester plusieurs horizons puis retenir le plus défavorable ne teste plus au seuil annoncé, et fait rejeter des modèles corrects environ deux fois trop souvent.`,
  },

  cascade_confirmation: {
    title: 'Pourquoi un second test quand le premier rejette',
    body:
      `Un test statistique répond à une question précise par un seul chemin, avec ses angles morts. Jarque-Bera ne regarde que l'asymétrie et l'aplatissement, et rejette vite sur des résidus réels ; Ljung-Box somme des autocorrélations empiriques sans conditionner sur les régresseurs du modèle. Quand l'un d'eux rejette, cette application en calcule donc un second, d'une AUTRE famille, choisi pour le contexte : Breusch-Godfrey (test du multiplicateur de Lagrange) pour l'autocorrélation ; Shapiro-Wilk, Anderson-Darling ou Lilliefors pour la normalité, selon la taille de l'échantillon ; McLeod-Li ou Breusch-Pagan pour l'homoscédasticité, selon que le modèle porte ou non des régresseurs. Ce second test ne contredit pas le premier : il dit si le rejet TIENT. Les deux rejettent, le problème est réel et il faut y remédier. Ils divergent, le rejet est limite et n'appelle qu'une réserve. Le test primaire ne rejette pas, aucun second calcul n'est fait : chercher un test jusqu'à en trouver un qui rejette serait exactement l'erreur inverse. La contre-épreuve se lance à la demande, sous les graphiques, et jamais d'office : un rejet mérite d'abord d'être regardé sur l'ACF des résidus et le QQ-plot, qui montrent l'AMPLITUDE de l'écart là où une p-value ne dit que son existence.`,
  },

  jarque_bera: {
    title: 'Jarque-Bera : la normalité des résidus',
    body:
      `Le test de Jarque-Bera (1980) confronte l'asymétrie et l'aplatissement des résidus à ceux d'une loi normale. La normalité n'est pas nécessaire pour que les estimations soient valables, mais elle justifie l'inférence exacte (tests de Student, intervalles de confiance gaussiens). Un rejet n'invalide donc pas le modèle : il invite surtout à élargir les intervalles de prévision et à interpréter les p-values avec prudence, d'autant que la non-normalité résiduelle est fréquente sur données réelles (queues épaisses, quelques points extrêmes).`,
  },

  arch_lm: {
    title: 'ARCH-LM : la variance est-elle constante ?',
    body:
      `Le test du multiplicateur de Lagrange d'Engle (1982) cherche des « regroupements de volatilité » : des périodes calmes et des périodes agitées qui s'enchaînent, signe que la variance conditionnelle n'est pas constante. Sur les résidus d'un modèle de moyenne, un effet ARCH significatif ne remet pas en cause la moyenne estimée, mais indique qu'une part de l'information (la dynamique de la variance) reste à modéliser : c'est précisément le rôle des modèles GARCH du module Volatilité, vers lequel l'application vous oriente alors automatiquement.`,
  },

  cusum: {
    title: 'CUSUM : les paramètres sont-ils stables dans le temps ?',
    body:
      `Le test CUSUM (Brown, Durbin & Evans, 1975) cumule les résidus au fil du temps et compare cette somme cumulée à une bande de confiance. Si les paramètres du modèle sont stables sur toute la période, la trajectoire reste à l'intérieur de la bande. Un franchissement signale une instabilité, souvent une rupture structurelle que le modèle n'a pas prise en compte. C'est un complément visuel aux tests de rupture : là où ceux-ci datent une cassure, le CUSUM montre COMMENT l'écart s'accumule.`,
  },

  garch_persistence: {
    title: 'GARCH : persistance α + β et variance de long terme',
    body:
      `Dans un GARCH(1,1), la variance conditionnelle de demain dépend du choc d'aujourd'hui (coefficient α, effet ARCH) et de la variance d'aujourd'hui (coefficient β, effet GARCH). Leur somme α + β mesure la PERSISTANCE de la volatilité : plus elle est proche de 1, plus un pic de volatilité met de temps à se résorber. Tant que α + β < 1, la variance non conditionnelle (de long terme) est finie et bien définie ; lorsque α + β = 1, on tombe dans le cas IGARCH, où les chocs de volatilité ne s'estompent jamais complètement (Bollerslev, 1986 ; Engle & Bollerslev, 1986).`,
  },

  sign_bias: {
    title: 'Biais de signe (Engle-Ng) : faut-il un modèle à levier ?',
    body:
      `Sur les marchés financiers, une mauvaise nouvelle (choc négatif) fait souvent grimper la volatilité davantage qu'une bonne nouvelle de même ampleur : c'est l'effet de levier. Le test de biais de signe d'Engle et Ng (1993) détecte cette asymétrie dans les résidus d'un GARCH symétrique. S'il est significatif, un modèle asymétrique, EGARCH (Nelson, 1991) ou TGARCH/GJR (Glosten-Jagannathan-Runkle, 1993), est justifié : ces modèles laissent les chocs positifs et négatifs agir différemment sur la variance.`,
  },

  var_model: {
    title: 'VAR : dynamique conjointe de plusieurs séries',
    body:
      `Un modèle vectoriel autorégressif (Sims, 1980) traite plusieurs séries de façon symétrique : chacune dépend de ses propres retards ET des retards des autres, sans imposer a priori qui cause quoi. Il exige des séries stationnaires (on différencie au besoin) et un choix soigneux du nombre de retards p, arbitré par les critères d'information (AIC, HQ, SC/BIC, FPE). Le VAR est la porte d'entrée de l'analyse dynamique de l'étape 8 (fonctions de réponse impulsionnelle, décomposition de la variance, causalité de Granger). Sa stabilité se vérifie par les modules des racines, qui doivent tous être inférieurs à 1.`,
  },

  johansen: {
    title: 'Johansen : cointégration et choix VAR / VECM',
    body:
      `Deux séries non stationnaires peuvent partager une relation d'équilibre de long terme : elles dérivent chacune, mais restent liées : elles sont cointégrées. Le test de Johansen (1988, 1991) détermine le nombre de telles relations (le rang de cointégration) à partir de la statistique de trace et de la valeur propre maximale. S'il existe au moins une relation de cointégration, un VECM (modèle à correction d'erreur) est la bonne spécification : il sépare la dynamique de court terme de la force de rappel vers l'équilibre. En l'absence de cointégration, on estime plutôt un VAR sur les séries différenciées.`,
  },

  pesaran_bounds: {
    title: 'Test aux bornes de Pesaran : la relation de long terme',
    body:
      `Lorsque les variables ne partagent pas le même ordre d'intégration (certaines I(0), d'autres I(1)), le cadre de Johansen ne s'applique pas. Le test aux bornes de Pesaran, Shin et Smith (2001) autorise ce mélange : il teste l'existence d'une relation de niveau (cointégration) par un test de Fisher, comparé à DEUX bornes critiques. Si la statistique F dépasse la borne supérieure I(1), la relation de long terme est confirmée (le modèle ARDL/ECM est justifié) ; si elle est sous la borne inférieure I(0), il n'y a pas de relation ; entre les deux, le test est non concluant.`,
  },

  markov_switching: {
    title: 'Markov-Switching : des régimes qui reviennent',
    body:
      `Certaines séries alternent entre des régimes distincts (expansion et récession, faible et forte volatilité) sans que la transition soit une rupture unique et définitive. Le modèle à changements de régime de Hamilton (1989) suppose un état caché qui suit une chaîne de Markov : les paramètres (moyenne, variance, dynamique) changent selon le régime, et le modèle estime à la fois ces paramètres, la matrice de probabilités de transition, et la probabilité « lissée » d'être dans chaque régime à chaque date. À distinguer d'une rupture structurelle isolée, que l'on traite plutôt par une indicatrice dans un modèle standard.`,
  },

  hypotheses_validation: {
    title: 'Pourquoi valider les hypothèses ICI, après l\'estimation',
    body:
      `Un modèle n'est crédible que si ses hypothèses tiennent. Or beaucoup ne se vérifient qu'APRÈS l'estimation, sur les résidus : absence d'autocorrélation (Ljung-Box), normalité (Jarque-Bera), variance constante (ARCH-LM), stabilité (CUSUM). C'est pourquoi la validation vit dans cette page, au plus près de chaque modèle estimé. Un avertissement n'empêche jamais de continuer : il éclaire une limite à garder en tête. Le statut global (hypothèses satisfaites, avec réserves, ou violées) est mémorisé et vous sera rappelé au moment de la comparaison honnête des modèles, à l'étape 7.`,
  },
}

export default econometricsInfo
