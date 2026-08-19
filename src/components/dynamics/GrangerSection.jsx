/* =============================================================================
   ISSEA Time Series Studio — ③ Causalité de Granger (P8 / TS-090)
   -----------------------------------------------------------------------------
   Tableau croisé complet (lignes = cause présumée, colonnes = variable
   expliquée) ; clic sur une cellule → TestCard (H0/H1/verdict) de la paire.

   La mise en garde « précédence prédictive ≠ causalité structurelle » vit
   désormais dans un bouton d'alerte, à côté du ⓘ de l'en-tête, au lieu d'un
   bandeau permanent. Elle reste le contresens le plus fréquent sur ce test —
   raison pour laquelle elle porte un triangle ambré et non l'icône neutre —
   mais un avertissement affiché en toutes circonstances cesse d'être lu, et il
   repoussait le tableau des résultats vers le bas de la carte.
   ========================================================================== */

import { GitBranch, Play } from 'lucide-react'
import { Card, CardBody, CardHeader, Button, Alert, Badge, cn } from '../shared/ui.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import TestCard from '../shared/TestCard.jsx'
import { dynamicsInfo } from '../../content/dynamicsInfo.js'
import { asArray, fmtP } from '../econometrics/util.js'

export default function GrangerSection({
  onRun, result, loading, error, selectedPair, onSelectPair, pairResult, pairLoading,
}) {
  const cells = asArray(result?.cells)
  const vars = asArray(result?.variables)
  const varLabels = asArray(result?.variable_labels)
  const cellOf = (cause, effect) => cells.find((c) => c.cause === cause && c.effect === effect)

  return (
    <Card>
      <CardHeader aside={result && <Badge tone="neutral">{result.n_significant} / {result.n_tests} significatives</Badge>}>
        <span className="inline-flex items-center gap-2">
          <GitBranch size={14} strokeWidth={1.9} className="text-accent" />
          Causalité de Granger
          <InfoPopover entry={dynamicsInfo.granger} />
          <InfoPopover
            tone="warning"
            title="Précédence prédictive n'est pas causalité structurelle"
            body={[
              "Ce test dit seulement que le passé d'une variable aide à prévoir l'autre. Il ne démontre aucun mécanisme.",
              "Une troisième variable omise, ou une anticipation des agents, produit exactement le même résultat : la précédence dans le temps ne suffit jamais à établir une causalité.",
            ].join('\n')}
          />
        </span>
      </CardHeader>

      <CardBody className="space-y-4">
        <Button icon={Play} loading={loading} onClick={onRun}>Tester toutes les paires</Button>

        {error && <Alert tone="danger" title="Calcul impossible">{error}</Alert>}

        {result?.toda_yamamoto && (
          <Alert tone="info" title="Procédure adaptée aux variables non stationnaires">
            <span className="inline-flex items-start gap-1.5">
              <span>{result.method_fr}</span>
              <InfoPopover entry={dynamicsInfo.toda_yamamoto} />
            </span>
          </Alert>
        )}

        {cells.length > 0 && (
          <div className="space-y-2">
            <h4 className="text-[13px] font-semibold text-fg">Tableau croisé</h4>
            <div className="overflow-x-auto">
              <table className="w-full border-collapse text-[12.5px]">
                <caption className="sr-only">
                  Causalité de Granger : chaque cellule teste si la variable en ligne précède celle en colonne.
                </caption>
                <thead>
                  <tr>
                    <th scope="col" className="text-left font-medium text-subtle px-3 py-2 border-b border-border">
                      Cause présumée ↓ / Expliquée →
                    </th>
                    {vars.map((v, i) => (
                      <th key={v} scope="col"
                          className="text-left font-medium text-fg px-3 py-2 border-b border-border whitespace-nowrap">
                        {varLabels[i] || v}
                      </th>
                    ))}
                  </tr>
                </thead>
                <tbody>
                  {vars.map((cause, i) => (
                    <tr key={cause}>
                      <th scope="row"
                          className="text-left font-medium text-fg px-3 py-2 border-b border-border whitespace-nowrap">
                        {varLabels[i] || cause}
                      </th>
                      {vars.map((effect) => {
                        const c = cellOf(cause, effect)
                        if (!c) {
                          return (
                            <td key={effect} className="px-3 py-2 border-b border-border text-subtle text-center"
                                aria-label="Sans objet">—</td>
                          )
                        }
                        const isSel = selectedPair?.cause === cause && selectedPair?.effect === effect
                        return (
                          <td key={effect} className="px-1.5 py-1.5 border-b border-border">
                            <button
                              type="button"
                              onClick={() => onSelectPair({ cause, effect })}
                              aria-pressed={isSel}
                              className={cn(
                                'w-full flex items-center gap-2 rounded-token px-2 py-1.5 text-left',
                                'transition-colors duration-token',
                                'focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[var(--ring)]',
                                isSel ? 'bg-accent-weak' : 'hover:bg-surface-2',
                              )}
                            >
                              <Badge tone={c.reject ? 'success' : 'neutral'}>
                                {c.reject ? 'Oui' : 'Non'}
                              </Badge>
                              <span className="font-mono tabular-nums text-[11.5px] text-subtle">
                                p = {fmtP(c.p_value)}
                              </span>
                            </button>
                          </td>
                        )
                      })}
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
            <p className="text-[11.5px] text-subtle leading-snug">
              « Oui » = H0 rejetée au seuil de 5 % : le passé de la variable en ligne aide à prévoir celle en
              colonne. Cliquez une cellule pour le détail du test. {result.summary_fr}
            </p>
          </div>
        )}

        {pairLoading && <p className="text-[12.5px] text-muted">Test en cours…</p>}
        {pairResult && !pairLoading && (
          <TestCard
            name={pairResult.test_card?.label_fr}
            h0={pairResult.test_card?.h0_fr}
            h1={pairResult.test_card?.h1_fr}
            stats={asArray(pairResult.test_card?.stats)}
            pValue={pairResult.test_card?.p_value}
            reject={pairResult.test_card?.reject}
            verdict={pairResult.test_card?.message_fr}
            info={<InfoPopover entry={pairResult.toda_yamamoto ? dynamicsInfo.toda_yamamoto : dynamicsInfo.granger} />}
          />
        )}
      </CardBody>
    </Card>
  )
}
