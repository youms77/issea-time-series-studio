/* =============================================================================
   ISSEA Time Series Studio — Panneau de modélisation économétrique (P5 / TS-060)
   -----------------------------------------------------------------------------
   Cinq sections EMPILÉES sur une seule page :

     ① Choisir le modèle   (onglets de modules · cartes au nom seul ·
                            « Description du modèle » dépliée en dessous)
     ② Pré-tests           (ARCH-LM, Johansen, sélection de retard) — section
                            ABSENTE quand le module n'en a pas, plutôt que vide
     ③ Configurer          (série(s), paramètres essentiels, indicatrices ;
                            paramètres avancés repliés)
     ④ Estimer & résultats
     ⑤ Diagnostics         (validation des hypothèses sur les résidus)

   Elles vivaient auparavant dans un sous-parcours, un volet à l'écran à la fois.
   Ce découpage se justifiait quand la page portait aussi une colonne latérale et
   un résumé d'étape : elle était alors trop dense. La colonne partie, la page
   respire, et enchaîner les sections par simple défilement raconte mieux le
   déroulé d'une modélisation qu'une succession d'écrans.

   L'état vit ICI, dans le panneau, et non dans chaque section : elles décrivent
   UNE seule estimation. Changer de module ou de modèle réinitialise ce qu'il faut.
   ========================================================================== */

import { useCallback, useEffect, useMemo, useState } from 'react'
import { useTranslation } from 'react-i18next'
import {
  Play, FlaskConical, ChevronDown, Lock, CheckCircle2, Sparkles,
} from 'lucide-react'
import { Card, CardHeader, CardBody, Button, Alert, Input, Select, cn } from '../shared/ui.jsx'
import TestCard from '../shared/TestCard.jsx'
import DataGrid from '../shared/DataGrid.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import { useChartDims } from '../shared/ChartFrame.jsx'
import { econometricsInfo } from '../../content/econometricsInfo.js'
import { api } from '../../lib/api.js'
import { asArray } from './util.js'
import ResultsSection from './ResultsSection.jsx'
import DiagnosticsSection from './DiagnosticsSection.jsx'

const INFO_FOR_MODEL = {
  arima: econometricsInfo.arima_family, sarima: econometricsInfo.arima_family,
  arma: econometricsInfo.arima_family, ar: econometricsInfo.arima_family, ma: econometricsInfo.arima_family,
  auto_arima: econometricsInfo.arima_family,
  var: econometricsInfo.var_model, vecm: econometricsInfo.johansen, ardl_ecm: econometricsInfo.pesaran_bounds,
  garch: econometricsInfo.garch_persistence, egarch: econometricsInfo.sign_bias, tgarch: econometricsInfo.sign_bias,
  arch: econometricsInfo.garch_persistence, igarch: econometricsInfo.garch_persistence,
  markov_switching: econometricsInfo.markov_switching,
}

function defaultsFromSchema(model) {
  const out = {}
  for (const p of asArray(model?.params)) if (p.default !== null && p.default !== undefined) out[p.name] = p.default
  return out
}

