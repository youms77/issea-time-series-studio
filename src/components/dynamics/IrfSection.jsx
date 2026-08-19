/* =============================================================================
   ISSEA Time Series Studio — ① Réponses aux impulsions (P8 / TS-090)
   -----------------------------------------------------------------------------
   Essentiel visible / avancé repliable (UX §4) : les sélecteurs impulsion et
   réponse (« toutes » par défaut → grille) restent en vue ; l'orthogonalisation,
   l'éditeur d'ordre, le cumul et l'horizon vivent dans « Options avancées ».

   L'hypothèse d'identification (ordre de Cholesky) vit dans un bouton d'alerte
   posé dans l'en-tête, à côté du ⓘ. Elle conditionne bel et bien la lecture des
   courbes, mais un bandeau ambré permanent au-dessus du graphique le repoussait
   hors de l'écran à chaque calcul. L'ordre retenu reste visible d'un coup d'oeil
   sous forme d'étiquette dans l'en-tête.
   ========================================================================== */

import { useState } from 'react'
import { Activity, ChevronDown, ChevronRight, Play } from 'lucide-react'
import { Card, CardBody, CardHeader, Button, Select, Label, Alert, Badge, cn } from '../shared/ui.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import SvgFrame from '../explore/SvgFrame.jsx'
import { dynamicsInfo } from '../../content/dynamicsInfo.js'
import { asArray, fmtNum } from '../econometrics/util.js'
import OrderEditor from './OrderEditor.jsx'

