/* =============================================================================
   ISSEA Time Series Studio — Volet ⑤ Validation croisée
   -----------------------------------------------------------------------------
   ADF, Phillips-Perron et KPSS sur la série stationnarisée, en DEUX
   spécifications appariées : constante seule ↔ KPSS de niveau, constante +
   tendance ↔ KPSS de tendance. Chaque test de racine unitaire se lit contre le
   KPSS qui teste LA MÊME forme déterministe (Kwiatkowski et al., 1992) ; les
   croiser ne teste rien de défini.

   Ce que ce volet corrige, et qui l'avait rendu illisible :
     · toute « H0 rejetée » était peinte en vert, y compris pour les KPSS où le
       rejet est un MAUVAIS signe. D'où l'impression que l'application exigeait
       les deux KPSS non rejetés. Le sens de chaque test vient désormais du
       backend (`good_when_reject`) plutôt que d'être redeviné ici ;
     · la règle appliquée n'était écrite nulle part ;
     · « Imposer d = 1 » était un no-op quand d valait déjà 1 : la transformation
       repart toujours de la série préparée, donc le verdict revenait identique.
       Le bouton annonce et applique maintenant l'ordre SUIVANT.
   ========================================================================== */

import { useEffect, useState } from 'react'
import { CheckCircle2, Play, ShieldQuestion, ArrowDown10 } from 'lucide-react'
import { Section, Card, Button, Alert, Badge } from '../shared/ui.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import PrepareSeriesChips from '../prepare/PrepareSeriesChips.jsx'
import { stationarityInfo } from '../../content/stationarityInfo.js'
import { asArray, asText } from '../../lib/normalize.js'
import { verdictFr, isStationaryVerdict } from '../../lib/verdicts.js'
import { api } from '../../lib/api.js'

const fmt = (x, d = 3) => (x == null || !isFinite(x) ? '—' : Number(x).toFixed(d))

/* Le rejet est un bon signe pour ADF et PP (H0 = racine unitaire), un mauvais
   pour les KPSS (H0 = stationnarité). Le backend le dit, on ne le redevine pas ;
   `good_when_reject` peut manquer sur une réponse ancienne, d'où le repli. */
function TestRow({ label, t, fallbackGood = true }) {
  if (!t) return null
  const good = typeof t.good_when_reject === 'boolean' ? t.good_when_reject : fallbackGood
  const favourable = t.reject === true ? good : t.reject === false ? !good : null
  const tone = favourable === true ? 'success' : favourable === false ? 'warning' : 'neutral'
  return (
    <tr className="border-b border-border/60">
      <td className="py-2.5 pr-3 text-fg whitespace-nowrap">{label}</td>
      <td className="py-2.5 px-3 text-muted text-[11.5px] leading-tight">{asText(t.h0_fr)}</td>
      <td className="py-2.5 px-3 text-right font-mono tabular-nums text-fg">{fmt(t.stat)}</td>
      <td className="py-2.5 px-3 text-right font-mono tabular-nums text-muted">{fmt(t.cv5)}</td>
      <td className="py-2.5 pl-3">
        <Badge tone={tone}>{t.reject ? 'H0 rejetée' : 'H0 non rejetée'}</Badge>
      </td>
    </tr>
  )
}

/* Intertitre d'appariement : les six lignes ne forment pas une liste plate, elles
   forment deux blocs qui répondent chacun à une question différente. */
function SpecHead({ children }) {
  return (
    <tr className="bg-surface-2">
      <td colSpan={5} className="py-1.5 px-3 text-[11px] uppercase tracking-wide text-subtle">
        {children}
      </td>
    </tr>
  )
}

