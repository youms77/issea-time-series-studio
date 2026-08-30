/* =============================================================================
   ISSEA Time Series Studio — Volet ② Transformation (stabilisation de variance)
   -----------------------------------------------------------------------------
   Recommandation PRÉ-REMPLIE (recalculée sur la série complétée), avec
   avertissement si elle diverge de l'exploration. Application log / Box-Cox /
   racine / aucune ; refus propre si l'échelle est incompatible (≤ 0), avec
   proposition de décalage.
   ========================================================================== */

import { useEffect, useRef, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { Sigma, Check, TriangleAlert } from 'lucide-react'
import { useTheme } from '../../context/ThemeContext.jsx'
import { Section, Card, Button, Alert, Badge, Input, Label, cn } from '../shared/ui.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import { useChartDims } from '../shared/ChartFrame.jsx'
import SvgFrame from '../explore/SvgFrame.jsx'
import useExplore from '../explore/useExplore.js'
import PrepareSeriesChips from './PrepareSeriesChips.jsx'
import { prepareInfo } from '../../content/prepareInfo.js'
import { asText } from '../../lib/normalize.js'
import { api } from '../../lib/api.js'

// Codes de méthode figés (ils partent au backend) ; seuls les libellés sont traduits
// (`transform.methods` pour les boutons, `transform.methodsInline` en incise de phrase).
const METHOD_VALUES = ['none', 'log', 'sqrt', 'boxcox']

export default function VoletTransformation({ sid, series, active, onActive, statusByName, onChanged }) {
  const { t } = useTranslation('prepare')
  const { theme } = useTheme()
  const [method, setMethod] = useState('none')
  const [lambda, setLambda] = useState('')
  const [shift, setShift] = useState('')
  const [busy, setBusy] = useState(false)
  const [result, setResult] = useState(null)
  const [refusal, setRefusal] = useState(null)
  const [actionError, setActionError] = useState(null)
  const [dimsBB, setDimsBB] = useState({ width_in: 5, height_in: 3.4 })
  // Le graphique avant/après naît de l'action « Appliquer » : sa largeur doit
  // être connue AVANT l'appel, donc mesurée sur une sonde toujours montée et
  // non sur le cadre du dessin, qui n'existe pas encore. `insetPx` retire le
  // rembourrage de la Card `p-4` qui l'accueillera ; `columns: 2` parce que
  // l'avant et l'après sont désormais DEUX dessins côte à côte, chacun sur la
  // moitié de la rangée.
  const [probeRef, dimsRes] = useChartDims(0.78, { insetPx: 32, columns: 2 })

  const { data, loading, error } = useExplore(
    (theme) => api.prepare.transformSuggest({ sid, series: active, theme, ...dimsBB }),
    [sid, active, dimsBB.width_in]
  )

  // Remise à zéro au changement de SÉRIE — et non à chaque arrivée de `data`.
  // Le diagnostic est aussi redemandé quand la fenêtre change de largeur : keyé
  // sur `data`, ce nettoyage effaçait le panneau « transformation appliquée »
  // dès qu'on redimensionnait, et le choix de méthode de l'utilisateur avec.
  useEffect(() => {
    setResult(null); setRefusal(null); setActionError(null); setShift('')
  }, [active])

  // Pré-remplissage méthode + λ depuis la recommandation : une seule fois par
  // série, sinon un simple redimensionnement écraserait un choix manuel.
  const prefilledFor = useRef(null)
  useEffect(() => {
    if (!data?.recommendation || prefilledFor.current === active) return
    prefilledFor.current = active
    setMethod(data.recommendation.method || 'none')
    setLambda(data.recommendation.lambda != null ? String(Number(data.recommendation.lambda).toFixed(2)) : '')
  }, [data, active])

  // Redessin du graphique déjà affiché quand la fenêtre (ou le thème) change.
  // `replot` : le backend relit l'état stocké et retrace — il n'applique rien
  // et ne journalise rien. Un échec est silencieux : le dessin actuel reste.
  useEffect(() => {
    if (!result) return
    let cancelled = false
    api.prepare.transformApply({ sid, series: active, replot: true, theme, ...dimsRes })
      .then((r) => {
        const before = asText(r?.svg_before)
        const after = asText(r?.svg_after)
        if (!cancelled && before && after) {
          setResult((prev) => (prev ? { ...prev, svg_before: before, svg_after: after } : prev))
        }
      })
      .catch(() => {})
    return () => { cancelled = true }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [dimsRes.width_in, theme])

  async function apply(withShift) {
    setBusy(true); setActionError(null); setRefusal(null)
    try {
      const r = await api.prepare.transformApply({
        sid, series: active, method,
        lambda: method === 'boxcox' && lambda !== '' ? Number(lambda) : undefined,
        shift: withShift != null ? Number(withShift) : (shift !== '' ? Number(shift) : undefined),
        theme, ...dimsRes,
      })
      if (r.ok === false) {
        setRefusal({ message: r.message_fr, proposed_shift: r.proposed_shift })
        return
      }
      setResult(r)
      onChanged?.()
    } catch (e) {
      setActionError(e?.message || t('transform.applyError'))
    } finally {
      setBusy(false)
    }
  }

  const rec = data?.recommendation
  const changed = data?.changed_since_exploration

  return (
    <Section
      eyebrow={t('transform.eyebrow')} title={t('transform.title')}
      subtitle={t('transform.subtitle')}
    >
      <PrepareSeriesChips series={series} active={active} onChange={onActive} statusByName={statusByName} />

      {error && <Alert tone="danger" title={t('transform.diagnosticFailed')}>{error}</Alert>}
      {actionError && <div className="mb-4"><Alert tone="danger" title={t('transform.applyFailed')}>{actionError}</Alert></div>}

      <div className="grid lg:grid-cols-2 gap-5">
        {/* Recommandation pré-remplie */}
        <Card className="p-5">
          <div className="flex items-center gap-2 mb-3">
            <span className="eyebrow">{t('transform.recommendation')}</span>
            <InfoPopover entry={prepareInfo.transform_reapply} />
          </div>
          {loading || !rec ? (
            <div className="skeleton rounded-token h-24" />
          ) : (
            <>
              <div className="flex items-center gap-3 mb-3">
                <Badge tone={rec.method === 'none' ? 'neutral' : 'accent'}>{rec.method_fr}</Badge>
                {rec.method === 'boxcox' && rec.lambda != null && (
                  <span className="font-mono tabular-nums text-[13px] text-muted">λ = {Number(rec.lambda).toFixed(2)}</span>
                )}
              </div>
              <p className="text-[13px] text-fg leading-relaxed">{rec.justification_fr}</p>
              {typeof data.exploration_method === 'string' && data.exploration_method && (
                <p className="mt-3 text-[12px] text-subtle border-t border-border pt-3">
                  {t('transform.recommendedAtExploration')} <span className="text-muted font-medium">{METHOD_VALUES.includes(data.exploration_method) ? t('transform.methodsInline.' + data.exploration_method) : data.exploration_method}</span>.
                </p>
              )}
              {changed && (
                <div className="mt-3">
                  <Alert tone="warning" title={t('transform.changedTitle')}>{data.warning_fr}</Alert>
                </div>
              )}
            </>
          )}
        </Card>

        {/* Diagnostic graphique (Buys-Ballot) */}
        <Card className="p-4">
          <h3 className="text-[14px] font-semibold text-fg mb-3">{t('transform.dispersionVsLevel')}</h3>
          <SvgFrame
            svg={data?.buys_ballot?.available ? data.buys_ballot.svg : null}
            loading={loading} height={200} emptyIcon={Sigma} name="buys_ballot"
            onDims={setDimsBB} aspect={0.68}
            message={data?.buys_ballot && !data.buys_ballot.available ? data.buys_ballot.message_fr : null}
          />
        </Card>
      </div>

      {/* Choix + application */}
      <Card className="p-5 mt-5">
        <span className="eyebrow">{t('transform.applyEyebrow')}</span>
        <div className="mt-3 flex flex-wrap items-end gap-3">
          <div className="flex flex-wrap gap-1.5">
            {METHOD_VALUES.map((v) => (
              <button key={v} type="button" onClick={() => setMethod(v)} aria-pressed={method === v}
                className={cn('px-3 py-1.5 rounded-token text-[12.5px] font-medium border transition-colors duration-token',
                  method === v ? 'border-[var(--accent)] text-accent bg-accent-weak' : 'border-border text-muted hover:text-fg hover:bg-surface-2')}>
                {t('transform.methods.' + v)}
              </button>
            ))}
          </div>
          {method === 'boxcox' && (
            <div className="w-24">
              <Label htmlFor="lambda">λ</Label>
              <Input id="lambda" value={lambda} onChange={(e) => setLambda(e.target.value)} placeholder="0.30" className="font-mono" />
            </div>
          )}
          <Button icon={Check} loading={busy} onClick={() => apply()}>{t('transform.applyButton')}</Button>
        </div>

        {refusal && (
          <div className="mt-4">
            <Alert tone="warning" title={t('transform.scaleRefused')}>
              {refusal.message}
              {refusal.proposed_shift != null && (
                <div className="mt-2">
                  <Button size="sm" variant="secondary" icon={TriangleAlert} loading={busy}
                    onClick={() => apply(refusal.proposed_shift)}>
                    {t('transform.applyWithShift', { value: Number(refusal.proposed_shift).toPrecision(4) })}
                  </Button>
                </div>
              )}
            </Alert>
          </div>
        )}
      </Card>

      {/* Sonde de largeur : mesure la place du futur graphique avant l'appel. */}
      <div ref={probeRef} aria-hidden className="h-0" />

      {result && (
        <Card className="p-4 mt-5">
          <div className="flex items-center gap-2 mb-2 text-[13px] text-[var(--success)]">
            <Check size={16} strokeWidth={2} /> {t('transform.applied', { label: asText(result.label_fr) })}
          </div>
          {/* Avant / après CÔTE À CÔTE : empilés, les deux courbes se partageaient
              la hauteur et l'effet de la transformation devenait indéchiffrable.
              Sur mobile, la grille retombe naturellement en une colonne. */}
          <div className="grid gap-5 lg:grid-cols-2">
            <SvgFrame svg={result.svg_before} height={240} name="transformation_avant" aspect={0.78} />
            <SvgFrame svg={result.svg_after} height={240} name="transformation_apres" aspect={0.78} />
          </div>
        </Card>
      )}
    </Section>
  )
}
