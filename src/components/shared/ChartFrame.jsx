/* =============================================================================
   ISSEA Time Series Studio — ChartFrame (cadre commun de tous les graphiques)
   -----------------------------------------------------------------------------
   Trois responsabilités, réunies ici pour que tout graphique de l'application se
   comporte pareil sans que chaque volet ait à y penser :

   1. ÉCHELLE HONNÊTE. Le backend R produit un SVG à une taille physique donnée
      (svglite écrit `width='576.00pt'`). Le CSS l'étirait ensuite à 100 % de la
      largeur du conteneur : sur un grand écran, un SVG de 768 px étalé sur
      1400 px voyait TOUT son texte grossir de 80 %. D'où des étiquettes d'axes
      énormes en plein écran, correctes en petite fenêtre.
      La correction est double :
        - `useMeasuredWidth` mesure le conteneur, et les graphiques qui savent
          se re-demander (mode `fetcher`) sont rendus à la bonne taille ;
        - pour les SVG déjà reçus (mode `svg`, produits par une action de
          l'utilisateur et non re-demandables), on plafonne l'agrandissement à
          1× : le dessin peut RÉTRÉCIR sur une fenêtre étroite, jamais grossir.

   2. TÉLÉCHARGEMENT. Bouton SVG (fidèle, vectoriel) et PNG (rendu à 2× pour
      l'insertion dans un document). Aucun aller-retour serveur : le SVG est
      déjà dans la page.

   3. CADRE. Titre optionnel, bouton ⓘ, états de chargement / vide / erreur,
      identiques partout.

   Les deux modes d'emploi :
     <ChartFrame fetcher={(theme, dims) => api...({ ...dims })} />   // responsive
     <ChartFrame svg={result.svg} />                                 // SVG reçu
   ========================================================================== */

