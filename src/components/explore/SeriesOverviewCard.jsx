/* =============================================================================
   ISSEA Time Series Studio — SeriesOverviewCard (volet ① : lecture graphique)
   -----------------------------------------------------------------------------
   Une carte par série : la courbe (contrôles conservés — couleur, log, points,
   moyenne mobile, zoom de plage) + la CARTE D'IDENTITÉ (n, période, fréquence,
   extrêmes datés, manquants). AUCUN moment (voir ⓘ identity_card) : les moments
   d'une série non stationnaire dépendent du temps et n'estiment rien de stable.
   ========================================================================== */

import { useCallback, useState } from 'react'
import { TrendingUp } from 'lucide-react'
import { Card } from '../shared/ui.jsx'
import GgPlot from '../shared/GgPlot.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import PlotControls from './PlotControls.jsx'
import { exploreInfo } from '../../content/exploreInfo.js'
import { api } from '../../lib/api.js'

function fmtNum(x) {
  if (x == null || !isFinite(x)) return '—'
  const a = Math.abs(x)
  if (a !== 0 && (a < 0.01 || a >= 1e6)) return x.toExponential(2)
  return Number(x).toLocaleString('fr-FR', { maximumFractionDigits: 2 })
}

function Stat({ label, value, sub }) {
  return (
    <div className="min-w-0">
      <div className="text-[10.5px] uppercase tracking-wide text-subtle">{label}</div>
      <div className="font-mono tabular-nums text-[13px] text-fg truncate">{value}</div>
      {sub && <div className="text-[10.5px] text-subtle truncate">{sub}</div>}
    </div>
  )
}

export default function SeriesOverviewCard({ sid, name, label, widthIn = 8, bounds = null, identity = null, height = 260 }) {
  const [controls, setControls] = useState({ color: null, log_y: false, show_points: false, ma_order: 0, range: {} })
  const [meta, setMeta] = useState(null)
  const ctrlKey = JSON.stringify({ controls, widthIn, name })

  // `dims` vient de la mesure réelle du conteneur (ChartFrame) : le graphique
  // est rendu à la taille où il sera affiché, donc son texte garde partout la
  // même taille physique, en 1280 comme en 1920 px.
  const fetcher = useCallback(
    (theme, dims) => {
      const colors = {}
      if (controls.color) colors[name] = controls.color
      return api.explore.seriesPlot({
        sid, series: [name], theme,
        width_in: dims?.width_in ?? widthIn,
        height_in: dims?.height_in ?? Math.max(2.6, widthIn * 0.42),
        colors, log_y: controls.log_y, show_points: controls.show_points,
        ma_order: controls.ma_order, range: controls.range,
      })
    },
    // eslint-disable-next-line react-hooks/exhaustive-deps
    [sid, ctrlKey]
  )

  return (
    <Card className="p-4">
      <div className="flex items-center gap-2 mb-3">
        <span className="grid place-items-center w-6 h-6 rounded-token bg-accent-weak text-accent shrink-0">
          <TrendingUp size={13} strokeWidth={2} />
        </span>
        <h3 className="text-[14px] font-semibold text-fg truncate flex-1">{label}</h3>
        <InfoPopover entry={exploreInfo.identity_card} label="Pourquoi pas de moyenne ni de variance ?" />
      </div>

      <PlotControls value={controls} onChange={setControls} allowColor bounds={bounds} />
      <GgPlot fetcher={fetcher} height={height} onResult={setMeta} name={`serie_${label}`} />

      {meta?.log_refused && (
        <p className="mt-1 text-[11.5px] text-[var(--warning)] leading-snug">
          Échelle logarithmique ignorée : la série contient des valeurs nulles ou négatives.
        </p>
      )}

      {/* Carte d'identité */}
      {identity && (
        <div className="mt-4 pt-4 border-t border-border grid grid-cols-2 sm:grid-cols-3 gap-x-4 gap-y-3">
          <Stat label="Observations" value={fmtNum(identity.n)} sub={identity.freq_fr} />
          <Stat label="Début" value={identity.start} />
          <Stat label="Fin" value={identity.end} />
          <Stat label="Minimum" value={fmtNum(identity.min)} sub={identity.min_date} />
          <Stat label="Maximum" value={fmtNum(identity.max)} sub={identity.max_date} />
          <Stat
            label="Manquants"
            value={identity.missing > 0 ? fmtNum(identity.missing) : 'Aucun'}
            sub={identity.missing > 0 ? `${fmtNum(identity.missing_pct)} %` : null}
          />
        </div>
      )}
    </Card>
  )
}
