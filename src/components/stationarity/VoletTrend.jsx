/* =============================================================================
   ISSEA Time Series Studio — Volet ① Forme de la tendance
   -----------------------------------------------------------------------------
   Compare par MCO les formes de tendance candidates sur la série préparée et
   propose la meilleure (AIC). Les formes EXPONENTIELLE et LOGARITHMIQUE ne sont
   proposées que si aucune transformation stabilisatrice n'a été appliquée en
   Préparation : sur une série déjà passée au logarithme, une exponentielle EST
   une droite. Quand elles sont écartées, la raison est affichée plutôt que tue.
   Choix confirmé par l'utilisateur.
   ========================================================================== */

import { useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { TrendingUp, Check } from 'lucide-react'
import { useTheme } from '../../context/ThemeContext.jsx'
import { Section, Card, Button, Alert, Badge, cn } from '../shared/ui.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import SvgFrame from '../explore/SvgFrame.jsx'
import PrepareSeriesChips from '../prepare/PrepareSeriesChips.jsx'
import { stationarityInfo } from '../../content/stationarityInfo.js'
import { asArray, asText } from '../../lib/normalize.js'
import { api } from '../../lib/api.js'

const fmt = (x, d = 1) => (x == null || !isFinite(x) ? '—' : Number(x).toFixed(d))
const fmtP = (p) => (p == null || !isFinite(p) ? '—' : p < 0.001 ? Number(p).toExponential(2) : Number(p).toFixed(3))

export default function VoletTrend({ sid, series, active, onActive, statusByName, onChanged }) {
  const { t } = useTranslation('stationarity')
  const { theme } = useTheme()
  const [data, setData] = useState(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState(null)
  const [choice, setChoice] = useState(null)
  const [saving, setSaving] = useState(false)
  const [confirmed, setConfirmed] = useState(null)
  // Dimensions mesurées du conteneur (remontées par SvgFrame) : le graphique
  // est redemandé à la bonne largeur quand la fenêtre change, au lieu de
  // rester figé à la taille en dur du premier appel.
  const [dims, setDims] = useState({ width_in: 8, height_in: 4.2 })

  useEffect(() => {
    let cancelled = false
    setLoading(true); setError(null); setData(null); setChoice(null); setConfirmed(null)
    api.stationarity.trendFit({ sid, series: active, theme, ...dims })
      .then((r) => { if (!cancelled) { setData(r); setChoice(r.recommended_degree) } })
      .catch((e) => { if (!cancelled) setError(e?.message || t('trend.computeError')) })
      .finally(() => { if (!cancelled) setLoading(false) })
    return () => { cancelled = true }
  }, [sid, active, theme, dims.width_in])

  async function confirm() {
    if (!choice) return
    setSaving(true); setError(null)
    try {
      const r = await api.stationarity.trendFit({ sid, series: active, confirm_degree: choice })
      setConfirmed(r.confirmed || { degree: choice })
      onChanged?.()
    } catch (e) {
      setError(e?.message || t('trend.confirmError'))
    } finally {
      setSaving(false)
    }
  }

  const cands = asArray(data?.candidates)
  const chosen = cands.find((c) => c.degree === choice) || null
  const excluded = asText(data?.excluded_fr)

  return (
    <Section
      eyebrow={t('trend.eyebrow')} title={t('trend.title')}
      subtitle={t('trend.subtitle')}
    >
      <PrepareSeriesChips series={series} active={active} onChange={onActive} statusByName={statusByName} />

      {error && <div className="mb-4"><Alert tone="danger" title={t('trend.errorTitle')}>{error}</Alert></div>}

      <Card className="p-5">
        <div className="flex items-center gap-2 mb-3">
          <h3 className="text-[14px] font-semibold text-fg flex-1">{t('trend.comparisonTitle')}</h3>
          <InfoPopover entry={stationarityInfo.trend_form_selection} />
        </div>

        {loading ? (
          <div className="skeleton rounded-token-md h-64" />
        ) : (
          <>
            <div className="overflow-x-auto">
              <table className="w-full text-[12.5px] border-collapse">
                <thead>
                  <tr className="text-subtle text-left border-b border-border">
                    <th className="py-2 pr-3 font-medium">{t('trend.colForm')}</th>
                    <th className="py-2 px-3 font-medium text-right">{t('trend.colAdjR2')}</th>
                    <th className="py-2 px-3 font-medium text-right">AIC</th>
                    <th className="py-2 px-3 font-medium text-right">BIC</th>
                    <th className="py-2 pl-3 font-medium">{t('trend.colChoice')}</th>
                  </tr>
                </thead>
                <tbody>
                  {cands.map((c) => {
                    const isBest = c.is_best
                    const isChosen = choice === c.degree
                    return (
                      <tr
                        key={c.degree}
                        className={cn('border-b border-border/60 cursor-pointer transition-colors',
                          isChosen ? 'bg-accent-weak' : 'hover:bg-surface-2')}
                        onClick={() => setChoice(c.degree)}
                      >
                        <td className="py-2.5 pr-3">
                          <span className="inline-flex items-center gap-2">
                            <span className="font-medium text-fg">{c.form_fr}</span>
                            {isBest && <Badge tone="success">{t('trend.bestAic')}</Badge>}
                          </span>
                        </td>
                        <td className="py-2.5 px-3 text-right font-mono tabular-nums text-muted">{fmt(c.adj_r2, 3)}</td>
                        <td className="py-2.5 px-3 text-right font-mono tabular-nums text-fg">{fmt(c.aic, 1)}</td>
                        <td className="py-2.5 px-3 text-right font-mono tabular-nums text-muted">{fmt(c.bic, 1)}</td>
                        <td className="py-2.5 pl-3">
                          <input type="radio" name="trendform" checked={isChosen}
                            onChange={() => setChoice(c.degree)} className="accent-[var(--accent)]" />
                        </td>
                      </tr>
                    )
                  })}
                </tbody>
              </table>
            </div>

            {/* Coefficients de la forme choisie. On retrouve la candidate par son
                `degree` et NON par sa position : les formes exponentielle (4) et
                logarithmique (5) ne sont pas toujours présentes, et un index
                positionnel désignerait alors la mauvaise ligne. */}
            {chosen && (
              <div className="mt-3 flex flex-wrap gap-x-5 gap-y-1.5 text-[12px]">
                {asArray(chosen.coefs).map((co, i) => (
                  <span key={i} className="text-muted">
                    <span className="font-mono text-subtle">{co.term_fr}</span> ={' '}
                    <span className="font-mono text-fg">{fmt(co.estimate, 4)}</span>
                    <span className="text-subtle"> (p {fmtP(co.p_value)})</span>
                  </span>
                ))}
              </div>
            )}

            {/* Quand des formes sont écartées, on dit POURQUOI : une absence
                silencieuse laisserait croire à un oubli. */}
            {excluded && (
              <p className="mt-3 flex items-start gap-1.5 text-[12px] text-subtle leading-relaxed">
                <span>{excluded}</span>
                <InfoPopover entry={stationarityInfo.trend_form_extra} />
              </p>
            )}

            <div className="mt-4"><SvgFrame svg={data?.svg} height={280} name="formes_de_tendance" onDims={setDims} aspect={0.5} /></div>

            <div className="mt-4 flex items-center gap-3">
              <Button icon={Check} loading={saving} onClick={confirm} disabled={!choice}>
                {t('trend.confirmForm', { form: chosen?.form_fr?.toLowerCase() || '' })}
              </Button>
              {confirmed && (
                <span className="inline-flex items-center gap-1.5 text-[13px] text-[var(--success)]">
                  <TrendingUp size={15} strokeWidth={2} /> {t('trend.kept', { form: asText(confirmed.form_fr) })}
                </span>
              )}
            </div>
          </>
        )}
      </Card>
    </Section>
  )
}
