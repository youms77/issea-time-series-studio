/* =============================================================================
   ISSEA Time Series Studio — Carte de décision du SYSTÈME (k ≥ 2)
   -----------------------------------------------------------------------------
   Le chaînon qui manquait entre la Stationnarisation et la Modélisation. Le
   moteur de recommandation lisait déjà les ordres d'intégration série par série,
   mais l'utilisateur ne les voyait jamais réunis, ni ce qu'ils impliquaient :
   tous I(1) appelle Johansen puis un VECM, un mélange I(0)/I(1) interdit le VECM
   et appelle un ARDL, tous I(0) autorise un VAR directement sur les niveaux.

   Les corrélations vivent ICI et nulle part avant : les séries y sont enfin
   stationnaires, donc leurs moments existent. C'est la même règle que celle du
   volet ⑥, qui ne révèle les moments qu'après le verdict.
   ========================================================================== */

import { useCallback, useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { Network, ArrowRight } from 'lucide-react'
import { Section, Card, Alert, Badge, Skeleton } from '../shared/ui.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import { stationarityInfo } from '../../content/stationarityInfo.js'
import { asArray, asText } from '../../lib/normalize.js'
import { verdictFr } from '../../lib/verdicts.js'
import { api } from '../../lib/api.js'

/* RÈGLE DU PROJET, payée plusieurs fois : ne JAMAIS présumer la forme d'un champ
   backend. Un NULL R arrive en objet vide `{}`, qu'un JSX rend en « Objects are
   not valid as a React child » et qui démonte la page entière ; un NA arrive en
   chaîne « NA ». Toute cellule passe donc par un normalisateur. */
const fmtCorr = (v) => {
  const n = typeof v === 'number' ? v : Number(v)
  return Number.isFinite(n) ? n.toFixed(2) : '—'
}
/* Texte affichable, ou le glyphe de valeur absente. */
const txt = (v) => {
  if (v == null) return '—'
  if (typeof v === 'string') return v === 'NA' || v === '' ? '—' : v
  if (typeof v === 'number') return Number.isFinite(v) ? String(v) : '—'
  return '—'
}
/* Entier affichable, ou le glyphe. */
const int = (v) => {
  const n = typeof v === 'number' ? v : Number(v)
  return Number.isFinite(n) ? String(n) : '—'
}
/* Teinte proportionnelle à la force de la liaison : la lecture se fait d'un coup
   d'oeil, sans avoir à comparer trente nombres deux à deux. */
const corrBg = (v) => {
  const n = Math.abs(Number(v))
  if (!Number.isFinite(n)) return undefined
  const tok = Number(v) >= 0 ? 'var(--accent)' : 'var(--warning)'
  return `color-mix(in srgb, ${tok} ${Math.round(n * 26)}%, transparent)`
}

export default function SystemDecisionCard({ sid }) {
  const { t } = useTranslation('common')
  const [data, setData] = useState(null)
  const [loading, setLoading] = useState(true)

  const load = useCallback(() => {
    if (!sid) return
    setLoading(true)
    api.stationarity.systemSummary({ sid })
      .then(setData)
      .catch(() => setData(null))
      .finally(() => setLoading(false))
  }, [sid])
  useEffect(() => { load() }, [load])

  if (loading) return <Skeleton className="w-full rounded-token-md" height={220} />
  // Une seule série : il n'y a pas de système. La carte se retire, elle ne
  // s'affiche pas vide (même principe que les volets sans objet).
  if (!data || data.available === false) return null

  const rows = asArray(data.rows)
  const reco = data.recommendation || {}
  const co = data.correlations || {}
  const names = asArray(co.names)
  const cells = asArray(co.matrix)
  const cross = asArray(co.cross)
  const at = (r, c) => cells.find((x) => x.row === r && x.col === c)?.value

  return (
    <Section
      eyebrow={t('system.eyebrow')} title={t('system.title')}
      subtitle={t('system.subtitle')}
    >
      <Card className="p-5">
        <div className="flex flex-wrap items-center gap-2 mb-3">
          <span className="grid place-items-center w-6 h-6 rounded-token bg-accent-weak text-accent shrink-0">
            <Network size={13} strokeWidth={2} />
          </span>
          <h3 className="text-[14px] font-semibold text-fg flex-1">
            {t('system.ordersTitle')}
          </h3>
          <InfoPopover entry={stationarityInfo.system_decision} />
        </div>

        <div className="overflow-x-auto rounded-token-md border border-border">
          <table className="w-full text-[12.5px]">
            <thead>
              <tr className="bg-surface-2 text-subtle">
                <th className="text-left font-medium px-3 py-2">{t('system.colSeries')}</th>
                <th className="text-left font-medium px-3 py-2">{t('system.colVerdict')}</th>
                <th className="text-left font-medium px-3 py-2">{t('system.colNature')}</th>
                <th className="text-right font-medium px-3 py-2">d</th>
                <th className="text-right font-medium px-3 py-2">D</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-border">
              {rows.map((r) => (
                <tr key={r.series}>
                  <td className="px-3 py-1.5 text-fg">{txt(r.label) === '—' ? txt(r.series) : txt(r.label)}</td>
                  <td className="px-3 py-1.5">
                    {/* L'ENUM du backend (« a_revoir », tiret bas compris) était
                        affiché tel quel dans un tableau par ailleurs rédigé. */}
                    <Badge tone={verdictFr(r.verdict, { assumed: r.assumed }).tone}>
                      {verdictFr(r.verdict, { assumed: r.assumed }).label}
                    </Badge>
                  </td>
                  <td className="px-3 py-1.5 text-muted">{txt(r.conclusion)}</td>
                  <td className="px-3 py-1.5 text-right font-mono tabular-nums text-fg">{int(r.d)}</td>
                  <td className="px-3 py-1.5 text-right font-mono tabular-nums text-muted">{int(r.D)}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>

        <div className="mt-3 flex flex-wrap gap-1.5">
          <Badge tone="neutral">{t('system.badgeI0', { count: int(data.n_i0) })}</Badge>
          <Badge tone="neutral">{t('system.badgeI1', { count: int(data.n_i1) })}</Badge>
          {Number(data.n_i2) > 0 && <Badge tone="danger">{t('system.badgeI2', { count: int(data.n_i2) })}</Badge>}
        </div>

        {/* La conséquence, écrite. C'est le coeur de la carte. */}
        <div className="mt-4 rounded-token-md border border-[var(--accent-weak-border)] bg-accent-weak p-4">
          <div className="flex items-start gap-2.5">
            <ArrowRight size={16} strokeWidth={2} className="text-accent mt-0.5 shrink-0" />
            <div className="min-w-0">
              <div className="text-[13.5px] font-semibold text-fg">{txt(reco.title_fr)}</div>
              <p className="mt-1 text-[13px] text-muted leading-relaxed">{txt(reco.body_fr)}</p>
            </div>
          </div>
        </div>
      </Card>

      {/* Corrélations : ICI, et pas avant. */}
      <Card className="p-5 mt-4">
        <div className="flex flex-wrap items-center gap-2 mb-3">
          <h3 className="text-[14px] font-semibold text-fg flex-1">
            {t('system.linksTitle')}
          </h3>
          <InfoPopover entry={stationarityInfo.correlations_stationary} />
        </div>

        {co.available === false ? (
          <Alert tone="info" title={t('system.notComputable')}>{asText(co.message_fr)}</Alert>
        ) : (
          <>
            <div className="overflow-x-auto rounded-token-md border border-border">
              <table className="w-full text-[12.5px]">
                <thead>
                  <tr className="bg-surface-2 text-subtle">
                    <th className="text-left font-medium px-3 py-2" />
                    {names.map((n) => (
                      <th key={String(n)} className="text-right font-medium px-3 py-2 whitespace-nowrap">{txt(n)}</th>
                    ))}
                  </tr>
                </thead>
                <tbody className="divide-y divide-border">
                  {names.map((r) => (
                    <tr key={String(r)}>
                      <td className="px-3 py-1.5 text-fg whitespace-nowrap">{txt(r)}</td>
                      {names.map((c) => (
                        <td key={String(c)} className="px-3 py-1.5 text-right font-mono tabular-nums text-fg"
                            style={{ backgroundColor: r === c ? undefined : corrBg(at(r, c)) }}>
                          {fmtCorr(at(r, c))}
                        </td>
                      ))}
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>

            {cross.length > 0 && (
              <div className="mt-4">
                <span className="eyebrow">{t('system.bestLagEyebrow')}</span>
                <ul className="mt-2 space-y-1">
                  {cross.map((p, i) => (
                    <li key={i} className="text-[12.5px] text-muted leading-relaxed">
                      <span className="text-fg">{txt(p.a)}</span>{t('system.bestLagAnd')}<span className="text-fg">{txt(p.b)}</span>
                      {t('system.bestLagMid')}
                      <span className="font-mono text-fg">{int(p.best_lag)}</span>{t('system.bestLagPeriods')}
                      <span className="font-mono">{fmtCorr(p.best_value)}</span>{t('system.bestLagVs')}
                      <span className="font-mono">{fmtCorr(p.contemporaneous)}</span>{t('system.bestLagEnd')}
                    </li>
                  ))}
                </ul>
              </div>
            )}

            <p className="mt-3 text-[12px] text-subtle leading-relaxed">{asText(co.message_fr)}</p>
          </>
        )}
      </Card>
    </Section>
  )
}
