# Jeu de démonstration : la transmission de la politique monétaire en zone euro

Fichier : `demo_zone_euro.csv` · 309 observations mensuelles · janvier 2000 à septembre 2025 ·
5 séries · aucune valeur manquante.

---

## L'idée économique

Quand une banque centrale relève son taux directeur, que se passe-t-il, et dans quel ordre ?
La théorie répond par une chaîne : le taux monte, le crédit se resserre, la masse monétaire
freine, l'activité ralentit, le chômage monte, et les prix finissent par céder. Cette chaîne
met des mois à se dérouler, et c'est précisément pour cela qu'elle ne se lit pas dans un
tableau de corrélations. Il faut un modèle de système.

Ce jeu de données réunit les cinq variables de ce mécanisme pour la zone euro, de l'entrée en
vigueur de l'euro à aujourd'hui. C'est le système macroéconomique le plus enseigné au monde,
celui des travaux de Christiano, Eichenbaum et Evans puis, pour l'Europe, de Peersman et
Smets. Il a une propriété rare pour un jeu pédagogique : le résultat qu'il produit est
**contre-intuitif**, et c'est ce qui le rend formateur.

---

## Les cinq variables

Toutes proviennent du portail de données de la Banque centrale européenne
(`data-api.ecb.europa.eu`), accessible sans compte ni clé d'API.

| Colonne | Ce que c'est | Clé SDMX | Correction saisonnière |
|---|---|---|---|
| `HICP` | Indice des prix à la consommation harmonisé, base 2015 = 100 | `ICP/M.U2.N.000000.4.INX` | **Aucune** (données brutes) |
| `Euribor_3M` | Taux interbancaire à 3 mois, en pourcentage | `FM/M.U2.EUR.RT.MM.EURIBOR3MD_.HSTA` | Sans objet (un taux) |
| `Industrial_Production` | Indice de production industrielle hors construction | `STS/M.I9.Y.PROD.NS0020.4.000` | Jours ouvrables |
| `Unemployment_Rate` | Taux de chômage, 15 à 74 ans, en pourcentage | `LFSI/M.I9.S.UNEHRT.TOTAL0.15_74.T` | **Oui**, à la source |
| `M3` | Agrégat monétaire M3, indice d'encours notionnels | `BSI/M.U2.Y.V.M30.X.I.U2.2300.Z01.E` | Oui |

### Le rôle de chacune

- **`Euribor_3M` est l'instrument.** Le taux directeur de la BCE n'est pas directement le taux
  auquel les banques se prêtent : l'Euribor 3 mois est le prix effectif de la liquidité à court
  terme, et c'est lui qui transmet la décision au reste de l'économie.
- **`M3` est la quantité.** Si la politique monétaire agit par le crédit, c'est là que l'effet
  doit apparaître en premier.
- **`Industrial_Production` est l'activité réelle.** L'industrie réagit plus vite et plus
  franchement que le PIB total, et elle est disponible en mensuel.
- **`Unemployment_Rate` est le marché du travail.** Il réagit tard : c'est la variable qui
  montre le mieux qu'un choc met des trimestres à se propager.
- **`HICP` est le prix.** L'objectif final de la banque centrale, et la variable qui bouge en
  dernier.

---

## Ce que les données disent réellement

Les propriétés ci-dessous ont été **vérifiées sur ce fichier**, pas supposées. Elles indiquent
ce que chaque étape du parcours devrait trouver.

### Saisonnalité (Kruskal-Wallis sur le mois, série différenciée)

| Série | p | Verdict |
|---|---|---|
| `HICP` | 2,4 × 10⁻³³ | **Saisonnalité franche** |
| `Euribor_3M` | 0,82 | Aucune |
| `Industrial_Production` | 0,94 | Aucune (corrigée à la source) |
| `Unemployment_Rate` | 0,90 | Aucune (corrigée à la source) |
| `M3` | 1,00 | Aucune |

