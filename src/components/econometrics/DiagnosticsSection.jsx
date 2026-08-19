/* =============================================================================
   ISSEA Time Series Studio — Validation des hypothèses (diagnostics des résidus)
   -----------------------------------------------------------------------------
   « Vérifier les hypothèses » → POST /api/econometrics/diagnostics. Rend des
   TestCards (H0/H1/verdict) adaptées au modèle + graphiques (ACF des résidus,
   QQ-plot, histogramme, CUSUM, stabilité VAR) + un badge par hypothèse et un
   statut global. Un avertissement n'empêche JAMAIS de continuer (pédagogie, pas
   blocage) — le statut est journalisé et rappelé à l'étape 7.

   CASCADE DE CONFIRMATION, EN DEUX TEMPS. Le premier appel ne rend que les tests
   PRINCIPAUX : quatre cartes de même nature, en grille régulière, puis les
   graphiques. Une hypothèse dont le test rejette est marquée « à confirmer ».
   Un bouton, sous les graphiques, lance le second appel (`with_confirmation`),
   qui ajoute les contre-épreuves dans leur propre bloc et arrête les statuts.

   Pourquoi deux temps : mêlées aux principaux, les confirmations cassaient la
   grille (une carte isolée laissait une demi-ligne vide à côté d'elle) et
   noyaient les quatre tests que tout le monde connaît. Et méthodologiquement,
   un rejet mérite d'être regardé à l'ACF et au QQ-plot avant qu'un second test
   ne vienne le trancher.
   ========================================================================== */

import { useEffect, useMemo, useState } from 'react'
import { ShieldCheck, CornerDownRight, FlaskConical } from 'lucide-react'
import { Card, CardHeader, CardBody, Button, Badge } from '../shared/ui.jsx'
import TestCard from '../shared/TestCard.jsx'
import SvgFrame from '../explore/SvgFrame.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import { useChartDims } from '../shared/ChartFrame.jsx'
import { econometricsInfo } from '../../content/econometricsInfo.js'
import { api } from '../../lib/api.js'
import { asArray, statusTone, hypothesisTone, HYPOTHESIS_LABELS } from './util.js'

const INFO_FOR = {
  ljung_box: econometricsInfo.ljung_box, portmanteau: econometricsInfo.portmanteau_mv,
  ljung_box_sq: econometricsInfo.arch_lm,
  jarque_bera: econometricsInfo.jarque_bera, jb_var: econometricsInfo.jarque_bera_mv,
  jb_decomp: econometricsInfo.jarque_bera_mv,
  arch_lm: econometricsInfo.arch_lm, arch_var: econometricsInfo.arch_mv,
  arch_uni: econometricsInfo.arch_lm,
  serial_es: econometricsInfo.edgerton_shukur,
  cusum: econometricsInfo.cusum, cusum_mv: econometricsInfo.cusum,
  stability: econometricsInfo.inverse_roots_mv,
  signbias: econometricsInfo.sign_bias,
}

/* Légendes des graphiques de diagnostic. Elles étaient écrites une par une dans
   le JSX, si bien que tout nouveau graphique restait invisible tant qu'on n'avait
   pas ajouté sa <figure>. La table + la boucle règlent le problème une fois. */
const SVG_CAPTIONS = {
  resid_acf: 'ACF des résidus',
  qq: 'QQ-plot (normalité)',
  hist: 'Histogramme & densité des résidus',
  cusum: 'CUSUM (stabilité)',
  inverse_roots: 'Racines inverses et cercle unité',
  stability: 'Modules des racines (stabilité)',
  regimes: 'Probabilités de régime',
}
/* Un champ numerique du backend peut arriver en chaine : on le ramene a un
   nombre, ou a null. Ne jamais presumer la forme d'un champ backend. */
const numOrNull = (v) => {
  const n = typeof v === 'number' ? v : Number(v)
  return v == null || v === '' || !Number.isFinite(n) ? null : n
}
const SVG_ORDER = ['inverse_roots', 'resid_acf', 'qq', 'hist', 'cusum', 'stability', 'regimes']
/* Ces graphiques-la ne decrivent qu'une equation dans un modele de systeme. */
const MULTI_EQ_SVG = new Set(['resid_acf', 'qq', 'cusum', 'hist'])

