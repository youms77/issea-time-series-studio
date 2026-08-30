/* =============================================================================
   ISSEA Time Series Studio — Bloc 1 : Features temporelles (P6 / TS-070)
   -----------------------------------------------------------------------------
   Configuration causale (retards, retard saisonnier, moyenne/écart-type mobile,
   calendrier cyclique, tendance, indicatrices du contexte, autres séries en
   prédicteurs retardés) + aperçu de la matrice + explication FR de chaque
   feature. Chaque changement recalcule l'aperçu via POST /api/ml/features.
   ========================================================================== */

import { useCallback, useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { ChevronDown, Sparkles } from 'lucide-react'
import { Card, CardHeader, CardBody, Button, Alert, Input, Skeleton, cn } from '../shared/ui.jsx'
import DataGrid from '../shared/DataGrid.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import { mlInfo } from '../../content/mlInfo.js'
import { api } from '../../lib/api.js'
import { asArray, fmtNum } from './util.js'

const LAG_CHIPS = Array.from({ length: 24 }, (_, i) => i + 1)

export default function FeaturesPanel({ sid, series, seriesList, config, onConfigChange, onPreview }) {
  const { t } = useTranslation('ml')
  const [dummies, setDummies] = useState([])
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState(null)
  const [preview, setPreview] = useState(null)
  const [showAllLags, setShowAllLags] = useState(false)
  const [showDict, setShowDict] = useState(false)

  const otherOptions = seriesList.filter((s) => s.name !== series)

  const refresh = useCallback((cfg) => {
    if (!sid || !series) return
    setLoading(true); setError(null)
    api.ml.features({ sid, series, config: cfg || {} })
      .then((r) => {
        setPreview(r)
        onConfigChange(r.config)
        onPreview?.(r)
      })
      .catch((e) => setError(e?.message || t('features.errorFallback')))
      .finally(() => setLoading(false))
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [sid, series])

  // Chargement initial (config vide -> le backend applique ses défauts) et à
  // chaque changement de série.
  useEffect(() => { refresh(null) }, [sid, series]) // eslint-disable-line react-hooks/exhaustive-deps

  useEffect(() => {
    let cancel = false
    if (!series) { setDummies([]); return }
    api.econometrics.indicators(sid, series).then((r) => {
      if (!cancel) setDummies(asArray(r.indicators))
    }).catch(() => { if (!cancel) setDummies([]) })
    return () => { cancel = true }
  }, [sid, series])

  if (!config) {
    return (
      <Card>
        <CardHeader>{t('features.title')}</CardHeader>
        <CardBody><Skeleton className="w-full rounded-token-md" height={160} /></CardBody>
      </Card>
    )
  }

  const set = (patch) => onConfigChange({ ...config, ...patch })
  const toggleLag = (k) => {
    const has = config.lags.includes(k)
    const next = has ? config.lags.filter((x) => x !== k) : [...config.lags, k].sort((a, b) => a - b)
    set({ lags: next.length ? next : [1] })
  }
  const toggleDummy = (id) => {
    const has = config.include_dummies.includes(id)
    set({ include_dummies: has ? config.include_dummies.filter((x) => x !== id) : [...config.include_dummies, id] })
  }
  const toggleOther = (name) => {
    const has = config.other_series.includes(name)
    set({ other_series: has ? config.other_series.filter((x) => x !== name) : [...config.other_series, name] })
  }

  const visibleLags = showAllLags ? LAG_CHIPS : LAG_CHIPS.slice(0, 12)
  const previewCols = preview ? asArray(preview.feature_cols).map((c) => ({ key: c, label: c, type: 'numeric' })) : []
  const previewRows = preview ? asArray(preview.preview).map((r) => ({ ...r })) : []

  return (
    <Card>
      <CardHeader aside={<InfoPopover entry={mlInfo.feature_leakage} />}>{t('features.title')}</CardHeader>
      <CardBody className="space-y-5">
        <div>
          <div className="eyebrow mb-2">{t('features.lags')}</div>
          <div className="flex flex-wrap gap-1.5">
            {visibleLags.map((k) => {
              const on = config.lags.includes(k)
              return (
                <button key={k} onClick={() => toggleLag(k)}
                  className={cn('px-2.5 py-1 rounded-token text-[12px] font-mono border transition-colors duration-token',
                    on ? 'border-[var(--accent)] bg-accent-weak text-accent' : 'border-border text-muted hover:border-border-strong')}>
                  {k}
                </button>
              )
            })}
            <button onClick={() => setShowAllLags((v) => !v)} className="inline-flex items-center gap-1 px-2 text-[12px] text-muted hover:text-fg">
              <ChevronDown size={13} className={cn('transition-transform', showAllLags && 'rotate-180')} /> {showAllLags ? t('features.less') : t('features.more')}
            </button>
          </div>
        </div>

        <div className="grid grid-cols-1 sm:grid-cols-3 gap-x-5 gap-y-3">
          <label className="flex items-center gap-2 text-[12.5px] text-fg cursor-pointer">
            <input type="checkbox" className="accent-[var(--accent)]" checked={config.seasonal_lag}
              onChange={(e) => set({ seasonal_lag: e.target.checked })} />
            {t('features.seasonalLag')}
          </label>
          <div>
            <label className="text-[12px] font-medium text-muted mb-1 block">{t('features.rollWindow')}</label>
            <Input type="number" min={2} max={48} value={config.roll_window}
              onChange={(e) => set({ roll_window: Number(e.target.value) || 2 })} />
          </div>
          <label className="flex items-center gap-2 text-[12.5px] text-fg cursor-pointer">
            <input type="checkbox" className="accent-[var(--accent)]" checked={config.calendar}
              onChange={(e) => set({ calendar: e.target.checked })} />
            {t('features.calendar')}
          </label>
          <label className="flex items-center gap-2 text-[12.5px] text-fg cursor-pointer">
            <input type="checkbox" className="accent-[var(--accent)]" checked={config.trend}
              onChange={(e) => set({ trend: e.target.checked })} />
            {t('features.trend')}
          </label>
        </div>

        {dummies.length > 0 && (
          <div>
            <div className="eyebrow mb-2">{t('features.dummies')}</div>
            <div className="flex flex-wrap gap-2">
              {dummies.map((d) => {
                const on = config.include_dummies.includes(d.id)
                return (
                  <label key={d.id} className={cn('inline-flex items-center gap-2 px-3 py-1.5 rounded-token border cursor-pointer text-[12.5px] transition-colors duration-token',
                    on ? 'border-[var(--accent)] bg-accent-weak text-accent' : 'border-border text-muted hover:border-border-strong')}>
                    <input type="checkbox" className="accent-[var(--accent)]" checked={on} onChange={() => toggleDummy(d.id)} />
                    {d.label_fr}
                  </label>
                )
              })}
            </div>
          </div>
        )}

        {otherOptions.length > 0 && (
          <div>
            <div className="eyebrow mb-2">{t('features.otherSeries')}</div>
            <div className="flex flex-wrap gap-2">
              {otherOptions.map((s) => {
                const on = config.other_series.includes(s.name)
                return (
                  <button key={s.name} onClick={() => toggleOther(s.name)}
                    className={cn('px-3 py-1.5 rounded-token text-[12.5px] border transition-colors duration-token',
                      on ? 'border-[var(--accent)] bg-accent-weak text-accent' : 'border-border text-muted hover:border-border-strong')}>
                    {s.label}
                  </button>
                )
              })}
            </div>
          </div>
        )}

        <div className="flex items-center gap-3">
          <Button icon={Sparkles} size="sm" variant="secondary" loading={loading} onClick={() => refresh(config)}>
            {t('features.refresh')}
          </Button>
          {preview && <span className="text-[12px] text-subtle">{t('features.rowsInfo', { rows: preview.n_rows, dropped: preview.dropped_rows })}</span>}
        </div>

        {error && <Alert tone="danger">{error}</Alert>}

        {preview && (
          <div className="space-y-3">
            <div className="eyebrow">{t('features.previewTitle')}</div>
            <DataGrid columns={[{ key: 'date', label: t('features.colDate'), type: 'date' }, { key: 'y', label: t('features.colTarget'), type: 'numeric' }, ...previewCols]}
              rows={previewRows} dense maxHeight={240} />
            {/* Le dictionnaire des features est utile mais long : replié par
                défaut, il ne pousse plus le reste du volet hors de l'écran. */}
            <div>
              <button
                onClick={() => setShowDict((v) => !v)}
                aria-expanded={showDict}
                className="inline-flex items-center gap-1.5 text-[12.5px] text-muted hover:text-fg"
              >
                <ChevronDown size={14} className={cn('transition-transform', showDict && 'rotate-180')} />
                {t('features.showDict', { count: asArray(preview.features).length })}
              </button>
              {showDict && (
                <ul className="grid grid-cols-1 sm:grid-cols-2 gap-x-5 gap-y-1.5 mt-3">
                  {asArray(preview.features).map((f) => (
                    <li key={f.feature} className="text-[12px] text-muted leading-snug">
                      <span className="font-mono text-fg">{f.feature}</span> : {f.label_fr}
                    </li>
                  ))}
                </ul>
              )}
            </div>
          </div>
        )}
      </CardBody>
    </Card>
  )
}
