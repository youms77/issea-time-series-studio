#!/usr/bin/env node
/* =============================================================================
   ISSEA Time Series Studio — Audit i18n
   -----------------------------------------------------------------------------
   Aucun test automatisé n'existe dans ce dépôt : ce script est le seul
   compteur objectif de progression du chantier de traduction (voir le plan
   d'i18n, section F). Il fait deux choses, sans dépendance externe :

     1. Compte le français résiduel : lignes contenant un caractère accenté,
        HORS commentaires, HORS src/i18n/ et src/content/ (déjà traités comme
        des dictionnaires bilingues), et HORS la liste d'exclusion des enums
        qui pilotent le contrôle de flux (voir plan, section D) — les traduire
        casserait la logique, pas seulement l'affichage.

     2. Compare les jeux de clés FR / EN de chaque espace de noms i18next
        (src/i18n/fr/*.json vs src/i18n/en/*.json) et signale les clés
        manquantes ou orphelines.

   Usage :  node scripts/i18n-audit.mjs
   Sortie non nulle si au moins une incohérence de clés est détectée (utile en
   CI plus tard) ; le compteur de français résiduel n'est, lui, qu'informatif :
   il ne peut retomber à zéro qu'à la toute fin du chantier (lot T7).
   ========================================================================== */

import { readFileSync, readdirSync, statSync } from 'node:fs'
import { join, relative, dirname, extname } from 'node:path'
import { fileURLToPath } from 'node:url'

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..')

const ACCENT_RE = /[éèàçùêôîûœÉÈÀÇÙÊÔÎÛŒëïüâäöÄÖÜ]/

// Valeurs françaises porteuses de logique (miroitées avec le backend R) :
// ne JAMAIS les compter comme du français résiduel à traduire.
const ENUM_LITERALS = [
  'stationnaire_tendance',
  'assumé stationnaire',
  'non_stationnaire',
  'stationnaire',
  'déterministe',
  'confirmée',
  'a_revoir',
]

const FRONTEND_EXCLUDED_DIRS = new Set(['node_modules', 'dist', 'i18n', 'content'])
const BACKEND_EXCLUDED_DIRS = new Set(['venv', 'data'])
// Catalogues de messages backend (backend/R/i18n.R, i18n_msg_*.R) : le pendant
// R de src/i18n/ côté frontend. Leur colonne fr = "..." est un dictionnaire,
// pas du français resté à traduire — même exclusion logique que i18n/ ci-dessus.
// `model_registry.R` rejoint la liste : depuis le lot T3, il EST le dictionnaire
// FRANÇAIS du registre de modèles (la surcouche anglaise vit dans
// i18n_msg_econometrics.R, sous MODEL_EN, parce que le registre est une constante
// évaluée au démarrage du serveur). Le compter comme du français « résiduel »
// gonflerait le compteur d'une dette qui n'existe pas. `ml_registry.R` le
// rejoint au lot T4, pour exactement la même raison (surcouche ML_MODEL_EN dans
// i18n_msg_ml.R).
// Lot T6 : la banque de questions de l'assistant IA est bilingue PAR
// CONSTRUCTION — chaque fiche porte `note_fr`/`note_en` et `sources_fr`/
// `sources_en` côte à côte (résolus à la lecture par .aq_note_text(), pas au
// chargement du fichier), et `ai_prompts.R` écrit chaque ligne de gabarit en
// paire `trv(fr, en)`. Le français qui y reste EST la moitié voulue d'un
// contenu bilingue, pas une dette de traduction : compter ces 4 fichiers
// gonflerait le compteur exactement comme le ferait model_registry.R.
const BACKEND_EXCLUDED_FILE_RE = /^(i18n(_msg_\w+)?|model_registry|ml_registry|ai_prompts|ai_question_bank|ai_bank_models|ai_bank_results)\.R$/

function walk(dir, excludedDirNames, exts, out = [], excludedFileRe = null) {
  let entries
  try {
    entries = readdirSync(dir)
  } catch {
    return out
  }
  for (const name of entries) {
    const full = join(dir, name)
    const st = statSync(full)
    if (st.isDirectory()) {
      if (excludedDirNames.has(name)) continue
      walk(full, excludedDirNames, exts, out, excludedFileRe)
    } else if (exts.includes(extname(name)) && !(excludedFileRe && excludedFileRe.test(name))) {
      out.push(full)
    }
  }
  return out
}

/** Retire grossièrement les commentaires JS (// et /* *\/) d'une ligne déjà
 *  isolée. Ne gère pas les cas pathologiques (chaîne contenant "//") : un
 *  compteur d'audit tolère l'approximation, un compilateur non. */
function stripJsLineComment(line) {
  const idx = line.indexOf('//')
  return idx === -1 ? line : line.slice(0, idx)
}

function stripRLineComment(line) {
  const idx = line.indexOf('#')
  return idx === -1 ? line : line.slice(0, idx)
}

function stripEnumLiterals(line) {
  let out = line
  for (const lit of ENUM_LITERALS) {
    out = out.split(`'${lit}'`).join('').split(`"${lit}"`).join('')
  }
  return out
}

