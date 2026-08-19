/* =============================================================================
   ISSEA Time Series Studio — ContextBanner (« Mémoire d'analyse »)
   -----------------------------------------------------------------------------
   Élément signature de l'app : bandeau repliable résumant l'Analysis Context de
   la session (nb de séries, fréquence, anomalies détectées, transformations,
   verdict de stationnarité). Affiché sur les étapes 3 → 9.

   Consomme GET /api/context/{sid}. Tant qu'aucune analyse n'est en cours (pas de
   session, backend absent, ou contexte vide), affiche « Aucune analyse en
   cours » — aucune donnée n'est inventée.
   ========================================================================== */

import { useCallback, useEffect, useState } from 'react'
import { Brain, ChevronDown, AlertTriangle, Wand2, Waves } from 'lucide-react'
import { api } from '../../lib/api.js'
import { useJourney } from '../../context/JourneyContext.jsx'
import { cn, Badge, Skeleton } from './ui.jsx'
import { verdictFr } from '../../lib/verdicts.js'

/* Normalise un champ backend en tableau (jsonlite auto_unbox peut réduire un
   tableau de longueur 1 en objet). */
function asArray(x) {
  if (Array.isArray(x)) return x
  if (x == null) return []
  return [x]
}

/* Compte les anomalies détectées dans le contexte, avec repli robuste. */
function anomalyCount(anomalies) {
  if (!anomalies) return 0
  const { missing = [], outliers = [], breaks = [] } = anomalies
  return (asArray(missing).length) + (asArray(outliers).length) + (asArray(breaks).length)
}

/* Synthèse de stationnarité par série (d/D, nature, verdict) + ruptures tranchées. */
function stationaritySummary(ctx) {
  const stat = ctx?.stationarity
  const seriesNames = ctx?.series ? Object.keys(ctx.series) : []
  if (!stat || seriesNames.length === 0) return null
  const rows = seriesNames
    .map((name) => {
      const r = stat[name]
      if (!r || typeof r !== 'object') return null
      const io = r.integration_order || {}
      return {
        name, label: ctx.series[name]?.label || name,
        verdict: typeof r.verdict === 'string' ? r.verdict : null,
        d: io.d ?? null, D: io.D ?? null,
        nature: r.seasonality_nature_temporal?.value ?? null,
        p: r.identification?.p ?? null, q: r.identification?.q ?? null,
      }
    })
    .filter(Boolean)
  const breaks = asArray(ctx?.anomalies?.breaks)
  const nConfirmed = breaks.filter((b) => b?.verdict === 'confirmée').length
  const nDiscarded = breaks.filter((b) => b?.verdict === 'écartée').length
  if (rows.length === 0 && nConfirmed === 0 && nDiscarded === 0) return null
  return { rows, nConfirmed, nDiscarded, done: stat.done === true }
}

