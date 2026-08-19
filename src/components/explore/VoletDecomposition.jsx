/* =============================================================================
   ISSEA Time Series Studio — Volet ② Décomposition
   -----------------------------------------------------------------------------
   STL (tendance / saisonnier / résidu) ou tendance loess seule si non saisonnier.
   Forces Ft/Fs (Hyndman) en jauges 0-1.

   Deux réglages INDÉPENDANTS, souvent confondus :
     - le SCHÉMA (additif y = T+S+R, ou multiplicatif y = T×S×R) : c'est un choix
       de modèle, il change les composantes calculées ;
     - l'ÉCHELLE d'affichage (linéaire ou log) : c'est un choix de lecture, il ne
       change rien au calcul. Elle n'a de sens qu'en additif — le multiplicatif
       travaille déjà en log par construction, l'offrir reviendrait à prendre le
       logarithme deux fois.

   Sous le graphique, une lecture comparative des deux schémas, AU CONDITIONNEL :
   c'est une heuristique sur la dispersion relative des résidus, pas un test.
   ========================================================================== */

import { useCallback, useEffect, useState } from 'react'
import { Layers, Lightbulb } from 'lucide-react'
import { Section, Card, Badge, Alert, cn } from '../shared/ui.jsx'
import GgPlot from '../shared/GgPlot.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import SeriesActiveChips from './SeriesActiveChips.jsx'
import { Gauge01 } from './Gauge.jsx'
import { exploreInfo } from '../../content/exploreInfo.js'
import { asText } from '../../lib/normalize.js'
import { api } from '../../lib/api.js'

const SCHEMES = [
  { value: 'additive', label: 'Additive', hint: 'y = tendance + saison + résidu' },
  { value: 'multiplicative', label: 'Multiplicative', hint: 'y = tendance × saison × résidu' },
]