function auditAccentedLines(files, { isJsLike }) {
  const offenders = []
  let totalLines = 0
  let inBlockComment = false

  for (const file of files) {
    const raw = readFileSync(file, 'utf8')
    const lines = raw.split(/\r?\n/)
    let fileCount = 0
    inBlockComment = false

    for (const rawLine of lines) {
      let line = rawLine

      if (isJsLike) {
        if (inBlockComment) {
          const endIdx = line.indexOf('*/')
          if (endIdx === -1) continue
          line = line.slice(endIdx + 2)
          inBlockComment = false
        }
        // Ligne ouvrant un commentaire de bloc sans le refermer : on ne garde
        // que la partie avant /*, et on bascule l'état pour les lignes suivantes.
        const startIdx = line.indexOf('/*')
        if (startIdx !== -1) {
          const endIdx = line.indexOf('*/', startIdx)
          if (endIdx === -1) {
            line = line.slice(0, startIdx)
            inBlockComment = true
          } else {
            line = line.slice(0, startIdx) + line.slice(endIdx + 2)
          }
        }
        line = stripJsLineComment(line)
      } else {
        line = stripRLineComment(line)
      }

      line = stripEnumLiterals(line)

      if (ACCENT_RE.test(line)) {
        fileCount++
        totalLines++
      }
    }

    if (fileCount > 0) offenders.push([relative(ROOT, file), fileCount])
  }

  offenders.sort((a, b) => b[1] - a[1])
  return { totalLines, offenders }
}

function flattenKeys(obj, prefix = '') {
  const keys = []
  for (const [k, v] of Object.entries(obj)) {
    const full = prefix ? `${prefix}.${k}` : k
    if (v && typeof v === 'object' && !Array.isArray(v)) {
      keys.push(...flattenKeys(v, full))
    } else {
      keys.push(full)
    }
  }
  return keys
}

function auditI18nKeys() {
  const frDir = join(ROOT, 'src', 'i18n', 'fr')
  const enDir = join(ROOT, 'src', 'i18n', 'en')
  let namespaces
  try {
    namespaces = readdirSync(frDir).filter((f) => f.endsWith('.json'))
  } catch {
    return { problems: [], namespaceCount: 0 }
  }

  const problems = []
  for (const ns of namespaces) {
    const frPath = join(frDir, ns)
    const enPath = join(enDir, ns)
    let frJson, enJson
    try {
      frJson = JSON.parse(readFileSync(frPath, 'utf8'))
    } catch (e) {
      problems.push(`${ns} : JSON français invalide (${e.message})`)
      continue
    }
    try {
      enJson = JSON.parse(readFileSync(enPath, 'utf8'))
    } catch {
      problems.push(`${ns} : espace de noms absent côté anglais (src/i18n/en/${ns} manquant)`)
      continue
    }

    const frKeys = new Set(flattenKeys(frJson))
    const enKeys = new Set(flattenKeys(enJson))

    const missingInEn = [...frKeys].filter((k) => !enKeys.has(k))
    const orphanInEn = [...enKeys].filter((k) => !frKeys.has(k))

    if (missingInEn.length > 0) {
      problems.push(`${ns} : ${missingInEn.length} clé(s) manquante(s) côté EN — ${missingInEn.slice(0, 8).join(', ')}${missingInEn.length > 8 ? '…' : ''}`)
    }
    if (orphanInEn.length > 0) {
      problems.push(`${ns} : ${orphanInEn.length} clé(s) orpheline(s) côté EN (absentes du FR) — ${orphanInEn.slice(0, 8).join(', ')}${orphanInEn.length > 8 ? '…' : ''}`)
    }
  }

  return { problems, namespaceCount: namespaces.length }
}

function main() {
  const frontendFiles = walk(join(ROOT, 'src'), FRONTEND_EXCLUDED_DIRS, ['.js', '.jsx'])
  const backendFiles = walk(join(ROOT, 'backend'), BACKEND_EXCLUDED_DIRS, ['.R'], [], BACKEND_EXCLUDED_FILE_RE)

  const frontendAudit = auditAccentedLines(frontendFiles, { isJsLike: true })
  const backendAudit = auditAccentedLines(backendFiles, { isJsLike: false })
  const keysAudit = auditI18nKeys()

  console.log('=== Audit i18n — ISSEA Time Series Studio ===\n')

  console.log(`Français résiduel — frontend (src/**/*.{js,jsx}, hors i18n/ et content/)`)
  console.log(`  lignes accentuées hors commentaires : ${frontendAudit.totalLines}`)
  for (const [file, count] of frontendAudit.offenders.slice(0, 15)) {
    console.log(`    ${String(count).padStart(4)}  ${file}`)
  }
  if (frontendAudit.offenders.length > 15) {
    console.log(`    … et ${frontendAudit.offenders.length - 15} autre(s) fichier(s)`)
  }

  console.log(`\nFrançais résiduel — backend (backend/**/*.R)`)
  console.log(`  lignes accentuées hors commentaires : ${backendAudit.totalLines}`)
  for (const [file, count] of backendAudit.offenders.slice(0, 15)) {
    console.log(`    ${String(count).padStart(4)}  ${file}`)
  }
  if (backendAudit.offenders.length > 15) {
    console.log(`    … et ${backendAudit.offenders.length - 15} autre(s) fichier(s)`)
  }

  console.log(`\nCohérence des clés i18next (${keysAudit.namespaceCount} espace(s) de noms)`)
  if (keysAudit.problems.length === 0) {
    console.log('  OK — aucune clé manquante ni orpheline.')
  } else {
    for (const p of keysAudit.problems) console.log(`  ✗ ${p}`)
  }

  console.log('')
  if (keysAudit.problems.length > 0) {
    console.log(`Échec : ${keysAudit.problems.length} incohérence(s) de clés à corriger.`)
    process.exit(1)
  }
  console.log('Incohérences de clés : aucune. Le compteur de français résiduel ci-dessus mesure la progression du chantier.')
}

main()
