/* =============================================================================
   ISSEA Time Series Studio — À propos (+ avis)
   -----------------------------------------------------------------------------
   - Présentation éditoriale de la plateforme (TS-000 : vision, parcours, mémoire
     d'analyse, garde-fous).
   - « Votre avis » : sélecteur d'étoiles accessible + commentaire + envoi.
   - « Ils en parlent » : note moyenne + avis récents.

   Les avis passent par /api/reviews (P0-4). Tant que le backend n'est pas lancé,
   l'envoi affiche une erreur claire et la liste montre un état vide — aucun avis
   n'est inventé.
   ========================================================================== */

import { useCallback, useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { Star, Send, Compass, Brain, Lock, GraduationCap } from 'lucide-react'
import { api } from '../lib/api.js'
import Footer from '../components/landing/Footer.jsx'
import { Card, Button, Textarea, Alert, Skeleton, useToast, cn } from '../components/shared/ui.jsx'

const PILLAR_KEYS = [
  { icon: Compass, key: 'journey' },
  { icon: Brain, key: 'memory' },
  { icon: Lock, key: 'guardrails' },
  { icon: GraduationCap, key: 'pedagogy' },
]

export default function About() {
  const { t } = useTranslation('about')

  return (
    <main className="bg-canvas text-fg">
      {/* En-tête éditorial */}
      <section className="relative overflow-hidden border-b border-border bg-surface-2">
        <div aria-hidden className="bg-issea pointer-events-none absolute inset-0 hidden md:block" />
        <div className="relative max-w-[860px] mx-auto px-5 lg:px-8 py-16 lg:py-20">
          <div className="eyebrow mb-3">{t('eyebrow')}</div>
          <h1 className="text-[32px] lg:text-[44px] font-semibold leading-[1.08] tracking-[-0.02em] text-fg">
            {t('hero.title')}
          </h1>
          <p className="mt-5 text-[16px] lg:text-[17px] text-muted leading-relaxed max-w-2xl">
            {t('hero.bodyBefore')} <span className="text-fg">{t('hero.quote')}</span>
            {t('hero.bodyAfter')}
          </p>
        </div>
      </section>

      {/* Piliers */}
      <section className="border-b border-border">
        <div className="max-w-[860px] mx-auto px-5 lg:px-8 py-16">
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
            {PILLAR_KEYS.map((p) => {
              const Icon = p.icon
              return (
                <div key={p.key} className="rounded-token-md border border-border bg-surface p-6 shadow-token-sm">
                  <span className="grid place-items-center w-10 h-10 rounded-token mb-4 bg-accent-weak text-accent">
                    <Icon size={19} strokeWidth={1.75} />
                  </span>
                  <h2 className="text-[16px] font-semibold tracking-tight text-fg mb-1.5">
                    {t(`pillars.${p.key}.title`)}
                  </h2>
                  <p className="text-[13.5px] text-muted leading-relaxed">{t(`pillars.${p.key}.text`)}</p>
                </div>
              )
            })}
          </div>
        </div>
      </section>

      {/* Auteur */}
      <section className="border-b border-border">
        <div className="max-w-[860px] mx-auto px-5 lg:px-8 py-16">
          <div className="eyebrow mb-3">{t('author.eyebrow')}</div>
          <h2 className="text-[24px] font-semibold tracking-tight text-fg mb-4">
            {t('author.title')}
          </h2>
          {/* Portrait à gauche, texte à droite. Sous le point de rupture `sm`,
              la grille repasse à une colonne : la photo se place AU-DESSUS du
              texte au lieu de lui voler la largeur sur un écran de téléphone.
              L'image garde son ratio natif (338 x 370) : `h-auto` plutôt qu'un
              `aspect-*` forcé, donc aucun recadrage du visage. */}
          <div className="grid grid-cols-1 sm:grid-cols-[190px_1fr] gap-8 items-start">
            <figure className="max-w-[190px]">
              <img
                src="/YBJ.png"
                alt={t('author.photoAlt')}
                className="w-full h-auto rounded-token-md border border-border shadow-token-sm"
              />
              <figcaption className="mt-3">
                <span className="block text-[13px] font-medium text-fg leading-snug">
                  {t('author.cardName')}
                </span>
                <span className="block text-[11.5px] text-subtle leading-snug mt-0.5">
                  {t('author.cardRole')}
                </span>
                <span className="block text-[11.5px] text-subtle leading-snug">
                  {t('author.cardPromo')}
                </span>
              </figcaption>
            </figure>
            <div className="text-[14px] text-muted leading-relaxed space-y-3">
              <p>
                {t('author.p1Before')}<span className="text-fg font-medium">{t('author.name')}</span>
                {t('author.p1After')}
              </p>
              <p>{t('author.p2')}</p>
              <p>{t('author.p3')}</p>
            </div>
          </div>
        </div>
      </section>

      {/* Avis */}
      <section className="border-b border-border">
        <div className="max-w-[860px] mx-auto px-5 lg:px-8 py-16 grid grid-cols-1 lg:grid-cols-2 gap-8 items-start">
          <ReviewForm />
          <ReviewList />
        </div>
      </section>

      <Footer />
    </main>
  )
}

/* -------- Formulaire d'avis -------------------------------------------------*/
function ReviewForm() {
  const { t } = useTranslation('about')
  const toast = useToast()
  const [rating, setRating] = useState(0)
  const [hover, setHover] = useState(0)
  const [comment, setComment] = useState('')
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState(null)

  async function handleSubmit(e) {
    e.preventDefault()
    setError(null)
    if (rating < 1) {
      setError(t('reviewForm.ratingRequired'))
      return
    }
    setLoading(true)
    try {
      await api.reviews.create(rating, comment.trim())
      toast.show(t('reviewForm.submitSuccess'), { tone: 'success' })
      setRating(0)
      setComment('')
      window.dispatchEvent(new Event('issea-reviews-updated'))
    } catch (err) {
      setError(err?.message || t('reviewForm.submitError'))
    } finally {
      setLoading(false)
    }
  }

  return (
    <div>
      <div className="eyebrow mb-3">{t('reviewForm.eyebrow')}</div>
      <h2 className="text-[22px] font-semibold tracking-tight text-fg mb-1">{t('reviewForm.title')}</h2>
      <p className="text-[14px] text-muted leading-relaxed mb-5">
        {t('reviewForm.subtitle')}
      </p>

      <Card className="p-6">
        <form onSubmit={handleSubmit} className="space-y-5">
          {error && <Alert tone="danger">{error}</Alert>}

          <div>
            <div className="text-[12px] font-medium text-muted mb-2">{t('reviewForm.ratingLabel')}</div>
            <div role="radiogroup" aria-label={t('reviewForm.ratingGroupLabel')} className="flex items-center gap-1.5">
              {[1, 2, 3, 4, 5].map((n) => {
                const active = (hover || rating) >= n
                return (
                  <button
                    key={n}
                    type="button"
                    role="radio"
                    aria-checked={rating === n}
                    aria-label={t('reviewForm.star', { count: n })}
                    onClick={() => setRating(n)}
                    onMouseEnter={() => setHover(n)}
                    onMouseLeave={() => setHover(0)}
                    className="p-1 rounded-token transition-transform duration-token hover:scale-110 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[var(--ring)]"
                  >
                    <Star
                      size={26}
                      strokeWidth={1.6}
                      className={cn('transition-colors duration-token', active ? 'text-[var(--warning)]' : 'text-subtle')}
                      style={active ? { fill: 'var(--warning)' } : undefined}
                    />
                  </button>
                )
              })}
            </div>
          </div>

          <div>
            <div className="text-[12px] font-medium text-muted mb-1.5">{t('reviewForm.commentLabel')}</div>
            <Textarea
              rows={4}
              maxLength={1000}
              value={comment}
              onChange={(e) => setComment(e.target.value)}
              placeholder={t('reviewForm.commentPlaceholder')}
            />
            <div className="mt-1 text-right text-[11px] text-subtle font-mono">{comment.length} / 1000</div>
          </div>

          <Button type="submit" icon={Send} loading={loading}>
            {t('reviewForm.submit')}
          </Button>
        </form>
      </Card>
    </div>
  )
}

/* -------- Liste des avis récents --------------------------------------------*/
function ReviewList() {
  const { t } = useTranslation('about')
  const [data, setData] = useState(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState(false)

  const load = useCallback(async () => {
    setLoading(true)
    setError(false)
    try {
      const res = await api.reviews.list(10)
      setData(res)
    } catch {
      setError(true)
      setData(null)
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => {
    load()
    const onUpdate = () => load()
    window.addEventListener('issea-reviews-updated', onUpdate)
    return () => window.removeEventListener('issea-reviews-updated', onUpdate)
  }, [load])

  const reviews = data?.reviews || []
  const average = data?.average ?? null
  const count = data?.count ?? 0

  return (
    <div>
      <div className="eyebrow mb-3">{t('reviewList.eyebrow')}</div>
      <div className="flex items-baseline gap-3 mb-5">
        <span className="font-mono text-[36px] leading-none text-fg">
          {average != null ? Number(average).toFixed(1) : '—'}
        </span>
        <div className="flex flex-col">
          <StarRow value={average || 0} />
          <span className="text-[12px] text-muted mt-1">
            {count > 0 ? t('reviewList.count', { count }) : t('reviewList.noReviewsYet')}
          </span>
        </div>
      </div>

      {loading ? (
        <div className="space-y-3">
          <Skeleton height={72} className="rounded-token-md" />
          <Skeleton height={72} className="rounded-token-md" />
        </div>
      ) : error || reviews.length === 0 ? (
        <Card className="p-6 text-center">
          <p className="text-[13px] text-muted leading-relaxed">
            {t('reviewList.empty')}
          </p>
        </Card>
      ) : (
        <div className="space-y-3">
          {reviews.map((r, i) => (
            <Card key={r.id ?? i} className="p-4">
              <div className="flex items-center justify-between mb-1.5">
                <StarRow value={r.rating} size={14} />
                <span className="text-[11px] font-mono text-subtle">{r.email_masked || t('reviewList.anonymous')}</span>
              </div>
              {r.comment && <p className="text-[13px] text-fg leading-relaxed">{r.comment}</p>}
            </Card>
          ))}
        </div>
      )}
    </div>
  )
}

function StarRow({ value = 0, size = 16 }) {
  const { t } = useTranslation('about')
  return (
    <div className="flex items-center gap-0.5" aria-label={t('reviewList.ratingOutOf5', { value: Number(value).toFixed(1) })}>
      {[1, 2, 3, 4, 5].map((n) => {
        const active = value >= n - 0.5
        return (
          <Star
            key={n}
            size={size}
            strokeWidth={1.6}
            className={active ? 'text-[var(--warning)]' : 'text-subtle'}
            style={active ? { fill: 'var(--warning)' } : undefined}
          />
        )
      })}
    </div>
  )
}