export default function VoletDecomposition({ sid, series, active, onActive }) {
  const [scheme, setScheme] = useState('additive')
  const [onLog, setOnLog] = useState(false)
  const [meta, setMeta] = useState(null)
  // λ du filtre de Hodrick-Prescott, utilisé SEULEMENT en mode tendance & cycle.
  // `null` = laisser le backend appliquer la valeur de Ravn-Uhlig.
  const [lambda, setLambda] = useState(null)

  // Nouvelle série : on repart des réglages neutres.
  useEffect(() => { setScheme('additive'); setOnLog(false); setMeta(null); setLambda(null) }, [active])

  const isMult = scheme === 'multiplicative'
  // Mode « tendance & cycle » : il n'y a pas de composante saisonnière à extraire
  // (série annuelle, ou trop peu de cycles complets). Le backend le signale par
  // `trend_cycle`, on ne le redevine pas ici.
  const trendCycle = meta?.trend_cycle === true
  const key = JSON.stringify({ sid, active, scheme, onLog: isMult ? false : onLog, lambda })

  const fetcher = useCallback(
    (theme, dims) => api.explore.decomposition({
      sid, series: active, theme, scheme,
      on_log: isMult ? false : onLog,
      ...(lambda != null ? { lambda } : {}),
      width_in: dims?.width_in ?? 8, height_in: dims?.height_in ?? 6,
    }),
    // eslint-disable-next-line react-hooks/exhaustive-deps
    [key]
  )

  const refusal = asText(meta?.scheme_refused_fr)
  const comparisonText = asText(meta?.comparison?.message_fr)
  const comparisonDecisive = meta?.comparison?.decisive === true

  return (
    <Section
      eyebrow="Volet"
      title={trendCycle ? 'Tendance & cycle' : 'Décomposition'}
      subtitle={trendCycle
        ? "Sans composante saisonnière à extraire, la question utile devient : quelle est la tendance de fond, et de combien la série s'en écarte-t-elle ? Le filtre de Hodrick-Prescott sépare les deux. C'est la lecture qu'un macroéconomiste fait d'une série annuelle."
        : "Séparer la série en tendance, composante saisonnière et résidu (STL). C'est ici que se lit la nature du schéma, additif ou multiplicatif : cette lecture oriente la transformation du volet suivant."}
    >
      <SeriesActiveChips series={series} active={active} onChange={onActive} />

      <Card className="p-4">
        <div className="flex flex-wrap items-center gap-2 mb-4">
          <span className="grid place-items-center w-6 h-6 rounded-token bg-accent-weak text-accent shrink-0">
            <Layers size={13} strokeWidth={2} />
          </span>
          <h3 className="text-[14px] font-semibold text-fg">
            {trendCycle ? 'Composantes (tendance et cycle)' : 'Composantes (STL)'}
          </h3>
          <InfoPopover entry={trendCycle ? exploreInfo.trend_cycle : exploreInfo.decomposition} />
        </div>

        {/* Réglages */}
        <div className="flex flex-wrap items-center gap-x-6 gap-y-3 mb-4 pb-4 border-b border-border">
          {/* Le schéma additif/multiplicatif n'a de sens qu'avec une saison à
              séparer : sans elle, il n'y a rien à multiplier. */}
          <div className={cn('flex items-center gap-2', trendCycle && 'hidden')}>
            <span className="text-[12px] text-subtle">Schéma</span>
            <div className="flex gap-1.5">
              {SCHEMES.map((s) => (
                <button
                  key={s.value}
                  type="button"
                  onClick={() => setScheme(s.value)}
                  aria-pressed={scheme === s.value}
                  title={s.hint}
                  className={cn(
                    'px-3 py-1.5 rounded-token text-[12.5px] font-medium border transition-colors duration-token',
                    scheme === s.value
                      ? 'border-[var(--accent)] text-accent bg-accent-weak'
                      : 'border-border text-muted hover:text-fg hover:bg-surface-2',
                  )}
                >
                  {s.label}
                </button>
              ))}
            </div>
          </div>

          <div className="flex items-center gap-2">
            <span className="text-[12px] text-subtle">Échelle</span>
            <button
              type="button"
              onClick={() => setOnLog((v) => !v)}
              aria-pressed={!isMult && onLog}
              disabled={isMult}
              title={isMult
                ? 'Le schéma multiplicatif travaille déjà en logarithme : la bascule serait redondante.'
                : 'Afficher la décomposition en échelle logarithmique.'}
              className={cn(
                'px-3 py-1.5 rounded-token text-[12.5px] font-medium border transition-colors duration-token',
                !isMult && onLog
                  ? 'border-[var(--accent-weak-border)] text-accent bg-accent-weak'
                  : 'border-border text-muted hover:text-fg hover:bg-surface-2',
                isMult && 'opacity-45 cursor-not-allowed hover:text-muted hover:bg-transparent',
              )}
            >
              Logarithmique
            </button>
          </div>

          {/* Lissage de la tendance : plus λ est grand, plus la tendance est
              rigide et plus le cycle absorbe. La valeur par défaut vient du
              backend (règle de Ravn-Uhlig), on l'affiche pour que le réglage se
              fasse en connaissant son point de départ. */}
          {trendCycle && (
            <div className="flex items-center gap-2">
              <span className="text-[12px] text-subtle">Lissage λ</span>
              <input
                type="number"
                min={0.1}
                step="any"
                value={lambda ?? meta?.lambda ?? ''}
                onChange={(e) => {
                  const v = Number(e.target.value)
                  setLambda(Number.isFinite(v) && v > 0 ? v : null)
                }}
                className="w-28 px-2 py-1.5 rounded-token border border-border bg-surface text-[12.5px] font-mono tabular-nums text-fg focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[var(--ring)]"
              />
              {meta?.lambda_default != null && lambda != null
                && Number(lambda) !== Number(meta.lambda_default) && (
                <button
                  type="button"
                  onClick={() => setLambda(null)}
                  className="text-[11.5px] text-accent hover:underline"
                >
                  revenir à {meta.lambda_default}
                </button>
              )}
            </div>
          )}

          <div className="flex-1" />
          <Badge tone={trendCycle ? 'info' : isMult ? 'info' : 'neutral'}>
            {trendCycle ? 'y = tendance + cycle' : isMult ? 'y = T × S × R' : 'y = T + S + R'}
          </Badge>
        </div>

        {/* La décomposition empile 3 ou 4 panneaux : elle a besoin d'un ratio
            bien plus haut qu'une courbe simple, sinon les facettes s'écrasent. */}
        <GgPlot fetcher={fetcher} height={420} aspect={0.75} onResult={setMeta} name="decomposition" />

        {refusal && (
          <div className="mt-3">
            <Alert tone="warning" title="Schéma multiplicatif impossible">{refusal}</Alert>
          </div>
        )}

        {/* Lecture comparative des deux schémas, au conditionnel. */}
        {comparisonText && (
          <div className="mt-4 flex items-start gap-2.5 rounded-token bg-surface-2 px-4 py-3">
            <Lightbulb size={15} strokeWidth={1.9}
                       className="shrink-0 mt-0.5"
                       style={{ color: comparisonDecisive ? 'var(--accent)' : 'var(--fg-subtle)' }} />
            <p className="text-[12.5px] text-fg leading-relaxed">{comparisonText}</p>
          </div>
        )}

        {meta?.available && (
          <div className="mt-4 pt-4 border-t border-border grid sm:grid-cols-2 gap-x-8 gap-y-3 max-w-xl">
            <Gauge01 label="Force de tendance (Ft)" value={meta.Ft}
                     hint="Part de structure expliquée par la tendance." />
            {meta.seasonal
              ? <Gauge01 label="Force de saisonnalité (Fs)" value={meta.Fs}
                         hint="Part de structure expliquée par la saison." />
              : <p className="text-[12px] text-subtle self-center">
                  Pas de composante saisonnière : la force de saisonnalité est sans objet.
                </p>}
          </div>
        )}

        <p className="mt-4 text-[11.5px] text-subtle leading-snug">
          Aucune transformation n'est appliquée à vos données : ce volet observe, il ne modifie rien.
        </p>
      </Card>
    </Section>
  )
}
