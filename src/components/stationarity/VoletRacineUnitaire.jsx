/* =============================================================================
   ISSEA Time Series Studio — Volet ③ Racine unitaire & verdict des ruptures
   -----------------------------------------------------------------------------
   Stratégie séquentielle de Dolado-Jenkinson-Sosvilla-Rivero / Enders : arbre de
   décision (modèle 3 → 2 → 1), chaque nœud avec son verdict et ses valeurs
   critiques de Dickey-Fuller. Puis, s'il existe des ruptures candidates « en
   attente » (P3), on les tranche : Zivot-Andrews vs ADF standard → confirmée/écartée.
   ========================================================================== */

import { useCallback, useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { Sigma, Play, GitBranch, Scissors, Check, X } from 'lucide-react'
import { Section, Card, Button, Alert, Badge, cn } from '../shared/ui.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import PrepareSeriesChips from '../prepare/PrepareSeriesChips.jsx'
import { stationarityInfo } from '../../content/stationarityInfo.js'
import { api } from '../../lib/api.js'
import { asArray } from '../../lib/normalize.js'

const fmt = (x, d = 3) => (x == null || !isFinite(x) ? '—' : Number(x).toFixed(d))

// Valeurs d'ENUM du backend : jamais traduites, seule leur TONALITÉ vit ici ;
// le libellé affiché se lit dans `unitroot.conclusions` / `unitroot.verdicts`.
const CONCL_TONE = { DS: 'warning', TS: 'accent', stationnaire: 'success' }
const BREAK_VERDICTS = ['confirmée', 'écartée', 'en_attente']

function NodeCard({ node, terminal }) {
  const { t } = useTranslation('stationarity')
  const tone = node.reject ? 'var(--success)' : 'var(--danger)'
  const cmp = node.f_type ? '≥' : '≤'
  return (
    <div className={cn('rounded-token-md border bg-surface p-4', terminal ? 'border-[var(--accent)] shadow-token-sm' : 'border-border')}>
      <div className="flex items-start gap-2">
        <span className="grid place-items-center w-5 h-5 rounded-token bg-surface-2 text-subtle mt-0.5 shrink-0">
          <GitBranch size={12} strokeWidth={2} />
        </span>
        <h4 className="text-[13px] font-semibold text-fg flex-1 leading-snug">{node.name_fr}</h4>
        {terminal && <Badge tone="accent">{t('unitroot.decisiveNode')}</Badge>}
      </div>
      <dl className="grid grid-cols-[auto_1fr] gap-x-3 gap-y-1 text-[12px] mt-2.5 ml-7">
        <dt className="font-mono text-subtle">H0</dt><dd className="text-muted">{node.h0_fr}</dd>
        <dt className="font-mono text-subtle">H1</dt><dd className="text-muted">{node.h1_fr}</dd>
      </dl>
      <div className="flex flex-wrap items-center gap-x-4 gap-y-1 mt-3 ml-7 text-[12px]">
        <span className="text-subtle">{t('unitroot.stat')}<span className="font-mono text-fg">{fmt(node.stat)}</span></span>
        <span className="text-subtle">{t('unitroot.cv5')}<span className="font-mono text-fg">{fmt(node.cv5)}</span></span>
        <span className="font-medium" style={{ color: tone }}>
          {node.reject ? t('unitroot.h0RejectedCmp', { cmp }) : t('unitroot.h0NotRejected')}
        </span>
      </div>
    </div>
  )
}

export default function VoletRacineUnitaire({ sid, series, active, onActive, statusByName, onChanged }) {
  const { t } = useTranslation('stationarity')
  const [result, setResult] = useState(null)
  const [criterion, setCriterion] = useState('AIC')
  const [running, setRunning] = useState(false)
  const [error, setError] = useState(null)
  const [breaks, setBreaks] = useState([])
  const [resolving, setResolving] = useState(false)
  const [resolveOut, setResolveOut] = useState(null)

  const loadBreaks = useCallback(() => {
    api.context.get(sid).then((c) => {
      setBreaks(asArray(c?.anomalies?.breaks)
        .filter((b) => b.series === active && b.decision === 'conserver_candidat'))
    }).catch(() => setBreaks([]))
  }, [sid, active])

  useEffect(() => {
    setResult(null); setError(null); setResolveOut(null)
    loadBreaks()
  }, [sid, active, loadBreaks])

  async function runAdf() {
    setRunning(true); setError(null)
    try {
      const r = await api.stationarity.sequentialAdf({ sid, series: active, criterion })
      setResult(r)
      onChanged?.()
    } catch (e) {
      setError(e?.message || t('unitroot.strategyError'))
    } finally {
      setRunning(false)
    }
  }

  async function resolveBreaks() {
    setResolving(true); setError(null)
    try {
      const r = await api.stationarity.resolveBreakVerdicts({ sid, series: active })
      setResolveOut(r)
      loadBreaks()
    } catch (e) {
      setError(e?.message || t('unitroot.resolveError'))
    } finally {
      setResolving(false)
    }
  }

  const nodes = asArray(result?.nodes)
  const resolveResults = asArray(resolveOut?.results)
  const concl = result?.conclusion
    ? { tone: CONCL_TONE[result.conclusion] || 'neutral',
        label: CONCL_TONE[result.conclusion] ? t(`unitroot.conclusions.${result.conclusion}`) : result.conclusion }
    : null
  // Libellé affiché d'un verdict de rupture ; valeur inconnue affichée telle quelle.
  const verdictLabel = (v) => (BREAK_VERDICTS.includes(v) ? t(`unitroot.verdicts.${v}`) : v)
  const pending = breaks.filter((b) => (b.verdict || 'en_attente') === 'en_attente')

  return (
    <Section
      eyebrow={t('unitroot.eyebrow')} title={t('unitroot.title')}
      subtitle={t('unitroot.subtitle')}
    >
      <PrepareSeriesChips series={series} active={active} onChange={onActive} statusByName={statusByName} />

      {error && <div className="mb-4"><Alert tone="danger" title={t('unitroot.errorTitle')}>{error}</Alert></div>}

      <Card className="p-5">
        <div className="flex items-center gap-2 mb-3">
          <h3 className="text-[14px] font-semibold text-fg flex-1">{t('unitroot.strategyTitle')}</h3>
          <InfoPopover entry={stationarityInfo.sequential_adf_strategy} />
        </div>

        {/* Critère de sélection des retards. Il est OFFERT et non figé : l'AIC
            protège mieux la taille du test de racine unitaire (Ng & Perron,
            1995), mais l'imposer en silence dans une application qui enseigne la
            démarche serait une faute. Le ⓘ porte la justification. */}
        <div className="flex flex-wrap items-center gap-2 mb-4 pb-4 border-b border-border">
          <span className="text-[12px] text-subtle">{t('unitroot.lagsChosenBy')}</span>
          <div className="flex gap-1.5">
            {['AIC', 'BIC'].map((c) => (
              <button
                key={c}
                type="button"
                onClick={() => setCriterion(c)}
                aria-pressed={criterion === c}
                className={cn('px-3 py-1.5 rounded-token text-[12.5px] font-medium border transition-colors duration-token',
                  criterion === c
                    ? 'border-[var(--accent)] text-accent bg-accent-weak'
                    : 'border-border text-muted hover:text-fg hover:bg-surface-2')}
              >
                {c}
              </button>
            ))}
          </div>
          <InfoPopover entry={stationarityInfo.lag_criterion} label={t('unitroot.lagCriterionLabel')} />
        </div>

        {!result ? (
          <div className="flex items-center gap-3">
            <Button icon={Play} loading={running} onClick={runAdf}>{t('unitroot.runStrategy')}</Button>
          </div>
        ) : (
          <>
            <div className="space-y-2.5">
              {nodes.map((node, i) => (
                <div key={node.id}>
                  {i > 0 && (
                    <div className="ml-2.5 my-1 h-3 border-l-2 border-dashed border-border" aria-hidden="true" />
                  )}
                  <NodeCard node={node} terminal={i === nodes.length - 1} />
                </div>
              ))}
            </div>

            <div className="mt-4 flex flex-wrap items-center gap-3 rounded-token bg-surface-2 px-4 py-3">
              <Sigma size={16} strokeWidth={2} className="text-accent" />
              <span className="text-[13px] font-medium text-fg">{t('unitroot.conclusionLabel')}</span>
              {concl && <Badge tone={concl.tone}>{concl.label}</Badge>}
              <span className="text-[12.5px] text-muted">· {result.method_fr}</span>
              {result.criterion && (
                <span className="text-[12px] text-subtle">
                  {t('unitroot.lagsSelection', { lags: result.lags, criterion: result.criterion })}
                </span>
              )}
            </div>
            <p className="mt-2 text-[12.5px] text-muted leading-relaxed">{result.note_fr}</p>
            <div className="mt-3">
              <Button size="sm" variant="ghost" icon={Play} loading={running} onClick={runAdf}>{t('unitroot.rerun')}</Button>
            </div>
          </>
        )}
      </Card>

      {/* Verdict des ruptures candidates (seulement si des candidats existent) */}
      {breaks.length > 0 && (
        <Card className="p-5 mt-4">
          <div className="flex items-center gap-2 mb-1">
            <Scissors size={15} strokeWidth={2} className="text-muted" />
            <h3 className="text-[14px] font-semibold text-fg flex-1">{t('unitroot.breakVerdictTitle')}</h3>
            <InfoPopover entry={stationarityInfo.break_verdict_resolution} />
          </div>
          <p className="text-[12.5px] text-muted mb-3">
            {breaks.length >= 2 ? t('unitroot.breakIntroMulti') : t('unitroot.breakIntroSingle')}
          </p>

          <div className="overflow-x-auto">
            <table className="w-full text-[12.5px] border-collapse">
              <thead>
                <tr className="text-subtle text-left border-b border-border">
                  <th className="py-2 pr-3 font-medium">{t('unitroot.colDate')}</th>
                  <th className="py-2 px-3 font-medium">{t('unitroot.colType')}</th>
                  <th className="py-2 pl-3 font-medium">{t('unitroot.colStatus')}</th>
                </tr>
              </thead>
              <tbody>
                {breaks.map((b) => {
                  const v = b.verdict || 'en_attente'
                  const tone = v === 'confirmée' ? 'success' : v === 'écartée' ? 'neutral' : 'warning'
                  return (
                    <tr key={b.date} className="border-b border-border/60">
                      <td className="py-2.5 pr-3 font-mono text-fg">{b.date}</td>
                      <td className="py-2.5 px-3 text-muted">{b.kind === 'trend' ? t('unitroot.kindTrend') : t('unitroot.kindLevel')}</td>
                      <td className="py-2.5 pl-3"><Badge tone={tone}>{verdictLabel(v)}</Badge></td>
                    </tr>
                  )
                })}
              </tbody>
            </table>
          </div>

          {resolveOut?.multi_break && (
            <div className="mt-3 rounded-token bg-surface-2 px-4 py-3 text-[12px]">
              <div className="flex flex-wrap items-center gap-2 mb-2">
                <span className="font-medium text-fg">
                  {t('unitroot.multiBreakTitle', { count: resolveOut.multi_break.n_breaks })}
                </span>
                <Badge tone={resolveOut.multi_break.reject_unit_root ? 'success' : 'warning'}>
                  {resolveOut.multi_break.reject_unit_root ? t('unitroot.multiRejected') : t('unitroot.multiNotRejected')}
                </Badge>
                <InfoPopover entry={stationarityInfo.multi_break_unit_root} />
              </div>
              <div className="text-muted mb-2.5">
                t<sub>α</sub> = <span className="font-mono text-fg">{fmt(resolveOut.multi_break.t_alpha)}</span>
                {' · '}{t('unitroot.cv5')}<span className="font-mono text-fg">{fmt(resolveOut.multi_break.cv5)}</span>
                {' · '}{resolveOut.multi_break.lags}{t('unitroot.multiLags')}
                {' · '}{t('unitroot.multiMc', { reps: resolveOut.multi_break.mc_reps })}
              </div>
              <div className="overflow-x-auto">
                <table className="w-full text-[12px] border-collapse">
                  <thead>
                    <tr className="text-subtle text-left border-b border-border">
                      <th className="py-1.5 pr-3 font-medium">{t('unitroot.colBreak')}</th>
                      <th className="py-1.5 px-3 font-medium">{t('unitroot.colTDummy')}</th>
                      <th className="py-1.5 px-3 font-medium">{t('unitroot.colPMc')}</th>
                      <th className="py-1.5 pl-3 font-medium">{t('unitroot.colConfirmation')}</th>
                    </tr>
                  </thead>
                  <tbody>
                    {asArray(resolveOut.multi_break.per_break).map((pb) => (
                      <tr key={pb.date} className="border-b border-border/60">
                        <td className="py-1.5 pr-3 font-mono text-fg">{pb.date}</td>
                        <td className="py-1.5 px-3 font-mono text-muted">{fmt(pb.t_stat, 2)}</td>
                        <td className="py-1.5 px-3 font-mono text-muted">{fmt(pb.p_value)}</td>
                        <td className="py-1.5 pl-3">
                          <Badge tone={pb.confirmed ? 'success' : 'neutral'}>{verdictLabel(pb.confirmed ? 'confirmée' : 'écartée')}</Badge>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </div>
          )}

          {resolveOut?.zivot_andrews && (
            <div className="mt-3 grid sm:grid-cols-2 gap-2 text-[12px]">
              <div className="rounded-token bg-surface-2 px-3 py-2">
                <div className="text-subtle">{t('unitroot.adfStandard')}</div>
                <div className="text-fg font-medium">{resolveOut.adf_standard_rejects ? t('unitroot.adfRejects') : t('unitroot.adfNotRejects')}</div>
              </div>
              <div className="rounded-token bg-surface-2 px-3 py-2">
                <div className="text-subtle">{t('unitroot.zaTitle')}</div>
                <div className="text-fg font-medium">
                  {t('unitroot.zaLine', { stat: fmt(resolveOut.zivot_andrews.stat), cv5: fmt(resolveOut.zivot_andrews.cv5) })}
                  {resolveOut.zivot_andrews.reject ? t('unitroot.zaRejects') : t('unitroot.zaNotRejects')}
                </div>
              </div>
            </div>
          )}

          {resolveResults.length > 0 && (
            <ul className="mt-3 space-y-1.5">
              {resolveResults.map((r, i) => (
                <li key={i} className="flex items-start gap-2 text-[12.5px] text-muted leading-relaxed">
                  {r.verdict === 'confirmée'
                    ? <Check size={14} strokeWidth={2} className="text-[var(--success)] mt-0.5 shrink-0" />
                    : <X size={14} strokeWidth={2} className="text-subtle mt-0.5 shrink-0" />}
                  <span><span className="font-mono text-fg">{r.date}</span> : {r.justification_fr}</span>
                </li>
              ))}
            </ul>
          )}

          <div className="mt-4">
            <Button size="sm" icon={Scissors} loading={resolving} onClick={resolveBreaks}
              disabled={pending.length === 0 && !!resolveOut}>
              {pending.length > 0 ? t('unitroot.resolveBreaks') : t('unitroot.resolveAgain')}
            </Button>
          </div>
        </Card>
      )}
    </Section>
  )
}
