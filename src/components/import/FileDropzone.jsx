/* =============================================================================
   ISSEA Time Series Studio — Import · Bloc 1 « Fichier »
   -----------------------------------------------------------------------------
   Zone de dépôt (drag & drop + bouton), 3 formats annoncés. Après upload :
   choix de feuille si Excel multi-feuilles, puis aperçu DataGrid + orientation
   devinée par le backend.
   ========================================================================== */

import { useCallback, useEffect, useRef, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { UploadCloud, FileSpreadsheet, FileText, CheckCircle2, RotateCcw, Sparkles } from 'lucide-react'
import { api } from '../../lib/api.js'
import { Button, Select, Label, Badge, Alert, Spinner, cn } from '../shared/ui.jsx'
import DataGrid from '../shared/DataGrid.jsx'

const ACCEPTED_EXT = ['csv', 'xlsx', 'xls']

export default function FileDropzone({ sid, onSid, onUploaded, result, onReset }) {
  const { t, i18n } = useTranslation('import')
  const inputRef = useRef(null)
  const [file, setFile] = useState(null)
  const [dragOver, setDragOver] = useState(false)
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState(null)
  const [chosenSheet, setChosenSheet] = useState('')

  /* Jeux de démonstration servis par le backend. Un serveur qui n'en propose
     aucun (fichiers absents) rend une liste vide et la carte ne s'affiche pas.

     Le catalogue est REDEMANDÉ à chaque changement de langue : libellés et
     descriptions viennent du serveur, qui les résout selon l'en-tête
     Accept-Language. Sans cette dépendance, basculer FR/EN laissait une carte
     française décrivant des jeux en anglais. C'est le cas où le rechargement
     est légitime : de la présentation pure, sans effet de bord ni calcul, à
     l'inverse d'un résultat estimé qu'on ne rejoue pas dans le dos de
     l'utilisateur. */
  const [demos, setDemos] = useState([])
  const [demoBusy, setDemoBusy] = useState(null)
  const [demoError, setDemoError] = useState(null)

  useEffect(() => {
    let cancel = false
    api.import.demoList()
      .then((r) => { if (!cancel) setDemos(Array.isArray(r?.datasets) ? r.datasets : []) })
      .catch(() => { if (!cancel) setDemos([]) })
    return () => { cancel = true }
  }, [i18n.language])

  const doUpload = useCallback(
    async (f, { sheet, sidOverride } = {}) => {
      setLoading(true)
      setError(null)
      try {
        const res = await api.import.upload(f, { sid: sidOverride ?? sid, sheet })
        onSid(res.sid)
        onUploaded(res)
      } catch (e) {
        setError(e?.message || t('dropzone.uploadFailed'))
      } finally {
        setLoading(false)
      }
    },
    [sid, onSid, onUploaded],
  )

  const handleFile = useCallback(
    (f) => {
      if (!f) return
      const ext = f.name.split('.').pop()?.toLowerCase()
      if (!ACCEPTED_EXT.includes(ext)) {
        setError(t('dropzone.unrecognizedFormat'))
        return
      }
      setFile(f)
      setChosenSheet('')
      doUpload(f)
    },
    [doUpload],
  )

  /* La réponse de `demo()` a la même forme que celle de `upload()` : les deux
     gestionnaires du dépôt manuel sont réutilisés tels quels. */
  const loadDemo = useCallback(
    async (id) => {
      setDemoBusy(id)
      setDemoError(null)
      try {
        const res = await api.import.demo(sid, id)
        // Le récapitulatif « fichier chargé » est piloté par `file`. Sur le
        // chemin de démonstration il n'y a pas d'objet File local : on le
        // reconstitue depuis la réponse, sinon la zone de dépôt et la carte
        // resteraient affichées au-dessus d'un jeu pourtant déjà importé.
        setFile({ name: res.filename, size: res.size_bytes ?? 0 })
        onSid(res.sid)
        onUploaded(res)
      } catch (e) {
        setDemoError(e?.message || t('demo.failed'))
      } finally {
        setDemoBusy(null)
      }
    },
    [sid, onSid, onUploaded],
  )

  function handleDrop(e) {
    e.preventDefault()
    setDragOver(false)
    const f = e.dataTransfer.files?.[0]
    handleFile(f)
  }

  function handleSheetConfirm() {
    if (!file || !chosenSheet) return
    doUpload(file, { sheet: chosenSheet, sidOverride: result?.sid })
  }

  function reset() {
    setFile(null)
    setChosenSheet('')
    setError(null)
    onReset()
  }

  const needsSheetChoice = result?.format === 'excel' && !result?.preview

  return (
    <div className="space-y-4">
      {!file && (
        <div
          onDragOver={(e) => {
            e.preventDefault()
            setDragOver(true)
          }}
          onDragLeave={() => setDragOver(false)}
          onDrop={handleDrop}
          onClick={() => inputRef.current?.click()}
          role="button"
          tabIndex={0}
          onKeyDown={(e) => e.key === 'Enter' && inputRef.current?.click()}
          className={cn(
            'rounded-token-md border-2 border-dashed py-12 px-8 text-center cursor-pointer transition-colors duration-token',
            dragOver ? 'border-accent bg-accent-weak' : 'border-border bg-surface-2 hover:border-border-strong',
          )}
        >
          <input
            ref={inputRef}
            type="file"
            accept=".csv,.xlsx,.xls"
            className="hidden"
            onChange={(e) => handleFile(e.target.files?.[0])}
          />
          <UploadCloud size={26} strokeWidth={1.6} className="mx-auto mb-3 text-accent" />
          <p className="text-[14px] font-medium text-fg">{t('dropzone.dropHint')}</p>
          <p className="mt-1.5 text-[12px] text-muted">{t('dropzone.formatsHint')}</p>
          <div className="mt-4 flex items-center justify-center gap-2">
            <Badge tone="neutral"><FileText size={11} strokeWidth={2} /> CSV</Badge>
            <Badge tone="neutral"><FileSpreadsheet size={11} strokeWidth={2} /> Excel</Badge>
            <Badge tone="neutral">{t('dropzone.wideFormatBadge')}</Badge>
          </div>
        </div>
      )}

      {/* Démonstration : proposée UNIQUEMENT tant qu'aucun fichier n'est chargé,
          comme la zone de dépôt elle-même. Un filet la sépare pour qu'elle se
          lise comme une porte d'entrée alternative, pas comme une option du
          dépôt. */}
      {!file && demos.length > 0 && (
        <div className="rounded-token-md border border-border bg-surface px-4 py-3.5">
          <div className="flex items-start gap-2.5">
            <Sparkles size={15} strokeWidth={1.8} className="text-accent mt-0.5 shrink-0" />
            <div className="min-w-0">
              <p className="text-[13px] font-medium text-fg">{t('demo.title')}</p>
              <p className="text-[12px] text-muted leading-relaxed mt-0.5">{t('demo.subtitle')}</p>
            </div>
          </div>

          <ul className="mt-3 space-y-2">
            {demos.map((d) => (
              <li
                key={d.id}
                className="flex flex-wrap items-center justify-between gap-3 rounded-token border border-border bg-surface-2 px-3 py-2.5"
              >
                <div className="min-w-0 flex-1">
                  <div className="flex items-center gap-2 flex-wrap">
                    <span className="text-[12.5px] font-medium text-fg">{d.label_fr}</span>
                    <Badge tone="neutral">
                      {t('demo.meta', { count: d.n_series })} · {d.frequency_fr}
                    </Badge>
                  </div>
                  <p className="text-[11.5px] text-muted leading-snug mt-1">{d.description_fr}</p>
                </div>
                <Button
                  size="sm"
                  variant="secondary"
                  loading={demoBusy === d.id}
                  disabled={demoBusy !== null && demoBusy !== d.id}
                  onClick={() => loadDemo(d.id)}
                >
                  {demoBusy === d.id ? t('demo.loading') : t('demo.load')}
                </Button>
              </li>
            ))}
          </ul>

          {/* Alert ne prend pas de className : la marge vit sur l'enveloppe. */}
          {demoError && <div className="mt-3"><Alert tone="danger">{demoError}</Alert></div>}
        </div>
      )}

      {file && (
        <div className="flex items-center justify-between gap-3 rounded-token border border-border bg-surface-2 px-4 py-3">
          <div className="flex items-center gap-2.5 min-w-0">
            {loading ? <Spinner size={16} /> : <CheckCircle2 size={16} className="text-[var(--success)] shrink-0" strokeWidth={2} />}
            <span className="text-[13px] text-fg font-medium truncate">{file.name}</span>
            <span className="text-[12px] text-subtle shrink-0">
              {t('dropzone.fileSize', { size: (file.size / 1024).toFixed(0) })}
            </span>
          </div>
          <Button variant="ghost" size="sm" icon={RotateCcw} onClick={reset}>{t('dropzone.changeFile')}</Button>
        </div>
      )}

      {error && <Alert tone="danger">{error}</Alert>}

      {needsSheetChoice && (
        <div className="rounded-token-md border border-border bg-surface p-4 space-y-3">
          <Label hint={t('dropzone.sheetHint')}>
            {t('dropzone.sheetLabel')}
          </Label>
          <div className="flex items-center gap-3">
            <Select value={chosenSheet} onChange={(e) => setChosenSheet(e.target.value)} className="max-w-xs">
              <option value="">{t('dropzone.sheetPlaceholder')}</option>
              {result.sheets.map((s) => (
                <option key={s} value={s}>{s}</option>
              ))}
            </Select>
            <Button size="sm" disabled={!chosenSheet} loading={loading} onClick={handleSheetConfirm}>
              {t('dropzone.loadSheet')}
            </Button>
          </div>
        </div>
      )}

      {result?.preview && (
        <div className="space-y-2.5">
          <div className="flex flex-wrap items-center gap-2">
            <Badge tone="info">{t('dropzone.rowCount', { count: result.preview.n_rows })}</Badge>
            <Badge tone="info">{t('dropzone.colCount', { count: result.preview.n_cols })}</Badge>
            {result.format === 'csv' && (
              <Badge tone="neutral">
                {t('dropzone.separatorBadge', {
                  sep: result.detect.separator === '\t' ? t('dropzone.tab') : result.detect.separator,
                  decimal: result.detect.decimal,
                  encoding: result.detect.encoding,
                })}
              </Badge>
            )}
            {result.sheet && <Badge tone="neutral">{t('dropzone.sheetBadge', { sheet: result.sheet })}</Badge>}
            <Badge tone={result.orientation_guess === 'wide' ? 'warning' : 'success'}>
              {t('dropzone.orientationGuess', { value: result.orientation_guess === 'wide' ? t('dropzone.wideFormat') : t('dropzone.longFormat') })}
            </Badge>
          </div>
          <DataGrid
            dense
            maxHeight={280}
            columns={result.preview.columns.map((c) => ({ key: c.name, label: c.name, type: c.type }))}
            rows={result.preview.rows}
          />
        </div>
      )}
    </div>
  )
}