export default function ModulePanel({
  sid, module, moduleTabs, seriesList, theme, initialSelection, recommendations, onRunCreated,
}) {
  const { t } = useTranslation('econometrics')
  const models = useMemo(() => asArray(module?.models), [module])
  const isMulti = module?.id === 'multivarie'
  const isVol = module?.id === 'volatilite'
  const hasPretests = isVol || isMulti

  const pickInitialModel = useCallback(() => {
    if (initialSelection?.model_id && models.some((m) => m.id === initialSelection.model_id)) return initialSelection.model_id
    const firstAvail = models.find((m) => m.available)
    return (firstAvail || models[0])?.id || null
  }, [initialSelection, models])

  const [modelId, setModelId] = useState(pickInitialModel)
  const model = useMemo(() => models.find((m) => m.id === modelId) || null, [models, modelId])

  const [series, setSeries] = useState(() => {
    const init = asArray(initialSelection?.series)
    if (init.length) return init
    return isMulti ? seriesList.slice(0, 2).map((s) => s.name) : [seriesList[0]?.name].filter(Boolean)
  })
  const [params, setParams] = useState(() => ({ ...defaultsFromSchema(model), ...(initialSelection?.params || {}) }))
  const [showAdv, setShowAdv] = useState(false)
  const [dummies, setDummies] = useState([])          // [{id,label_fr,default_checked}]
  const [checked, setChecked] = useState(() => new Set())

  const [pretest, setPretest] = useState(null)
  const [pretesting, setPretesting] = useState(false)
  const [run, setRun] = useState(null)
  const [estimating, setEstimating] = useState(false)
  const [estError, setEstError] = useState(null)

  // Les graphiques naissent du bouton « Estimer » : leur largeur doit être connue
  // AVANT l'appel. Maintenant que les sections sont empilées, la sonde est TOUJOURS
  // montée dans le flux — elle ne peut plus mesurer trop tard.
  const [probeRef, dims] = useChartDims(0.45)

  // Changement de modèle → réinitialise paramètres / résultats.
  useEffect(() => {
    const prefill = initialSelection?.model_id === modelId ? (initialSelection?.params || {}) : {}
    setParams({ ...defaultsFromSchema(model), ...prefill })
    setRun(null); setPretest(null); setEstError(null)
    if (isMulti) {
      const init = asArray(initialSelection?.series)
      if (initialSelection?.model_id === modelId && init.length) setSeries(init)
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [modelId])

  // Indicatrices (xreg) pour la série univariée sélectionnée.
  useEffect(() => {
    let cancel = false
    if (!model?.uses_xreg || isMulti || !series[0]) { setDummies([]); setChecked(new Set()); return }
    const seeded = asArray(initialSelection?.dummies)
    if (initialSelection?.model_id === modelId && seeded.length) {
      setDummies(seeded)
      setChecked(new Set(seeded.filter((d) => d.default_checked).map((d) => d.id)))
      return
    }
    api.econometrics.indicators(sid, series[0]).then((r) => {
      if (cancel) return
      const inds = asArray(r.indicators)
      setDummies(inds)
      setChecked(new Set(inds.filter((d) => d.default_checked).map((d) => d.id)))
    }).catch(() => { if (!cancel) { setDummies([]); setChecked(new Set()) } })
    return () => { cancel = true }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [modelId, series[0]])

  // Pré-tests automatiques pour volatilité & multivarié.
  const runPretests = useCallback(async () => {
    if (!model) return
    setPretesting(true)
    try {
      const r = await api.econometrics.pretests({ sid, model_id: modelId, series })
      setPretest(r)
    } catch (e) { setPretest({ error: true, message_fr: e?.message }) }
    finally { setPretesting(false) }
  }, [sid, modelId, model, series])

  useEffect(() => {
    if ((isVol && series[0]) || (isMulti && series.length >= 2)) runPretests()
    else setPretest(null)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [modelId, series.join(',')])

  const archPlausible = pretest?.arch_plausible
  const seriesOk = isMulti ? series.length >= 2 : series.length >= 1
  const canEstimate = !!model?.available && seriesOk

  // Redessin quand la fenêtre (ou le thème) change. `replot` reconstruit les
  // graphiques depuis le run déjà stocké : il ne ré-estime PAS, donc il ne crée
  // ni second run_id ni seconde ligne dans « Modèles estimés ».
  useEffect(() => {
    if (!run?.run_id) return
    let cancelled = false
    api.econometrics.train({ sid, run_id: run.run_id, replot: true, theme, ...dims })
      .then((r) => {
        if (cancelled || r?.ok === false || !r?.svgs) return
        setRun((prev) => (prev && prev.run_id === r.run_id ? { ...prev, svgs: r.svgs } : prev))
      })
      .catch(() => {})
    return () => { cancelled = true }
    // Volontairement PAS de `run` en dépendance : une estimation fraîche est déjà
    // dessinée à la bonne taille, la redemander serait un aller-retour pour rien.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [dims.width_in, theme])

  async function estimate() {
    setEstimating(true); setEstError(null); setRun(null)
    try {
      const r = await api.econometrics.train({
        sid, model_id: modelId, series, params,
        include_dummies: [...checked], theme, ...dims,
      })
      setRun(r); onRunCreated?.()
    } catch (e) { setEstError(e?.message || t('panel.estimateError')) }
    finally { setEstimating(false) }
  }

  const essentials = asArray(model?.params).filter((p) => !p.advanced)
  const advanced = asArray(model?.params).filter((p) => p.advanced)

  // Raisons de la recommandation du modèle COURANT : elles quittent les cartes du
  // bandeau (où trois listes à puces côte à côte formaient un mur) pour rejoindre
  // la description, là où l'on regarde une fois le choix fait.
  const recoReasons = useMemo(() => {
    const hit = asArray(recommendations).find((r) => r.model_id === modelId)
    return asArray(hit?.reasons_fr)
  }, [recommendations, modelId])

  if (!models.length) return <Alert tone="info">{t('panel.noModelInModule')}</Alert>

  // Numérotation : le module sans pré-tests en compte une de moins.
  const n = (k) => (hasPretests ? ['①', '②', '③', '④', '⑤'] : ['①', null, '②', '③', '④'])[k]

  return (
    <div className="space-y-12">
      {/* ------------------------------------------------------------------ ① */}
      <section className="space-y-5">
        <SectionHead
          n={n(0)} title={t('panel.s1Title')}
          aside={INFO_FOR_MODEL[modelId] ? <InfoPopover entry={INFO_FOR_MODEL[modelId]} /> : null}
        />

        {/* Les types de modélisation appartiennent au choix du modèle : ils le
            découpent. Les placer au-dessus du titre en faisait une navigation de
            page, ce qu'ils ne sont pas. */}
        {moduleTabs}

        <div className="grid gap-2.5 sm:grid-cols-2 lg:grid-cols-3">
          {models.map((m) => {
            const on = m.id === modelId
            return (
              <button
                key={m.id}
                onClick={() => m.available && setModelId(m.id)}
                disabled={!m.available}
                className={cn(
                  'text-left rounded-token-md border px-3.5 py-3 transition-all duration-token',
                  on ? 'border-[var(--accent)] bg-accent-weak shadow-token-sm' : 'border-border bg-surface hover:border-border-strong',
                  !m.available && 'opacity-55 cursor-not-allowed',
                )}
                title={m.available ? '' : (m.unavailable_reason_fr || t('panel.unavailable'))}
              >
                <div className="flex items-center gap-1.5">
                  <span className={cn('text-[13px] font-medium leading-snug', on ? 'text-accent' : 'text-fg')}>
                    {m.label_fr}
                  </span>
                  {!m.available && <Lock size={12} strokeWidth={2} className="text-subtle shrink-0" />}
                </div>
              </button>
            )
          })}
        </div>

        {model && !model.available && (
          <Alert tone="warning" title={t('panel.unavailableTitle')}>{model.unavailable_reason_fr}</Alert>
        )}

        {model && <ModelDescription model={model} reasons={recoReasons} />}
      </section>

      {/* ------------------------------------------------------------------ ② */}
      {hasPretests && (
        <section className="space-y-5">
          <SectionHead
            n={n(1)} title={isVol ? t('panel.s2TitleVol') : t('panel.s2TitleMulti')}
            subtitle={isVol ? t('panel.s2SubtitleVol') : t('panel.s2SubtitleMulti')}
            aside={pretesting ? <span className="text-[12px] text-subtle">{t('panel.computing')}</span> : null}
          />
          {pretest?.error && <Alert tone="danger">{pretest.message_fr}</Alert>}
          {pretest?.headline_fr && (
            <Alert tone={isVol ? (archPlausible ? 'success' : 'warning') : 'info'}>{pretest.headline_fr}</Alert>
          )}
          {asArray(pretest?.tests).length > 0 && (
            <div className="grid grid-cols-1 lg:grid-cols-2 gap-4">
              {asArray(pretest.tests).map((t) => (
                <TestCard key={t.id} testId={t.id} name={t.label_fr} h0={t.h0_fr} h1={t.h1_fr}
                  stats={asArray(t.stats)} pValue={t.p_value == null || !isFinite(t.p_value) ? null : t.p_value}
                  reject={t.reject} verdict={t.message_fr} />
              ))}
            </div>
          )}
          {asArray(pretest?.info?.lag_selection?.table).length > 0 && (
            <Card>
              <CardHeader>{t('panel.lagCriteria')}</CardHeader>
              <CardBody>
                <DataGrid dense maxHeight={220}
                  columns={[{ key: 'p', label: 'p', type: 'numeric' }, { key: 'AIC', label: 'AIC', type: 'numeric' },
                    { key: 'HQ', label: 'HQ', type: 'numeric' }, { key: 'SC', label: 'SC (BIC)', type: 'numeric' },
                    { key: 'FPE', label: 'FPE', type: 'numeric' }]}
                  rows={asArray(pretest.info.lag_selection.table)} />
              </CardBody>
            </Card>
          )}
          {!pretest && !pretesting && (
            <Alert tone="info">{t('panel.pretestPrompt', { what: isMulti ? t('panel.atLeastTwoSeries') : t('panel.oneSeries') })}</Alert>
          )}
        </section>
      )}

      {/* ------------------------------------------------------------------ ③ */}
      <section className="space-y-5">
        <SectionHead
          n={n(2)} title={t('panel.s3Title')}
          subtitle={t('panel.s3Subtitle')}
        />

        <Card>
          <CardHeader>{isMulti ? t('panel.seriesCardMulti') : t('panel.seriesCardSingle')}</CardHeader>
          <CardBody>
            <div className="flex flex-wrap gap-2">
              {seriesList.map((s) => {
                const on = series.includes(s.name)
                return (
                  <button
                    key={s.name}
                    onClick={() => {
                      if (isMulti) setSeries((prev) => on ? prev.filter((x) => x !== s.name) : [...prev, s.name])
                      else setSeries([s.name])
                    }}
                    className={cn('px-3 py-1.5 rounded-token text-[12.5px] border transition-colors duration-token',
                      on ? 'border-[var(--accent)] bg-accent-weak text-accent' : 'border-border text-muted hover:text-fg hover:border-border-strong')}
                  >
                    {s.label}
                  </button>
                )
              })}
            </div>
            {isMulti && series.length < 2 && (
              <p className="text-[12px] text-subtle mt-2.5">
                {t('panel.needTwoSeries')}
              </p>
            )}
          </CardBody>
        </Card>

        <Card>
          <CardHeader aside={<span className="text-subtle">{t('panel.prefilledAside')}</span>}>
            {t('panel.paramsTitle')}
          </CardHeader>
          <CardBody className="space-y-4">
            <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-x-5 gap-y-3">
              {essentials.map((p) => <ParamField key={p.name} p={p} value={params[p.name]}
                onChange={(v) => setParams((prev) => ({ ...prev, [p.name]: v }))} />)}
            </div>

            {dummies.length > 0 && (
              <div className="pt-1">
                <div className="eyebrow mb-2">{t('panel.dummiesEyebrow')}</div>
                <div className="flex flex-wrap gap-2">
                  {dummies.map((d) => {
                    const on = checked.has(d.id)
                    return (
                      <label key={d.id} className={cn('inline-flex items-center gap-2 px-3 py-1.5 rounded-token border cursor-pointer text-[12.5px] transition-colors duration-token',
                        on ? 'border-[var(--accent)] bg-accent-weak text-accent' : 'border-border text-muted hover:border-border-strong')}>
                        <input type="checkbox" className="accent-[var(--accent)]" checked={on}
                          onChange={() => setChecked((prev) => { const n2 = new Set(prev); n2.has(d.id) ? n2.delete(d.id) : n2.add(d.id); return n2 })} />
                        {d.label_fr}
                      </label>
                    )
                  })}
                </div>
              </div>
            )}

            {advanced.length > 0 && (
              <div>
                <button onClick={() => setShowAdv((v) => !v)} className="inline-flex items-center gap-1.5 text-[12.5px] text-muted hover:text-fg">
                  <ChevronDown size={14} className={cn('transition-transform', showAdv && 'rotate-180')} /> {t('panel.advancedParams')}
                </button>
                {showAdv && (
                  <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-x-5 gap-y-3 mt-3">
                    {advanced.map((p) => <ParamField key={p.name} p={p} value={params[p.name]}
                      onChange={(v) => setParams((prev) => ({ ...prev, [p.name]: v }))} />)}
                  </div>
                )}
              </div>
            )}
          </CardBody>
        </Card>
      </section>

      {/* ------------------------------------------------------------------ ④ */}
      <section className="space-y-5">
        {/* Sonde de largeur, PREMIÈRE de la pile : dans un conteneur `space-y-*`,
            un enfant qui suit reçoit la marge et creuse un vide là où la sonde ne
            doit rien occuper. */}
        <div ref={probeRef} className="h-0" aria-hidden="true" />

        <SectionHead
          n={n(3)} title={t('panel.s4Title')}
          subtitle={t('panel.s4Subtitle')}
        />

        {isVol && pretest && archPlausible === false && (
          <Alert tone="warning" title={t('panel.archWeakTitle')}>
            {t('panel.archWeakBody')}
          </Alert>
        )}

        <div className="flex flex-wrap items-center gap-3">
          <Button icon={Play} onClick={estimate} loading={estimating} disabled={!canEstimate}>
            {run ? t('panel.reestimate') : t('panel.estimate')}
          </Button>
          <span className="text-[12.5px] text-subtle">
            {model?.label_fr} · {series.join(', ') || t('panel.noSeries')}
          </span>
          {estError && <span className="text-[12.5px] text-[var(--danger)]">{estError}</span>}
        </div>

        {run ? <ResultsSection run={run} /> : (
          <Alert tone="info">{t('panel.estimatePrompt')}</Alert>
        )}
      </section>

      {/* ------------------------------------------------------------------ ⑤ */}
      <section className="space-y-5">
        <SectionHead
          n={n(4)} title={t('panel.s5Title')}
          subtitle={t('panel.s5Subtitle')}
          aside={<InfoPopover entry={econometricsInfo.hypotheses_validation} />}
        />
        {run?.run_id ? (
          <DiagnosticsSection sid={sid} runId={run.run_id} theme={theme} onStatus={() => onRunCreated?.()} />
        ) : (
          <Alert tone="info">{t('panel.diagnosticsPrompt')}</Alert>
        )}
      </section>
    </div>
  )
}

/* En-tête de section : le numéro, une phrase au plus, et le ⓘ. */
function SectionHead({ n, title, subtitle, aside }) {
  const { t } = useTranslation('econometrics')
  return (
    <div className="flex items-start gap-3">
      <div className="min-w-0 flex-1">
        <span className="eyebrow">{t('panel.sectionLabel', { n })}</span>
        <h2 className="text-[17px] font-semibold text-fg leading-snug mt-0.5">{title}</h2>
        {subtitle && <p className="text-[13px] text-muted leading-relaxed mt-1.5 max-w-3xl">{subtitle}</p>}
      </div>
      {aside && <div className="shrink-0 pt-1">{aside}</div>}
    </div>
  )
}

/* Description du modèle : TOUT ce qu'il y a à dire du modèle retenu, au même
   endroit et en entier. Les cartes ne portent plus que le nom — une description
   coupée par « … » dans une carte de hauteur fixe ne renseignait personne. */
function ModelDescription({ model, reasons }) {
  const { t } = useTranslation('econometrics')
  const hyp = asArray(model.hypotheses_fr)
  const pre = asArray(model.prerequisites_fr)
  const rs = asArray(reasons)
  return (
    <Card>
      <CardHeader aside={model.engine ? <span className="font-mono text-subtle">{model.engine}</span> : null}>
        {t('panel.descTitle')}
      </CardHeader>
      <CardBody className="space-y-5">
        <div>
          <h3 className="text-[14px] font-semibold text-fg">{model.label_fr}</h3>
          {model.notes_fr && (
            <p className="text-[13px] text-muted leading-relaxed mt-1.5">{model.notes_fr}</p>
          )}
        </div>

        {rs.length > 0 && (
          <div className="rounded-token bg-accent-weak px-3.5 py-3" style={{ borderLeft: '3px solid var(--accent)' }}>
            <div className="flex items-center gap-1.5 text-[12px] font-medium text-accent mb-1.5">
              <Sparkles size={13} strokeWidth={1.9} /> {t('panel.whyRecommended')}
            </div>
            <ul className="space-y-1">
              {rs.map((r, i) => (
                <li key={i} className="flex items-start gap-2 text-[12.5px] text-muted leading-snug">
                  <span className="w-1 h-1 rounded-full bg-accent mt-1.5 shrink-0" />{r}
                </li>
              ))}
            </ul>
          </div>
        )}

        {(hyp.length > 0 || pre.length > 0) && (
          <div className="grid grid-cols-1 md:grid-cols-2 gap-5">
            {hyp.length > 0 && (
              <div>
                <div className="eyebrow mb-2">{t('panel.modelHypotheses')}</div>
                <ul className="space-y-1.5">
                  {hyp.map((h, i) => (
                    <li key={i} className="flex items-start gap-2 text-[12.5px] text-muted leading-snug">
                      <CheckCircle2 size={13} strokeWidth={1.9} className="text-[var(--success)] mt-0.5 shrink-0" /> {h}
                    </li>
                  ))}
                </ul>
              </div>
            )}
            {pre.length > 0 && (
              <div>
                <div className="eyebrow mb-2">{t('panel.prerequisites')}</div>
                <ul className="space-y-1.5">
                  {pre.map((p, i) => (
                    <li key={i} className="flex items-start gap-2 text-[12.5px] text-muted leading-snug">
                      <span className="w-1 h-1 rounded-full bg-accent mt-1.5 shrink-0" /> {p}
                    </li>
                  ))}
                </ul>
              </div>
            )}
          </div>
        )}

        {model.scale_fr && (
          <p className="text-[12px] text-subtle pt-1 border-t border-border">{t('panel.estimatedOn', { scale: model.scale_fr })}</p>
        )}
      </CardBody>
    </Card>
  )
}

function ParamField({ p, value, onChange }) {
  const label = (
    <label className="flex items-center gap-1.5 text-[12px] font-medium text-muted mb-1.5">
      {p.label_fr}
      {p.help_fr && <span title={p.help_fr} className="text-subtle cursor-help"><FlaskConical size={12} /></span>}
    </label>
  )
  if (p.type === 'bool') {
    return (
      <div>
        <label className="inline-flex items-center gap-2 text-[12.5px] text-fg cursor-pointer">
          <input type="checkbox" className="accent-[var(--accent)]" checked={!!value} onChange={(e) => onChange(e.target.checked)} />
          {p.label_fr}
        </label>
        {p.help_fr && <p className="text-[11px] text-subtle mt-1 leading-snug">{p.help_fr}</p>}
      </div>
    )
  }
  if (p.type === 'select') {
    return (
      <div>{label}
        <Select value={value ?? ''} onChange={(e) => onChange(e.target.value)}>
          {asArray(p.options).map((o) => <option key={o.value} value={o.value}>{o.label_fr}</option>)}
        </Select>
      </div>
    )
  }
  return (
    <div>{label}
      <Input type="number" value={value ?? ''} min={p.min} max={p.max} step={p.step || 1}
        onChange={(e) => onChange(e.target.value === '' ? '' : Number(e.target.value))} />
    </div>
  )
}
