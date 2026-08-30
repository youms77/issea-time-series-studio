/* =============================================================================
   ISSEA Time Series Studio — Volet ③ Points atypiques (Chen-Liu)
   -----------------------------------------------------------------------------
   Détection conjointe ARIMA + effets (AO/LS/TC[/IO]) sur la série transformée.
   Un changement de niveau (LS) est proposé comme candidat de rupture au volet ⑤.
   Traiter (remplacer / winsoriser / conserver + indicatrice) résout le volet.
   ========================================================================== */

import { useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { ScanSearch, AlertTriangle, Check, Scissors, Ban } from 'lucide-react'
import { useTheme } from '../../context/ThemeContext.jsx'
import { Section, Card, Button, Alert, Badge, Select, Label, cn } from '../shared/ui.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import { useChartDims } from '../shared/ChartFrame.jsx'
import SvgFrame from '../explore/SvgFrame.jsx'
import PrepareSeriesChips from './PrepareSeriesChips.jsx'
import { prepareInfo } from '../../content/prepareInfo.js'
import { asText } from '../../lib/normalize.js'
import { api } from '../../lib/api.js'

// Codes de traitement figés (ils partent au backend) ; seul le libellé est traduit.
const TREATMENT_VALUES = ['replace_adjusted', 'replace_interpolated', 'winsorize', 'keep_indicator']

function fmtP(x) {
  if (x == null || !isFinite(x)) return '—'
  return Number(x).toFixed(2)
}

export default function VoletAtypiques({ sid, series, active, onActive, statusByName, onChanged }) {
  const { t } = useTranslation('prepare')
  const { theme } = useTheme()
  const [detecting, setDetecting] = useState(false)
  const [detect, setDetect] = useState(null)
  const [error, setError] = useState(null)
  const [selected, setSelected] = useState({})
  const [treatment, setTreatment] = useState('replace_adjusted')
  const [treating, setTreating] = useState(false)
  const [treated, setTreated] = useState(null)
  // Échec de la détection : distinct d'une erreur de saisie, il porte sa propre
  // issue (poursuivre sans traiter) au lieu d'un simple message rouge.
  const [failure, setFailure] = useState(null)
  // Le graphique naît de l'action « Détecter » : sa largeur doit donc être
  // connue AVANT l'appel. La sonde (toujours montée, cf. rendu) mesure la
  // colonne ; `insetPx` retire le rembourrage de la Card `p-4` qui accueillera
  // le dessin. Sans cela le SVG arrivait à 8 pouces et laissait un vide à
  // droite — c'est exactement pourquoi le graphique d'APRÈS traitement, lui,
  // occupait toute la largeur : il partait avec la mesure enfin disponible.
  const [probeRef, dims] = useChartDims(0.45, { insetPx: 32 })

  useEffect(() => {
    setDetect(null); setError(null); setSelected({}); setTreated(null); setFailure(null)
  }, [active])

  // Redessin quand la fenêtre (ou le thème) change. On retrace CELUI des deux
  // graphiques qui est à l'écran : le traité s'il existe, la détection sinon.
  // `replot` ne relance ni tso() ni le traitement — il relit le cache.
  useEffect(() => {
    if (!detect) return
    let cancelled = false
    const showsTreated = Boolean(treated)
    const call = showsTreated
      ? api.prepare.outliersTreat({ sid, series: active, replot: true, theme, ...dims })
      : api.prepare.outliersDetect({ sid, series: active, replot: true, theme, ...dims })
    call
      .then((r) => {
        const svg = asText(r?.svg)
        if (cancelled || !svg) return
        const merge = (prev) => (prev ? { ...prev, svg } : prev)
        if (showsTreated) setTreated(merge)
        else setDetect(merge)
      })
      .catch(() => {})
    return () => { cancelled = true }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [dims.width_in, theme])

  async function runDetect() {
    setDetecting(true); setError(null); setTreated(null); setFailure(null)
    try {
      const r = await api.prepare.outliersDetect({ sid, series: active, theme, ...dims })
      if (r.available === false) { setError(r.message_fr); return }
      // Échec de la DÉTECTION, pas erreur de l'utilisateur : le volet doit rester
      // franchissable par une décision assumée, sans quoi la préparation ne peut
      // plus jamais être terminée sur cette série.
      if (r.ok === false) { setFailure(r); onChanged?.(); return }
      setDetect(r)
      setSelected(Object.fromEntries((r.outliers || []).map((o) => [o.ind, true])))
      onChanged?.() // statut 'clean' si aucun atypique
    } catch (e) {
      setError(e?.message || t('outliers.detectError'))
    } finally {
      setDetecting(false)
    }
  }

  async function treat() {
    const ids = Object.entries(selected).filter(([, v]) => v).map(([k]) => Number(k))
    if (ids.length === 0) return
    setTreating(true); setError(null)
    try {
      const r = await api.prepare.outliersTreat({ sid, series: active, action: treatment, ids, theme, ...dims })
      setTreated(r)
      onChanged?.()
    } catch (e) {
      setError(e?.message || t('outliers.treatError'))
    } finally {
      setTreating(false)
    }
  }

  /* Décision assumée de ne rien traiter. Elle n'exige aucune sélection : c'est
     l'issue quand la détection n'a pas abouti, et un choix légitime quand les
     points détectés sont jugés authentiques. */
  async function decideNone() {
    setTreating(true); setError(null)
    try {
      const r = await api.prepare.outliersTreat({ sid, series: active, action: 'aucune_action' })
      setTreated(r)
      onChanged?.()
    } catch (e) {
      setError(e?.message || t('outliers.decisionError'))
    } finally {
      setTreating(false)
    }
  }

  const outliers = detect?.outliers || []

  return (
    <Section
      eyebrow={t('outliers.eyebrow')} title={t('outliers.title')}
      subtitle={t('outliers.subtitle')}
    >
      <PrepareSeriesChips series={series} active={active} onChange={onActive} statusByName={statusByName} />

      {error && <div className="mb-4"><Alert tone="danger" title={t('outliers.errorTitle')}>{error}</Alert></div>}

      <div className="flex items-center gap-2 mb-4">
        <Button icon={ScanSearch} loading={detecting} onClick={runDetect}>
          {t('outliers.detectButton')}
        </Button>
        <InfoPopover entry={prepareInfo.outliers_chenliu} />
        {detecting && <span className="text-[12px] text-subtle">{t('outliers.detecting')}</span>}
      </div>

      {/* La détection n'a pas abouti : on dit pourquoi, et on offre la seule
          issue honnête plutôt que de bloquer l'étape indéfiniment. */}
      {failure && !treated && (
        <div className="mb-4">
          <Alert tone="warning" title={t('outliers.failureTitle')}>
            <p className="leading-relaxed">{asText(failure.message_fr)}</p>
            <p className="mt-2 leading-relaxed">{asText(failure.recovery_fr)}</p>
            <div className="mt-3">
              <Button size="sm" variant="secondary" icon={Ban} loading={treating} onClick={decideNone}>
                {t('outliers.continueWithout')}
              </Button>
            </div>
          </Alert>
        </div>
      )}
      {failure && treated && (
        <div className="mb-4">
          <Alert tone="info" title={t('outliers.decisionSaved')}>{asText(treated.verdict_fr)}</Alert>
        </div>
      )}

      {/* Sonde de largeur : sans hauteur ni contenu, elle sert uniquement à
          connaître la place disponible avant de lancer la détection. */}
      <div ref={probeRef} aria-hidden className="h-0" />

      {detect && (
        <>
          <Card className="p-4">
            <div className="flex items-center justify-between gap-2 mb-3">
              <h3 className="text-[14px] font-semibold text-fg">
                {t('outliers.countTitle', { count: detect.n })}{typeof detect.arima_order_fr === 'string' ? ` · ${detect.arima_order_fr}` : ''}
              </h3>
            </div>
            <SvgFrame svg={treated?.svg || detect.svg} height={240} emptyIcon={AlertTriangle}
                       name="points_atypiques" aspect={0.45} />
            <p className="mt-2 text-[13px] text-fg leading-relaxed">{treated ? treated.verdict_fr : detect.verdict_fr}</p>
          </Card>

          {detect.n_ls > 0 && (
            <div className="mt-4">
              <Alert tone="info" title={t('outliers.levelShiftTitle')}>
                <span className="inline-flex items-center gap-1.5"><Scissors size={13} strokeWidth={1.9} /> {detect.ls_bridge_fr}</span>
              </Alert>
            </div>
          )}

          {/* Liste + traitement */}
          {outliers.length > 0 && !treated && (
            <Card className="p-5 mt-4">
              <span className="eyebrow">{t('outliers.treatEyebrow')}</span>
              <ul className="mt-3 divide-y divide-border">
                {outliers.map((o) => (
                  <li key={o.ind} className="flex items-center gap-3 py-2">
                    <input type="checkbox" checked={!!selected[o.ind]}
                      onChange={(e) => setSelected((s) => ({ ...s, [o.ind]: e.target.checked }))}
                      className="accent-[var(--accent)]" />
                    <span className="font-mono text-[12px] text-fg w-24">{o.date}</span>
                    <Badge tone={o.type === 'LS' ? 'danger' : 'warning'}>{o.type_fr}</Badge>
                    <span className="text-[12px] text-muted ml-auto font-mono tabular-nums">
                      {t('outliers.magnitudeShort')} {Number(o.magnitude).toPrecision(3)} · |t| {fmtP(o.t_stat)}
                    </span>
                  </li>
                ))}
              </ul>
              <div className="mt-4 grid sm:grid-cols-[1fr_auto] gap-3 sm:items-end">
                <div>
                  <Label htmlFor="treatment">{t('outliers.treatmentLabel')}</Label>
                  <Select id="treatment" value={treatment} onChange={(e) => setTreatment(e.target.value)}>
                    {TREATMENT_VALUES.map((v) => <option key={v} value={v}>{t('outliers.treatments.' + v)}</option>)}
                  </Select>
                </div>
                <div className="flex items-center gap-2">
                  <Button icon={Check} loading={treating} onClick={treat}>{t('outliers.treatChecked')}</Button>
                  {/* Ne rien traiter est une décision, pas une absence de
                      décision : elle résout le volet et se lit dans le rapport. */}
                  <Button variant="ghost" size="sm" icon={Ban} loading={treating} onClick={decideNone}>
                    {t('outliers.treatNone')}
                  </Button>
                </div>
              </div>
            </Card>
          )}

          {detect.n === 0 && (
            <div className="mt-4 flex items-center gap-2 text-[13px] text-[var(--success)]">
              <Check size={16} strokeWidth={2} /> {t('outliers.noneFound')}
            </div>
          )}
          {treated && (
            <div className="mt-4 flex items-center gap-2 text-[13px] text-[var(--success)]">
              <Check size={16} strokeWidth={2} /> {t('outliers.treatedResolved', { count: treated.n_treated })}
            </div>
          )}
        </>
      )}
    </Section>
  )
}