export default function ContextBanner() {
  const { sid } = useJourney()
  const [open, setOpen] = useState(false)
  const [ctx, setCtx] = useState(null)
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState(false)

  const load = useCallback(async () => {
    if (!sid) {
      setCtx(null)
      return
    }
    setLoading(true)
    setError(false)
    try {
      const data = await api.context.get(sid)
      setCtx(data || null)
    } catch {
      setError(true)
      setCtx(null)
    } finally {
      setLoading(false)
    }
  }, [sid])

  useEffect(() => {
    load()
  }, [load])

  const hasAnalysis = Boolean(sid && ctx && !error)
  const nSeries = ctx?.series ? Object.keys(ctx.series).length : ctx?.meta?.n_series ?? 0
  // Le libellé français, pas le code interne : `meta.frequency` vaut « annual »,
  // c'est `meta.frequency_fr` qui vaut « Annuelle ».
  const frequency = ctx?.meta?.frequency_fr ?? ctx?.meta?.frequency ?? null
  const nAnomalies = anomalyCount(ctx?.anomalies)
  const nTransfos = Array.isArray(ctx?.transformations) ? ctx.transformations.length : 0
  const statSum = stationaritySummary(ctx)
  const verdictRows = statSum?.rows?.filter((r) => r.verdict) || []
  // Résumé de nature : si toutes les séries ont le même verdict, un seul libellé ;
  // sinon, on montre le décompte de verdicts posés.
  const natureLabel = (() => {
    if (statSum?.done) return 'Stationnarité posée'
    if (verdictRows.length === 0) return null
    const uniq = [...new Set(verdictRows.map((r) => r.verdict))]
    if (uniq.length === 1) return uniq[0]
    return `${verdictRows.length} verdict${verdictRows.length > 1 ? 's' : ''} posé${verdictRows.length > 1 ? 's' : ''}`
  })()
  const verdict = natureLabel ?? ctx?.stationarity?.verdict_fr ?? null
  // Badge d'ordre d'intégration (si au moins une série a un d/D défini).
  const orderBadge = (() => {
    const withOrder = (statSum?.rows || []).filter((r) => r.d != null || r.D != null)
    if (withOrder.length === 0) return null
    if (withOrder.length === 1) return `d/D : ${withOrder[0].d ?? 0}/${withOrder[0].D ?? 0}`
    return `${withOrder.length} série(s) intégrées`
  })()

  return (
    <div className="mb-6 rounded-token-md border border-border bg-surface-2 shadow-token-sm overflow-hidden">
      <button
        type="button"
        onClick={() => setOpen((o) => !o)}
        aria-expanded={open}
        className="w-full flex items-center gap-3 px-4 py-3 text-left hover:bg-surface transition-colors duration-token"
      >
        <span className="grid place-items-center w-8 h-8 rounded-token bg-accent-weak text-accent shrink-0">
          <Brain size={16} strokeWidth={1.9} />
        </span>
        <div className="min-w-0 flex-1">
          <div className="flex items-center gap-2">
            <span className="text-[13px] font-semibold text-fg">Mémoire d’analyse</span>
            {loading && <Skeleton width={54} height={12} />}
            {!loading && !hasAnalysis && (
              <span className="text-[12px] text-subtle">Aucune analyse en cours</span>
            )}
          </div>
          {!loading && hasAnalysis && (
            <div className="mt-1 flex flex-wrap items-center gap-1.5">
              <Badge tone="neutral">{nSeries} série{nSeries > 1 ? 's' : ''}</Badge>
              {frequency && <Badge tone="neutral">{frequency}</Badge>}
              {nAnomalies > 0 && (
                <Badge tone="warning">
                  {nAnomalies} anomalie{nAnomalies > 1 ? 's' : ''}
                </Badge>
              )}
              {nTransfos > 0 && (
                <Badge tone="accent">
                  {nTransfos} transformation{nTransfos > 1 ? 's' : ''}
                </Badge>
              )}
              {verdict && <Badge tone="info">{verdict}</Badge>}
              {orderBadge && <Badge tone="accent">{orderBadge}</Badge>}
              {statSum?.nConfirmed > 0 && (
                <Badge tone="warning">{statSum.nConfirmed} rupture{statSum.nConfirmed > 1 ? 's' : ''} confirmée{statSum.nConfirmed > 1 ? 's' : ''}</Badge>
              )}
            </div>
          )}
        </div>
        <ChevronDown
          size={16}
          strokeWidth={2}
          className={cn('text-subtle transition-transform duration-token shrink-0', open && 'rotate-180')}
        />
      </button>

      {open && (
        <div className="px-4 pb-4 pt-1 border-t border-border">
          {!hasAnalysis ? (
            <p className="text-[13px] text-muted leading-relaxed py-2">
              La mémoire d’analyse se remplira au fil du parcours : métadonnées des séries,
              anomalies détectées, transformations appliquées et verdicts de tests. Elle guidera
              ensuite les recommandations de modèles et le rapport final.
            </p>
          ) : (
            <div className="grid grid-cols-1 sm:grid-cols-3 gap-3 py-2">
              <ContextTile icon={Waves} label="Nature diagnostiquée" value={verdict || 'À déterminer'} />
              <ContextTile
                icon={AlertTriangle}
                label="Anomalies"
                value={nAnomalies > 0 ? `${nAnomalies} détectée${nAnomalies > 1 ? 's' : ''}` : 'Aucune'}
              />
              <ContextTile
                icon={Wand2}
                label="Transformations"
                value={nTransfos > 0 ? `${nTransfos} appliquée${nTransfos > 1 ? 's' : ''}` : 'Aucune'}
              />
              {statSum && (statSum.nConfirmed > 0 || statSum.nDiscarded > 0) && (
                <ContextTile
                  icon={AlertTriangle}
                  label="Ruptures tranchées"
                  value={`${statSum.nConfirmed} confirmée${statSum.nConfirmed > 1 ? 's' : ''}, ${statSum.nDiscarded} écartée${statSum.nDiscarded > 1 ? 's' : ''}`}
                />
              )}
              {verdictRows.length > 0 && (
                <div className="sm:col-span-3 rounded-token border border-border bg-surface p-3">
                  <div className="flex items-center gap-1.5 text-subtle mb-2">
                    <Waves size={13} strokeWidth={1.8} />
                    <span className="eyebrow">Stationnarité par série</span>
                  </div>
                  <ul className="space-y-1">
                    {statSum.rows.map((r) => (
                      <li key={r.name} className="flex flex-wrap items-center gap-x-2 gap-y-1 text-[12.5px]">
                        <span className="text-fg font-medium truncate max-w-[160px]">{r.label}</span>
                        {r.verdict && (
                          <Badge tone={verdictFr(r.verdict).tone}>{verdictFr(r.verdict).label}</Badge>
                        )}
                        {(r.d != null || r.D != null) && <span className="text-subtle font-mono">d/D {r.d ?? 0}/{r.D ?? 0}</span>}
                        {r.nature && <span className="text-subtle">· {r.nature}</span>}
                        {(r.p != null && r.q != null) && <span className="text-subtle font-mono">· ARMA({r.p},{r.q})</span>}
                      </li>
                    ))}
                  </ul>
                </div>
              )}
            </div>
          )}
        </div>
      )}
    </div>
  )
}

function ContextTile({ icon: Icon, label, value }) {
  return (
    <div className="rounded-token border border-border bg-surface p-3">
      <div className="flex items-center gap-1.5 text-subtle mb-1.5">
        <Icon size={13} strokeWidth={1.8} />
        <span className="eyebrow">{label}</span>
      </div>
      <div className="text-[13px] font-medium text-fg leading-snug">{value}</div>
    </div>
  )
}
