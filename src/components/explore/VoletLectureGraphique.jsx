/* =============================================================================
   ISSEA Time Series Studio — Volet ① Lecture graphique
   -----------------------------------------------------------------------------
   Grille dynamique des séries (2 colonnes ; dernière pleine largeur si impair ;
   1 colonne sur mobile) : courbe + carte d'identité par série. Aucun moment.
   ========================================================================== */

import { useMemo } from 'react'
import { Section } from '../shared/ui.jsx'
import SeriesChips from './SeriesChips.jsx'
import ExploreGrid from './ExploreGrid.jsx'
import SeriesOverviewCard from './SeriesOverviewCard.jsx'
import useExplore from './useExplore.js'
import { api } from '../../lib/api.js'

export default function VoletLectureGraphique({ sid, seriesList, labels, bounds, selected, onSelectedChange }) {
  const key = selected.join('|')
  const { data } = useExplore((/* theme */) => api.explore.identityCard(sid, selected), [sid, key])

  const identities = useMemo(() => {
    const map = {}
    for (const c of data?.series || []) map[c.series] = c
    return map
  }, [data])

  return (
    <Section
      eyebrow="Volet" title="Lecture graphique"
      subtitle="Choisissez les séries à observer. Chaque carte donne la courbe et sa carte d'identité. La moyenne et la variance n'y figurent pas : sur une série non stationnaire, elles dépendent du temps et n'estiment rien de stable."
    >
      <div className="mb-5">
        <SeriesChips series={seriesList} selected={selected} onChange={onSelectedChange} />
      </div>
      <ExploreGrid
        items={selected}
        renderItem={(name, { widthIn }) => (
          <SeriesOverviewCard
            sid={sid} name={name} label={labels[name] || name}
            widthIn={widthIn} bounds={bounds} identity={identities[name]}
          />
        )}
      />
    </Section>
  )
}
