/* =============================================================================
   ISSEA Time Series Studio — Volet ④ Saisonnalité
   -----------------------------------------------------------------------------
   Gauche : profil saisonnier moyen (boîtes détrendées + moyennes) + test de
   Kruskal-Wallis → EXISTENCE. Droite : graphique saisonnier superposé (une
   courbe/année) + lecture additive/multiplicative → NATURE. Avertissement si
   incohérence avec le volet ②. Si série non saisonnière : carte explicative.
   ========================================================================== */

import { useState } from 'react'
import { CalendarRange, Waves } from 'lucide-react'
import { Section, Card, Badge, Skeleton, Alert } from '../shared/ui.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import TestCard from '../shared/TestCard.jsx'
import SeriesActiveChips from './SeriesActiveChips.jsx'
import SvgFrame from './SvgFrame.jsx'
import useExplore from './useExplore.js'
import { exploreInfo } from '../../content/exploreInfo.js'
import { api } from '../../lib/api.js'

export default function VoletSaisonnalite({ sid, series, active, onActive }) {
  // Les deux graphiques occupent les deux colonnes d'une même grille : ils ont
  // donc la même largeur, et une seule mesure suffit. Elle est prise sur celui
  // de gauche, dont le cadre est monté quoi qu'il arrive (chargement, message
  // d'indisponibilité), et sert aux deux requêtes.
  const [dims, setDims] = useState({ width_in: 6, height_in: 3.6 })
  const ex = useExplore(
    (theme) => api.explore.seasonalityExistence({ sid, series: active, theme, ...dims }),
    [sid, active, dims.width_in]
  )
  const na = useExplore(
    (theme) => api.explore.seasonalityNature({ sid, series: active, theme, ...dims }),
    [sid, active, dims.width_in]
  )
  const e = ex.data
  const n = na.data
  const nonSeasonal = e && e.available === false && e.seasonal === false

  return (
    <Section
      eyebrow="Volet" title="Saisonnalité"
      subtitle="Deux questions distinctes : la saisonnalité existe-t-elle (test de Kruskal-Wallis sur la série détrendée) ? Et de quelle nature est-elle : additive ou multiplicative (graphique saisonnier superposé) ?"
    >
      <SeriesActiveChips series={series} active={active} onChange={onActive} />

      {nonSeasonal ? (
        <Alert tone="info" title="Série sans fréquence saisonnière">
          {e.message_fr} Ce volet est sans objet pour cette série ; vous pouvez continuer.
        </Alert>
      ) : (
        <div className="grid lg:grid-cols-2 gap-5 items-start">
          {/* Existence */}
          <div className="space-y-4">
            <Card className="p-4">
              <div className="flex items-center gap-2 mb-3">
                <span className="grid place-items-center w-6 h-6 rounded-token bg-accent-weak text-accent shrink-0">
                  <CalendarRange size={13} strokeWidth={2} />
                </span>
                <h3 className="text-[14px] font-semibold text-fg flex-1">Profil saisonnier moyen</h3>
                <InfoPopover entry={exploreInfo.seasonality_existence} />
              </div>
              <SvgFrame svg={e?.available ? e.svg : null} loading={ex.loading} error={ex.error}
                        message={e && !e.available ? e.message_fr : null} height={220}
                        name="profil_saisonnier" onDims={setDims} aspect={0.6} />
            </Card>

            {ex.loading ? (
              <Skeleton className="w-full rounded-token-md" height={180} />
            ) : e?.available ? (
              <TestCard
                name="Test de Kruskal-Wallis"
                h0={e.h0_fr} h1={e.h1_fr}
                stats={[
                  { label: 'H', value: Number(e.H).toFixed(2) },
                  { label: 'ddl', value: e.ddl },
                ]}
                pValue={e.p_value} reject={e.exists} verdict={e.verdict_fr}
                info={<InfoPopover entry={exploreInfo.seasonality_existence} />}
              />
            ) : null}
          </div>

          {/* Nature */}
          <div className="space-y-4">
            <Card className="p-4">
              <div className="flex items-center gap-2 mb-3">
                <span className="grid place-items-center w-6 h-6 rounded-token bg-accent-weak text-accent shrink-0">
                  <Waves size={13} strokeWidth={2} />
                </span>
                <h3 className="text-[14px] font-semibold text-fg flex-1">Graphique saisonnier superposé</h3>
                <InfoPopover entry={exploreInfo.seasonality_nature} />
              </div>
              <SvgFrame svg={n?.available ? n.svg : null} loading={na.loading} error={na.error}
                        message={n && !n.available ? n.message_fr : null} height={220}
                        name="graphique_saisonnier" />
            </Card>

            {na.loading ? (
              <Skeleton className="w-full rounded-token-md" height={120} />
            ) : n?.nature_available ? (
              <Card className="p-4">
                <div className="flex items-center gap-2 mb-2">
                  <Badge tone={n.nature === 'multiplicative' ? 'info' : 'neutral'}>
                    {n.nature === 'multiplicative' ? 'Multiplicative' : 'Additive'}
                  </Badge>
                  {n.low_confidence && <span className="text-[11px] text-subtle">confiance limitée (peu d'années)</span>}
                </div>
                <p className="text-[13px] text-muted leading-relaxed">{n.nature_fr}</p>
              </Card>
            ) : n && n.available ? (
              <Alert tone="neutral">{n.nature_message_fr}</Alert>
            ) : null}

            {n?.nature_available && n.coherent === false && (
              <Alert tone="warning" title="Diagnostics à confronter">{n.coherence_fr}</Alert>
            )}
          </div>
        </div>
      )}
    </Section>
  )
}
