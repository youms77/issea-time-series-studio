/* =============================================================================
   ISSEA Time Series Studio — Volet ② Variance & transformation
   -----------------------------------------------------------------------------
   Buys-Ballot (dispersion vs niveau) + λ de Box-Cox (Guerrero) + recommandation
   combinée {none | log | boxcox}. RIEN n'est appliqué ici : la transformation se
   fera à l'étape Préparation.
   ========================================================================== */

import { useState } from 'react'
import { Section, Card, Badge, Skeleton, Alert } from '../shared/ui.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import SeriesActiveChips from './SeriesActiveChips.jsx'
import SvgFrame from './SvgFrame.jsx'
import { LambdaGauge } from './Gauge.jsx'
import useExplore from './useExplore.js'
import { exploreInfo } from '../../content/exploreInfo.js'
import { api } from '../../lib/api.js'

const METHOD = {
  none: { label: 'Aucune transformation', tone: 'neutral' },
  log: { label: 'Logarithme', tone: 'accent' },
  boxcox: { label: 'Box-Cox', tone: 'info' },
}

export default function VoletVarianceTransform({ sid, series, active, onActive, label }) {
  // Graphique de LECTURE : il se redemande tout seul. La première requête part à
  // la taille par défaut, la mesure arrive, la requête se rejoue à la bonne
  // largeur — un aller-retour de trop, mais aucun état à retrouver côté serveur.
  const [dims, setDims] = useState({ width_in: 5, height_in: 3.4 })
  const { data, loading, error } = useExplore(
    (theme) => api.explore.varianceDiagnosis({ sid, series: active, theme, ...dims }),
    [sid, active, dims.width_in]
  )
  const bb = data?.buys_ballot
  const gu = data?.guerrero
  const rec = data?.recommendation
  const m = rec ? METHOD[rec.method] || METHOD.none : null

  return (
    <Section
      eyebrow="Volet" title="Variance & transformation"
      subtitle="La dispersion de la série croît-elle avec son niveau ? Deux diagnostics concordants, le graphique moyenne–écart-type et le λ de Box-Cox, décident s'il faut stabiliser la variance, et comment."
    >
      <SeriesActiveChips series={series} active={active} onChange={onActive} />

      {error && <Alert tone="danger" title="Diagnostic impossible">{error}</Alert>}

      {/* Sur grand écran : le graphique occupe TOUTE la colonne de gauche, et la
          colonne de droite se partage en deux lignes (λ puis recommandation).
          Sous `lg`, la grille retombe en une colonne empilée — la disposition
          téléphone, qui convenait déjà. */}
      <div className="grid gap-5 lg:grid-cols-2 lg:grid-rows-[auto_1fr] items-stretch">
        {/* Buys-Ballot : colonne gauche, sur les deux lignes */}
        <Card className="p-4 lg:row-span-2 flex flex-col">
          <div className="flex items-center gap-2 mb-3">
            <h3 className="text-[14px] font-semibold text-fg flex-1">Dispersion vs niveau (Buys-Ballot)</h3>
            <InfoPopover entry={exploreInfo.buys_ballot} />
          </div>
          <div className="flex-1 flex items-center">
            <SvgFrame
              svg={bb?.available ? bb.svg : null}
              loading={loading} height={260} name="buys_ballot"
              message={bb && !bb.available ? bb.message_fr : null}
              onDims={setDims} aspect={0.68}
            />
          </div>
        </Card>

        {/* Guerrero : colonne droite, 1re ligne */}
        <Card className="p-4">
          <div className="flex items-center gap-2 mb-3">
            <h3 className="text-[14px] font-semibold text-fg flex-1">λ de Box-Cox (Guerrero)</h3>
            <InfoPopover entry={exploreInfo.guerrero} />
          </div>
          {loading ? (
            <Skeleton className="w-full rounded-token-md" height={120} />
          ) : gu?.available ? (
            <div className="pt-4">
              <LambdaGauge lambda={gu.lambda} />
              <p className="mt-5 text-[12px] text-muted leading-snug">
                {Math.abs(gu.lambda) < 0.3
                  ? 'λ proche de 0 : le logarithme est indiqué.'
                  : Math.abs(gu.lambda - 1) < 0.25
                  ? 'λ proche de 1 : aucune transformation nécessaire.'
                  : 'λ intermédiaire : une transformation de Box-Cox de ce paramètre stabilise la variance.'}
              </p>
            </div>
          ) : (
            <p className="text-[13px] text-muted leading-relaxed">{gu?.message_fr}</p>
          )}
        </Card>

        {/* Recommandation : colonne droite, 2e ligne */}
        <Card className="p-4">
          <div className="flex items-center gap-2 mb-3">
            <span className="eyebrow">Recommandation</span>
            <InfoPopover entry={exploreInfo.log_transform} label="Pourquoi transformer, et avant tout le reste ?" />
          </div>
          {loading || !rec ? (
            <Skeleton className="w-full rounded-token" height={72} />
          ) : (
            <>
              {/* La conclusion sur sa PROPRE ligne, en vert : c'est le résultat
                  que l'utilisateur vient chercher, il ne doit pas se confondre
                  avec la justification qui suit. */}
              <p className="text-[14px] font-semibold leading-snug mb-1" style={{ color: 'var(--success)' }}>
                {m.label === 'Aucune transformation'
                  ? 'Aucune transformation recommandée.'
                  : `Transformation ${m.label.toLowerCase()} recommandée.`}
                {rec.method === 'boxcox' && rec.lambda != null && (
                  <span className="font-mono tabular-nums font-normal"> λ = {Number(rec.lambda).toFixed(2)}</span>
                )}
              </p>
              <p className="mt-3 text-[13px] text-muted leading-relaxed">{rec.justification_fr}</p>
              <p className="mt-3 text-[12px] text-subtle leading-relaxed border-t border-border pt-3">
                Rien n'est appliqué ici : l'exploration ne fait qu'observer. La transformation se fera,
                si vous la retenez, à l'étape <span className="text-muted font-medium">Préparation</span>,
                qui pré-remplira ce choix.
              </p>
            </>
          )}
        </Card>
      </div>
    </Section>
  )
}
