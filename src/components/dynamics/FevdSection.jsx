/* =============================================================================
   ISSEA Time Series Studio — ② Décomposition de la variance (P8 / TS-090)
   -----------------------------------------------------------------------------
   Graphique en aires empilées + table + lecture française automatique de la
   ligne à l'horizon maximal, posée SOUS le graphique (UX §6 : graphique →
   statistiques → lecture en français).

   L'ordre de Cholesky n'est pas éditable ici : c'est le MÊME que celui du volet
   ① (une seule hypothèse d'identification par page, sinon deux volets
   raconteraient deux systèmes différents). Il est rappelé, avec un renvoi.
   ========================================================================== */

import { useTranslation } from 'react-i18next'
import { Layers, Play } from 'lucide-react'
import { Card, CardBody, CardHeader, Button, Select, Label, Alert, Badge } from '../shared/ui.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import SvgFrame from '../explore/SvgFrame.jsx'
import DataGrid from '../shared/DataGrid.jsx'
import { dynamicsInfo } from '../../content/dynamicsInfo.js'
import { asArray } from '../econometrics/util.js'

export default function FevdSection({ nAhead, onNAheadChange, onRun, result, loading, error, orderFr }) {
  const { t } = useTranslation('dynamics')
  const rows = asArray(result?.rows)
  const readings = asArray(result?.readings)

  /* Table : une ligne par (variable expliquée, horizon), une colonne par source
     de choc — la forme sous laquelle une FEVD se lit et se recopie dans un
     rapport. */
  const impulses = [...new Set(rows.map((r) => r.impulse_label))]
  const keys = [...new Set(rows.map((r) => `${r.response_label}|${r.horizon}`))]
  const tableRows = keys.map((k) => {
    const [resp, h] = k.split('|')
    const row = { variable: resp, horizon: Number(h) }
    impulses.forEach((imp) => {
      const cell = rows.find((r) => r.response_label === resp && String(r.horizon) === h && r.impulse_label === imp)
      row[imp] = cell ? Math.round(cell.share * 1000) / 10 : null
    })
    return row
  })
  const columns = [
    { key: 'variable', label: t('fevd.colVariance'), type: 'text' },
    { key: 'horizon', label: t('fevd.colHorizon'), type: 'numeric' },
    ...impulses.map((imp) => ({ key: imp, label: t('fevd.colShocks', { name: imp }), type: 'numeric' })),
  ]

  return (
    <Card>
      <CardHeader aside={result && <Badge tone="neutral">{t('fevd.orthogonalized')}</Badge>}>
        <span className="inline-flex items-center gap-2">
          <Layers size={14} strokeWidth={1.9} className="text-accent" />
          {t('fevd.title')}
          <InfoPopover entry={dynamicsInfo.fevd} />
        </span>
      </CardHeader>

      <CardBody className="space-y-4">
        <div className="grid grid-cols-1 sm:grid-cols-[160px_1fr] gap-3 items-end">
          <div>
            <Label htmlFor="fevd-h" hint={t('fevd.horizonHint')}>{t('fevd.horizon')}</Label>
            <Select id="fevd-h" value={String(nAhead)} onChange={(e) => onNAheadChange(Number(e.target.value))}>
              {[6, 12, 18, 24, 36, 48].map((h) => <option key={h} value={h}>{h}</option>)}
            </Select>
          </div>
          <div>
            <Button icon={Play} loading={loading} onClick={onRun}>{t('fevd.run')}</Button>
          </div>
        </div>

        {error && <Alert tone="danger" title={t('fevd.errorTitle')}>{error}</Alert>}

        <SvgFrame
          svg={result?.svg} loading={loading} height={320}
          message={t('fevd.placeholder')}
        />

        {/* Lecture FR automatique, sous le graphique */}
        {readings.length > 0 && (
          <ul className="space-y-1.5">
            {readings.map((r, i) => (
              <li key={i} className="rounded-token bg-surface-2 px-3 py-2 text-[12.5px] text-muted leading-relaxed">
                {r.reading_fr}
              </li>
            ))}
          </ul>
        )}

        {result?.identification_fr && (
          <p className="text-[11.5px] text-subtle leading-snug">
            {result.identification_fr} {t('fevd.orderNote')}
          </p>
        )}

        {tableRows.length > 0 && (
          <div>
            <h4 className="text-[13px] font-semibold text-fg mb-2">{t('fevd.tableTitle')}</h4>
            <DataGrid columns={columns} rows={tableRows} maxHeight={280} dense />
          </div>
        )}
      </CardBody>
    </Card>
  )
}
