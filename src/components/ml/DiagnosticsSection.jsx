/* =============================================================================
   ISSEA Time Series Studio — Diagnostics de la validation glissante (P6 / TS-070)
   -----------------------------------------------------------------------------
   ACF des erreurs à un pas, erreurs par origine (dégradation dans le temps ?),
   prédit vs observé. Un avertissement n'empêche jamais de continuer.
   ========================================================================== */

import { useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { ShieldCheck } from 'lucide-react'
import { Card, CardHeader, CardBody, Button, Alert } from '../shared/ui.jsx'
import TestCard from '../shared/TestCard.jsx'
import SvgFrame from '../explore/SvgFrame.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import { useChartDims } from '../shared/ChartFrame.jsx'
import { mlInfo } from '../../content/mlInfo.js'
import { api } from '../../lib/api.js'
import { asArray } from './util.js'

export default function DiagnosticsSection({ sid, runId, theme }) {
  const { t } = useTranslation('ml')
  const [status, setStatus] = useState('idle') // idle | loading | done
  const [data, setData] = useState(null)
  const [error, setError] = useState(null)
  // Les graphiques naissent du bouton « Calculer les diagnostics » : la sonde
  // (voir plus bas) mesure une colonne de la grille où ils apparaîtront.
  const [probeRef, dims] = useChartDims(0.42)

  // Redessin au redimensionnement / changement de thème. `replot` ne renvoie
  // que les graphiques et ne journalise rien.
  useEffect(() => {
    if (status !== 'done') return
    let cancelled = false
    api.ml.diagnostics({ sid, run_id: runId, replot: true, theme, ...dims })
      .then((r) => {
        if (cancelled || !r?.svgs) return
        setData((prev) => (prev ? { ...prev, svgs: r.svgs } : prev))
      })
      .catch(() => {})
    return () => { cancelled = true }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [dims.width_in, theme])

  async function verify() {
    setStatus('loading'); setError(null)
    try {
      const r = await api.ml.diagnostics({ sid, run_id: runId, theme, ...dims })
      setData(r); setStatus('done')
    } catch (e) {
      setError(e?.message || t('diagnostics.errorFallback'))
      setStatus('idle')
    }
  }

  const tests = asArray(data?.tests)
  const svgs = data?.svgs || {}

  return (
    <Card>
      <CardHeader aside={<InfoPopover entry={mlInfo.cv_diagnostics} />}>{t('diagnostics.title')}</CardHeader>
      <CardBody className="space-y-4">
        {/* Sonde de mesure : même grille que les graphiques à venir, donc même
            largeur de colonne — mais toujours montée et de hauteur nulle. Elle
            est PREMIÈRE de la pile `space-y-4` à dessein : un enfant suivant
            recevrait la marge de l'espacement vertical et creuserait un vide de
            16 px là où elle ne doit rien occuper. */}
        <div className="grid grid-cols-1 lg:grid-cols-2 gap-5" aria-hidden="true">
          <div ref={probeRef} className="h-0" />
        </div>

        {status !== 'done' && (
          <div className="flex items-center justify-between gap-4 flex-wrap">
            <p className="text-[13px] text-muted leading-relaxed max-w-xl">{t('diagnostics.intro')}</p>
            <Button icon={ShieldCheck} variant="secondary" loading={status === 'loading'} onClick={verify}>
              {t('diagnostics.compute')}
            </Button>
          </div>
        )}
        {error && <p className="text-[12.5px] text-[var(--danger)]">{error}</p>}

        {status === 'done' && data && (
          <>
            {data.degradation && (
              <Alert tone="warning" title={t('diagnostics.degradationTitle')}>{data.degradation_fr}</Alert>
            )}
            {!data.degradation && <Alert tone="success">{data.degradation_fr}</Alert>}

            {tests.length > 0 && (
              <div className="grid grid-cols-1 lg:grid-cols-2 gap-4">
                {tests.map((tst) => (
                  <TestCard key={tst.id} testId={tst.id} name={tst.label_fr} h0={tst.h0_fr} h1={tst.h1_fr}
                    stats={asArray(tst.stats)} pValue={tst.p_value == null || !isFinite(tst.p_value) ? null : tst.p_value}
                    reject={tst.reject} verdict={tst.message_fr} />
                ))}
              </div>
            )}

            {(svgs.resid_acf || svgs.errors_by_origin || svgs.pred_vs_observed) && (
              <div className="grid grid-cols-1 lg:grid-cols-2 gap-5 pt-1">
                {svgs.resid_acf && (
                  <figure><figcaption className="text-[12px] text-muted mb-1.5">{t('diagnostics.residAcf')}</figcaption>
                    <SvgFrame svg={svgs.resid_acf} height={220} /></figure>)}
                {svgs.errors_by_origin && (
                  <figure><figcaption className="text-[12px] text-muted mb-1.5">{t('diagnostics.errorsByOrigin')}</figcaption>
                    <SvgFrame svg={svgs.errors_by_origin} height={220} /></figure>)}
                {svgs.pred_vs_observed && (
                  <figure><figcaption className="text-[12px] text-muted mb-1.5">{t('diagnostics.predVsObserved')}</figcaption>
                    <SvgFrame svg={svgs.pred_vs_observed} height={220} /></figure>)}
                {!svgs.resid_acf && (
                  <p className="text-[12px] text-subtle self-center">{t('diagnostics.acfSkipped')}</p>
                )}
              </div>
            )}
          </>
        )}
      </CardBody>
    </Card>
  )
}
