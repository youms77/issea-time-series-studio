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
import { useTranslation } from 'react-i18next'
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

// Natures saisonnières : valeurs d'ENUM du backend, jamais traduites ; leur
// libellé affiché vit dans l'espace de noms `stationarity`, avec le volet qui les
// produit — d'où la clé préfixée ci-dessous.
const NATURES = ['déterministe', 'stochastique']

export default function ContextBanner() {
  const { t } = useTranslation('common')
  const natureOf = (v) => (NATURES.includes(v) ? t(`stationarity:seasonality.natures.${v}`) : v)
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
    if (statSum?.done) return t('context.stationaritySet')
    if (verdictRows.length === 0) return null
    const uniq = [...new Set(verdictRows.map((r) => r.verdict))]
    // `verdictFr` traduit la valeur d'enum ; l'enum lui-même ne change jamais.
    if (uniq.length === 1) return verdictFr(uniq[0]).label
    return t('context.verdictsSet', { count: verdictRows.length })
  })()
  const verdict = natureLabel ?? ctx?.stationarity?.verdict_fr ?? null
  // Badge d'ordre d'intégration (si au moins une série a un d/D défini).
  const orderBadge = (() => {
    const withOrder = (statSum?.rows || []).filter((r) => r.d != null || r.D != null)
    if (withOrder.length === 0) return null
    if (withOrder.length === 1) return t('context.orderSingle', { d: withOrder[0].d ?? 0, D: withOrder[0].D ?? 0 })
    return t('context.orderMany', { count: withOrder.length })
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
            <span className="text-[13px] font-semibold text-fg">{t('context.title')}</span>
            {loading && <Skeleton width={54} height={12} />}
            {!loading && !hasAnalysis && (
              <span className="text-[12px] text-subtle">{t('context.none')}</span>
            )}
          </div>
          {!loading && hasAnalysis && (
            <div className="mt-1 flex flex-wrap items-center gap-1.5">
              <Badge tone="neutral">{t('context.series', { count: nSeries })}</Badge>
              {frequency && <Badge tone="neutral">{frequency}</Badge>}
              {nAnomalies > 0 && (
                <Badge tone="warning">
                  {t('context.anomalies', { count: nAnomalies })}
                </Badge>
              )}
              {nTransfos > 0 && (
                <Badge tone="accent">
                  {t('context.transforms', { count: nTransfos })}
                </Badge>
              )}
              {verdict && <Badge tone="info">{verdict}</Badge>}
              {orderBadge && <Badge tone="accent">{orderBadge}</Badge>}
              {statSum?.nConfirmed > 0 && (
                <Badge tone="warning">{t('context.breaksConfirmed', { count: statSum.nConfirmed })}</Badge>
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
              {t('context.emptyBody')}
            </p>
          ) : (
            <div className="grid grid-cols-1 sm:grid-cols-3 gap-3 py-2">
              <ContextTile icon={Waves} label={t('context.tileNature')} value={verdict || t('context.tileNatureEmpty')} />
              <ContextTile
                icon={AlertTriangle}
                label={t('context.tileAnomalies')}
                value={nAnomalies > 0 ? t('context.detected', { count: nAnomalies }) : t('context.tileNone')}
              />
              <ContextTile
                icon={Wand2}
                label={t('context.tileTransforms')}
                value={nTransfos > 0 ? t('context.applied', { count: nTransfos }) : t('context.tileNone')}
              />
              {statSum && (statSum.nConfirmed > 0 || statSum.nDiscarded > 0) && (
                <ContextTile
                  icon={AlertTriangle}
                  label={t('context.tileBreaks')}
                  value={t('context.breaksSplit', {
                    confirmed: t('context.confirmed', { count: statSum.nConfirmed }),
                    discarded: t('context.discarded', { count: statSum.nDiscarded }),
                  })}
                />
              )}
              {verdictRows.length > 0 && (
                <div className="sm:col-span-3 rounded-token border border-border bg-surface p-3">
                  <div className="flex items-center gap-1.5 text-subtle mb-2">
                    <Waves size={13} strokeWidth={1.8} />
                    <span className="eyebrow">{t('context.perSeriesEyebrow')}</span>
                  </div>
                  <ul className="space-y-1">
                    {statSum.rows.map((r) => (
                      <li key={r.name} className="flex flex-wrap items-center gap-x-2 gap-y-1 text-[12.5px]">
                        <span className="text-fg font-medium truncate max-w-[160px]">{r.label}</span>
                        {r.verdict && (
                          <Badge tone={verdictFr(r.verdict).tone}>{verdictFr(r.verdict).label}</Badge>
                        )}
                        {(r.d != null || r.D != null) && <span className="text-subtle font-mono">d/D {r.d ?? 0}/{r.D ?? 0}</span>}
                        {r.nature && <span className="text-subtle">· {natureOf(r.nature)}</span>}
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
