/* =============================================================================
   ISSEA Time Series Studio — Import · Bloc 2 « Orientation »
   -----------------------------------------------------------------------------
   Affiché uniquement quand le backend devine un format LARGE (une ligne par
   série, une colonne par période — type Banque mondiale). Carte pédagogique
   (schéma avant/après) + sélection des colonnes d'identification et de
   période + bascule vers le format long, avec comparaison avant/après.
   ========================================================================== */

import { useMemo, useState } from 'react'
import { ArrowRight, Info } from 'lucide-react'
import { api } from '../../lib/api.js'
import { Button, Alert, cn } from '../shared/ui.jsx'
import DataGrid from '../shared/DataGrid.jsx'

const PERIOD_PATTERNS = [
  /^(19|20)\d{2}$/,
  /^(19|20)\d{2}\s*\[.*\]$/i,
  /^(19|20)\d{2}[-_/. ]?[qt]\d$/i,
  /^[qt]\d[-_/. ]?(19|20)\d{2}$/i,
  /^(19|20)\d{2}[-_/.](0?[1-9]|1[0-2])$/,
  /^[a-zà-ÿ]{3,10}[-_. ]?(19|20)\d{2}$/i,
]
function looksLikePeriod(name) {
  const n = name.trim()
  return PERIOD_PATTERNS.some((re) => re.test(n))
}

export default function OrientationCard({ sid, columns, onPivoted, pivotResult }) {
  const periodDefaults = useMemo(() => columns.filter((c) => looksLikePeriod(c.name)).map((c) => c.name), [columns])
  const idDefaults = useMemo(() => columns.filter((c) => !periodDefaults.includes(c.name)).map((c) => c.name), [columns, periodDefaults])

  const [idCols, setIdCols] = useState(idDefaults)
  const [periodCols, setPeriodCols] = useState(periodDefaults)
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState(null)

  function toggle(list, setList, name) {
    setList((cur) => (cur.includes(name) ? cur.filter((n) => n !== name) : [...cur, name]))
  }

  async function handlePivot() {
    if (idCols.length === 0 || periodCols.length === 0) {
      setError("Sélectionnez au moins une colonne d'identification et une colonne de période.")
      return
    }
    setLoading(true)
    setError(null)
    try {
      const res = await api.import.pivot(sid, idCols, periodCols)
      onPivoted(res)
    } catch (e) {
      setError(e?.message || 'Le pivot a échoué.')
    } finally {
      setLoading(false)
    }
  }

  return (
    <div className="space-y-5">
      <div className="rounded-token-md border border-border bg-surface-2 p-4">
        <div className="flex items-start gap-2.5 mb-3">
          <Info size={16} strokeWidth={1.8} className="text-info mt-0.5 shrink-0" />
          <p className="text-[13px] text-fg leading-relaxed">
            Ce fichier ressemble à un format <strong>large</strong> : chaque ligne est une série
            (ex. un pays), et chaque colonne est une période (ex. une année). Pour l'analyser, il
            faut le basculer en format <strong>long</strong> : une colonne « date » et une colonne
            par série.
          </p>
        </div>
        <div className="flex items-center gap-4 justify-center flex-wrap">
          <MiniSchema
            title="Avant (large)"
            headers={['Pays', '1990', '1991', '1992']}
            rows={[
              ['Cameroun', '12', '13', '14'],
              ['France', '55', '57', '58'],
            ]}
          />
          <ArrowRight size={20} strokeWidth={2} className="text-subtle shrink-0" />
          <MiniSchema
            title="Après (long)"
            headers={['date', 'Cameroun', 'France']}
            rows={[
              ['1990', '12', '55'],
              ['1991', '13', '57'],
              ['1992', '14', '58'],
            ]}
          />
        </div>
      </div>

      <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
        <ColumnPicker
          title="Colonnes d'identification"
          hint="Ce qui distingue chaque série (ex. Pays, Nom de l'indicateur)."
          columns={columns}
          selected={idCols}
          onToggle={(n) => toggle(idCols, setIdCols, n)}
        />
        <ColumnPicker
          title="Colonnes de période"
          hint="Les colonnes qui représentent des dates (ex. 1990, 1991…)."
          columns={columns}
          selected={periodCols}
          onToggle={(n) => toggle(periodCols, setPeriodCols, n)}
        />
      </div>

      {error && <Alert tone="danger">{error}</Alert>}

      <div className="flex justify-end">
        <Button loading={loading} onClick={handlePivot}>Basculer en format long</Button>
      </div>

      {pivotResult && (
        <div className="space-y-3">
          <Alert tone="success">
            {pivotResult.n_series} série{pivotResult.n_series > 1 ? 's' : ''} identifiée{pivotResult.n_series > 1 ? 's' : ''} après bascule.
          </Alert>
          <div className="grid grid-cols-1 lg:grid-cols-2 gap-4">
            <div>
              <div className="eyebrow mb-2">Avant</div>
              <DataGrid dense maxHeight={240}
                columns={pivotResult.preview_before.columns.map((c) => ({ key: c.name, label: c.name, type: c.type }))}
                rows={pivotResult.preview_before.rows} />
            </div>
            <div>
              <div className="eyebrow mb-2">Après</div>
              <DataGrid dense maxHeight={240}
                columns={pivotResult.preview_after.columns.map((c) => ({ key: c.name, label: c.name, type: c.type }))}
                rows={pivotResult.preview_after.rows} />
            </div>
          </div>
        </div>
      )}
    </div>
  )
}

function ColumnPicker({ title, hint, columns, selected, onToggle }) {
  return (
    <div className="rounded-token-md border border-border bg-surface p-4">
      <div className="mb-2">
        <div className="text-[13px] font-medium text-fg">{title}</div>
        <p className="text-[12px] text-muted mt-0.5">{hint}</p>
      </div>
      <div className="max-h-44 overflow-auto space-y-1 pr-1">
        {columns.map((c) => (
          <label key={c.name} className="flex items-center gap-2 text-[12.5px] text-fg py-0.5 cursor-pointer">
            <input
              type="checkbox"
              checked={selected.includes(c.name)}
              onChange={() => onToggle(c.name)}
              className="accent-[var(--accent)]"
            />
            <span className="truncate">{c.name}</span>
          </label>
        ))}
      </div>
      <div className="mt-2 text-[11px] text-subtle">{selected.length} sélectionnée{selected.length > 1 ? 's' : ''}</div>
    </div>
  )
}

function MiniSchema({ title, headers, rows }) {
  return (
    <div>
      <div className="text-[11px] text-subtle text-center mb-1.5 font-mono">{title}</div>
      <table className={cn('border-collapse text-[11px] rounded-token overflow-hidden border border-border')}>
        <thead>
          <tr>
            {headers.map((h, i) => (
              <th key={i} className="bg-surface-2 border border-border px-2 py-1 text-muted font-medium">{h}</th>
            ))}
          </tr>
        </thead>
        <tbody>
          {rows.map((r, i) => (
            <tr key={i}>
              {r.map((v, j) => (
                <td key={j} className="border border-border px-2 py-1 text-fg font-mono tabular-nums text-center">{v}</td>
              ))}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  )
}
