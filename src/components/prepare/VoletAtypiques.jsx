/* =============================================================================
   ISSEA Time Series Studio — Volet ③ Points atypiques (Chen-Liu)
   -----------------------------------------------------------------------------
   Détection conjointe ARIMA + effets (AO/LS/TC[/IO]) sur la série transformée.
   Un changement de niveau (LS) est proposé comme candidat de rupture au volet ⑤.
   Traiter (remplacer / winsoriser / conserver + indicatrice) résout le volet.
   ========================================================================== */

import { useEffect, useState } from 'react'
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

const TREATMENTS = [
  { value: 'replace_adjusted', label: 'Remplacer par la valeur ajustée du modèle (recommandé)' },
  { value: 'replace_interpolated', label: 'Remplacer par interpolation linéaire' },
  { value: 'winsorize', label: 'Winsoriser (ramener aux 5e/95e centiles)' },
  { value: 'keep_indicator', label: 'Conserver, avec une indicatrice pour les modèles' },
]

function fmtP(t) {
  if (t == null || !isFinite(t)) return '—'
  return Number(t).toFixed(2)
}

export default function VoletAtypiques({ sid, series, active, onActive, statusByName, onChanged }) {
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
      setError(e?.message || 'La détection a échoué.')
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
      setError(e?.message || 'Le traitement a échoué.')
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
      setError(e?.message || "La décision n'a pas pu être enregistrée.")
    } finally {
      setTreating(false)
    }
  }

  const outliers = detect?.outliers || []

  return (
    <Section
      eyebrow="Volet" title="Points atypiques"
      subtitle="La méthode de Chen & Liu estime en même temps un modèle ARIMA et les effets atypiques : un point est jugé anormal par rapport à ce que la dynamique de la série laissait prévoir, et classé par type."
    >
      <PrepareSeriesChips series={series} active={active} onChange={onActive} statusByName={statusByName} />

      {error && <div className="mb-4"><Alert tone="danger" title="Détection / traitement">{error}</Alert></div>}

      <div className="flex items-center gap-2 mb-4">
        <Button icon={ScanSearch} loading={detecting} onClick={runDetect}>
          Détecter les atypiques (méthode Chen-Liu)
        </Button>
        <InfoPopover entry={prepareInfo.outliers_chenliu} />
        {detecting && <span className="text-[12px] text-subtle">estimation ARIMA en cours, quelques secondes…</span>}
      </div>

      {/* La détection n'a pas abouti : on dit pourquoi, et on offre la seule
          issue honnête plutôt que de bloquer l'étape indéfiniment. */}
      {failure && !treated && (
        <div className="mb-4">
          <Alert tone="warning" title="La détection n'a pas abouti sur cette série">
            <p className="leading-relaxed">{asText(failure.message_fr)}</p>
            <p className="mt-2 leading-relaxed">{asText(failure.recovery_fr)}</p>
            <div className="mt-3">
              <Button size="sm" variant="secondary" icon={Ban} loading={treating} onClick={decideNone}>
                Poursuivre sans traiter d'atypique
              </Button>
            </div>
          </Alert>
        </div>
      )}
      {failure && treated && (
        <div className="mb-4">
          <Alert tone="info" title="Décision enregistrée">{asText(treated.verdict_fr)}</Alert>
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
                {detect.n} point(s) atypique(s){typeof detect.arima_order_fr === 'string' ? ` · ${detect.arima_order_fr}` : ''}
              </h3>
            </div>
            <SvgFrame svg={treated?.svg || detect.svg} height={240} emptyIcon={AlertTriangle}
                       name="points_atypiques" aspect={0.45} />
            <p className="mt-2 text-[13px] text-fg leading-relaxed">{treated ? treated.verdict_fr : detect.verdict_fr}</p>
          </Card>

          {detect.n_ls > 0 && (
            <div className="mt-4">
              <Alert tone="info" title="Changement de niveau détecté">
                <span className="inline-flex items-center gap-1.5"><Scissors size={13} strokeWidth={1.9} /> {detect.ls_bridge_fr}</span>
              </Alert>
            </div>
          )}

          {/* Liste + traitement */}
          {outliers.length > 0 && !treated && (
            <Card className="p-5 mt-4">
              <span className="eyebrow">Traiter</span>
              <ul className="mt-3 divide-y divide-border">
                {outliers.map((o) => (
                  <li key={o.ind} className="flex items-center gap-3 py-2">
                    <input type="checkbox" checked={!!selected[o.ind]}
                      onChange={(e) => setSelected((s) => ({ ...s, [o.ind]: e.target.checked }))}
                      className="accent-[var(--accent)]" />
                    <span className="font-mono text-[12px] text-fg w-24">{o.date}</span>
                    <Badge tone={o.type === 'LS' ? 'danger' : 'warning'}>{o.type_fr}</Badge>
                    <span className="text-[12px] text-muted ml-auto font-mono tabular-nums">
                      ampl. {Number(o.magnitude).toPrecision(3)} · |t| {fmtP(o.t_stat)}
                    </span>
                  </li>
                ))}
              </ul>
              <div className="mt-4 grid sm:grid-cols-[1fr_auto] gap-3 sm:items-end">
                <div>
                  <Label htmlFor="treatment">Traitement</Label>
                  <Select id="treatment" value={treatment} onChange={(e) => setTreatment(e.target.value)}>
                    {TREATMENTS.map((t) => <option key={t.value} value={t.value}>{t.label}</option>)}
                  </Select>
                </div>
                <div className="flex items-center gap-2">
                  <Button icon={Check} loading={treating} onClick={treat}>Traiter les points cochés</Button>
                  {/* Ne rien traiter est une décision, pas une absence de
                      décision : elle résout le volet et se lit dans le rapport. */}
                  <Button variant="ghost" size="sm" icon={Ban} loading={treating} onClick={decideNone}>
                    N'en traiter aucun
                  </Button>
                </div>
              </div>
            </Card>
          )}

          {detect.n === 0 && (
            <div className="mt-4 flex items-center gap-2 text-[13px] text-[var(--success)]">
              <Check size={16} strokeWidth={2} /> Aucun point atypique : ce volet est résolu.
            </div>
          )}
          {treated && (
            <div className="mt-4 flex items-center gap-2 text-[13px] text-[var(--success)]">
              <Check size={16} strokeWidth={2} /> {treated.n_treated} point(s) traité(s) : ce volet est résolu.
            </div>
          )}
        </>
      )}
    </Section>
  )
}
