/* =============================================================================
   ISSEA Time Series Studio — Volet ⑤ Autocorrélations descriptives
   -----------------------------------------------------------------------------
   ACF et PACF en DEUX graphiques distincts, sur deux colonnes (une seule colonne
   sous `lg`). Les constats de lecture sont rendus SOUS les graphiques, dans le
   flux de la page : ils étaient auparavant dessinés à l'intérieur du panneau
   ACF, où ils recouvraient les barres et n'étaient ni sélectionnables ni
   accessibles.

   C'est un diagnostic descriptif, pas une identification ARMA : celle-ci se fera
   sur la série stationnarisée, à l'étape 4.
   ========================================================================== */

import { useState } from 'react'
import { Waypoints } from 'lucide-react'
import { Section, Card } from '../shared/ui.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import SeriesActiveChips from './SeriesActiveChips.jsx'
import SvgFrame from './SvgFrame.jsx'
import useExplore from './useExplore.js'
import { exploreInfo } from '../../content/exploreInfo.js'
import { asArray } from '../../lib/normalize.js'
import { api } from '../../lib/api.js'

export default function VoletAutocorrelations({ sid, series, active, onActive }) {
  // Les deux corrélogrammes arrivent dans UNE réponse (mêmes données, même
  // bande de confiance) : un seul appel, deux SVG. Ils occupent les deux
  // colonnes d'une même grille, donc une seule mesure — prise sur l'ACF —
  // dimensionne les deux.
  const [dims, setDims] = useState({ width_in: 5.2, height_in: 3.2 })
  const { data, loading, error } = useExplore(
    (theme) => api.explore.acfPacf({ sid, series: active, theme, ...dims }),
    [sid, active, dims.width_in],
  )

  const readings = asArray(data?.readings_fr)

  return (
    <Section
      eyebrow="Volet" title="Autocorrélations"
      subtitle="La forme de l'ACF empirique se lit comme un symptôme : une décroissance lente trahit une tendance, des pics aux retards saisonniers une saisonnalité persistante."
    >
      <SeriesActiveChips series={series} active={active} onChange={onActive} />

      <div className="grid gap-5 lg:grid-cols-2">
        <Card className="p-4">
          <div className="flex items-center gap-2 mb-3">
            <span className="grid place-items-center w-6 h-6 rounded-token bg-accent-weak text-accent shrink-0">
              <Waypoints size={13} strokeWidth={2} />
            </span>
            <h3 className="text-[14px] font-semibold text-fg flex-1">ACF (autocorrélation simple)</h3>
            <InfoPopover entry={exploreInfo.acf_pacf} />
          </div>
          <SvgFrame svg={data?.svg_acf} loading={loading} error={error} height={230} name="acf"
                    onDims={setDims} aspect={0.62} />
        </Card>

        <Card className="p-4">
          <div className="flex items-center gap-2 mb-3">
            <span className="grid place-items-center w-6 h-6 rounded-token bg-accent-weak text-accent shrink-0">
              <Waypoints size={13} strokeWidth={2} />
            </span>
            <h3 className="text-[14px] font-semibold text-fg flex-1">PACF (autocorrélation partielle)</h3>
          </div>
          <SvgFrame svg={data?.svg_pacf} loading={loading} error={error} height={230} name="pacf" />
        </Card>
      </div>

      {/* Interprétation, séparée des graphiques. */}
      {readings.length > 0 && (
        <Card className="p-5 mt-5">
          <span className="eyebrow">Ce que l'on peut en lire</span>
          <ul className="mt-3 space-y-2.5">
            {readings.map((r, i) => (
              <li key={i} className="flex items-start gap-2.5 text-[13px] leading-relaxed">
                <span className="mt-1.5 w-1.5 h-1.5 rounded-full bg-accent shrink-0" />
                <span className="text-muted">{r}</span>
              </li>
            ))}
          </ul>
          {data?.period > 1 && (
            <p className="mt-3 pt-3 border-t border-border text-[12px] text-subtle leading-relaxed">
              Les retards multiples de {data.period} (les retards saisonniers) sont mis en évidence sur
              les corrélogrammes. La zone ombrée est la bande de non-significativité : une barre qui y
              reste est indistinguable de zéro.
            </p>
          )}
        </Card>
      )}
    </Section>
  )
}