Le HICP est le seul servi en données **brutes** par la BCE, et il porte donc une saisonnalité
massive : soldes de janvier et de juillet, énergie en hiver, tourisme en été. C'est
volontaire. Les volets de saisonnalité des étapes 2 et 4 ont ainsi de la matière réelle à
traiter, au lieu d'annoncer « sans objet » sur cinq séries pré-nettoyées.

### Ordre d'intégration (ADF avec tendance, puis contre-épreuve KPSS)

| Série | Niveau | Différence | Conclusion |
|---|---|---|---|
| `HICP` | ADF −0,27 (crit. −3,42) | ADF −12,30 | **I(1)** |
| `Euribor_3M` | ADF −2,15 | ADF −6,24 | **I(1)** |
| `Unemployment_Rate` | ADF −0,75 | ADF −6,11 | **I(1)** |
| `M3` | ADF −0,79 | ADF −6,43 | **I(1)** |
| `Industrial_Production` | ADF −4,23, KPSS 0,125 (crit. 0,146) | | **Stationnaire autour d'une tendance** |

**Le cas de la production industrielle est le plus intéressant du jeu.** Les deux tests sont
d'accord : l'ADF rejette la racine unitaire, et le KPSS ne rejette pas la stationnarité. La
série est donc trend-stationnaire, pas intégrée, alors que les quatre autres le sont. Un
utilisateur qui différencie tout par réflexe sur-différencie cette série et injecte une
moyenne mobile parasite dans ses résidus. La spécification appariée ADF plus KPSS que
l'étape 4 impose existe exactement pour attraper cela.

### Cointégration (Johansen, trace, constante, K = 2)

| Hypothèse | Statistique | Seuil 5 % |
|---|---|---|
| r = 0 | 168,52 | 76,07 |
| r ≤ 1 | 62,13 | 53,12 |
| r ≤ 2 | 18,75 | 34,91 |

**Rang retenu : r = 2.** Deux relations d'équilibre de long terme lient les cinq variables. La
première est la relation quantitative attendue entre la monnaie et les prix ; la seconde
s'interprète comme une règle de politique monétaire reliant le taux à l'activité et à
l'inflation. Un VECM est donc justifié, et un VAR en différences perdrait cette information de
long terme.

### Retard du VAR en niveaux

Schwarz retient 2, Hannan-Quinn 4, Akaike 13. Le désaccord est net et normal : Akaike
sur-paramètre en mensuel. C'est un cas d'usage direct du sélecteur de retard de l'étape 5.

---

## Ce que chaque étape du parcours peut en tirer

| Étape | Ce qu'il y a à faire |
|---|---|
| **1. Import** | Cinq séries mensuelles, colonne `date` déjà au format ISO. Réserver 12 à 24 observations de test. |
| **2. Exploration** | Le HICP monte sans discontinuer, la production oscille, le chômage dessine deux crises (2008 et 2020). Autocorrélations très persistantes, corrélations croisées décalées entre le taux et l'activité. |
| **3. Préparation** | Le choc Covid d'avril 2020 est un point atypique massif sur la production industrielle : le conserver ou le traiter est une vraie décision, pas un exercice. Ruptures structurelles attendues en 2008 et 2020. |
| **4. Stationnarisation** | Saisonnalité du HICP à retirer, quatre séries à différencier une fois, et la production industrielle à **ne pas** différencier. |
| **5. Modélisation** | SARIMA sur le HICP seul, puis VECM à rang 2 sur le système. Le désaccord AIC/BIC sur le retard est à trancher. |
| **6. Machine Learning** | Le taux et la monnaie font de bons prédicteurs retardés de l'inflation. Comparaison honnête avec la naïve saisonnière, qui est difficile à battre sur un indice de prix. |
| **7. Prévision** | Évaluation sur test réservé, à l'échelle d'origine. Diebold-Mariano entre SARIMA et VECM. |
| **8. Dynamique** | Le cœur du jeu, voir ci-dessous. |
| **9. Rapport** | Un récit complet, avec des décisions justifiées à chaque étape. |

---

