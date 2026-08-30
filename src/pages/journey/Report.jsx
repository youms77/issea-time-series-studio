/* =============================================================================
   ISSEA Time Series Studio — Étape 9 : Rapport (P9 / TS-100)
   -----------------------------------------------------------------------------
   « Comment restituer honnêtement ce que j'ai trouvé ? » — deux colonnes :
   à gauche le plan du document (complétude par section, inclure/exclure, titre
   et auteur), à droite les formats et la génération.

   Le document est DÉRIVÉ de la mémoire d'analyse : aucun chiffre n'y est
   recalculé, et une étape non parcourue y est signalée comme non couverte plutôt
   que comblée. C'est la démonstration finale de l'Analysis Context.

   Le téléchargement passe par un fetch() authentifié puis un lien blob : le
   filtre d'auth du backend exige un en-tête Bearer, qu'un <a href> n'enverrait
   pas (voir getBlob() dans lib/api.js).
   ========================================================================== */

import { useCallback, useEffect, useMemo, useRef, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { ShieldCheck } from 'lucide-react'
import PageShell from '../../components/shell/PageShell.jsx'
import ContextBanner from '../../components/shared/ContextBanner.jsx'
import StepSummary from '../../components/shared/StepSummary.jsx'
import AiQuestionsCard from '../../components/shared/AiQuestionsCard.jsx'
import InfoPopover from '../../components/shared/InfoPopover.jsx'
import { Alert, Skeleton, Card, CardBody, useToast } from '../../components/shared/ui.jsx'
import { useJourney } from '../../context/JourneyContext.jsx'
import { findStepById } from '../../lib/journey.js'
import { api } from '../../lib/api.js'
import { asArray } from '../../components/econometrics/util.js'
import PlanPanel from '../../components/report/PlanPanel.jsx'
import FormatsPanel from '../../components/report/FormatsPanel.jsx'
import reportInfo from '../../content/reportInfo.js'

export default function Report() {
  const { t } = useTranslation('report')
  const { sid, refresh } = useJourney()
  const step = findStepById('report')
  const toast = useToast()

  const [preview, setPreview] = useState(null)
  const [loading, setLoading] = useState(true)
  const [loadError, setLoadError] = useState(null)

  const [included, setIncluded] = useState({})
  const [title, setTitle] = useState('')
  const [author, setAuthor] = useState('')

  const [building, setBuilding] = useState(null)
  const [results, setResults] = useState({})
  const [buildError, setBuildError] = useState(null)
  const [downloading, setDownloading] = useState(null)

  /* Les objets blob doivent être révoqués : sans cela, chaque téléchargement
     laisse le fichier entier en mémoire jusqu'au rechargement de la page. */
  const objectUrls = useRef([])
  useEffect(() => () => objectUrls.current.forEach((u) => URL.revokeObjectURL(u)), [])

  const load = useCallback(async () => {
    if (!sid) {
      setLoading(false)
      setLoadError(t('error.noSession'))
      return
    }
    setLoading(true)
    setLoadError(null)
    try {
      const pv = await api.report.preview(sid)
      setPreview(pv)
      /* Toutes les sections cochées par défaut, y compris les non couvertes :
         les exclure serait un choix silencieux à la place de l'utilisateur. */
      const next = {}
      asArray(pv?.sections).forEach((s) => {
        next[s.id] = true
      })
      setIncluded(next)
      if (pv?.title_fr) setTitle(pv.title_fr)
    } catch (e) {
      setLoadError(e?.message || t('error.loadFailed'))
    } finally {
      setLoading(false)
    }
  }, [sid, t])

  useEffect(() => {
    load()
  }, [load])

  const sections = useMemo(() => asArray(preview?.sections), [preview])
  const formats = useMemo(() => asArray(preview?.formats), [preview])
  const gaps = useMemo(() => asArray(preview?.gaps_fr), [preview])

  const nIncluded = sections.filter((s) => included[s.id]).length

  const toggle = useCallback((id) => {
    setIncluded((prev) => ({ ...prev, [id]: !prev[id] }))
    /* Le plan a changé : un rapport déjà généré ne correspond plus à ce que
       montre l'écran. On efface les résultats plutôt que de laisser un bouton
       « Télécharger » qui livrerait un document périmé. */
    setResults({})
    setBuildError(null)
  }, [])

  const build = useCallback(
    async (format) => {
      if (!sid) return
      setBuilding(format)
      setBuildError(null)
      try {
        const chosen = sections.filter((s) => included[s.id]).map((s) => s.id)
        const res = await api.report.build({
          sid,
          format,
          sections: chosen,
          title: title || undefined,
          author: author || undefined,
        })
        setResults((prev) => ({
          ...prev,
          [format]: { token: res.token, filename: res.filename, size_bytes: res.size_bytes },
        }))
        toast.show(t('toast.ready', { filename: res.filename, count: res.n_sections ?? 0 }), {
          tone: 'success',
        })
        refresh?.()
      } catch (e) {
        setBuildError(e?.message || t('error.buildFailed'))
      } finally {
        setBuilding(null)
      }
    },
    [sid, sections, included, title, author, toast, refresh, t],
  )

  const download = useCallback(
    async (format) => {
      const r = results[format]
      if (!r || !sid) return
      setDownloading(format)
      try {
        const blob = await api.report.download(sid, r.token)
        const url = URL.createObjectURL(blob)
        objectUrls.current.push(url)
        const a = document.createElement('a')
        a.href = url
        a.download = r.filename
        document.body.appendChild(a)
        a.click()
        a.remove()
      } catch (e) {
        setBuildError(e?.message || t('error.downloadFailed'))
      } finally {
        setDownloading(null)
      }
    },
    [results, sid, t],
  )

  const findings = useMemo(() => {
    if (!preview) return []
    const count = (c) => sections.filter((s) => s.completeness === c).length
    const done = count('done')
    const partial = count('partial')
    const absent = count('absent')
    const na = count('na')
    /* Les sections « sans objet » sortent du dénominateur : les compter comme
       non couvertes reprocherait à l'analyse une étape qu'elle ne pouvait pas
       faire (l'analyse dynamique sur une série unique, par exemple). */
    const applicable = sections.length - na
    /* StepSummary attend des constats {text, tone}, pas des chaînes. */
    /* Les fragments « partielle(s) » et « non couverte(s) » sont des clés à
       part et non une interpolation de phrase : le français accorde le nom et
       l'anglais non, un gabarit partagé produirait une phrase fausse. */
    const out = [
      {
        tone: absent > 0 ? 'warning' : 'neutral',
        text: t('summary.coverage', {
          done,
          applicable,
          partial: partial > 0 ? t('summary.coveragePartial', { count: partial }) : '',
          absent: absent > 0 ? t('summary.coverageAbsent', { count: absent }) : '',
        }),
      },
      { tone: 'neutral', text: t('summary.noRecompute') },
    ]
    if (absent > 0) {
      out.push({ tone: 'info', text: t('summary.absentAnnounced') })
    }
    if (na > 0) {
      out.push({ tone: 'info', text: t('summary.na', { count: na }) })
    }
    return out
  }, [preview, sections, t])

  return (
    <PageShell
      title={step?.label}
      question={step?.question}
      eyebrow={t('common:step.ofNine', { num: step?.num ?? 9 })}
      description={
        preview?.dataset_fr
          ? t('page.descriptionWithDataset', { dataset: preview.dataset_fr })
          : t('page.description')
      }
    >
      <ContextBanner />

      {loading ? (
        <div className="space-y-4 mt-6">
          <Skeleton height={220} />
          <Skeleton height={160} />
        </div>
      ) : loadError ? (
        <div className="mt-6">
          <Alert tone="warning" title={t('error.unavailable')}>
            {loadError}
          </Alert>
        </div>
      ) : (
        <>
          {gaps.length > 0 && (
            <div className="mt-6">
              <Alert tone="info" title={t('gaps.title')}>
                {gaps.join(' ')}
              </Alert>
            </div>
          )}

          <div className="mt-6 grid grid-cols-1 lg:grid-cols-[minmax(0,1fr)_minmax(0,380px)] gap-6 items-start">
            <PlanPanel
              sections={sections}
              included={included}
              onToggle={toggle}
              title={title}
              author={author}
              onTitleChange={(v) => {
                setTitle(v)
                setResults({})
              }}
              onAuthorChange={(v) => {
                setAuthor(v)
                setResults({})
              }}
              disabled={building !== null}
            />

            <div className="space-y-5">
              {nIncluded === 0 && (
                <Alert tone="warning">{t('noSection')}</Alert>
              )}
              {buildError && (
                <Alert tone="danger" title={t('error.buildTitle')} onClose={() => setBuildError(null)}>
                  {buildError}
                </Alert>
              )}

              <FormatsPanel
                formats={formats}
                building={building}
                results={results}
                onBuild={build}
                onDownload={download}
                downloading={downloading}
                disabled={nIncluded === 0}
              />

              {/* Rappel d'honnêteté (TS-100 §P9-2.3) */}
              <Card>
                <CardBody>
                  <div className="flex items-start gap-3">
                    <span className="grid place-items-center w-7 h-7 rounded-token bg-surface-2 text-muted shrink-0">
                      <ShieldCheck size={15} strokeWidth={1.9} />
                    </span>
                    <div className="min-w-0">
                      <div className="flex items-center gap-2">
                        <h3 className="text-[14px] font-semibold text-fg">{t('credible.title')}</h3>
                        <InfoPopover entry={reportInfo.limites} />
                      </div>
                      <p className="text-[13px] text-muted leading-relaxed mt-1">{t('credible.text')}</p>
                    </div>
                  </div>
                </CardBody>
              </Card>
            </div>
          </div>

          <div className="mt-8 grid grid-cols-1 lg:grid-cols-2 gap-5 items-start">
            <div className="space-y-3">
              <div className="flex items-center gap-2">
                <h3 className="text-[14px] font-semibold text-fg">{t('summary.heading')}</h3>
                <InfoPopover entry={reportInfo.derive} />
              </div>
              <StepSummary
                title={t('summary.title')}
                findings={findings}
                rationale={t('summary.rationale')}
              />
            </div>
            {/* `step` est déjà passé par les autres étapes ; P10 le consommera
                pour extraire du contexte la tranche pertinente. */}
            <AiQuestionsCard step="report" />
          </div>
        </>
      )}
    </PageShell>
  )
}