export default function VoletValidation({ sid, series, active, onActive, statusByName, onChanged }) {
  // Une rupture confirmée change la LECTURE du désaccord entre ADF et KPSS :
  // c'est le biais de Perron, pas un mystère. On lit donc le contexte.
  const [hasConfirmedBreak, setHasConfirmedBreak] = useState(false)
  // Plan de transformation en vigueur : c'est lui qui dit quel ordre de
  // différenciation proposer ensuite, au lieu d'en réimposer un déjà appliqué.
  const [plan, setPlan] = useState(null)
  const [result, setResult] = useState(null)
  const [running, setRunning] = useState(false)
  const [error, setError] = useState(null)
  const [assuming, setAssuming] = useState(false)
  const [assumed, setAssumed] = useState(false)
  const [forcing, setForcing] = useState(false)
  const [forced, setForced] = useState(null)

  useEffect(() => {
    let cancelled = false
    setForced(null)
    api.context.get(sid)
      .then((c) => {
        if (cancelled) return
        const brk = asArray(c?.anomalies?.breaks)
        setHasConfirmedBreak(brk.some((b) => b?.series === active && b?.verdict === 'confirmée'))
        setPlan(c?.stationarity?.[active]?.transform_plan || null)
      })
      .catch(() => { if (!cancelled) { setHasConfirmedBreak(false); setPlan(null) } })
    return () => { cancelled = true }
  }, [sid, active])

  async function run() {
    setRunning(true); setError(null); setAssumed(false)
    try {
      const r = await api.stationarity.finalTests({ sid, series: active })
      setResult(r)
      onChanged?.()
    } catch (e) {
      setError(e?.message || "La validation n'a pas abouti.")
    } finally {
      setRunning(false)
    }
  }

  async function assume() {
    setAssuming(true); setError(null)
    try {
      await api.stationarity.assumeStationary({ sid, series: active })
      setAssumed(true)
      onChanged?.()
    } catch (e) {
      setError(e?.message || "La décision n'a pas abouti.")
    } finally {
      setAssuming(false)
    }
  }

  /* SECONDE SORTIE quand les tests ne concluent pas.
     Le piège, corrigé ici : la route `transform` repart TOUJOURS de la série
     préparée. Redemander d = 1 sur une série déjà différenciée une fois ne
     change donc rien, et le verdict revient à l'identique — boucle sans fin,
     sans le moindre message. On vise l'ordre SUIVANT, et le libellé l'annonce.
     Piège respecté : le backend n'honore d et D que dans la branche
     « difference », il faut donc envoyer les deux. */
  const currentD = Number.isFinite(Number(plan?.d)) ? Number(plan.d) : 0
  const nextD = currentD + 1
  const canDifferenceMore = nextD <= 2 // au-delà, on entre en I(3) : sur-différenciation

  async function forceDifference() {
    setForcing(true); setError(null); setForced(null)
    try {
      const D = result?.integration_order?.D ?? plan?.D ?? 0
      const tr = await api.stationarity.transform({
        sid, series: active, method: 'difference', d: nextD, D,
      })
      const r = await api.stationarity.finalTests({ sid, series: active })
      setResult(r); setForced({ d: tr?.d ?? nextD, D: tr?.D ?? D, verdict: r?.verdict })
      setPlan({ method: 'difference', d: tr?.d ?? nextD, D: tr?.D ?? D })
      setAssumed(false)
      onChanged?.()
    } catch (e) {
      setError(e?.message || "La différenciation imposée n'a pas abouti.")
    } finally {
      setForcing(false)
    }
  }

  const t = result?.tests
  const v = result?.verdict ? verdictFr(result.verdict) : null
  const settled = result ? isStationaryVerdict(result.verdict) : false

  return (
    <Section
      eyebrow="Volet" title="Validation croisée"
      subtitle="Des tests aux hypothèses nulles opposées, donc complémentaires. Chacun est lu contre celui qui teste la même forme déterministe : c'est leur concordance, appariement par appariement, qui dit si la série est vraiment devenue stationnaire."
    >
      <PrepareSeriesChips series={series} active={active} onChange={onActive} statusByName={statusByName} />

      {error && <div className="mb-4"><Alert tone="danger" title="Validation">{error}</Alert></div>}

      <Card className="p-5">
        <div className="flex items-center gap-2 mb-3">
          <h3 className="text-[14px] font-semibold text-fg flex-1">ADF · KPSS · Phillips-Perron</h3>
          <InfoPopover entry={stationarityInfo.adf_kpss_pp_concordance} />
        </div>

        {!result ? (
          <Button icon={Play} loading={running} onClick={run}>Lancer la validation</Button>
        ) : (
          <>
            <div className="overflow-x-auto">
              <table className="w-full text-[12.5px] border-collapse">
                <thead>
                  <tr className="text-subtle text-left border-b border-border">
                    <th className="py-2 pr-3 font-medium">Test</th>
                    <th className="py-2 px-3 font-medium">H0</th>
                    <th className="py-2 px-3 font-medium text-right">Statistique</th>
                    <th className="py-2 px-3 font-medium text-right">Seuil 5 %</th>
                    <th className="py-2 pl-3 font-medium">Résultat</th>
                  </tr>
                </thead>
                <tbody>
                  <SpecHead>Constante seule : stationnarité de niveau</SpecHead>
                  <TestRow label="ADF" t={t?.adf} />
                  <TestRow label="Phillips-Perron" t={t?.pp} />
                  <TestRow label="KPSS (niveau)" t={t?.kpss_mu} fallbackGood={false} />

                  <SpecHead>Constante + tendance : stationnarité autour d’une tendance</SpecHead>
                  <TestRow label="ADF" t={t?.adf_trend} />
                  <TestRow label="Phillips-Perron" t={t?.pp_trend} />
                  <TestRow label="KPSS (tendance)" t={t?.kpss_tau} fallbackGood={false} />
                </tbody>
              </table>
            </div>

            {/* La règle appliquée, écrite. Sans elle, six lignes de tests ne
                disent pas laquelle compte pour quoi. */}
            {result.rule_fr && (
              <p className="mt-3 text-[12px] text-subtle leading-relaxed border-l-2 border-border pl-3">
                {asText(result.rule_fr)}
              </p>
            )}

            <div className="mt-4 flex flex-wrap items-center gap-3 rounded-token bg-surface-2 px-4 py-3">
              <CheckCircle2 size={16} strokeWidth={2} className="text-accent" />
              <span className="text-[13px] font-medium text-fg">Verdict :</span>
              {v && <Badge tone={v.tone}>{v.label}</Badge>}
              {result.stationarity_kind === 'tendance' && (
                <span className="text-[12px] text-muted">tendance déterministe à porter dans le modèle</span>
              )}
            </div>
            <p className="mt-2 text-[13px] text-muted leading-relaxed">{asText(result.verdict_fr)}</p>

            {/* Le désaccord, NOMMÉ par le backend plutôt que décrit en dur ici :
                il connaît le sens de la contradiction, l'interface non. */}
            {result.contradictory === true && (
              <div className="mt-4">
                <Alert tone="warning" title="Les tests ne disent pas la même chose">
                  <p className="leading-relaxed">{asText(result.contradiction_fr)}</p>
                  {hasConfirmedBreak && (
                    <p className="mt-2 leading-relaxed">
                      Cette série porte une rupture confirmée. Un test de racine unitaire qui échoue
                      sur une série à rupture est un résultat attendu, et non une énigme : c'est le
                      biais mis en évidence par Perron (1989), déjà tranché au volet ③.
                    </p>
                  )}
                  <p className="mt-2 leading-relaxed">
                    Deux issues, toutes deux journalisées comme votre décision : retenir la
                    stationnarité en l'état, ou pousser la différenciation d'un ordre et revalider.
                  </p>
                </Alert>
              </div>
            )}

            <div className="mt-3 flex flex-wrap items-center gap-3">
              <Button size="sm" variant="ghost" icon={Play} loading={running} onClick={run}>Relancer</Button>
              {!settled && (
                <Button size="sm" variant="secondary" icon={ShieldQuestion} loading={assuming} onClick={assume}>
                  Assumer stationnaire (décision explicite)
                </Button>
              )}
              {!settled && canDifferenceMore && (
                <Button size="sm" variant="secondary" icon={ArrowDown10} loading={forcing} onClick={forceDifference}>
                  {currentD > 0
                    ? `Différencier une fois de plus (d = ${nextD})`
                    : 'Imposer une différenciation (d = 1)'}
                </Button>
              )}
              {assumed && <span className="text-[13px] text-[var(--warning)]">Série déclarée « assumée stationnaire ».</span>}
              {forced && (
                <span className="text-[13px] text-fg">
                  Différenciation imposée (d = {forced.d}, D = {forced.D}) puis revalidée.
                </span>
              )}
            </div>

            {!settled && !canDifferenceMore && (
              <p className="mt-3 text-[12.5px] text-muted leading-relaxed">
                La série est déjà différenciée deux fois : aller plus loin sur-différencierait, ce qui
                fabrique une moyenne mobile artificielle dans les résidus au lieu de retirer une
                tendance. Revenez au volet ④ pour changer de méthode (détrendage), ou assumez
                explicitement la stationnarité.
              </p>
            )}
          </>
        )}
      </Card>
    </Section>
  )
}
