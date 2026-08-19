/* =============================================================================
   ISSEA Time Series Studio — Volet ② Nature de la saisonnalité
   -----------------------------------------------------------------------------
   Question DISTINCTE de l'existence (déjà tranchée en Exploration) : la
   saisonnalité est-elle déterministe (indicatrices) ou stochastique (racine
   unitaire saisonnière, différenciation) ? Test HEGY + ACF saisonnière + nsdiffs.
   Si aucune saisonnalité détectée à l'exploration : volet auto-résolu (sans objet).
   ========================================================================== */

import { useEffect, useState } from 'react'
import { CircleSlash, Check, Repeat } from 'lucide-react'
import { useTheme } from '../../context/ThemeContext.jsx'
import { Section, Card, Button, Alert, Badge } from '../shared/ui.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import TestCard from '../shared/TestCard.jsx'
import SvgFrame from '../explore/SvgFrame.jsx'
import PrepareSeriesChips from '../prepare/PrepareSeriesChips.jsx'
import { stationarityInfo } from '../../content/stationarityInfo.js'
import { asArray, asText } from '../../lib/normalize.js'
import { api } from '../../lib/api.js'

const fmtP = (p) => (p == null || !isFinite(p) ? '—' : p < 0.001 ? Number(p).toExponential(2) : Number(p).toFixed(3))