import { useCallback, useEffect, useLayoutEffect, useMemo, useRef, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { ImageOff, Download, ChevronDown } from 'lucide-react'
import { useTheme } from '../../context/ThemeContext.jsx'
import { asText } from '../../lib/normalize.js'
import { Skeleton, cn } from './ui.jsx'

/* Un pouce CSS vaut 96 px : c'est la constante qui relie les pouces demandés au
   backend et les pixels mesurés dans la page. */
const PX_PER_INCH = 96

/* En deçà de cet écart, on ne re-demande pas le graphique : sans ce seuil, la
   moindre apparition de barre de défilement relancerait un rendu R. */
const RESIZE_THRESHOLD_PX = 24

/** Mesure la largeur utile d'un élément et la tient à jour au redimensionnement.
 *
 *  DEUX sources d'évènement, volontairement redondantes :
 *    - `ResizeObserver` capte les changements de mise en page à fenêtre
 *      CONSTANTE (ouverture d'un panneau latéral, repli du stepper, passage
 *      d'une colonne à deux) — un écouteur `resize` ne les verrait jamais ;
 *    - `window.resize` capte le redimensionnement de la fenêtre, y compris
 *      lorsque le ResizeObserver est mis en sommeil (onglet non composité,
 *      navigateur en arrière-plan), cas où il ne délivre aucun rappel.
 *  Le seuil et la temporisation évitent qu'un glissement de fenêtre ne
 *  déclenche une rafale de rendus R.
 *
 *  RÉFÉRENCE-FONCTION, et non `useRef`. Une page qui affiche d'abord un
 *  squelette (« if (!ctx) return <Skeleton/> ») monte son élément de mesure au
 *  DEUXIÈME rendu seulement. Avec un `useRef` et un effet à dépendances vides,
 *  l'effet s'exécutait alors que `ref.current` valait encore `null` : il
 *  repartait aussitôt, l'observateur n'était JAMAIS posé, et la largeur restait
 *  à zéro pour toute la vie de la page — le graphique arrivait au repli de
 *  8 pouces et laissait un vide à droite. React appelle une référence-fonction
 *  avec le nœud dès qu'il apparaît (et avec `null` au démontage) : l'effet se
 *  rejoue donc au bon moment.
 */
export function useMeasuredWidth() {
  const [el, setEl] = useState(null)
  const ref = useCallback((node) => setEl(node ?? null), [])
  const [width, setWidth] = useState(0)

  useLayoutEffect(() => {
    if (!el) return
    let timer = null

    const apply = (w) => {
      if (!w) return
      setWidth((prev) => (prev === 0 || Math.abs(w - prev) >= RESIZE_THRESHOLD_PX ? w : prev))
    }
    const measure = () => apply(el.getBoundingClientRect().width)
    const schedule = () => {
      if (timer) clearTimeout(timer)
      timer = setTimeout(measure, 180)
    }

    measure()
    const ro = new ResizeObserver(schedule)
    ro.observe(el)
    window.addEventListener('resize', schedule)
    return () => {
      if (timer) clearTimeout(timer)
      ro.disconnect()
      window.removeEventListener('resize', schedule)
    }
  }, [el])

  return [ref, width]
}

/** Dimensions à demander au backend pour remplir le conteneur mesuré.
 *
 *  À utiliser par les volets dont le SVG arrive DANS une réponse plus large
 *  (résultat d'un test, d'une transformation appliquée…) et ne peut donc pas
 *  passer par le mode `fetcher` de ChartFrame. Ils gardent leur appel existant
 *  et se contentent d'y injecter ces dimensions, plus de poser `ref` sur le
 *  conteneur du graphique :
 *
 *      const [chartRef, dims] = useChartDims(0.42)
 *      const { data } = useExplore((t) => api.x({ ..., ...dims }), [sid, dims.width_in])
 *      <div ref={chartRef}><SvgFrame svg={data?.svg} /></div>
 *
 *  Sans cela, le graphique reste figé à la largeur en dur demandée à l'origine
 *  et ne s'étire pas quand la fenêtre s'agrandit.
 *
 *  CAS DU GRAPHIQUE NÉ D'UNE ACTION (« Appliquer », « Détecter », « Traiter »).
 *  Là, le cadre du graphique n'existe PAS encore au moment de l'appel : il naît
 *  avec la réponse. Poser `ref` dessus mesure donc toujours trop tard — l'appel
 *  est parti avec la largeur par défaut (8 pouces = 768 px) et le SVG reçu, qui
 *  ne s'agrandit jamais au-delà de sa taille naturelle, laisse un vide à droite
 *  sur grand écran. La mesure doit précéder l'action : on pose `ref` sur une
 *  SONDE toujours montée, placée dans le même flux que le futur graphique.
 *
 *      const [probeRef, dims] = useChartDims(0.55, { insetPx: 32 })
 *      <div ref={probeRef} className="h-0" />        // sonde, toujours montée
 *      {result && <Card className="p-4"><SvgFrame svg={result.svg} /></Card>}
 *
 *  `insetPx` retire les rembourrages horizontaux qui séparent la sonde du
 *  conteneur réel du dessin (une Card `p-4` = 2 × 16 px). Le surestimer est sans
 *  gravité — le SVG trop large est simplement ramené à 100 % par le CSS ; le
 *  sous-estimer, lui, laisse revenir le vide.
 *
 *  `dims` est mémoïsé et sa largeur ne bouge que par paliers (seuil de
 *  `useMeasuredWidth`) : il peut donc servir directement de dépendance sans
 *  déclencher de rafale de requêtes.
 *
 *  TROISIÈME VALEUR RENVOYÉE, `measured` : faux tant que la sonde n'a rien
 *  mesuré (`dims` vaut alors le repli de 8 pouces, indiscernable d'une vraie
 *  mesure de 8 pouces). N'en ont besoin que les rares volets dont le graphique
 *  part TOUT SEUL au montage, sans clic : ils doivent attendre la mesure, faute
 *  de quoi leur unique appel — souvent le plus cher de l'application — arrive à
 *  la mauvaise taille et le redessin ne peut rien rattraper (le calcul n'est pas
 *  encore en cache au moment où la mesure tombe).
 */
export function useChartDims(
  aspect = 0.42,
  { minHeightIn = 2.4, maxHeightIn = 7, insetPx = 0, columns = 1, gapPx = 20 } = {}
) {
  const [ref, width] = useMeasuredWidth()
  const dims = useMemo(() => {
    // `columns` : quand la sonde mesure une rangée qui accueillera PLUSIEURS
    // graphiques côte à côte (avant/après, ACF/PACF), chacun ne reçoit qu'une
    // fraction de la largeur. Demander la largeur entière produirait un dessin
    // deux fois trop grand, donc un texte deux fois trop petit une fois réduit.
    const cols = Math.max(1, columns)
    const usable = width ? Math.max(0, width - insetPx - gapPx * (cols - 1)) : 0
    const widthIn = usable ? Math.max(2.4, usable / cols / PX_PER_INCH) : 8 / cols
    const heightIn = Math.min(maxHeightIn, Math.max(minHeightIn, widthIn * aspect))
    return { width_in: Number(widthIn.toFixed(2)), height_in: Number(heightIn.toFixed(2)) }
  }, [width, aspect, minHeightIn, maxHeightIn, insetPx, columns, gapPx])
  return [ref, dims, width > 0]
}

/* -------- Taille intrinsèque d'un SVG svglite ------------------------------- */
/* svglite écrit width/height en points (`576.00pt`). 1 pt = 1/72 pouce, et on
   affiche à 96 px/pouce : le facteur est donc 96/72 = 4/3. Un SVG sans unité
   est déjà en pixels. */
function intrinsicWidthPx(svgMarkup) {
  const m = /<svg[^>]*\swidth=['"]([\d.]+)(pt|px|in)?['"]/i.exec(svgMarkup || '')
  if (!m) return null
  const v = parseFloat(m[1])
  if (!isFinite(v) || v <= 0) return null
  const unit = (m[2] || 'px').toLowerCase()
  if (unit === 'pt') return v * (PX_PER_INCH / 72)
  if (unit === 'in') return v * PX_PER_INCH
  return v
}

/* -------- Téléchargements ---------------------------------------------------- */
function triggerDownload(blob, filename) {
  const url = URL.createObjectURL(blob)
  const a = document.createElement('a')
  a.href = url
  a.download = filename
  document.body.appendChild(a)
  a.click()
  a.remove()
  // Laisse au navigateur le temps de démarrer le téléchargement avant de
  // révoquer l'URL : révoquer immédiatement annule le transfert sur Safari.
  setTimeout(() => URL.revokeObjectURL(url), 4000)
}

/* Nom de fichier sûr. `\p{M}` (marques combinantes, drapeau `u`) retire les
   accents APRÈS décomposition NFD : sans cette étape, « Décomposition » finirait
   en « D_composition », l'accent étant balayé par le filtre alphanumérique. */
function safeName(name) {
  return (name || 'graphique')
    .normalize('NFD').replace(/\p{M}/gu, '')
    .replace(/[^a-zA-Z0-9._-]+/g, '_')
    .replace(/^_+|_+$/g, '')
    .slice(0, 80) || 'graphique'
}

function downloadSvg(markup, name) {
  const doc = markup.trim().startsWith('<?xml')
    ? markup
    : `<?xml version="1.0" encoding="UTF-8"?>\n${markup}`
  triggerDownload(new Blob([doc], { type: 'image/svg+xml;charset=utf-8' }), `${safeName(name)}.svg`)
}

/** PNG rendu à 2× sur un fond opaque : un PNG transparent collé dans un
 *  document Word au fond blanc rendrait le texte sombre illisible en thème
 *  sombre, et inversement. On peint donc la surface du thème courant. */
async function downloadPng(markup, name, background) {
  const width = intrinsicWidthPx(markup) || 900
  const hm = /<svg[^>]*\sheight=['"]([\d.]+)(pt|px|in)?['"]/i.exec(markup)
  let height = 500
  if (hm) {
    const v = parseFloat(hm[1])
    const unit = (hm[2] || 'px').toLowerCase()
    height = unit === 'pt' ? v * (PX_PER_INCH / 72) : unit === 'in' ? v * PX_PER_INCH : v
  }
  const scale = 2
  const blob = new Blob([markup], { type: 'image/svg+xml;charset=utf-8' })
  const url = URL.createObjectURL(blob)
  try {
    const img = await new Promise((resolve, reject) => {
      const i = new Image()
      i.onload = () => resolve(i)
      i.onerror = () => reject(new Error('SVG illisible'))
      i.src = url
    })
    const canvas = document.createElement('canvas')
    canvas.width = Math.round(width * scale)
    canvas.height = Math.round(height * scale)
    const ctx = canvas.getContext('2d')
    ctx.fillStyle = background || '#ffffff'
    ctx.fillRect(0, 0, canvas.width, canvas.height)
    ctx.drawImage(img, 0, 0, canvas.width, canvas.height)
    const png = await new Promise((res) => canvas.toBlob(res, 'image/png'))
    if (png) triggerDownload(png, `${safeName(name)}.png`)
  } finally {
    URL.revokeObjectURL(url)
  }
}

/* -------- Barre d'outils ------------------------------------------------------ */
function DownloadMenu({ markup, name }) {
  const { t } = useTranslation('common')
  const [open, setOpen] = useState(false)
  const ref = useRef(null)

  useEffect(() => {
    if (!open) return
    const onClick = (e) => { if (!ref.current?.contains(e.target)) setOpen(false) }
    const onKey = (e) => { if (e.key === 'Escape') setOpen(false) }
    window.addEventListener('mousedown', onClick)
    window.addEventListener('keydown', onKey)
    return () => {
      window.removeEventListener('mousedown', onClick)
      window.removeEventListener('keydown', onKey)
    }
  }, [open])

  const surface = typeof window !== 'undefined'
    ? getComputedStyle(document.documentElement).getPropertyValue('--surface').trim() || '#ffffff'
    : '#ffffff'

  return (
    <div ref={ref} className="relative">
      <button
        type="button"
        onClick={() => setOpen((v) => !v)}
        aria-haspopup="menu"
        aria-expanded={open}
        title={t('chart.download')}
        className={cn(
          'inline-flex items-center gap-1 px-1.5 py-1 rounded-token text-[11.5px] text-subtle',
          'hover:text-accent hover:bg-accent-weak transition-colors duration-token',
          'focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[var(--ring)]',
          open && 'text-accent bg-accent-weak',
        )}
      >
        <Download size={13} strokeWidth={2} />
        <ChevronDown size={11} strokeWidth={2} className={cn('transition-transform', open && 'rotate-180')} />
      </button>
      {open && (
        <div
          role="menu"
          className="absolute right-0 top-full mt-1 z-30 min-w-[132px] rounded-token-md border border-border bg-surface shadow-token-lg py-1"
        >
          <button
            role="menuitem"
            onClick={() => { downloadSvg(markup, name); setOpen(false) }}
            className="w-full text-left px-3 py-1.5 text-[12.5px] text-muted hover:text-fg hover:bg-surface-2"
          >
            {t('chart.svgImage')}
          </button>
          <button
            role="menuitem"
            onClick={() => { downloadPng(markup, name, surface); setOpen(false) }}
            className="w-full text-left px-3 py-1.5 text-[12.5px] text-muted hover:text-fg hover:bg-surface-2"
          >
            {t('chart.pngImage')}
          </button>
        </div>
      )}
    </div>
  )
}

/* -------- Rendu du SVG -------------------------------------------------------- */
/** Injecte le SVG en plafonnant son agrandissement à 1× (cf. point 1 en tête). */
export function SvgCanvas({ svg, className = '' }) {
  const maxW = intrinsicWidthPx(svg)
  return (
    <div
      className={cn('w-full [&>svg]:w-full [&>svg]:h-auto [&>svg]:block', className)}
      style={maxW ? { maxWidth: `${Math.round(maxW)}px` } : undefined}
      // SVG produit par notre propre backend (svglite) — injection contrôlée.
      dangerouslySetInnerHTML={{ __html: svg }}
    />
  )
}

/* -------- Composant principal -------------------------------------------------- */
export default function ChartFrame({
  // Mode « SVG déjà reçu »
  svg = null,
  // Mode « le cadre va chercher lui-même » : (theme, { widthIn, heightIn }) => Promise
  fetcher = null,
  aspect = 0.42,          // hauteur / largeur, utilisé en mode fetcher
  minHeightIn = 2.4,
  maxHeightIn = 7,
  svgKey = 'svg',
  deps = [],
  onResult = null,
  // Mode `svg` : remonte au parent les dimensions correspondant au conteneur
  // mesuré, pour qu'il puisse redemander SON graphique à la bonne taille.
  // Sans cela, un SVG déjà reçu reste figé à la largeur demandée à l'origine et
  // ne s'étire pas quand la fenêtre s'agrandit.
  onDims = null,
  // Présentation
  title = null,
  info = null,            // noeud React (ex. <InfoPopover .../>)
  name = 'graphique',     // nom de fichier au téléchargement
  height = 300,           // hauteur du squelette de chargement
  loading: loadingProp = false,
  error: errorProp = null,
  message = null,
  downloadable = true,
  emptyIcon: EmptyIcon = ImageOff,
  className = '',
  children = null,        // contenu additionnel sous le graphique
}) {
  const { t } = useTranslation('common')
  const { theme } = useTheme()
  const [ref, width] = useMeasuredWidth()
  const [fetched, setFetched] = useState(null)
  const [fetchMsg, setFetchMsg] = useState(null)
  const [loading, setLoading] = useState(Boolean(fetcher))
  const [error, setError] = useState(null)
  const onResultRef = useRef(onResult)
  onResultRef.current = onResult
  const onDimsRef = useRef(onDims)
  onDimsRef.current = onDims

  const depsKey = JSON.stringify(deps)

  // Remontée des dimensions mesurées (mode `svg`). `useMeasuredWidth` ne change
  // `width` que par paliers, donc cet effet ne se rejoue pas en rafale pendant
  // un glissement de fenêtre.
  useEffect(() => {
    if (!width || !onDimsRef.current) return
    const widthIn = Math.max(2.4, width / PX_PER_INCH)
    const heightIn = Math.min(maxHeightIn, Math.max(minHeightIn, widthIn * aspect))
    onDimsRef.current({
      width_in: Number(widthIn.toFixed(2)),
      height_in: Number(heightIn.toFixed(2)),
    })
  }, [width, aspect, minHeightIn, maxHeightIn])

  const load = useCallback(async (signal) => {
    if (!fetcher || !width) return
    setLoading(true); setError(null); setFetchMsg(null)
    const widthIn = Math.max(2.4, width / PX_PER_INCH)
    const heightIn = Math.min(maxHeightIn, Math.max(minHeightIn, widthIn * aspect))
    try {
      const res = await fetcher(theme, {
        widthIn, heightIn,
        width_in: Number(widthIn.toFixed(2)),
        height_in: Number(heightIn.toFixed(2)),
      })
      if (signal?.cancelled) return
      setFetched(asText(res?.[svgKey]))
      // asText, pas `|| null` : un message_fr absent arrive en objet vide `{}`
      // depuis R, qui est truthy et casserait le rendu.
      setFetchMsg(asText(res?.message_fr))
      onResultRef.current?.(res)
    } catch (e) {
      if (!signal?.cancelled) {
        setError(e?.message || t('chart.renderFailed'))
        setFetched(null)
      }
    } finally {
      if (!signal?.cancelled) setLoading(false)
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [fetcher, theme, width, aspect, minHeightIn, maxHeightIn, svgKey])

  useEffect(() => {
    if (!fetcher) return
    const signal = { cancelled: false }
    load(signal)
    return () => { signal.cancelled = true }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [load, depsKey])

  const markup = fetcher ? fetched : asText(svg)
  const isLoading = fetcher ? (loading || !width) : loadingProp
  const shownError = asText(fetcher ? error : errorProp)
  const shownMessage = asText(fetcher ? fetchMsg : message)

  const header = (title || info || (downloadable && markup)) && (
    <div className="flex items-center gap-2 mb-2.5">
      {title && <h3 className="text-[14px] font-semibold text-fg flex-1 min-w-0 truncate">{title}</h3>}
      {!title && <div className="flex-1" />}
      {info}
      {downloadable && markup && <DownloadMenu markup={markup} name={name} />}
    </div>
  )

  return (
    <div ref={ref} className={cn('w-full min-w-0', className)}>
      {header}
      {isLoading ? (
        <Skeleton className="w-full rounded-token-md" height={height} />
      ) : shownError || !markup ? (
        <div
          className="w-full grid place-items-center rounded-token-md border border-dashed border-border bg-surface-2 text-center px-6"
          style={{ minHeight: height }}
        >
          <div>
            <EmptyIcon size={20} strokeWidth={1.7} className="mx-auto mb-2 text-subtle" />
            <p className="text-[13px] text-muted leading-relaxed max-w-sm">
              {shownError || shownMessage || t('chart.unavailable')}
            </p>
          </div>
        </div>
      ) : (
        <SvgCanvas svg={markup} />
      )}
      {children}
    </div>
  )
}
