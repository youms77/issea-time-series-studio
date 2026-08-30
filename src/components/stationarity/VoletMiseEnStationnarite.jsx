/* =============================================================================
   ISSEA Time Series Studio — Volet ④ Mise en stationnarité
   -----------------------------------------------------------------------------
   Plan pré-rempli par le verdict (①+②+③) : TS → détrendage MCO (+ indicatrices
   des ruptures CONFIRMÉES, dummies si saisonnalité déterministe) ; DS →
   différenciation saisonnière D puis ordinaire d. Les ruptures écartées sont
   listées à part, en grisé. Application → avant/après.
   ========================================================================== */

import { useCallback, useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { Wand2, Check } from 'lucide-react'
import { useTheme } from '../../context/ThemeContext.jsx'
import { Section, Card, Button, Alert, Badge, Select, Label, Input } from '../shared/ui.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import { useChartDims } from '../shared/ChartFrame.jsx'
import SvgFrame from '../explore/SvgFrame.jsx'
import PrepareSeriesChips from '../prepare/PrepareSeriesChips.jsx'
import { stationarityInfo } from '../../content/stationarityInfo.js'
import { asText } from '../../lib/normalize.js'
import { api } from '../../lib/api.js'

// Valeurs d'ENUM de nature saisonnière : partagées avec le volet ②, jamais
// traduites ; leur libellé affiché vit dans `seasonality.natures`.
const NATURES = ['déterministe', 'stochastique']

export default function VoletMiseEnStationnarite({ sid, series, active, onActive, statusByName, onChanged }) {
  const { t } = useTranslation('stationarity')
  const { theme } = useTheme()
  const [row, setRow] = useState(null)
  const [breaks, setBreaks] = useState([])
  const [applying, setApplying] = useState(false)
  const [result, setResult] = useState(null)
  const [error, setError] = useState(null)
  // Le graphique avant/après naît de l'action « Appliquer » : la sonde (toujours
  // montée dans la Card, cf. rendu) donne sa largeur avant l'appel. Elle est
  // posée dans la Card même : aucun rembourrage à retirer.
  const [probeRef, dims] = useChartDims(0.55)

  const load = useCallback(() => {
    api.context.get(sid).then((c) => {
      setRow(c?.stationarity?.[active] || {})
      const all = Array.isArray(c?.anomalies?.breaks) ? c.anomalies.breaks : (c?.anomalies?.breaks ? [c.anomalies.breaks] : [])
      setBreaks(all.filter((b) => b.series === active))
    }).catch(() => { setRow({}); setBreaks([]) })
  }, [sid, active])

  useEffect(() => { setResult(null); setError(null); load() }, [sid, active, load])

  // Redessin quand la fenêtre (ou le thème) change — `replot` relit la série
  // stationnarisée en cache, il ne réapplique pas le plan.
  useEffect(() => {
    if (!result) return
    let cancelled = false
    api.stationarity.transform({ sid, series: active, replot: true, theme, ...dims })
      .then((r) => {
        const svg = asText(r?.svg)
        if (!cancelled && svg) setResult((prev) => (prev ? { ...prev, svg } : prev))
      })
      .catch(() => {})
    return () => { cancelled = true }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [dims.width_in, theme])

  /* Le backend accepte DÉJÀ method/d/D/degree/seasonal_dummies : ce volet ne les
     envoyait simplement jamais, et affichait « d = 1 » en dur. Piège respecté
     ici : d et D ne sont honorés que dans la branche « difference » ; demander
     une différenciation alors que la méthode reste « detrend » serait ignoré
     silencieusement, d'où la bascule automatique plus bas. */
  // Surcharges du plan. `{}` signifie « suivre la proposition ».
  const [override, setOverride] = useState({})
  useEffect(() => { setOverride({}) }, [active])

  async function apply() {
    setApplying(true); setError(null)
    try {
      const payload = { sid, series: active, theme, ...dims, method }
      if (method === 'difference') { payload.d = dOrder; payload.D = dSeasonal }
      if (method === 'detrend') { payload.degree = degree }
      const r = await api.stationarity.transform(payload)
      setResult(r)
      onChanged?.()
      load()
    } catch (e) {
      setError(e?.message || t('makestat.applyError'))
    } finally {
      setApplying(false)
    }
  }

  const concl = row?.unitroot?.conclusion
  // Plan DÉRIVÉ du verdict de racine unitaire, qui reste la proposition par
  // défaut. `override` porte les choix de l'utilisateur quand il en fait.
  const suggested = concl === 'DS' ? 'difference' : concl === 'TS' ? 'detrend' : 'none'
  const method = override.method ?? suggested
  const seasNat = row?.seasonality_nature_temporal?.value
  const dSeasonalDefault = seasNat === 'stochastique'
    ? (row?.seasonality_nature_temporal?.D_suggest ?? 1) : 0
  // Le défaut suit la MÉTHODE COURANTE, pas celle qui était suggérée : choisir
  // « différenciation » sur une série jugée TS laissait sinon d = 0, c'est-à-dire
  // une différenciation qui ne différencie rien.
  const dOrder = override.d ?? (method === 'difference' ? 1 : 0)
  const dSeasonal = override.D ?? dSeasonalDefault
  const degree = override.degree ?? (row?.trend_form?.degree ?? 1)
  const modified = Object.keys(override).length > 0

  const confirmedBreaks = breaks.filter((b) => b.verdict === 'confirmée')
  const excludedBreaks = breaks.filter((b) => b.verdict === 'écartée')
  const seasNature = row?.seasonality_nature_temporal?.value
  const natureLabel = (v) => (NATURES.includes(v) ? t(`seasonality.natures.${v}`) : v)
  const kindLabel = (k) => (k === 'trend' ? t('makestat.kindTrend') : t('makestat.kindLevel'))

  return (
    <Section
      eyebrow={t('makestat.eyebrow')} title={t('makestat.title')}
      subtitle={t('makestat.subtitle')}
    >
      <PrepareSeriesChips series={series} active={active} onChange={onActive} statusByName={statusByName} />

      {error && <div className="mb-4"><Alert tone="danger" title={t('makestat.errorTitle')}>{error}</Alert></div>}

      <Card className="p-5">
        <div className="flex items-center gap-2 mb-3">
          <h3 className="text-[14px] font-semibold text-fg flex-1">{t('makestat.planTitle')}</h3>
          <InfoPopover entry={stationarityInfo.detrend_vs_diff} />
        </div>

        {!concl ? (
          <Alert tone="warning" title={t('makestat.missingVerdictTitle')}>
            {t('makestat.missingVerdictBody')}
          </Alert>
        ) : (
          <>
            <div className="flex flex-wrap items-center gap-2 mb-3">
              <Badge tone={method === 'difference' ? 'warning' : method === 'detrend' ? 'accent' : 'success'}>
                {method === 'difference' ? t('makestat.badgeDifference') : method === 'detrend' ? t('makestat.badgeDetrend') : t('makestat.badgeNone')}
              </Badge>
              {method === 'detrend' && row?.trend_form?.form_fr && (
                <Badge tone="neutral">{t('makestat.badgeTrend', { form: String(row.trend_form.form_fr).toLowerCase() })}</Badge>
              )}
              {seasNature && <Badge tone="neutral">{t('makestat.badgeSeasonality', { nature: natureLabel(seasNature) })}</Badge>}
            </div>

            {/* Le plan est PROPOSÉ, pas imposé. Il découle du verdict de racine
                unitaire, mais l'utilisateur peut le contredire : sur une série
                dont il sait a priori qu'elle porte une racine unitaire, imposer
                d = 1 est un choix légitime, et l'application doit le permettre
                plutôt que de n'offrir que « assumer la stationnarité ». */}
            <div className="grid gap-3 sm:grid-cols-[minmax(0,15rem)_repeat(2,minmax(0,7rem))] sm:items-end">
              <div>
                <Label htmlFor="method">{t('makestat.methodLabel')}</Label>
                <Select id="method" value={method}
                        onChange={(e) => setOverride((o) => ({ ...o, method: e.target.value }))}>
                  <option value="difference">{t('makestat.optDifference')}</option>
                  <option value="detrend">{t('makestat.optDetrend')}</option>
                  <option value="none">{t('makestat.optNone')}</option>
                </Select>
              </div>
              {method === 'difference' && (
                <>
                  <div>
                    <Label htmlFor="dord" hint={t('makestat.dOrdinaryHint')}>{t('makestat.dOrdinaryLabel')}</Label>
                    <Input id="dord" type="number" min={0} max={2} value={dOrder}
                           onChange={(e) => setOverride((o) => ({ ...o, d: Number(e.target.value) }))} />
                  </div>
                  <div>
                    <Label htmlFor="dsea" hint={t('makestat.dSeasonalHint')}>{t('makestat.dSeasonalLabel')}</Label>
                    <Input id="dsea" type="number" min={0} max={2} value={dSeasonal}
                           onChange={(e) => setOverride((o) => ({ ...o, D: Number(e.target.value) }))} />
                  </div>
                </>
              )}
              {method === 'detrend' && (
                <div>
                  <Label htmlFor="deg" hint={t('makestat.degreeHint')}>{t('makestat.degreeLabel')}</Label>
                  <Input id="deg" type="number" min={1} max={3} value={degree}
                         onChange={(e) => setOverride((o) => ({ ...o, degree: Number(e.target.value) }))} />
                </div>
              )}
            </div>

            <ul className="mt-3 text-[13px] text-muted space-y-1.5 leading-relaxed">
              {method === 'difference' && (
                <>
                  <li>{t('makestat.bulletSeasonalDiffBefore')}<span className="font-mono text-fg">D = {dSeasonal}</span> {seasNature === 'stochastique' ? t('makestat.bulletSeasonalDiffStoch') : t('makestat.bulletSeasonalDiffDet')}</li>
                  <li>{t('makestat.bulletOrdinaryDiffBefore')}<span className="font-mono text-fg">d = {dOrder}</span>{t('makestat.bulletOrdinaryDiffAfter')}</li>
                </>
              )}
              {method === 'detrend' && (
                <>
                  <li>{t('makestat.bulletDetrendBefore')}<span className="font-mono text-fg">{degree}</span> {row?.trend_form?.form_fr ? t('makestat.bulletDetrendForm', { form: String(row.trend_form.form_fr).toLowerCase() }) : ''}</li>
                  {seasNature === 'déterministe' && <li>{t('makestat.bulletSeasonalDummies')}</li>}
                  <li>{t('makestat.bulletBreakDummiesBefore')}<span className="text-[var(--success)]">{t('makestat.bulletBreakDummiesEm')}</span>{t('makestat.bulletBreakDummiesAfter')}</li>
                </>
              )}
              {method === 'none' && <li>{t('makestat.bulletNone')}</li>}
            </ul>

            {modified && (
              <div className="mt-3 flex flex-wrap items-center gap-2">
                <Badge tone="warning">{t('makestat.planModified')}</Badge>
                <span className="text-[12px] text-subtle">
                  {t('makestat.planModifiedNote')}
                </span>
                <button type="button" onClick={() => setOverride({})}
                        className="text-[12px] text-accent hover:underline">
                  {t('makestat.backToPlan')}
                </button>
              </div>
            )}

            {/* Ruptures confirmées / écartées */}
            {(confirmedBreaks.length > 0 || excludedBreaks.length > 0) && (
              <div className="mt-4 grid sm:grid-cols-2 gap-3">
                <div className="rounded-token border border-border p-3">
                  <div className="eyebrow mb-1.5">{t('makestat.includedTitle')}</div>
                  {confirmedBreaks.length === 0
                    ? <p className="text-[12px] text-subtle">{t('makestat.none')}</p>
                    : <ul className="space-y-1">{confirmedBreaks.map((b) => (
                        <li key={b.date} className="text-[12.5px] text-fg font-mono flex items-center gap-1.5">
                          <Check size={12} className="text-[var(--success)]" /> {t('makestat.breakLine', { date: b.date, kind: kindLabel(b.kind) })}
                        </li>))}</ul>}
                </div>
                <div className="rounded-token border border-border p-3 opacity-70">
                  <div className="eyebrow mb-1.5">{t('makestat.excludedTitle')}</div>
                  {excludedBreaks.length === 0
                    ? <p className="text-[12px] text-subtle">{t('makestat.none')}</p>
                    : <ul className="space-y-1">{excludedBreaks.map((b) => (
                        <li key={b.date} className="text-[12.5px] text-subtle font-mono line-through">{b.date}</li>))}</ul>}
                </div>
              </div>
            )}

            <div className="mt-4 flex items-center gap-3">
              <Button icon={Wand2} loading={applying} onClick={apply}>{t('makestat.applyButton')}</Button>
              {result && <span className="text-[13px] text-[var(--success)]">{result.verdict_fr}</span>}
            </div>

            {/* Sonde de largeur : mesure la place du futur graphique avant l'appel. */}
            <div ref={probeRef} aria-hidden className="h-0" />

            {result?.svg && (
              <div className="mt-4">
                <SvgFrame svg={result.svg} height={300} name="serie_stationnarisee" aspect={0.55} />
                <p className="mt-2 text-[12px] text-subtle">
                  {t('makestat.pointsBeforeAfter', { before: result.n_before, after: result.n_after })}
                </p>
              </div>
            )}
          </>
        )}
      </Card>
    </Section>
  )
}