## L'étape 8 et le *price puzzle*

Ordre de Cholesky conseillé pour commencer, du plus exogène au plus endogène :

```
Industrial_Production  ->  HICP  ->  M3  ->  Euribor_3M  ->  Unemployment_Rate
```

Cet ordre suppose que la banque centrale observe l'activité et les prix quand elle décide, et
que ni l'activité ni les prix ne réagissent au taux dans le mois même. C'est l'hypothèse
standard, et elle est discutable.

Simulez ensuite un choc positif sur `Euribor_3M` et regardez la réponse du `HICP`. Vous
observerez probablement que **les prix montent d'abord**, pendant plusieurs mois, avant de
baisser. C'est le *price puzzle*, documenté depuis Sims (1992) : un resserrement monétaire
semble faire monter l'inflation.

Il n'y a pas de miracle économique là-dedans. L'explication tenue pour la bonne est que la
banque centrale relève ses taux **parce qu'elle anticipe** une inflation que le modèle, lui,
ne voit pas encore. La variable manquante (les anticipations, souvent approchées par un indice
de prix des matières premières) contamine l'identification.

C'est pour cela que ce jeu de données a été choisi. Le résultat oblige à comprendre que
l'ordre de Cholesky **n'est pas un réglage**, mais une hypothèse d'identification qui décide
du résultat. Déplacez le HICP après l'Euribor dans l'éditeur d'ordre du volet ①, relancez, et
regardez à quel point les réponses changent. Une conclusion qui ne survit pas à ce test tient
à l'hypothèse, pas aux données, et le rapport doit le dire.

À vérifier ensuite : la décomposition de la variance dira quelle part de l'imprévisibilité de
l'inflation vient des chocs monétaires (elle est en général modeste, autour de 10 à 20 %),
et la causalité de Granger dira si le taux précède l'activité ou si c'est l'inverse, ce qui
est la question de la règle de Taylor.

---

## Les limites, écrites plutôt que masquées

1. **Les corrections saisonnières ne sont pas homogènes.** Le HICP est brut, le chômage et M3
   sont corrigés des variations saisonnières, la production industrielle seulement des jours
   ouvrables. Estimer un VAR sur un mélange de séries brutes et corrigées est une entorse
   méthodologique connue : elle biaise légèrement les réponses à court terme. La solution
   propre est de désaisonnaliser le HICP à l'étape 4, ce que la plateforme permet, et c'est
   la raison pour laquelle la série est fournie brute.
2. **La zone euro change de composition.** Le HICP et M3 portent la mention « changing
   composition » : le périmètre passe de 11 pays en 1999 à 20 aujourd'hui. Les ruptures que
   l'étape 3 détectera en 2001, 2007 et 2015 peuvent venir de là autant que de l'économie.
3. **Deux crises dominent la période.** 2008 et 2020 pèsent lourd dans l'estimation. Un VAR
   linéaire suppose que le mécanisme est le même en crise et hors crise, ce qui est fort. Le
   modèle à changement de régime de l'étape 5 permet d'en douter.
4. **La borne basse des taux.** De 2015 à 2022, l'Euribor est négatif et quasi immobile : sur
   cette sous-période, la politique monétaire passe par des instruments (achats d'actifs,
   guidage des anticipations) que ce jeu ne contient pas.

---

## Reconstituer le fichier

Les cinq séries se retéléchargent en interrogeant, pour chaque clé SDMX du tableau ci-dessus :

```
https://data-api.ecb.europa.eu/service/data/<CLE>?format=csvdata&startPeriod=1999-01
```

Les colonnes utiles sont `TIME_PERIOD` et `OBS_VALUE`. Elles doivent être lues **par nom** et
non par position : les dimensions SDMX diffèrent d'un flux à l'autre, si bien que `OBS_VALUE`
ne tombe pas dans la même colonne pour `ICP` et pour `BSI`. La fusion se fait sur
`TIME_PERIOD`, en intersection stricte, pour qu'aucune ligne ne soit partiellement vide.