export default function VoletSaisonnalite({ sid, series, active, onActive, statusByName, onChanged }) {
  const { theme } = useTheme()
  const [data, setData] = useState(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState(null)
  const [saving, setSaving] = useState(false)
  const [confirmed, setConfirmed] = useState(null)
  // Dimensions mesurées du conteneur (remontées par SvgFrame) : le graphique
  // est redemandé à la bonne largeur quand la fenêtre change.
  const [dims, setDims] = useState({ width_in: 8, height_in: 3.2 })

  useEffect(() => {
    let cancelled = false
    setLoading(true); setError(null); setData(null); setConfirmed(null)
    api.stationarity.seasonalityDiagnose({ sid, series: active, theme, ...dims })
      .then((r) => { if (!cancelled) setData(r) })
      .catch((e) => { if (!cancelled) setError(e?.message || 'Le calcul a échoué.') })
      .finally(() => { if (!cancelled) setLoading(false) })
    return () => { cancelled = true }
  }, [sid, active, theme, dims.width_in])

  async function confirm(nature) {
    setSaving(true); setError(null)
    try {
      const r = await api.stationarity.seasonalityDiagnose({ sid, series: active, confirm_nature: nature })
      setConfirmed(r.confirmed?.value || nature)
      onChanged?.()
    } catch (e) {
      setError(e?.message || "La confirmation n'a pas abouti.")
    } finally {
      setSaving(false)
    }
  }

  const hegy = data?.hegy
  const proposed = data?.proposed_nature

  return (
    <Section
      eyebrow="Volet" title="Nature de la saisonnalité"
      subtitle="L'existence de la saisonnalité est acquise (Exploration). On tranche ici une autre question : est-elle stable (déterministe) ou évolutive (stochastique) ?"
    >
      <PrepareSeriesChips series={series} active={active} onChange={onActive} statusByName={statusByName} />

      {error && <div className="mb-4"><Alert tone="danger" title="Saisonnalité">{error}</Alert></div>}

      {loading ? (
        <div className="skeleton rounded-token-md h-48" />
      ) : data?.skip ? (
        <Card className="p-5">
          <div className="flex items-start gap-3">
            <CircleSlash size={18} strokeWidth={1.8} className="text-subtle mt-0.5" />
            <div>
              <div className="text-[14px] font-medium text-fg">Sans objet pour cette série</div>
              <p className="text-[13px] text-muted mt-1 leading-relaxed">{data.message_fr}</p>
              <p className="text-[12px] text-subtle mt-2">Ce volet est automatiquement considéré comme résolu.</p>
            </div>
          </div>
        </Card>
      ) : (
        <>
          {/* Rappel de l'exploration */}
          <Card className="p-5 mb-4" style={{ backgroundColor: 'var(--surface-2)' }}>
            <span className="eyebrow">Rappel de l'exploration (aucun recalcul)</span>
            <div className="mt-2 flex flex-wrap gap-x-6 gap-y-1.5 text-[13px] text-muted">
              <span>Kruskal-Wallis : p = <span className="font-mono text-fg">{fmtP(data?.reminder?.kw_p_value)}</span> → saisonnalité présente</span>
              {data?.reminder?.nature_add_mult && (
                <span>Nature (additive/multiplicative) : <span className="text-fg">{data.reminder.nature_add_mult}</span></span>
              )}
            </div>
          </Card>

          {/* Test HEGY */}
          <TestCard
            name="Test HEGY (racine unitaire saisonnière)"
            h0={data?.h0_fr}
            h1={data?.h1_fr}
            stats={[
              { label: 'Méthode', value: hegy?.available ? 'HEGY (uroot)' : 'OCSB (repli)' },
              ...(hegy?.p_zero != null ? [{ label: 'p (fréq. zéro)', value: fmtP(hegy.p_zero) }] : []),
              { label: 'nsdiffs → D', value: data?.nsdiffs_D ?? '—' },
            ]}
            pValue={hegy?.p_seasonal}
            reject={hegy?.available ? !hegy?.seasonal_unit_root : undefined}
            verdict={data?.justification_fr}
            info={<InfoPopover entry={stationarityInfo.seasonal_deterministic_stochastic} />}
          />

          {/* ACF saisonnière */}
          <Card className="p-5 mt-4">
            <span className="eyebrow">ACF aux retards saisonniers</span>
            {data?.seasonal_acf?.slow_decay
              ? <p className="text-[12px] text-muted mt-1">Autocorrélation encore forte aux retards saisonniers une fois la tendance retirée : indice d'une saisonnalité stochastique.</p>
              : <p className="text-[12px] text-muted mt-1">Décroissance nette une fois la tendance retirée : compatible avec une saisonnalité déterministe.</p>}
            <div className="mt-3"><SvgFrame svg={data?.svg} height={210} name="saisonnalite" onDims={setDims} aspect={0.4} /></div>

            {/* Le graphique montre la série telle quelle ; le diagnostic, lui,
                se lit après différenciation. On le dit, sinon l'utilisateur
                compare des barres hautes à un verdict qui les contredit. */}
            {asArray(data?.seasonal_acf?.values_detrended).length > 0 && (
              <p className="mt-3 pt-3 border-t border-border text-[12px] text-subtle leading-relaxed">
                Le graphique porte sur la série telle qu'elle est. Le diagnostic, lui, se lit sur la
                série une fois la tendance retirée, sans quoi la tendance gonflerait
                l'autocorrélation à tous les retards, y compris saisonniers. Valeurs retenues pour le
                diagnostic :{' '}
                {asArray(data.seasonal_acf.lags).map((l, i) => (
                  <span key={l} className="font-mono text-muted">
                    {i > 0 ? ', ' : ''}r({l}) = {Number(asArray(data.seasonal_acf.values_detrended)[i]).toFixed(2)}
                  </span>
                ))}.
              </p>
            )}
          </Card>

          {/* Désaccord explicite entre le test formel et la lecture graphique. */}
          {asText(data?.disagreement_fr) && (
            <div className="mt-4">
              <Alert tone="warning" title="Les deux diagnostics ne concordent pas">
                {asText(data.disagreement_fr)}
              </Alert>
            </div>
          )}

          {/* Décision */}
          <Card className="p-5 mt-4">
            <span className="eyebrow">Verdict proposé</span>
            <div className="mt-2 flex items-center gap-2">
              <Badge tone={proposed === 'stochastique' ? 'warning' : 'accent'}>
                <Repeat size={11} strokeWidth={2} /> {proposed}
              </Badge>
              <span className="text-[12.5px] text-muted">confirmez ou changez :</span>
            </div>
            <div className="mt-3 flex flex-wrap items-center gap-2">
              <Button size="sm" variant={proposed === 'déterministe' ? 'primary' : 'secondary'}
                icon={Check} loading={saving} onClick={() => confirm('déterministe')}>
                Déterministe (indicatrices)
              </Button>
              <Button size="sm" variant={proposed === 'stochastique' ? 'primary' : 'secondary'}
                icon={Check} loading={saving} onClick={() => confirm('stochastique')}>
                Stochastique (différenciation)
              </Button>
              {confirmed && (
                <span className="ml-1 text-[13px] text-[var(--success)]">Retenu : {confirmed}.</span>
              )}
            </div>
          </Card>
        </>
      )}
    </Section>
  )
}