export default function IrfSection({
  series = [], labels = {}, order = [], defaultOrder = [], onOrderChange,
  options, onOptionsChange, onRun, result, loading, error,
}) {
  const [advanced, setAdvanced] = useState(false)
  const pairs = asArray(result?.pairs).filter((p) => p.impulse !== p.response)
  const set = (k, v) => onOptionsChange({ ...options, [k]: v })

  return (
    <Card>
      <CardHeader
        aside={result && (
          <span className="inline-flex items-center gap-1.5">
            {result.ortho && result.order_fr && (
              <Badge tone="warning">ordre : {result.order_fr}</Badge>
            )}
            <Badge tone="neutral">{result.shock_fr}</Badge>
          </span>
        )}
      >
        <span className="inline-flex items-center gap-2">
          <Activity size={14} strokeWidth={1.9} className="text-accent" />
          Réponses aux impulsions
          <InfoPopover entry={dynamicsInfo.irf} />
          {/* L'identification n'existe qu'une fois le calcul lancé : le bouton
              n'apparaît donc pas avant, il n'aurait rien à dire. */}
          {result?.identification_fr && (
            <InfoPopover
              tone={result.ortho ? 'warning' : 'info'}
              title={result.ortho ? "Hypothèse d'identification" : "Sans hypothèse d'ordre"}
              body={[
                result.identification_fr,
                result.ortho && result.order_fr
                  ? `Ordre retenu : ${result.order_fr}${result.reordered ? " (modifié par rapport à l'ordre d'estimation)" : ''}`
                  : '',
              ].filter(Boolean).join('\n')}
            />
          )}
        </span>
      </CardHeader>

      <CardBody className="space-y-4">
        {/* ---- Essentiel : quoi choquer, quoi regarder ---- */}
        <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
          <div>
            <Label htmlFor="irf-impulse" hint="La variable choquée">Choc sur</Label>
            <Select id="irf-impulse" value={options.impulse}
                    onChange={(e) => set('impulse', e.target.value)}>
              <option value="all">Toutes les variables</option>
              {series.map((s) => <option key={s} value={s}>{labels[s] || s}</option>)}
            </Select>
          </div>
          <div>
            <Label htmlFor="irf-response" hint="La variable observée">Réponse de</Label>
            <Select id="irf-response" value={options.response}
                    onChange={(e) => set('response', e.target.value)}>
              <option value="all">Toutes les variables</option>
              {series.map((s) => <option key={s} value={s}>{labels[s] || s}</option>)}
            </Select>
          </div>
          <div className="flex items-end">
            <Button icon={Play} loading={loading} onClick={onRun} className="w-full">
              Calculer les réponses
            </Button>
          </div>
        </div>

        {/* ---- Avancé (replié) ---- */}
        <div className="rounded-token border border-border bg-surface-2">
          <button
            type="button"
            onClick={() => setAdvanced((v) => !v)}
            aria-expanded={advanced}
            className={cn('w-full flex items-center gap-2 px-3.5 py-2.5 text-[12.5px] text-muted',
                          'hover:text-fg focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[var(--ring)] rounded-token')}
          >
            {advanced ? <ChevronDown size={14} strokeWidth={2} /> : <ChevronRight size={14} strokeWidth={2} />}
            Options avancées : identification, horizon, cumul
          </button>

          {advanced && (
            <div className="px-3.5 pb-4 pt-1 space-y-4 border-t border-border">
              <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
                <div>
                  <Label htmlFor="irf-h" hint="Périodes après le choc">Horizon</Label>
                  <Select id="irf-h" value={String(options.n_ahead)}
                          onChange={(e) => set('n_ahead', Number(e.target.value))}>
                    {[6, 12, 18, 24, 36, 48].map((h) => <option key={h} value={h}>{h}</option>)}
                  </Select>
                </div>
                <div>
                  <Label htmlFor="irf-runs" hint="Réplications de l’intervalle">Bootstrap</Label>
                  <Select id="irf-runs" value={String(options.runs)}
                          onChange={(e) => set('runs', Number(e.target.value))}>
                    {[50, 100, 200, 500].map((r) => <option key={r} value={r}>{r}</option>)}
                  </Select>
                </div>
                <div className="space-y-2 sm:pt-6">
                  <label className="flex items-start gap-2 text-[12.5px] text-fg cursor-pointer">
                    <input type="checkbox" checked={options.ortho}
                           onChange={(e) => set('ortho', e.target.checked)}
                           className="mt-0.5 accent-[var(--accent)]" />
                    <span>Orthogonaliser les chocs <span className="text-subtle">(Cholesky)</span></span>
                  </label>
                  <label className="flex items-start gap-2 text-[12.5px] text-fg cursor-pointer">
                    <input type="checkbox" checked={options.cumulative}
                           onChange={(e) => set('cumulative', e.target.checked)}
                           className="mt-0.5 accent-[var(--accent)]" />
                    <span className="inline-flex items-center gap-1.5">
                      Réponse cumulée
                      <InfoPopover entry={dynamicsInfo.cumulative_irf} />
                    </span>
                  </label>
                </div>
              </div>

              <div className="pt-1">
                <div className="flex items-center gap-2 mb-2">
                  <h4 className="text-[13px] font-semibold text-fg">Ordre d’identification</h4>
                  <InfoPopover entry={dynamicsInfo.cholesky_order} />
                </div>
                <OrderEditor
                  order={order} labels={labels} defaultOrder={defaultOrder}
                  onChange={onOrderChange} disabled={!options.ortho}
                />
                {!options.ortho && (
                  <p className="text-[11.5px] text-subtle mt-2 leading-snug">
                    Sans orthogonalisation, l’ordre n’intervient pas : l’éditeur est désactivé.
                  </p>
                )}
              </div>
            </div>
          )}
        </div>

        {error && <Alert tone="danger" title="Calcul impossible">{error}</Alert>}

        <SvgFrame
          svg={result?.svg} loading={loading} height={420}
          message="Choisissez les variables puis lancez le calcul : la grille croise les réponses (en lignes) et les chocs (en colonnes)."
        />

        {result && (
          <p className="text-[11.5px] text-subtle leading-snug">
            Ruban = intervalle de confiance bootstrap à {Math.round((result.ci ?? 0.95) * 100)} % ({result.runs} réplications).
            Là où il contient la ligne zéro, la réponse n’est pas distinguable de zéro. Échelle : {result.scale_fr}.
          </p>
        )}

        {/* ---- Lectures françaises automatiques (réponses croisées) ---- */}
        {pairs.length > 0 && (
          <div className="space-y-2">
            <h4 className="text-[13px] font-semibold text-fg">Lecture des réponses croisées</h4>
            <ul className="space-y-1.5">
              {pairs.map((p, i) => (
                <li key={i} className="flex items-start gap-2.5 rounded-token bg-surface-2 px-3 py-2">
                  <span
                    className="mt-1 w-1.5 h-1.5 rounded-full shrink-0"
                    style={{ backgroundColor: p.any_significant ? 'var(--accent)' : 'var(--fg-subtle)' }}
                    aria-hidden="true"
                  />
                  <span className="text-[12.5px] text-muted leading-relaxed">
                    {p.reading_fr}
                    {p.any_significant && (
                      <span className="text-subtle"> (pic : {fmtNum(p.peak_value, 4)})</span>
                    )}
                  </span>
                </li>
              ))}
            </ul>
          </div>
        )}
      </CardBody>
    </Card>
  )
}
