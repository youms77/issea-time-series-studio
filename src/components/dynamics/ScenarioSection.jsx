/* =============================================================================
   ISSEA Time Series Studio — ④ Scénarios & simulation (P8 / TS-090)
   -----------------------------------------------------------------------------
   Constructeur de chocs (variable, date future, ampleur en écarts-types ou en
   unités) → « Simuler » → référence vs scénario + table des écarts.

   Les dates proposées sont EXCLUSIVEMENT celles de l'horizon simulé (liste
   fermée, pas un champ libre) : un choc ne peut pas survenir hors de la fenêtre
   de prévision, et le backend le refuserait. Autant rendre l'erreur impossible.

   ÉCART ASSUMÉ à TS-090 : pas de bouton « Ajouter au rapport ». Le prompt
   demande au backend de journaliser CHAQUE scénario simulé au contexte (« repris
   dans le rapport ») — ce qu'il fait. Un bouton d'ajout n'aurait donc rien à
   ajouter : il afficherait une action sans effet. On l'a remplacé par la mention
   explicite de ce qui est déjà vrai (règle d'or n° 4 : ne rien faire croire).
   ========================================================================== */

import { useTranslation } from 'react-i18next'
import { Zap, Play, Plus, Trash2, FileDown } from 'lucide-react'
import { Card, CardBody, CardHeader, Button, Select, Input, Label, Alert, Badge } from '../shared/ui.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import SvgFrame from '../explore/SvgFrame.jsx'
import DataGrid from '../shared/DataGrid.jsx'
import { dynamicsInfo } from '../../content/dynamicsInfo.js'
import { asArray, fmtNum } from '../econometrics/util.js'