export default function DiagnosticsSection({ sid, runId, theme, onStatus }) {
  const [status, setStatus] = useState('idle') // idle | loading | done
  const [data, setData] = useState(null)
  const [error, setError] = useState(null)
  const [confirming, setConfirming] = useState(false)
  // Les graphiques naissent du bouton « Vérifier les hypothèses » : la sonde
  // (voir plus bas) mesure une colonne de la grille où ils apparaîtront.
  const [probeRef, dims] = useChartDims(0.42)

  // Redessin au redimensionnement / changement de thème. `replot` refait les
  // tests (déterministes, peu coûteux) mais ne renvoie QUE les graphiques et ne
  // journalise rien : sans cela, chaque glissement de fenêtre aurait ajouté une
  // ligne « Diagnostics de … » au journal des décisions, donc au rapport.
  useEffect(() => {
    if (status !== 'done') return
    let cancelled = false
    api.econometrics.diagnostics({ sid, run_id: runId, replot: true, theme, ...dims })
      .then((r) => {
        if (cancelled || !r?.svgs) return
        setData((prev) => (prev ? { ...prev, svgs: r.svgs } : prev))
      })
      .catch(() => {})
    return () => { cancelled = true }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [dims.width_in, theme])

  async function verify(withConfirmation = false) {
    if (withConfirmation) setConfirming(true); else setStatus('loading')
    setError(null)
    try {
      const r = await api.econometrics.diagnostics({
        sid, run_id: runId, theme, ...dims,
        ...(withConfirmation ? { with_confirmation: true } : {}),
      })
      setData(r); setStatus('done')
      onStatus?.(r.global_status)
    } catch (e) {
      setError(e?.message || 'La vérification des hypothèses a échoué.')
      if (!withConfirmation) setStatus('idle')
    } finally {
      setConfirming(false)
    }
  }

  const tests = useMemo(() => asArray(data?.tests), [data])
  const svgs = data?.svgs || {}
  /* Ordre stable et connu d'abord, puis tout SVG inattendu : ainsi un graphique
     ajouté côté serveur s'affiche SANS toucher à ce fichier. */
  const figures = useMemo(() => {
    const keys = Object.keys(svgs).filter((k) => typeof svgs[k] === 'string' && svgs[k].length > 0)
    const known = SVG_ORDER.filter((k) => keys.includes(k))
    const rest = keys.filter((k) => !SVG_ORDER.includes(k))
    return [...known, ...rest].map((k) => [k, svgs[k]])
  }, [svgs])
  /* Les graphiques de résidus d'un système ne portent que sur UNE équation : le
     dire évite de croire qu'ils résument le système entier. */
  const eqLabel = data?.eq_label || null

  /* Les quatre tests principaux d'un côté, les contre-épreuves de l'autre. La
     séparation n'est pas cosmétique : mêlés, un test de confirmation isolé
     laissait une demi-ligne vide dans la grille, et surtout les quatre tests que
     tout le monde connaît se perdaient au milieu de tests non demandés. */
  const primaries = useMemo(() => tests.filter((t) => t.role !== 'confirmation'), [tests])
  const confirmations = useMemo(() => tests.filter((t) => t.role === 'confirmation'), [tests])
  const primaryById = useMemo(
    () => Object.fromEntries(primaries.map((t) => [t.id, t.label_fr])),
    [primaries],
  )

  const byHypothesis = data?.by_hypothesis || null
  const canConfirm = data?.confirmation_available && !data?.confirmation_done
  const nPending = data?.n_pending_confirmations ?? 0

  return (
    <Card>
      <CardHeader
        aside={
          <span className="flex items-center gap-2">
            <InfoPopover entry={econometricsInfo.hypotheses_validation} />
            <InfoPopover entry={econometricsInfo.cascade_confirmation} label="Pourquoi un second test" />
          </span>
        }
      >
        Validation des hypothèses
      </CardHeader>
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
            <p className="text-[13px] text-muted leading-relaxed max-w-xl">
              Les hypothèses d’un modèle se vérifient sur ses résidus, après estimation : autocorrélation,
              normalité, homoscédasticité, stabilité. Chacune a son test, et les graphiques les éclairent.
              Si l’un d’eux rejette, vous pourrez ensuite lancer une contre-épreuve. Un avertissement
              n’empêche pas de continuer.
            </p>
            <Button icon={ShieldCheck} variant="secondary" loading={status === 'loading'} onClick={() => verify(false)}>
              Vérifier les hypothèses
            </Button>
          </div>
        )}
        {error && <p className="text-[12.5px] text-[var(--danger)]">{error}</p>}

        {status === 'done' && data && (
          <>
            <div className="flex items-center gap-2.5 flex-wrap">
              <Badge tone={statusTone(data.global_status)}>Hypothèses {data.global_status}</Badge>
              <p className="text-[12.5px] text-muted flex-1 min-w-[200px]">{data.global_fr}</p>
              <Button size="sm" variant="ghost" onClick={() => verify(false)} loading={status === 'loading'}>Revérifier</Button>
            </div>

            {/* Une hypothèse par badge : le statut global agrège quatre questions
                différentes, et savoir LAQUELLE tient change ce qu'on fait ensuite. */}
            {byHypothesis && (
              <div className="flex flex-wrap gap-2 rounded-token bg-surface-2 px-3.5 py-3">
                {Object.entries(HYPOTHESIS_LABELS).map(([key, label]) => {
                  const st = byHypothesis[key]
                  if (!st) return null
                  return (
                    <span key={key} className="inline-flex items-center gap-1.5 text-[12px] text-muted">
                      {label}
                      <Badge tone={hypothesisTone(st)}>{st}</Badge>
                    </span>
                  )
                })}
              </div>
            )}

            {/* Les tests principaux, et eux seuls : une grille régulière de
                cartes de même nature, sans rien qui la déséquilibre. */}
            <div className="grid grid-cols-1 lg:grid-cols-2 gap-4 items-start">
              {primaries.map((t) => (
                <TestCard
                  key={t.id}
                  testId={t.id}
                  name={t.label_fr}
                  h0={t.h0_fr}
                  h1={t.h1_fr}
                  stats={asArray(t.stats)}
                  pValue={numOrNull(t.p_value)}
                  reject={t.reject}
                  verdict={t.message_fr}
                  info={INFO_FOR[t.id] ? <InfoPopover entry={INFO_FOR[t.id]} /> : null}
                />
              ))}
            </div>

            {figures.length > 0 && (
              <div className="grid grid-cols-1 lg:grid-cols-2 gap-5 pt-1">
                {figures.map(([key, svg]) => (
                  <figure key={key}>
                    <figcaption className="text-[12px] text-muted mb-1.5">
                      {SVG_CAPTIONS[key] || key}
                      {eqLabel && MULTI_EQ_SVG.has(key) ? ` · ${eqLabel}` : ''}
                    </figcaption>
                    <SvgFrame svg={svg} height={220} />
                  </figure>
                ))}
              </div>
            )}

            {/* Les contre-épreuves viennent APRÈS les graphiques, et seulement
                si on les demande. Un rejet mérite d'être regardé à l'ACF et au
                QQ-plot avant qu'un second test ne vienne le trancher. */}
            {canConfirm && (
              <div
                className="flex flex-wrap items-center justify-between gap-4 rounded-token-md bg-surface-2 px-4 py-3.5"
                style={{ borderLeft: '3px solid var(--warning)' }}
              >
                <p className="text-[12.5px] text-muted leading-relaxed max-w-2xl">
                  {nPending > 1
                    ? `${nPending} tests principaux rejettent leur hypothèse.`
                    : 'Un test principal rejette son hypothèse.'}{' '}
                  Un rejet à 5 % arrive une fois sur vingt même quand tout va bien : un second test, d’une autre
                  famille et choisi pour votre échantillon, dira si celui-ci tient.
                </p>
                <Button
                  icon={FlaskConical}
                  variant="secondary"
                  size="sm"
                  loading={confirming}
                  onClick={() => verify(true)}
                >
                  Lancer les tests de confirmation
                </Button>
              </div>
            )}

            {confirmations.length > 0 && (
              <div className="pt-1">
                <div className="flex items-center gap-1.5 eyebrow mb-3">
                  <CornerDownRight size={12} strokeWidth={2} />
                  Tests de confirmation
                </div>
                <div className="grid grid-cols-1 lg:grid-cols-2 gap-4 items-start">
                  {confirmations.map((c) => (
                    <div key={c.id} className="space-y-2">
                      <p className="text-[11.5px] text-subtle leading-snug">
                        {primaryById[c.parent_id]
                          ? `Contre-épreuve de « ${primaryById[c.parent_id]} ». `
                          : ''}
                        {c.why_fr}
                      </p>
                      <TestCard
                        testId={c.id}
                        name={c.label_fr}
                        h0={c.h0_fr}
                        h1={c.h1_fr}
                        stats={asArray(c.stats)}
                        pValue={c.p_value == null || !isFinite(c.p_value) ? null : c.p_value}
                        reject={c.reject}
                        verdict={c.message_fr}
                      />
                    </div>
                  ))}
                </div>
              </div>
            )}
          </>
        )}
      </CardBody>
    </Card>
  )
}
