/* =============================================================================
   ISSEA Time Series Studio — Bloc 2 : Choix du modèle (P6 / TS-070)
   -----------------------------------------------------------------------------
   Cartes du registre ML (xgboost, lightgbm, random_forest, lstm) : hypothèses
   ET limites affichées dès la sélection (le garde-fou d'extrapolation est de
   celles-ci), 3 préréglages (Rapide / Équilibré / Précis) en un clic, paramètres
   avancés repliés — même patron que ModulePanel.jsx (P5).
   ========================================================================== */

import { useEffect, useMemo, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { ChevronDown, Lock, CheckCircle2, AlertTriangle, FlaskConical } from 'lucide-react'
import { Card, CardHeader, CardBody, Alert, Input, Select, Badge, cn } from '../shared/ui.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import { mlInfo } from '../../content/mlInfo.js'
import { asArray } from './util.js'

const INFO_FOR_MODEL = {
  xgboost: mlInfo.xgboost, lightgbm: mlInfo.lightgbm,
  random_forest: mlInfo.random_forest, lstm: mlInfo.lstm,
}

function defaultsFromSchema(model) {
  const out = {}
  for (const p of asArray(model?.params)) if (p.default !== null && p.default !== undefined) out[p.name] = p.default
  return out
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
      <label className="inline-flex items-center gap-2 text-[12.5px] text-fg cursor-pointer">
        <input type="checkbox" className="accent-[var(--accent)]" checked={!!value} onChange={(e) => onChange(e.target.checked)} />
        {p.label_fr}
      </label>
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

export default function ModelPicker({ registry, modelId, onModelChange, params, onParamsChange, presetId, onPresetChange }) {
  const { t } = useTranslation('ml')
  const models = useMemo(() => asArray(registry?.models), [registry])
  const model = useMemo(() => models.find((m) => m.id === modelId) || null, [models, modelId])
  const [showAdv, setShowAdv] = useState(false)
  const [showHyp, setShowHyp] = useState(false)

  // Réinitialise les paramètres aux défauts du modèle quand il change.
  useEffect(() => {
    if (model) onParamsChange(defaultsFromSchema(model))
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [modelId])

  const applyPreset = (pid) => {
    const preset = asArray(model?.presets).find((p) => p.id === pid)
    onPresetChange(pid)
    if (preset) onParamsChange({ ...defaultsFromSchema(model), ...preset.values })
  }

  const essentials = asArray(model?.params).filter((p) => !p.advanced)
  const advanced = asArray(model?.params).filter((p) => p.advanced)

  return (
    <Card>
      <CardHeader>{t('model.title')}</CardHeader>
      <CardBody className="space-y-4">
        <div className="flex gap-2.5 overflow-x-auto pb-1">
          {models.map((m) => {
            const active = m.id === modelId
            return (
              <button key={m.id} onClick={() => m.available && onModelChange(m.id)} disabled={!m.available}
                className={cn('shrink-0 text-left rounded-token-md border px-3.5 py-2.5 min-w-[170px] max-w-[230px] transition-all duration-token',
                  active ? 'border-[var(--accent)] bg-accent-weak shadow-token-sm' : 'border-border bg-surface hover:border-border-strong',
                  !m.available && 'opacity-55 cursor-not-allowed')}
                title={m.available ? '' : (m.unavailable_reason_fr || t('model.unavailable'))}>
                <div className="flex items-center gap-1.5">
                  <span className={cn('text-[13px] font-medium', active ? 'text-accent' : 'text-fg')}>{m.label_fr}</span>
                  {!m.available && <Lock size={12} strokeWidth={2} className="text-subtle" />}
                </div>
                <p className="text-[11.5px] text-muted leading-snug mt-1 line-clamp-2">{m.notes_fr}</p>
              </button>
            )
          })}
        </div>

        {!model ? (
          <Alert tone="info">{t('model.none')}</Alert>
        ) : !model.available ? (
          <Alert tone="warning" title={t('model.unavailableTitle')}>{model.unavailable_reason_fr}</Alert>
        ) : (
          <>
            {/* Hypothèses et limites : présentes, mais repliées. Affichées d'un
                bloc, elles occupaient tout l'écran avant même qu'on ait choisi
                quoi que ce soit — et personne ne les lisait. */}
            <div>
              <div className="flex items-center gap-2">
                <button
                  onClick={() => setShowHyp((v) => !v)}
                  aria-expanded={showHyp}
                  className="inline-flex items-center gap-1.5 text-[12.5px] text-muted hover:text-fg"
                >
                  <ChevronDown size={14} className={cn('transition-transform', showHyp && 'rotate-180')} />
                  {t('model.hypothesesToggle', { model: model.label_fr })}
                </button>
                {INFO_FOR_MODEL[modelId] && <InfoPopover entry={INFO_FOR_MODEL[modelId]} />}
              </div>
              {showHyp && (
                <div className="grid grid-cols-1 md:grid-cols-2 gap-4 mt-3.5">
                  <div>
                    <div className="eyebrow mb-1.5">{t('model.hypotheses')}</div>
                    <ul className="space-y-1.5">
                      {asArray(model.hypotheses_fr).map((hh, i) => (
                        <li key={i} className="flex items-start gap-2 text-[12.5px] text-muted leading-snug">
                          <CheckCircle2 size={13} strokeWidth={1.9} className="text-[var(--success)] mt-0.5 shrink-0" /> {hh}
                        </li>
                      ))}
                    </ul>
                  </div>
                  <div>
                    <div className="eyebrow mb-1.5">{t('model.limits')}</div>
                    <ul className="space-y-1.5">
                      {asArray(model.limits_fr).map((ll, i) => (
                        <li key={i} className="flex items-start gap-2 text-[12.5px] text-muted leading-snug">
                          <AlertTriangle size={13} strokeWidth={1.9} className="text-[var(--warning)] mt-0.5 shrink-0" /> {ll}
                        </li>
                      ))}
                    </ul>
                  </div>
                </div>
              )}
            </div>

            <div>
              <div className="eyebrow mb-2">{t('model.preset')}</div>
              <div className="flex gap-2">
                {asArray(model.presets).map((p) => (
                  <button key={p.id} onClick={() => applyPreset(p.id)}
                    className={cn('px-3 py-1.5 rounded-token text-[12.5px] border transition-colors duration-token',
                      presetId === p.id ? 'border-[var(--accent)] bg-accent-weak text-accent' : 'border-border text-muted hover:border-border-strong')}>
                    {p.label_fr}
                  </button>
                ))}
                {presetId && <Badge tone="accent">{t('model.presetApplied')}</Badge>}
              </div>
            </div>

            <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-x-5 gap-y-3">
              {essentials.map((p) => <ParamField key={p.name} p={p} value={params[p.name]}
                onChange={(v) => onParamsChange({ ...params, [p.name]: v })} />)}
            </div>

            {advanced.length > 0 && (
              <div>
                <button onClick={() => setShowAdv((v) => !v)} className="inline-flex items-center gap-1.5 text-[12.5px] text-muted hover:text-fg">
                  <ChevronDown size={14} className={cn('transition-transform', showAdv && 'rotate-180')} /> {t('model.advancedParams')}
                </button>
                {showAdv && (
                  <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-x-5 gap-y-3 mt-3">
                    {advanced.map((p) => <ParamField key={p.name} p={p} value={params[p.name]}
                      onChange={(v) => onParamsChange({ ...params, [p.name]: v })} />)}
                  </div>
                )}
              </div>
            )}
          </>
        )}
      </CardBody>
    </Card>
  )
}
