# =============================================================================
# ISSEA Time Series Studio, image unique servant le frontend ET l'API
#
# Un seul conteneur, une seule origine : plumber sert les fichiers compilés du
# frontend et répond sur /api. Pas de CORS, pas de reverse proxy, une seule URL
# à communiquer à un jury.
#
# Taille attendue : de l'ordre de 2,5 Go, dont environ 400 Mo pour le moteur
# d'impression PDF. C'est le prix d'une quarantaine de paquets R d'économétrie.
# Si l'hébergeur retenu impose une image plus légère, le premier levier est
# --build-arg WITH_PDF_ENGINE=false (voir plus bas), le second serait de
# retirer les modèles les plus lourds (rugarch, KFAS, lightgbm).
# =============================================================================

# -----------------------------------------------------------------------------
# Étape 1, frontend. Node ne sert qu'à produire dist/, il ne suit pas en prod.
# -----------------------------------------------------------------------------
FROM node:22-slim AS frontend

WORKDIR /build

# Le verrou n'est PAS copié, et c'est délibéré : celui du dépôt a été produit
# sous Windows, sans les variantes Linux de rollup. Avec lui, `npm ci` comme
# `npm install` échouent sur un runner Ubuntu sur
# « Cannot find module @rollup/rollup-linux-x64-gnu ». Résoudre à neuf coûte
# quelques dizaines de secondes et fonctionne partout.
COPY package.json ./
RUN npm install --no-audit --no-fund

COPY index.html vite.config.js tailwind.config.js postcss.config.js ./
COPY public/ ./public/
COPY src/ ./src/

RUN npm run build

# -----------------------------------------------------------------------------
# Étape 2, image finale.
#
# rocker/r-ver et non r-base : cette image configure R sur le Posit Public
# Package Manager, qui sert des BINAIRES Linux compilés à l'avance. Les
# quarante paquets s'installent en quelques minutes au lieu de se compiler
# pendant plus d'une heure, avec le risque qu'une compilation échoue.
# -----------------------------------------------------------------------------
FROM rocker/r-ver:4.5.1

# Le moteur d'impression PDF (Google Chrome sans interface) pèse à lui seul
# environ 400 Mo. L'application sait vivre sans : report_pdf_engine() renvoie
# alors « aucun moteur disponible » et les exports HTML et DOCX continuent de
# fonctionner. Le drapeau existe pour l'hébergeur qui plafonnerait la taille.
ARG WITH_PDF_ENGINE=true

# Bibliothèques système exigées par les paquets R. Les noms se lisent ainsi :
#   sodium/openssl/curl/xml2 -> comptes, jetons JWT, appels de l'assistant IA
#   freetype/harfbuzz/fribidi/png/jpeg/tiff -> rendu des graphiques (ragg, svglite)
#   rsvg -> conversion SVG vers PNG de l'export DOCX
#   cmake -> exigé si un paquet doit malgré tout se compiler (lightgbm)
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      libsodium-dev \
      libssl-dev \
      libcurl4-openssl-dev \
      libxml2-dev \
      libfontconfig1-dev \
      libfreetype6-dev \
      libharfbuzz-dev \
      libfribidi-dev \
      libpng-dev \
      libjpeg-dev \
      libtiff-dev \
      librsvg2-dev \
      libgomp1 \
      cmake \
      curl \
      gnupg \
      ca-certificates \
      fonts-dejavu-core \
 && rm -rf /var/lib/apt/lists/*

# Moteur d'impression du rapport PDF.
#
# POURQUOI GOOGLE CHROME ET NON CHROMIUM : sur Ubuntu 24.04, le paquet
# `chromium` n'est plus qu'une passerelle vers un snap, et snapd ne tourne pas
# dans un conteneur. Le dépôt officiel de Google fournit, lui, un vrai paquet
# Debian. report_render_pdf.R le trouve seul, par Sys.which("google-chrome").
RUN if [ "$WITH_PDF_ENGINE" = "true" ]; then \
      curl -fsSL https://dl.google.com/linux/linux_signing_key.pub \
        | gpg --dearmor -o /usr/share/keyrings/google-chrome.gpg && \
      echo "deb [arch=amd64 signed-by=/usr/share/keyrings/google-chrome.gpg] https://dl.google.com/linux/chrome/deb/ stable main" \
        > /etc/apt/sources.list.d/google-chrome.list && \
      apt-get update && \
      apt-get install -y --no-install-recommends google-chrome-stable && \
      rm -rf /var/lib/apt/lists/* ; \
    fi

# Les paquets R viennent AVANT le code applicatif : c'est la couche la plus
# longue à construire et la moins changeante, donc celle qu'il faut garder en
# cache d'une poussée à l'autre.
#
# R_INSTALL_STRICT fait échouer la construction si un paquet manque, au lieu de
# produire une image qui démarre puis tombe en panne à la première requête.
COPY backend/install_packages.R /tmp/install_packages.R
RUN R_INSTALL_STRICT=true Rscript /tmp/install_packages.R \
 && rm /tmp/install_packages.R

# Hugging Face Spaces exécute le conteneur sous un utilisateur non privilégié
# d'UID 1000. On s'aligne dessus. L'utilisateur est désigné par son NUMÉRO et
# non par son nom : certaines images de base en possèdent déjà un à cet UID.
RUN if ! id -u 1000 >/dev/null 2>&1; then useradd -m -u 1000 app; fi \
 && mkdir -p /home/app \
 && chown -R 1000:1000 /home/app

# TS_ENV=production impose la présence de TS_JWT_SECRET : sans lui, le serveur
# REFUSE de démarrer, plutôt que de signer les jetons avec un secret éphémère
# qui invaliderait toutes les sessions à chaque redémarrage.
#
# TS_DB_PATH pointe vers /tmp, le seul emplacement inscriptible garanti chez
# tous les hébergeurs. La base est donc remise à zéro à chaque redémarrage :
# c'est assumé pour une démonstration, et documenté dans le README.
ENV TS_ENV=production \
    PORT=7860 \
    TS_DIST_DIR=/app/dist \
    TS_DB_PATH=/tmp/issea-ts/app.db \
    HOME=/home/app \
    XDG_CACHE_HOME=/tmp/.cache \
    R_LIBS_USER=/usr/local/lib/R/site-library

WORKDIR /app

# L'ordre suit la fréquence de changement : le backend bouge plus souvent que
# le frontend compilé, donc il vient en dernier pour préserver le cache.
COPY --from=frontend /build/dist ./dist
COPY run.R ./run.R
COPY backend/ ./backend/

RUN chown -R 1000:1000 /app
USER 1000

EXPOSE 7860

# start-period généreux : plumber source une cinquantaine de fichiers R et
# ouvre la base avant d'écouter. Trente secondes ne suffisent pas toujours.
HEALTHCHECK --interval=30s --timeout=5s --start-period=120s --retries=3 \
  CMD curl -fsS "http://127.0.0.1:${PORT:-7860}/api/health" > /dev/null || exit 1

# ENTRYPOINT vidé explicitement : certaines images de la famille rocker en
# posent un (lanceur de RStudio Server) qui prendrait le pas sur ce CMD.
ENTRYPOINT []
CMD ["sh", "-c", "exec Rscript run.R"]
