/* =============================================================================
   ISSEA Time Series Studio — Import · Bloc 3 « Calendrier & séries »
   -----------------------------------------------------------------------------
   Sélecteur de colonne de dates, fréquence (détectée automatiquement, TOUJOURS
   confirmée par l'utilisateur — jamais imposée silencieusement), cases à
   cocher des séries à analyser (+ renommage), avertissements non bloquants
   (doublons, trous de calendrier) en carte douce.
   ========================================================================== */

import { useEffect, useMemo, useRef, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { Check, PencilLine, ListChecks, Square } from 'lucide-react'
import { api } from '../../lib/api.js'
import { asArray } from '../../lib/normalize.js'
import { Button, Select, Label, Input, Alert, Spinner, Badge } from '../shared/ui.jsx'

export default function CalendarSeriesCard({ sid, columns, dateColGuess, onConfigured, configureResult }) {
  const { t } = useTranslation('import')
  const FREQUENCIES = [
    { value: 'annual', label: t('calendar.frequencies.annual') },
    { value: 'quarterly', label: t('calendar.frequencies.quarterly') },
    { value: 'monthly', label: t('calendar.frequencies.monthly') },
    { value: 'weekly', label: t('calendar.frequencies.weekly') },
    { value: 'daily', label: t('calendar.frequencies.daily') },
  ]
  const allNames = useMemo(() => columns.map((c) => c.name), [columns])
  const [dateCol, setDateCol] = useState(dateColGuess || allNames[0] || '')
  const [valueCols, setValueCols] = useState(allNames.filter((n) => n !== (dateColGuess || allNames[0])))
  const [labels, setLabels] = useState({})
  const [frequency, setFrequency] = useState('')
  const [frequencyTouched, setFrequencyTouched] = useState(false)
  const [detect, setDetect] = useState(null)
  const [detecting, setDetecting] = useState(false)
  const [confirming, setConfirming] = useState(false)
  const [error, setError] = useState(null)
  const debounceRef = useRef(null)

  // Séries proposées (tout sauf la colonne de date) et sélection effective.
  // Déclarées AVANT l'effet de détection : `valueCols` peut contenir l'ancienne
  // colonne de date le temps d'un rendu, et c'est cette liste assainie qui part
  // au serveur.
  const seriesChoices = useMemo(() => allNames.filter((n) => n !== dateCol), [allNames, dateCol])
  const selectedSeries = useMemo(
    () => seriesChoices.filter((n) => valueCols.includes(n)),
    [seriesChoices, valueCols]
  )
  const nSelected = selectedSeries.length
  const allSelected = seriesChoices.length > 0 && nSelected === seriesChoices.length

  // Détection auto (fréquence, erreurs de parsing, avertissements), jamais
  // persistée tant que l'utilisateur n'a pas confirmé (bouton plus bas).
  useEffect(() => {
    if (!sid || !dateCol || selectedSeries.length === 0 || configureResult) return
    if (debounceRef.current) clearTimeout(debounceRef.current)
    debounceRef.current = setTimeout(async () => {
      setDetecting(true)
      setError(null)
      try {
        const res = await api.import.configure({ sid, dateCol, valueCols: selectedSeries })
        setDetect(res)
        if (!frequencyTouched) setFrequency(res.frequency_detected || res.frequency || '')
      } catch (e) {
        setError(e?.message || t('calendar.detectionFailed'))
        setDetect(null)
      } finally {
        setDetecting(false)
      }
    }, 400)
    return () => clearTimeout(debounceRef.current)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [sid, dateCol, selectedSeries, configureResult])

  function toggleValueCol(name) {
    setValueCols((cur) => (cur.includes(name) ? cur.filter((n) => n !== name) : [...cur, name]))
  }

  async function handleConfirm() {
    setConfirming(true)
    setError(null)
    try {
      const res = await api.import.configure({
        sid, dateCol, valueCols: selectedSeries, frequency, seriesLabels: labels,
      })
      onConfigured(res)
    } catch (e) {
      setError(e?.message || t('calendar.confirmFailed'))
    } finally {
      setConfirming(false)
    }
  }

  const w = detect?.warnings
  // Toujours normaliser : un fichier ne présentant QU'UN avertissement de
  // bordure renvoyait une chaîne, et `.join()` faisait tomber la page entière.
  const boundary = asArray(w?.boundary)

  if (configureResult) {
    return (
      <div className="space-y-3">
        <Alert tone="success" title={t('calendar.confirmedTitle')}>
          {t('calendar.confirmedSummary', {
            n_obs: configureResult.n_obs,
            freq: configureResult.frequency_fr,
            start: configureResult.start,
            end: configureResult.end,
            count: Object.keys(configureResult.series).length,
          })}
        </Alert>
        <div className="flex flex-wrap gap-1.5">
          {Object.entries(configureResult.series).map(([key, label]) => (
            <Badge key={key} tone="accent">{label}</Badge>
          ))}
        </div>
      </div>
    )
  }

  return (
    <div className="space-y-5">
      <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
        <div>
          <Label hint={t('calendar.dateColumnHint')}>{t('calendar.dateColumnLabel')}</Label>
          <Select value={dateCol} onChange={(e) => {
            const next = e.target.value
            const prev = dateCol
            setDateCol(next)
            // On CONSERVE la sélection en cours, privée de la nouvelle colonne de
            // date. Le code précédent re-cochait tout : sur une base de vingt
            // séries, changer de colonne de date effaçait le tri que
            // l'utilisateur venait de faire.
            // L'ancienne colonne de date redevient une série candidate ; on ne la
            // coche d'office que si RIEN n'avait été décoché, sinon on ajouterait
            // une série à une sélection volontairement restreinte.
            setValueCols((cur) => {
              const wasAll = seriesChoices.length > 0 && seriesChoices.every((n) => cur.includes(n))
              const kept = cur.filter((n) => n !== next)
              return wasAll && prev && prev !== next && !kept.includes(prev)
                ? [...kept, prev]
                : kept
            })
          }}>
            {allNames.map((n) => <option key={n} value={n}>{n}</option>)}
          </Select>
        </div>
        <div>
          <Label hint={t('calendar.frequencyHint')}>{t('calendar.frequencyLabel')}</Label>
          <Select
            value={frequency}
            onChange={(e) => { setFrequency(e.target.value); setFrequencyTouched(true) }}
          >
            <option value="">{t('calendar.frequencyToDetect')}</option>
            {FREQUENCIES.map((f) => <option key={f.value} value={f.value}>{f.label}</option>)}
          </Select>
          {detect?.frequency_detected_fr && !frequencyTouched && (
            <p className="text-[11px] text-subtle mt-1">{t('calendar.frequencyAutoDetected', { freq: detect.frequency_detected_fr })}</p>
          )}
        </div>
      </div>

      <div>
        <div className="flex flex-wrap items-end justify-between gap-x-4 gap-y-1">
          <Label hint={t('calendar.seriesHint')}>
            {t('calendar.seriesLabel')}
          </Label>
          {/* Sur une base de vingt séries, en garder deux demandait dix-huit clics.
              Le compteur reprend celui du bloc 2 (ColumnPicker d'OrientationCard). */}
          <div className="flex items-center gap-1 shrink-0 pb-1">
            <span className="text-[11px] text-subtle mr-1 tabular-nums">
              {t('calendar.selectedOf', { count: nSelected, total: seriesChoices.length })}
            </span>
            <Button
              variant="ghost"
              size="sm"
              icon={ListChecks}
              disabled={allSelected}
              onClick={() => setValueCols(seriesChoices)}
            >
              {t('calendar.selectAll')}
            </Button>
            <Button
              variant="ghost"
              size="sm"
              icon={Square}
              disabled={nSelected === 0}
              onClick={() => setValueCols([])}
            >
              {t('calendar.deselectAll')}
            </Button>
          </div>
        </div>
        <div className="rounded-token-md border border-border bg-surface divide-y divide-border max-h-64 overflow-auto">
          {seriesChoices.map((name) => (
            <div key={name} className="flex items-center gap-3 px-3 py-2">
              <input
                type="checkbox"
                checked={valueCols.includes(name)}
                onChange={() => toggleValueCol(name)}
                className="accent-[var(--accent)] shrink-0"
              />
              <span className="text-[12.5px] text-fg flex-1 truncate" title={name}>{name}</span>
              {valueCols.includes(name) && (
                <div className="flex items-center gap-1.5 w-52 shrink-0">
                  <PencilLine size={12} className="text-subtle shrink-0" />
                  <Input
                    placeholder={t('calendar.labelPlaceholder')}
                    className="text-[12px] py-1"
                    value={labels[name] || ''}
                    onChange={(e) => setLabels((cur) => ({ ...cur, [name]: e.target.value }))}
                  />
                </div>
              )}
            </div>
          ))}
        </div>
      </div>

      {detecting && (
        <div className="flex items-center gap-2 text-[12.5px] text-muted"><Spinner size={14} /> {t('calendar.analyzingCalendar')}</div>
      )}

      {error && <Alert tone="danger">{error}</Alert>}

      {detect && !detecting && (
        <div className="space-y-2.5">
          {detect.n_parsed < detect.n_total && (
            <Alert tone="warning" title={t('calendar.datesUnrecognizedTitle')}>
              {t('calendar.datesUnrecognizedBody', {
                count: detect.n_total - detect.n_parsed,
                total: detect.n_total,
                example: detect.parse_errors?.[0]?.value ?? '—',
              })}
            </Alert>
          )}
          {w?.n_duplicates > 0 && (
            <Alert tone="warning" title={t('calendar.duplicatesTitle')}>
              {t('calendar.duplicatesBody', { count: w.n_duplicates })}
            </Alert>
          )}
          {w?.n_gaps > 0 && (
            <Alert tone="warning" title={t('calendar.gapsTitle')}>
              {t('calendar.gapsBody', { count: w.n_gaps })}
            </Alert>
          )}
          {boundary.length > 0 && (
            <Alert tone="info" title={t('calendar.boundaryTitle')}>
              {boundary.join(' ')}
            </Alert>
          )}
          {w?.n_duplicates === 0 && w?.n_gaps === 0 && boundary.length === 0 && (
            <Alert tone="success">{t('calendar.regularCalendar')}</Alert>
          )}
        </div>
      )}

      <div className="flex flex-wrap items-center justify-end gap-x-3 gap-y-1">
        {/* Un bouton grisé sans motif est ce qui perd l'utilisateur : on nomme
            ce qui manque, comme le fait déjà le sous-parcours de la Préparation. */}
        {(!frequency || nSelected === 0) && (
          <span className="text-[12px] text-subtle text-right">
            {nSelected === 0
              ? t('calendar.needSeries')
              : t('calendar.needFrequency')}
          </span>
        )}
        <Button icon={Check} loading={confirming} disabled={!frequency || nSelected === 0} onClick={handleConfirm}>
          {t('calendar.confirm')}
        </Button>
      </div>
    </div>
  )
}
