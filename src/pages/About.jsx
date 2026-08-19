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
import { Star, Send, Compass, Brain, Lock, GraduationCap } from 'lucide-react'
import { api } from '../lib/api.js'
import Footer from '../components/landing/Footer.jsx'
import { Card, Button, Textarea, Alert, Skeleton, useToast, cn } from '../components/shared/ui.jsx'

const PILLARS = [
  { icon: Compass, title: 'Un parcours, pas des modules', text: 'Neuf étapes ordonnées, de l’import au rapport. Chaque étape s’appuie sur les conclusions des précédentes ; le retour en arrière invalide proprement l’aval.' },
  { icon: Brain, title: 'Une mémoire d’analyse', text: 'Anomalies, transformations, tests et décisions sont journalisés. Cette mémoire recommande les modèles adaptés et alimente le rapport final.' },
  { icon: Lock, title: 'Des garde-fous non négociables', text: 'Jeu de test réservé dès l’import, validation à origine glissante, ruptures réinjectées dans les tests : les comparaisons restent honnêtes.' },
  { icon: GraduationCap, title: 'Une pédagogie active', text: 'Hypothèses H0/H1 explicites, verdicts en français, questions socratiques facultatives : le logiciel enseigne la démarche, il ne la remplace pas.' },
]

export default function About() {
  return (
    <main className="bg-canvas text-fg">
      {/* En-tête éditorial */}
      <section className="relative overflow-hidden border-b border-border bg-surface-2">
        <div aria-hidden className="bg-issea pointer-events-none absolute inset-0 hidden md:block" />
        <div className="relative max-w-[860px] mx-auto px-5 lg:px-8 py-16 lg:py-20">
          <div className="eyebrow mb-3">À propos</div>
          <h1 className="text-[32px] lg:text-[44px] font-semibold leading-[1.08] tracking-[-0.02em] text-fg">
            Une plateforme qui explique la démarche, pas seulement les résultats.
          </h1>
          <p className="mt-5 text-[16px] lg:text-[17px] text-muted leading-relaxed max-w-2xl">
            ISSEA Time Series Studio permet de mener une étude complète de série temporelle, de
            l'import des données au rapport final, sans écrire une ligne de code, tout en
            comprenant chaque décision méthodologique. Son credo, hérité de l'économétrie des
            séries temporelles : <span className="text-fg">« tous les modèles sont faux »</span>,
            et l'essentiel de l'information se gagne dans l'analyse descriptive, avant tout modèle.
          </p>
        </div>
      </section>

      {/* Piliers */}
      <section className="border-b border-border">
        <div className="max-w-[860px] mx-auto px-5 lg:px-8 py-16">
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
            {PILLARS.map((p) => {
              const Icon = p.icon
              return (
                <div key={p.title} className="rounded-token-md border border-border bg-surface p-6 shadow-token-sm">
                  <span className="grid place-items-center w-10 h-10 rounded-token mb-4 bg-accent-weak text-accent">
                    <Icon size={19} strokeWidth={1.75} />
                  </span>
                  <h2 className="text-[16px] font-semibold tracking-tight text-fg mb-1.5">{p.title}</h2>
                  <p className="text-[13.5px] text-muted leading-relaxed">{p.text}</p>
                </div>
              )
            })}
          </div>
        </div>
      </section>

      {/* Auteur */}
      <section className="border-b border-border">
        <div className="max-w-[860px] mx-auto px-5 lg:px-8 py-16">
          <div className="eyebrow mb-3">L'auteur</div>
          <h2 className="text-[24px] font-semibold tracking-tight text-fg mb-4">
            Qui a construit cette plateforme
          </h2>
          <div className="grid grid-cols-1 sm:grid-cols-[auto_1fr] gap-6 items-start">
            <span className="grid place-items-center w-16 h-16 rounded-token-md overflow-hidden border border-border shrink-0">
              <img src="/logo.jpeg" alt="" className="w-full h-full object-cover" />
            </span>
            <div className="text-[14px] text-muted leading-relaxed space-y-3">
              <p>
                Je m'appelle <span className="text-fg font-medium">Jordan Youmbi</span>, élève
                ingénieur statisticien économiste à l'Institut Sous-Régional de Statistique et
                d'Économie Appliquée (ISSEA), à Yaoundé.
              </p>
              <p>
                J'ai conçu et développé ISSEA Time Series Studio dans le cadre de ma formation,
                avec une conviction simple : un étudiant n'apprend pas l'économétrie des séries
                temporelles en obtenant des résultats, mais en comprenant pourquoi chaque test
                vient à ce moment précis de la démarche. C'est pour cela que la plateforme refuse
                les raccourcis, explicite ses hypothèses et assume ses limites plutôt que de les
                masquer derrière un chiffre.
              </p>
              <p>
                Le projet est ouvert aux remarques : le formulaire d'avis ci-dessous et les moyens
                de contact en bas de page mènent directement à moi.
              </p>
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
      setError('Sélectionnez une note (de 1 à 5 étoiles).')
      return
    }
    setLoading(true)
    try {
      await api.reviews.create(rating, comment.trim())
      toast.show('Merci ! Votre avis a bien été envoyé.', { tone: 'success' })
      setRating(0)
      setComment('')
      window.dispatchEvent(new Event('issea-reviews-updated'))
    } catch (err) {
      setError(err?.message || 'Envoi impossible pour le moment.')
    } finally {
      setLoading(false)
    }
  }

  return (
    <div>
      <div className="eyebrow mb-3">Votre avis</div>
      <h2 className="text-[22px] font-semibold tracking-tight text-fg mb-1">Aidez-nous à progresser</h2>
      <p className="text-[14px] text-muted leading-relaxed mb-5">
        Votre retour oriente les prochaines améliorations de la plateforme.
      </p>

      <Card className="p-6">
        <form onSubmit={handleSubmit} className="space-y-5">
          {error && <Alert tone="danger">{error}</Alert>}

          <div>
            <div className="text-[12px] font-medium text-muted mb-2">Votre note</div>
            <div role="radiogroup" aria-label="Note de 1 à 5 étoiles" className="flex items-center gap-1.5">
              {[1, 2, 3, 4, 5].map((n) => {
                const active = (hover || rating) >= n
                return (
                  <button
                    key={n}
                    type="button"
                    role="radio"
                    aria-checked={rating === n}
                    aria-label={`${n} étoile${n > 1 ? 's' : ''}`}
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
            <div className="text-[12px] font-medium text-muted mb-1.5">Commentaire (facultatif)</div>
            <Textarea
              rows={4}
              maxLength={1000}
              value={comment}
              onChange={(e) => setComment(e.target.value)}
              placeholder="Ce qui vous a aidé, ce qui pourrait être amélioré…"
            />
            <div className="mt-1 text-right text-[11px] text-subtle font-mono">{comment.length} / 1000</div>
          </div>

          <Button type="submit" icon={Send} loading={loading}>
            Envoyer mon avis
          </Button>
        </form>
      </Card>
    </div>
  )
}

/* -------- Liste des avis récents --------------------------------------------*/
function ReviewList() {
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
      <div className="eyebrow mb-3">Ils en parlent</div>
      <div className="flex items-baseline gap-3 mb-5">
        <span className="font-mono text-[36px] leading-none text-fg">
          {average != null ? Number(average).toFixed(1) : '—'}
        </span>
        <div className="flex flex-col">
          <StarRow value={average || 0} />
          <span className="text-[12px] text-muted mt-1">
            {count > 0 ? `${count} avis` : 'Aucun avis pour l’instant'}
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
            Soyez le premier à donner votre avis. Les retours récents s'afficheront ici.
          </p>
        </Card>
      ) : (
        <div className="space-y-3">
          {reviews.map((r, i) => (
            <Card key={r.id ?? i} className="p-4">
              <div className="flex items-center justify-between mb-1.5">
                <StarRow value={r.rating} size={14} />
                <span className="text-[11px] font-mono text-subtle">{r.email_masked || 'Anonyme'}</span>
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
  return (
    <div className="flex items-center gap-0.5" aria-label={`${Number(value).toFixed(1)} sur 5`}>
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
