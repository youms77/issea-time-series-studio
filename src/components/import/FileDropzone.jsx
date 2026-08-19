/* =============================================================================
   ISSEA Time Series Studio — Import · Bloc 1 « Fichier »
   -----------------------------------------------------------------------------
   Zone de dépôt (drag & drop + bouton), 3 formats annoncés. Après upload :
   choix de feuille si Excel multi-feuilles, puis aperçu DataGrid + orientation
   devinée par le backend.
   ========================================================================== */

import { useCallback, useRef, useState } from 'react'
import { UploadCloud, FileSpreadsheet, FileText, CheckCircle2, RotateCcw } from 'lucide-react'
import { api } from '../../lib/api.js'
import { Button, Select, Label, Badge, Alert, Spinner, cn } from '../shared/ui.jsx'
import DataGrid from '../shared/DataGrid.jsx'

const ACCEPTED_EXT = ['csv', 'xlsx', 'xls']

export default function FileDropzone({ sid, onSid, onUploaded, result, onReset }) {
  const inputRef = useRef(null)
  const [file, setFile] = useState(null)
  const [dragOver, setDragOver] = useState(false)
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState(null)
  const [chosenSheet, setChosenSheet] = useState('')

  const doUpload = useCallback(
    async (f, { sheet, sidOverride } = {}) => {
      setLoading(true)
      setError(null)
      try {
        const res = await api.import.upload(f, { sid: sidOverride ?? sid, sheet })
        onSid(res.sid)
        onUploaded(res)
      } catch (e) {
        setError(e?.message || "L'import a échoué.")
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
        setError('Format non reconnu. Formats acceptés : CSV, Excel (.xlsx/.xls).')
        return
      }
      setFile(f)
      setChosenSheet('')
      doUpload(f)
    },
    [doUpload],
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
          <p className="text-[14px] font-medium text-fg">Déposez votre fichier ici, ou cliquez pour le choisir</p>
          <p className="mt-1.5 text-[12px] text-muted">CSV · Excel (.xlsx/.xls) · format large type Banque mondiale · 50 Mo max</p>
          <div className="mt-4 flex items-center justify-center gap-2">
            <Badge tone="neutral"><FileText size={11} strokeWidth={2} /> CSV</Badge>
            <Badge tone="neutral"><FileSpreadsheet size={11} strokeWidth={2} /> Excel</Badge>
            <Badge tone="neutral">Format large (BM)</Badge>
          </div>
        </div>
      )}

      {file && (
        <div className="flex items-center justify-between gap-3 rounded-token border border-border bg-surface-2 px-4 py-3">
          <div className="flex items-center gap-2.5 min-w-0">
            {loading ? <Spinner size={16} /> : <CheckCircle2 size={16} className="text-[var(--success)] shrink-0" strokeWidth={2} />}
            <span className="text-[13px] text-fg font-medium truncate">{file.name}</span>
            <span className="text-[12px] text-subtle shrink-0">{(file.size / 1024).toFixed(0)} Ko</span>
          </div>
          <Button variant="ghost" size="sm" icon={RotateCcw} onClick={reset}>Changer de fichier</Button>
        </div>
      )}

      {error && <Alert tone="danger">{error}</Alert>}

      {needsSheetChoice && (
        <div className="rounded-token-md border border-border bg-surface p-4 space-y-3">
          <Label hint="Ce classeur contient plusieurs feuilles : choisissez celle à importer.">
            Feuille à importer
          </Label>
          <div className="flex items-center gap-3">
            <Select value={chosenSheet} onChange={(e) => setChosenSheet(e.target.value)} className="max-w-xs">
              <option value="">Choisir une feuille…</option>
              {result.sheets.map((s) => (
                <option key={s} value={s}>{s}</option>
              ))}
            </Select>
            <Button size="sm" disabled={!chosenSheet} loading={loading} onClick={handleSheetConfirm}>
              Charger cette feuille
            </Button>
          </div>
        </div>
      )}

      {result?.preview && (
        <div className="space-y-2.5">
          <div className="flex flex-wrap items-center gap-2">
            <Badge tone="info">{result.preview.n_rows} ligne{result.preview.n_rows > 1 ? 's' : ''}</Badge>
            <Badge tone="info">{result.preview.n_cols} colonne{result.preview.n_cols > 1 ? 's' : ''}</Badge>
            {result.format === 'csv' && (
              <Badge tone="neutral">
                séparateur « {result.detect.separator === '\t' ? 'tabulation' : result.detect.separator} » · décimal « {result.detect.decimal} » · {result.detect.encoding}
              </Badge>
            )}
            {result.sheet && <Badge tone="neutral">feuille « {result.sheet} »</Badge>}
            <Badge tone={result.orientation_guess === 'wide' ? 'warning' : 'success'}>
              Orientation devinée : {result.orientation_guess === 'wide' ? 'format large' : 'format long'}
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
