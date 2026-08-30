/* =============================================================================
   ISSEA Time Series Studio — Volet ④ Ruptures (candidates)
   -----------------------------------------------------------------------------
   Trois tests selon le cas : Chow (date connue), sup-F (date inconnue),
   Bai-Perron (plusieurs ruptures). AUCUN verdict rendu ici : les dates restent
   CANDIDATES, tranchées à la Stationnarisation. Bandeau permanent le rappelle.
   ========================================================================== */

import { useEffect, useMemo, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { Scissors, Play, Check, Ban, X, Plus } from 'lucide-react'
import { useTheme } from '../../context/ThemeContext.jsx'
import { Section, Card, Button, Alert, Badge, Select, Label, Input, cn } from '../shared/ui.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import { useChartDims } from '../shared/ChartFrame.jsx'
import SvgFrame from '../explore/SvgFrame.jsx'
import PrepareSeriesChips from './PrepareSeriesChips.jsx'
import CommonBreaksCard from './CommonBreaksCard.jsx'
import { prepareInfo } from '../../content/prepareInfo.js'
import { asArray, asText } from '../../lib/normalize.js'
import { api } from '../../lib/api.js'

/* Codes de test figés (ils partent au backend) ; le libellé vit dans
   `breaks.tests.<code>` et se relit à chaque rendu, donc à chaque langue. */
const TESTS = [
  { value: 'supF', info: prepareInfo.breaks_supF },
  { value: 'chow', info: prepareInfo.breaks_chow },
  { value: 'bairperron', info: prepareInfo.breaks_bairperron },
]

/* Bornes de hauteur de `useChartDims`, appliquées ici aux proportions propres à
   Bai-Perron : le panneau RSS/BIC superpose deux courbes de critères et respire
   plus haut que la série segmentée, qui reste une chronique plate. */
const clampIn = (v) => Number(Math.min(7, Math.max(2.4, v)).toFixed(2))

/* Le glyphe de valeur absente est la chaine reduite a un tiret : ce n'est pas
   une ponctuation de phrase, il aligne les colonnes chiffrees. */
const fmtNum = (v) => {
  if (v == null || !isFinite(v)) return '—'
  const a = Math.abs(v)
  if (a !== 0 && (a < 1e-3 || a >= 1e6)) return Number(v).toExponential(2)
  return Number(v).toFixed(a >= 100 ? 1 : 3)
}
const fmtPct = (v) => (v == null || !isFinite(v) ? '—' : `${(v * 100).toFixed(1)} %`)

/* Provenance d'une date candidate. `manual` n'y figure pas : c'est le cas par
   defaut, et le seul qui autorise le retrait de la ligne. Le libellé vit dans
   `breaks.origins.<code>` ; seule la tonalité du badge reste ici. */
const ORIGIN_CODES = ['chen_liu', 'bai_perron', 'supF', 'chow']

export default function VoletRuptures({ sid, series, active, onActive, statusByName, onChanged, multivariate = false }) {
  const { t } = useTranslation('prepare')
  const { theme } = useTheme()
  const [candidates, setCandidates] = useState([])
  const [manual, setManual] = useState([])
  const [newDate, setNewDate] = useState('')
  const [testType, setTestType] = useState('supF')
  const [spec, setSpec] = useState('level')
  const [chowDate, setChowDate] = useState('')
  const [running, setRunning] = useState(false)
  const [testResult, setTestResult] = useState(null)
  const [selected, setSelected] = useState({})
  const [kind, setKind] = useState('level')
  const [deciding, setDeciding] = useState(false)
  const [decided, setDecided] = useState(null)
  const [error, setError] = useState(null)
  // Reglages de Bai-Perron, laisses a `null` tant que l'utilisateur n'y touche
  // pas : c'est le backend qui applique alors sa regle (trimming plus large en
  // petit echantillon, plafond borne par la longueur minimale de segment).
  const [maxBreaks, setMaxBreaks] = useState(null)
  const [trim, setTrim] = useState(null)
  const [nBreaks, setNBreaks] = useState(null)
  // Dates issues d'un TEST et reportees dans la zone de decision. Elles gardent
  // leur origine, qui voyage jusqu'au rapport final.
  const [fromTest, setFromTest] = useState([])
  // Les graphiques naissent du bouton « Lancer le test » : leur largeur doit
  // être connue AVANT l'appel. La sonde (voir plus bas) est un enfant unique
  // d'une grille `lg:grid-cols-2` toujours montée — elle occupe donc exactement
  // la colonne qu'occupera le futur graphique, en une comme en deux colonnes.
  const [probeRef, dims] = useChartDims(0.45)
  const dimsBP = useMemo(() => ({
    width_in: dims.width_in,
    height_in: clampIn(dims.width_in * 0.6),    // panneau RSS/BIC
    height_in2: clampIn(dims.width_in * 0.45),  // série segmentée
  }), [dims.width_in])

  useEffect(() => {
    setTestResult(null); setDecided(null); setError(null); setManual([]); setSelected({})
    api.prepare.breaksCandidates({ sid, series: active })
      .then((r) => {
        setCandidates(r.candidates || [])
        if (r.candidates?.[0]?.date) setChowDate(r.candidates[0].date)
      })
      .catch(() => setCandidates([]))
  }, [sid, active])

  // Trois provenances possibles, et l'ordre compte peu : ce qui compte est que
  // l'origine soit CONSERVEE. Une date lue sur Bai-Perron etait auparavant
  // retapee a la main, donc journalisee comme saisie manuelle, et la tracabilite
  // methodologique se perdait entre l'etape 3 et le rapport.
  const allDates = useMemo(() => {
    const seen = new Map()
    for (const c of asArray(candidates)) if (c?.date) seen.set(c.date, { date: c.date, origin: 'chen_liu' })
    for (const f of fromTest) if (!seen.has(f.date)) seen.set(f.date, f)
    for (const d of manual) if (!seen.has(d)) seen.set(d, { date: d, origin: 'manual' })
    return [...seen.values()].sort((a, b) => a.date.localeCompare(b.date))
  }, [candidates, fromTest, manual])

  // Le test de Chow porte sur une date CONNUE : son bouton reste désactivé tant
  // qu'aucune date n'est sélectionnée. Or `chowDate` n'était renseignée qu'au
  // chargement, depuis le premier candidat Chen-Liu. Quand la détection n'en
  // proposait aucun, ajouter une date à la main ne débloquait donc jamais le
  // bouton : la liste se remplissait mais la sélection restait vide. On
  // resynchronise ici dès que la date retenue n'est plus dans la liste.
  useEffect(() => {
    if (allDates.length === 0) {
      if (chowDate) setChowDate('')
      return
    }
    if (!allDates.some((d) => d.date === chowDate)) setChowDate(allDates[0].date)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [allDates.map((d) => d.date).join('|')])

  // Redessin quand la fenêtre (ou le thème) change. `replot` relit le résultat
  // mis en cache côté serveur et se contente de retracer : ni Fstats sur toutes
  // les dates, ni programmation dynamique de Bai-Perron rejouées. Le test de
  // Chow ne produit aucun graphique — rien à redessiner.
  useEffect(() => {
    if (!testResult || testResult.test === 'chow') return
    let cancelled = false
    const call = testResult.test === 'supF'
      ? api.prepare.breaksSupF({ sid, series: active, replot: true, theme, ...dims })
      : api.prepare.breaksBaiPerron({ sid, series: active, replot: true, theme, ...dimsBP })
    call
      .then((r) => {
        if (cancelled || r?.ok === false) return
        const svg = asText(r?.svg); const svgBic = asText(r?.svg_bic)
        const svgSeg = asText(r?.svg_segments)
        if (!svg && !svgBic && !svgSeg) return
        setTestResult((prev) => (prev ? {
          ...prev,
          ...(svg ? { svg } : {}),
          ...(svgBic ? { svg_bic: svgBic } : {}),
          ...(svgSeg ? { svg_segments: svgSeg } : {}),
        } : prev))
      })
      .catch(() => {})
    return () => { cancelled = true }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [dims.width_in, theme])

  async function runTest() {
    setRunning(true); setError(null); setTestResult(null)
    try {
      let r
      if (testType === 'chow') r = await api.prepare.breaksChow({ sid, series: active, break_date: chowDate, spec })
      else if (testType === 'supF') r = await api.prepare.breaksSupF({ sid, series: active, spec, theme, ...dims })
      else r = await api.prepare.breaksBaiPerron({
        sid, series: active, spec, theme, ...dimsBP,
        ...(maxBreaks != null ? { max_breaks: maxBreaks } : {}),
        ...(trim != null ? { trim } : {}),
        ...(nBreaks != null ? { n_breaks: nBreaks } : {}),
      })
      setTestResult(r)
    } catch (e) {
      setError(e?.message || t('breaks.testError'))
    } finally {
      setRunning(false)
    }
  }

  /* Reporte dans « Decider » les dates que le test vient de proposer, et les
     coche. Le pont existait pour les changements de niveau de Chen-Liu ; il
     manquait pour les tests de rupture eux-memes, si bien qu'il fallait lire une
     date sur un graphique puis la retaper. */
  function reportTestDates() {
    const found = asArray(testResult?.breaks)
      .map((b) => b?.date)
      .filter(Boolean)
    const single = testResult?.break_date
    const dates = found.length > 0 ? found : (single ? [single] : [])
    if (dates.length === 0) return
    const origin = testResult?.test === 'bai_perron' ? 'bai_perron'
      : testResult?.test === 'supF' ? 'supF' : 'chow'
    setFromTest((prev) => {
      const known = new Set(prev.map((x) => x.date))
      return [...prev, ...dates.filter((d) => !known.has(d)).map((d) => ({ date: d, origin }))]
    })
    setSelected((sel) => ({ ...sel, ...Object.fromEntries(dates.map((d) => [d, true])) }))
    // La specification testee dit ce que la rupture affecte : le niveau seul, ou
    // aussi la pente. Reporter ce choix evite une incoherence silencieuse entre
    // ce qui a ete teste et ce qui sera enregistre.
    setKind(testResult?.spec === 'trend' ? 'trend' : 'level')
  }

  function addManual() {
    if (newDate && !manual.includes(newDate)) { setManual((m) => [...m, newDate]); setNewDate('') }
  }

  async function decide(action) {
    const dates = Object.entries(selected).filter(([, v]) => v).map(([k]) => k)
    setDeciding(true); setError(null)
    try {
      // Origine COMMUNE aux dates cochees quand elles viennent toutes du meme
      // test ; sinon on laisse le backend deduire (candidat Chen-Liu, ou manuel).
      const origins = [...new Set(dates.map((d) => allDates.find((x) => x.date === d)?.origin))]
      const origin = origins.length === 1 ? origins[0] : undefined
      const r = await api.prepare.breaksDecide({
        sid, series: active, action, kind, break_dates: dates,
        ...(origin ? { origin } : {}),
      })
      setDecided(r)
      onChanged?.()
    } catch (e) {
      setError(e?.message || t('breaks.decideError'))
    } finally {
      setDeciding(false)
    }
  }

  return (
    <Section
      eyebrow={t('breaks.eyebrow')} title={t('breaks.title')}
      subtitle={t('breaks.subtitle')}
    >
      <PrepareSeriesChips series={series} active={active} onChange={onActive} statusByName={statusByName} />

      {/* Le rappel « ces ruptures restent des candidates » a quitté le haut de
          page : il vit maintenant sous les graphiques, avec le verdict du test,
          là où l'utilisateur en a réellement besoin. */}
      {error && <div className="mb-4"><Alert tone="danger" title={t('breaks.errorTitle')}>{error}</Alert></div>}

      {/* Candidats pré-remplis + ajout manuel */}
      <Card className="p-5">
        <span className="eyebrow">{t('breaks.candidatesEyebrow')}</span>
        {allDates.length === 0 ? (
          <p className="mt-2 text-[13px] text-muted">{t('breaks.noCandidate')}</p>
        ) : (
          <ul className="mt-3 space-y-1.5">
            {allDates.map((d) => (
              <li key={d.date} className="flex items-center gap-2.5">
                <input type="checkbox" checked={!!selected[d.date]}
                  onChange={(e) => setSelected((s) => ({ ...s, [d.date]: e.target.checked }))}
                  className="accent-[var(--accent)]" />
                <span className="font-mono text-[12px] text-fg">{d.date}</span>
                {/* L'origine se lit ici ET voyage jusqu'au rapport : une date
                    reportee d'un test ne doit pas passer pour une saisie a la
                    main, sinon la tracabilite methodologique se perd. */}
                {ORIGIN_CODES.includes(d.origin)
                  ? <Badge tone="accent">
                      <Scissors size={11} strokeWidth={2} /> {t('breaks.origins.' + d.origin)}
                    </Badge>
                  : <Badge tone="neutral">{t('breaks.originManual')}</Badge>}
                {d.origin === 'manual' && (
                  <button onClick={() => setManual((m) => m.filter((x) => x !== d.date))} className="text-subtle hover:text-fg ml-1" aria-label={t('breaks.remove')}><X size={13} /></button>
                )}
              </li>
            ))}
          </ul>
        )}
        <div className="mt-3 flex items-end gap-2">
          <div>
            <Label htmlFor="newbreak">{t('breaks.addKnownDate')}</Label>
            <Input id="newbreak" type="date" value={newDate} onChange={(e) => setNewDate(e.target.value)} className="w-44" />
          </div>
          <Button size="sm" variant="secondary" icon={Plus} onClick={addManual}>{t('breaks.add')}</Button>
        </div>
      </Card>

      {/* Tests */}
      <Card className="p-5 mt-4">
        <span className="eyebrow">{t('breaks.testEyebrow')}</span>
        <div className="mt-3 flex flex-wrap items-end gap-3">
          <div className="flex flex-wrap gap-1.5">
            {TESTS.map((tst) => (
              <span key={tst.value} className="inline-flex items-center gap-1">
                <button type="button" onClick={() => setTestType(tst.value)} aria-pressed={testType === tst.value}
                  className={cn('px-3 py-1.5 rounded-token text-[12.5px] font-medium border transition-colors duration-token',
                    testType === tst.value ? 'border-[var(--accent)] text-accent bg-accent-weak' : 'border-border text-muted hover:text-fg hover:bg-surface-2')}>
                  {t('breaks.tests.' + tst.value)}
                </button>
                <InfoPopover entry={tst.info} />
              </span>
            ))}
          </div>
          <div className="w-40">
            <Label htmlFor="spec">{t('breaks.specLabel')}</Label>
            <Select id="spec" value={spec} onChange={(e) => setSpec(e.target.value)}>
              <option value="level">{t('breaks.specLevel')}</option>
              <option value="trend">{t('breaks.specTrend')}</option>
            </Select>
          </div>
          {testType === 'chow' && (
            <div className="w-40">
              <Label htmlFor="chowdate">{t('breaks.testedDate')}</Label>
              <Select id="chowdate" value={chowDate} onChange={(e) => setChowDate(e.target.value)}>
                {allDates.length === 0 && <option value="">—</option>}
                {allDates.map((d) => <option key={d.date} value={d.date}>{d.date}</option>)}
              </Select>
            </div>
          )}
          <Button icon={Play} loading={running} onClick={runTest} disabled={testType === 'chow' && !chowDate}>{t('breaks.runTest')}</Button>
        </div>

        {/* Reglages propres a Bai-Perron. Ils etaient figes dans le code (5
            ruptures au plus, trimming 0,10) et invisibles : l'utilisateur ne
            pouvait ni voir la contrainte, ni la desserrer, ni imposer son propre
            nombre de ruptures. */}
        {testType === 'bairperron' && (
          <div className="mt-3 flex flex-wrap items-end gap-3 rounded-token bg-surface-2 px-4 py-3">
            <div className="w-44">
              <Label htmlFor="nbreaks" hint={t('breaks.nBreaksHint')}>
                {t('breaks.nBreaksLabel')}
              </Label>
              <Select id="nbreaks" value={nBreaks == null ? '' : String(nBreaks)}
                      onChange={(e) => setNBreaks(e.target.value === '' ? null : Number(e.target.value))}>
                <option value="">{t('breaks.letCriterionDecide')}</option>
                {Array.from({ length: (testResult?.max_breaks ?? 5) + 1 }, (_, i) => (
                  <option key={i} value={i}>{i === 0 ? t('breaks.noneZero') : i}</option>
                ))}
              </Select>
            </div>
            <div className="w-36">
              <Label htmlFor="maxbreaks" hint={t('breaks.maxHint')}>{t('breaks.maxLabel')}</Label>
              <Input id="maxbreaks" type="number" min={1} max={9} value={maxBreaks ?? ''}
                     placeholder={String(testResult?.max_breaks ?? 5)}
                     onChange={(e) => setMaxBreaks(e.target.value === '' ? null : Number(e.target.value))} />
            </div>
            <div className="w-44">
              <Label htmlFor="trim" hint={t('breaks.trimHint')}>
                {t('breaks.trimLabel')}
              </Label>
              <Input id="trim" type="number" min={0.05} max={0.35} step={0.05} value={trim ?? ''}
                     placeholder={testResult?.trim != null ? String(testResult.trim) : '0.20'}
                     onChange={(e) => setTrim(e.target.value === '' ? null : Number(e.target.value))} />
            </div>
            {testResult?.min_segment != null && (
              <p className="text-[11.5px] text-subtle leading-snug max-w-[22rem] pb-1.5">
                {t('breaks.segmentNoteA')}{' '}
                <span className="font-mono text-fg">{testResult.min_segment}</span> {t('breaks.segmentNoteB')}
                {testResult.n != null ? t('breaks.segmentNoteOutOf', { n: testResult.n }) : ''}
                {/* L'espace avant le point-virgule est une typographie FRANÇAISE :
                    il vit donc dans la valeur traduite, pas dans le gabarit JSX. */}
                {t('breaks.segmentNoteC')}{' '}
                <span className="font-mono text-fg">{testResult.max_breaks}</span>{' '}
                {t('breaks.segmentNoteD')}
              </p>
            )}
          </div>
        )}

        {/* Sonde de mesure : même grille et même carte que les graphiques à
            venir, donc même largeur de colonne — mais toujours montée, et de
            hauteur nulle. C'est elle qui permet de demander le graphique à la
            bonne taille dès le premier essai. */}
        <div className="grid gap-4 lg:grid-cols-2" aria-hidden="true">
          <div ref={probeRef} className="h-0" />
        </div>

        {testResult && (
          <div className="mt-4 border-t border-border pt-4">
            {/* DEUX colonnes : à gauche le diagnostic du test, à droite la série
                avec ses tendances ajustées de part et d'autre de la rupture.
                La première dit OÙ ; la seconde montre CE QUI change. */}
            <div className="grid gap-4 lg:grid-cols-2">
              {testResult.svg && (
                <div>
                  <div className="text-[12px] font-medium text-muted mb-1.5">
                    {t('breaks.fTrajectory')}
                  </div>
                  <SvgFrame svg={testResult.svg} height={230} name="rupture_statistique_f" />
                </div>
              )}
              {testResult.svg_bic && (
                <div>
                  <div className="text-[12px] font-medium text-muted mb-1.5">
                    {t('breaks.bicChoice')}
                  </div>
                  <SvgFrame svg={testResult.svg_bic} height={230} name="rupture_bic" />
                </div>
              )}
              {testResult.svg_segments && (
                <div>
                  <div className="text-[12px] font-medium text-muted mb-1.5">
                    {t('breaks.segmentsPlot')}
                  </div>
                  <SvgFrame svg={testResult.svg_segments} height={230} name="rupture_tendances" />
                </div>
              )}
            </div>

            {/* LA TABLE DES CRITERES. Elle etait deja sur le fil (champ `table`)
                et personne ne la lisait : le nombre de ruptures se lisait donc
                sur un graphique a echelles libres, ou une courbe presque plate
                parait accidentee. */}
            {asArray(testResult.table).length > 0 && (
              <div className="mt-4">
                <div className="text-[12px] font-medium text-muted mb-1.5">
                  {t('breaks.criteriaComparison')}
                </div>
                <div className="overflow-x-auto rounded-token-md border border-border">
                  <table className="w-full text-[12.5px]">
                    <thead>
                      <tr className="bg-surface-2 text-subtle">
                        <th className="text-left font-medium px-3 py-2">{t('breaks.colBreaks')}</th>
                        <th className="text-right font-medium px-3 py-2">RSS</th>
                        <th className="text-right font-medium px-3 py-2">{t('breaks.colGain')}</th>
                        <th className="text-right font-medium px-3 py-2">BIC</th>
                        <th className="text-right font-medium px-3 py-2">LWZ</th>
                        <th className="text-left font-medium px-3 py-2">{t('breaks.colKept')}</th>
                      </tr>
                    </thead>
                    <tbody className="divide-y divide-border">
                      {asArray(testResult.table).map((row) => (
                        <tr key={row.n_breaks}
                            className={cn(row.optimal && 'bg-accent-weak')}>
                          <td className="px-3 py-1.5 font-mono tabular-nums text-fg">{row.n_breaks}</td>
                          <td className="px-3 py-1.5 text-right font-mono tabular-nums text-muted">{fmtNum(row.RSS)}</td>
                          <td className="px-3 py-1.5 text-right font-mono tabular-nums text-muted">{fmtPct(row.rss_gain)}</td>
                          <td className="px-3 py-1.5 text-right font-mono tabular-nums text-muted">{fmtNum(row.BIC)}</td>
                          <td className="px-3 py-1.5 text-right font-mono tabular-nums text-muted">{fmtNum(row.LWZ)}</td>
                          <td className="px-3 py-1.5">
                            <span className="inline-flex flex-wrap gap-1">
                              {row.optimal && <Badge tone="accent">{t('breaks.badgeKept')}</Badge>}
                              {row.best_lwz && !row.optimal && <Badge tone="neutral">LWZ</Badge>}
                              {row.best_bic && <Badge tone="neutral">BIC</Badge>}
                            </span>
                          </td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
                <p className="mt-2 text-[11.5px] text-subtle leading-relaxed">
                  {t('breaks.criteriaNoteBefore')}<span className="font-mono">strucchange</span>{t('breaks.criteriaNoteAfter')}
                </p>
              </div>
            )}

            {/* Le pont vers la zone de decision : les dates etaient calculees,
                envoyees, et jamais affichees. Il fallait les lire sur un trait
                vertical puis les retaper a la main. */}
            {(asArray(testResult.breaks).length > 0 || testResult.break_date) && (
              <div className="mt-4 rounded-token-md border border-border p-4">
                <div className="flex flex-wrap items-center gap-2 mb-2">
                  <span className="eyebrow flex-1">{t('breaks.testDatesEyebrow')}</span>
                  <Button size="sm" variant="secondary" icon={Plus} onClick={reportTestDates}>
                    {t('breaks.reportToDecide')}
                  </Button>
                </div>
                <ul className="space-y-1">
                  {(asArray(testResult.breaks).length > 0
                    ? asArray(testResult.breaks)
                    : [{ date: testResult.break_date }]
                  ).map((b) => (
                    <li key={b.date} className="flex flex-wrap items-baseline gap-2 text-[12.5px]">
                      <span className="font-mono text-fg">{b.date}</span>
                      {b.ci_low && b.ci_high && (
                        <span className="text-subtle">
                          {t('breaks.uncertainDate')} <span className="font-mono">{b.ci_low}</span> {t('breaks.uncertainAnd')}{' '}
                          <span className="font-mono">{b.ci_high}</span>
                        </span>
                      )}
                    </li>
                  ))}
                </ul>
              </div>
            )}

            {/* Bloc unique de lecture : verdict, hypothèses, puis le rappel que
                la rupture reste candidate. Ces textes étaient auparavant
                dispersés (l'un incrusté dans le graphique, l'autre en bandeau
                tout en haut de la page). */}
            <div className="mt-4 rounded-token-md border border-border bg-surface-2 p-4 space-y-2.5">
              <p className="text-[13px] text-fg leading-relaxed">{testResult.verdict_fr}</p>
              {testResult.h0_fr && (
                <p className="text-[12px] text-subtle leading-relaxed">
                  <span className="font-medium">{t('breaks.h0Label')}</span> {testResult.h0_fr}{' · '}
                  <span className="font-medium">{t('breaks.h1Label')}</span> {testResult.h1_fr}
                </p>
              )}
              {testResult.svg && (
                <p className="text-[12px] text-subtle leading-relaxed">
                  {t('breaks.plotLegend')}
                </p>
              )}
              <div className="pt-2.5 border-t border-border flex items-start gap-1.5">
                <p className="text-[12.5px] text-fg leading-relaxed flex-1">
                  <span className="font-medium">{t('breaks.stillCandidatesStrong')}</span>{' '}
                  {t('breaks.stillCandidatesRest')}
                </p>
                <InfoPopover entry={prepareInfo.breaks_verdict_deferred} />
              </div>
            </div>
          </div>
        )}
      </Card>

      {/* Décision */}
      <Card className="p-5 mt-4">
        <span className="eyebrow">{t('breaks.decideEyebrow')}</span>
        <div className="mt-3 flex flex-wrap items-end gap-3">
          <div className="w-40">
            <Label htmlFor="kind">{t('breaks.dummyKind')}</Label>
            <Select id="kind" value={kind} onChange={(e) => setKind(e.target.value)}>
              <option value="level">{t('breaks.kindLevel')}</option>
              <option value="trend">{t('breaks.kindTrend')}</option>
            </Select>
          </div>
          <Button size="sm" icon={Check} loading={deciding} onClick={() => decide('conserver_candidat')}
            disabled={Object.values(selected).filter(Boolean).length === 0}>{t('breaks.keepAsCandidate')}</Button>
          <Button size="sm" variant="secondary" icon={X} loading={deciding} onClick={() => decide('ecarter')}
            disabled={Object.values(selected).filter(Boolean).length === 0}>{t('breaks.discard')}</Button>
          <Button size="sm" variant="ghost" icon={Ban} loading={deciding} onClick={() => decide('aucune_action')}>{t('breaks.noAction')}</Button>
        </div>
        {decided && (
          <div className="mt-3 flex items-center gap-2 text-[13px] text-[var(--success)]">
            <Check size={16} strokeWidth={2} /> {decided.decision_fr}
          </div>
        )}
      </Card>
      {/* Lecture TRANSVERSALE : une date partagee par plusieurs series ne se
          lit pas comme une suite d'accidents independants. */}
      {multivariate && <CommonBreaksCard sid={sid} refreshKey={decided ? 1 : 0} />}

    </Section>
  )
}
