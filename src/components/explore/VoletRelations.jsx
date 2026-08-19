/* =============================================================================
   ISSEA Time Series Studio — Volet « Relations entre séries » (k ≥ 2)
   -----------------------------------------------------------------------------
   Retenir plusieurs séries est un CHOIX : le parcours doit poser la question du
   système, et pas seulement enchaîner k analyses parallèles. Ce volet est le
   premier endroit où les séries se regardent ensemble.

   Ce qu'il montre : les trajectoires ramenées à une base 100 commune, et la
   couverture réelle de l'échantillon commun.
   Ce qu'il NE montre PAS, délibérément : aucun coefficient de corrélation. Sur
   des séries de niveau non stationnaires, deux tendances parallèles suffisent à
   produire une corrélation forte sans le moindre lien (Granger et Newbold, 1974).
   Les corrélations arrivent à la Stationnarisation, une fois les séries rendues
   stationnaires, et le volet le dit plutôt que de laisser un vide.
   ========================================================================== */

import { useCallback, useEffect, useState } from 'react'
import { Network } from 'lucide-react'
import { Section, Card, Alert, Badge } from '../shared/ui.jsx'
import GgPlot from '../shared/GgPlot.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import SeriesChips from './SeriesChips.jsx'
import { exploreInfo } from '../../content/exploreInfo.js'
import { asArray, asText } from '../../lib/normalize.js'
import { api } from '../../lib/api.js'

export default function VoletRelations({ sid, seriesList, selected, onSelectedChange }) {
  const [meta, setMeta] = useState(null)

  /* `fetcher` DOIT avoir une reference stable : ChartFrame le met dans les
     dependances de son useCallback de chargement. Une fonction recreee a chaque
     rendu y declenche un rechargement perpetuel, et le graphique n'apparait
     jamais. Meme patron que les autres volets. */
  const key = JSON.stringify({ sid, selected })

  /* INTERBLOCAGE corrigé ici. `meta.available === false` (moins de deux séries
     cochées) fait remplacer le graphique par un message. Comme la remise à zéro
     de `meta` ne dépendait que de `sid`, recocher une série ne remontait jamais
     GgPlot : `onResult` n'était donc plus jamais rappelé, `meta` restait figé sur
     le refus, et le graphique ne revenait PLUS JAMAIS. La sélection fait partie
     de `key` : c'est lui qui doit piloter la remise à zéro. */
  useEffect(() => { setMeta(null) }, [key])

  const fetcher = useCallback(
    (theme, dims) => api.explore.coMovement({
      sid, series: selected, theme,
      width_in: dims?.width_in ?? 8, height_in: dims?.height_in ?? 3.8,
    }),
    // eslint-disable-next-line react-hooks/exhaustive-deps
    [key]
  )

  const coverage = asArray(meta?.coverage)
  const refus = meta && meta.available === false ? asText(meta.message_fr) : null

  return (
    <Section
      eyebrow="Volet transversal" title="Relations entre séries"
      subtitle="Vos séries partagent-elles une trajectoire commune ? La question qui compte vraiment, celle d'une relation de long terme entre elles, ne se lit pas sur un graphique : elle se teste par la cointégration, une fois les séries stationnarisées. Ici, la première lecture du système."
    >
      <SeriesChips series={seriesList} selected={selected} onChange={onSelectedChange} />

      <Card className="p-4">
        <div className="flex flex-wrap items-center gap-2 mb-4">
          <span className="grid place-items-center w-6 h-6 rounded-token bg-accent-weak text-accent shrink-0">
            <Network size={13} strokeWidth={2} />
          </span>
          <h3 className="text-[14px] font-semibold text-fg">Co-mouvement, base 100</h3>
          <InfoPopover entry={exploreInfo.comovement} />
          {meta?.base_date && <Badge tone="neutral">base au {meta.base_date}</Badge>}
        </div>

        {refus ? (
          <Alert tone="info" title="Comparaison impossible">{refus}</Alert>
        ) : (
          <GgPlot key={key} fetcher={fetcher} height={320} aspect={0.45}
                  onResult={setMeta} name="co_mouvement" />
        )}

        {meta?.available && (
          <>
            <p className="mt-3 text-[12.5px] text-muted leading-relaxed">{asText(meta.message_fr)}</p>

            {coverage.length > 0 && (
              <div className="mt-4 overflow-x-auto rounded-token-md border border-border">
                <table className="w-full text-[12.5px]">
                  <thead>
                    <tr className="bg-surface-2 text-subtle">
                      <th className="text-left font-medium px-3 py-2">Série</th>
                      <th className="text-left font-medium px-3 py-2">Début</th>
                      <th className="text-left font-medium px-3 py-2">Fin</th>
                      <th className="text-right font-medium px-3 py-2">Observations</th>
                      <th className="text-right font-medium px-3 py-2">Manquantes</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-border">
                    {coverage.map((c) => (
                      <tr key={c.series}>
                        <td className="px-3 py-1.5 text-fg">{c.label}</td>
                        <td className="px-3 py-1.5 font-mono tabular-nums text-muted">{c.start || '—'}</td>
                        <td className="px-3 py-1.5 font-mono tabular-nums text-muted">{c.end || '—'}</td>
                        <td className="px-3 py-1.5 text-right font-mono tabular-nums text-muted">{c.n_obs}</td>
                        <td className="px-3 py-1.5 text-right font-mono tabular-nums">
                          {c.n_missing > 0
                            ? <span className="text-[var(--warning)]">{c.n_missing}</span>
                            : <span className="text-muted">0</span>}
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )}

            <p className="mt-3 text-[11.5px] text-subtle leading-snug">
              L'échantillon commun compte {meta.n_common} observation(s) sur {meta.n_total} :
              c'est lui qui limitera tout modèle de système, car une seule série trouée ampute
              l'ensemble.
            </p>
          </>
        )}
      </Card>
    </Section>
  )
}