export default function ScenarioSection({
  series = [], labels = {}, futureDates = [], h, onHChange,
  shocks, onShocksChange, onRun, result, loading, error,
}) {
  const { t } = useTranslation('dynamics')
  const deviations = asArray(result?.deviations)
  const impacts = asArray(result?.impacts)

  const update = (i, patch) => onShocksChange(shocks.map((s, j) => (j === i ? { ...s, ...patch } : s)))
  const add = () => onShocksChange([...shocks, {
    variable: series[0], date_future: futureDates[Math.min(2, futureDates.length - 1)] || '', size: 1, unit: 'sd',
  }])
  const remove = (i) => onShocksChange(shocks.filter((_, j) => j !== i))

  const valid = shocks.length > 0 &&
    shocks.every((s) => s.variable && s.date_future && Number(s.size) !== 0 && isFinite(Number(s.size)))

  /* En-tête et nom de fichier suivent la langue ; les champs numériques restent
     au format « point décimal, séparateur virgule », lisible par les deux
     tableurs (le CSV de la prévision, lui, a un séparateur par langue). */
  function exportCsv() {
    const lines = deviations.map((d) => [
      d.date, d.variable_label, d.reference, d.scenario, d.ecart, d.ecart_pct,
    ].join(','))
    const blob = new Blob([[t('scenario.csvHeader'), ...lines].join('\n')], { type: 'text/csv;charset=utf-8' })
    const url = URL.createObjectURL(blob)
    const a = document.createElement('a')
    a.href = url; a.download = t('scenario.csvFileName'); a.click()
    URL.revokeObjectURL(url)
  }

  return (
    <Card>
      <CardHeader aside={result && <Badge tone="neutral">{t('scenario.horizonBadge', { h: result.h })}</Badge>}>
        <span className="inline-flex items-center gap-2">
          <Zap size={14} strokeWidth={1.9} className="text-accent" />
          {t('scenario.title')}
          <InfoPopover entry={dynamicsInfo.scenario} />
        </span>
      </CardHeader>

      <CardBody className="space-y-4">
        <div className="grid grid-cols-1 sm:grid-cols-[160px_1fr] gap-3 items-end">
          <div>
            <Label htmlFor="scen-h" hint={t('scenario.horizonHint')}>{t('scenario.horizon')}</Label>
            <Select id="scen-h" value={String(h)} onChange={(e) => onHChange(Number(e.target.value))}>
              {[6, 12, 18, 24, 36].map((x) => <option key={x} value={x}>{x}</option>)}
            </Select>
          </div>
        </div>

        {/* ---- Constructeur de chocs ---- */}
        <div className="space-y-2">
          <h4 className="text-[13px] font-semibold text-fg">{t('scenario.shocksTitle')}</h4>
          {shocks.length === 0 && (
            <p className="text-[12.5px] text-muted">{t('scenario.noShock')}</p>
          )}
          {shocks.map((s, i) => (
            <div key={i} className="grid grid-cols-1 sm:grid-cols-[1fr_1fr_100px_130px_auto] gap-2 items-end
                                    rounded-token border border-border bg-surface-2 p-2.5">
              <div>
                <Label htmlFor={`sh-var-${i}`}>{t('scenario.shockVariable')}</Label>
                <Select id={`sh-var-${i}`} value={s.variable} onChange={(e) => update(i, { variable: e.target.value })}>
                  {series.map((x) => <option key={x} value={x}>{labels[x] || x}</option>)}
                </Select>
              </div>
              <div>
                <Label htmlFor={`sh-date-${i}`}>{t('scenario.shockDate')}</Label>
                <Select id={`sh-date-${i}`} value={s.date_future} onChange={(e) => update(i, { date_future: e.target.value })}>
                  {futureDates.map((d) => <option key={d} value={d}>{d}</option>)}
                </Select>
              </div>
              <div>
                <Label htmlFor={`sh-size-${i}`}>{t('scenario.shockSize')}</Label>
                <Input id={`sh-size-${i}`} type="number" step="0.5" value={s.size}
                       onChange={(e) => update(i, { size: e.target.value })} />
              </div>
              <div>
                <Label htmlFor={`sh-unit-${i}`}>{t('scenario.shockUnit')}</Label>
                <Select id={`sh-unit-${i}`} value={s.unit} onChange={(e) => update(i, { unit: e.target.value })}>
                  <option value="sd">{t('scenario.unitSd')}</option>
                  <option value="units">{t('scenario.unitUnits')}</option>
                </Select>
              </div>
              <Button variant="ghost" size="sm" icon={Trash2} onClick={() => remove(i)}
                      aria-label={t('scenario.removeShockAria', { n: i + 1 })}>
                <span className="sr-only sm:not-sr-only">{t('scenario.remove')}</span>
              </Button>
            </div>
          ))}
          <div className="flex flex-wrap gap-2 pt-1">
            <Button variant="secondary" size="sm" icon={Plus} onClick={add}
                    disabled={futureDates.length === 0}>
              {t('scenario.addShock')}
            </Button>
            <Button icon={Play} loading={loading} onClick={onRun} disabled={!valid}>
              {t('scenario.run')}
            </Button>
          </div>
          {shocks.length > 1 && (
            <p className="text-[11.5px] text-subtle leading-snug">{t('scenario.additiveNote')}</p>
          )}
        </div>

        {error && <Alert tone="danger" title={t('scenario.errorTitle')}>{error}</Alert>}

        <SvgFrame
          svg={result?.svg} loading={loading} height={380}
          message={t('scenario.placeholder')}
        />

        {result && (
          <>
            <Alert tone="info" title={result.shocks_fr}>{result.method_fr}</Alert>

            {impacts.length > 0 && (
              <ul className="space-y-1.5">
                {impacts.map((im, i) => (
                  <li key={i} className="rounded-token bg-surface-2 px-3 py-2 text-[12.5px] text-muted leading-relaxed">
                    {im.reading_fr}
                  </li>
                ))}
              </ul>
            )}

            <div>
              <div className="flex items-center justify-between gap-2 mb-2">
                <h4 className="text-[13px] font-semibold text-fg">{t('scenario.deviationsTitle')}</h4>
                <Button variant="ghost" size="sm" icon={FileDown} onClick={exportCsv}>{t('scenario.exportCsv')}</Button>
              </div>
              <DataGrid
                columns={[
                  { key: 'date', label: t('scenario.colDate'), type: 'date' },
                  { key: 'variable_label', label: t('scenario.colVariable'), type: 'text' },
                  { key: 'reference', label: t('scenario.colReference'), type: 'numeric' },
                  { key: 'scenario', label: t('scenario.colScenario'), type: 'numeric' },
                  { key: 'ecart', label: t('scenario.colGap'), type: 'numeric' },
                  { key: 'ecart_pct', label: t('scenario.colGapPct'), type: 'numeric' },
                ]}
                rows={deviations}
                maxHeight={300}
                dense
              />
              <p className="text-[11.5px] text-subtle leading-snug mt-2">
                {t('scenario.scaleNote', { scale: result.scale_fr })}
              </p>
            </div>
          </>
        )}
      </CardBody>
    </Card>
  )
}
