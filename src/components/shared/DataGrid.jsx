/* =============================================================================
   ISSEA Time Series Studio — DataGrid (grille de données)
   -----------------------------------------------------------------------------
   Grille TanStack Table : tri au clic sur l'en-tête, colonnes typées (les
   valeurs numériques passent en JetBrains Mono tabular-nums, alignées à
   droite, par cohérence avec le reste de l'app). Scroll horizontal/vertical
   interne — jamais le body de page (fichiers larges, ex. format Banque
   mondiale avec des dizaines de colonnes de périodes).

   Props :
     - columns   : [{ key, label?, type? }]  (type: "numeric" | "date" | "text")
     - rows      : [{ [key]: value }]
     - maxHeight : hauteur max de la zone de défilement (px, défaut 360)
     - dense     : cellules plus compactes (aperçus avant/après)
     - empty     : message affiché quand rows est vide
   ========================================================================== */

import { useMemo, useState } from 'react'
import { useTranslation } from 'react-i18next'
import {
  useReactTable,
  getCoreRowModel,
  getSortedRowModel,
  flexRender,
} from '@tanstack/react-table'
import { ArrowUp, ArrowDown, ChevronsUpDown } from 'lucide-react'
import { cn } from './ui.jsx'
import i18n from '../../i18n/index.js'

export default function DataGrid({ columns = [], rows = [], maxHeight = 360, dense = false, empty }) {
  const { t } = useTranslation('common')
  const [sorting, setSorting] = useState([])

  const colDefs = useMemo(
    () =>
      columns.map((c) => ({
        // accessorFn (pas accessorKey) : les noms de séries réels contiennent
        // souvent des points (ex. codes Banque mondiale "NE.CON.PRVT.KD"), que
        // TanStack interpréterait sinon comme un chemin imbriqué (row.NE.CON…)
        // et résoudrait à `undefined`.
        id: c.key,
        accessorFn: (row) => row[c.key],
        header: c.label ?? c.key,
        meta: { type: c.type },
        cell: (info) => formatCell(info.getValue(), c.type),
      })),
    [columns],
  )

  const table = useReactTable({
    data: rows,
    columns: colDefs,
    state: { sorting },
    onSortingChange: setSorting,
    getCoreRowModel: getCoreRowModel(),
    getSortedRowModel: getSortedRowModel(),
  })

  if (rows.length === 0) {
    return (
      <div className="rounded-token border border-dashed border-border bg-surface-2 py-8 text-center text-[13px] text-muted">
        {empty ?? t('table.noData')}
      </div>
    )
  }

  const cellPad = dense ? 'px-2.5 py-1.5' : 'px-3 py-2'

  return (
    <div className="rounded-token border border-border bg-surface overflow-hidden">
      <div className="overflow-auto" style={{ maxHeight }}>
        <table className="w-full border-collapse text-[12.5px]">
          <thead className="sticky top-0 z-10 bg-surface-2">
            {table.getHeaderGroups().map((hg) => (
              <tr key={hg.id}>
                {hg.headers.map((header) => {
                  const numeric = header.column.columnDef.meta?.type === 'numeric'
                  const sortDir = header.column.getIsSorted()
                  return (
                    <th
                      key={header.id}
                      scope="col"
                      className={cn(
                        'border-b border-border font-medium text-muted select-none whitespace-nowrap',
                        cellPad,
                        numeric ? 'text-right' : 'text-left',
                      )}
                    >
                      <button
                        type="button"
                        onClick={header.column.getToggleSortingHandler()}
                        className={cn(
                          'inline-flex items-center gap-1 hover:text-fg transition-colors duration-token',
                          numeric && 'flex-row-reverse',
                        )}
                      >
                        <span>{flexRender(header.column.columnDef.header, header.getContext())}</span>
                        {sortDir === 'asc' && <ArrowUp size={11} strokeWidth={2} />}
                        {sortDir === 'desc' && <ArrowDown size={11} strokeWidth={2} />}
                        {!sortDir && <ChevronsUpDown size={11} strokeWidth={2} className="text-subtle" />}
                      </button>
                    </th>
                  )
                })}
              </tr>
            ))}
          </thead>
          <tbody>
            {table.getRowModel().rows.map((row) => (
              <tr key={row.id} className="hover:bg-surface-2 transition-colors duration-token">
                {row.getVisibleCells().map((cell) => {
                  const numeric = cell.column.columnDef.meta?.type === 'numeric'
                  return (
                    <td
                      key={cell.id}
                      className={cn(
                        'border-b border-border text-fg whitespace-nowrap',
                        cellPad,
                        numeric ? 'text-right font-mono tabular-nums' : 'text-left',
                      )}
                    >
                      {flexRender(cell.column.columnDef.cell, cell.getContext())}
                    </td>
                  )
                })}
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </div>
  )
}

function formatCell(value, type) {
  if (value === null || value === undefined || value === '') return <span className="text-subtle">—</span>
  if (type === 'numeric' && typeof value === 'number') {
    const locale = i18n.language === 'en' ? 'en-US' : 'fr-FR'
    return value.toLocaleString(locale, { maximumFractionDigits: 4 })
  }
  return String(value)
}
