/* =============================================================================
   ISSEA Time Series Studio — Carte de l'assistant IA (P10 / TS-110)
   -----------------------------------------------------------------------------
   Une carte, DEUX fonctions symétriques :

     « Poser une question » — l'UTILISATEUR interroge l'assistant. Deux voies :
        · la BANQUE : questions pré-rédigées, affichées seulement si elles ont du
          sens pour CETTE analyse (prédicat côté serveur), libellés remplis des
          vraies valeurs (« Pourquoi p = 0 et q = 1 ? »). Réponse en trois
          couches : faits, rédaction, fiche méthodologique (voir AiAnswer.jsx).
          FONCTIONNE SANS CLÉ : faits et fiche sont servis quoi qu'il arrive.
        · la QUESTION LIBRE : ce que l'utilisateur écrit lui-même. La banque
          couvre le fréquent, elle n'a jamais eu vocation à couvrir TOUT — un
          assistant qui ne répond qu'à des questions prévues d'avance n'est pas
          un assistant, c'est un sommaire. Faute de fiche de repli, cette voie
          dépend réellement du modèle : sans clé, elle le dit.

     « Approfondir » — l'ASSISTANT interroge l'utilisateur (questions socratiques
        de fin d'étape). Dépend réellement du modèle : sans clé, la carte le dit.

   Cette carte est déjà posée sur toutes les étapes du parcours : la brancher ici
   suffit à l'activer partout. D'où son autonomie — elle lit la session et son
   propre état, sans que chaque page ait à s'en occuper.

   RÈGLE PRODUIT (TS-001 §4.10) : aucun appel automatique. Rien ne part sans un
   clic. Les résultats calculés de l'étape restent toujours affichés avant et
   indépendamment de cette carte.
   ========================================================================== */

import { useCallback, useEffect, useState } from 'react'
import { Sparkles, MessageCircleQuestion, CornerDownLeft } from 'lucide-react'
import { Button, Skeleton, Alert, Input } from './ui.jsx'
import AiAnswer from './AiAnswer.jsx'
import { useJourney } from '../../context/JourneyContext.jsx'
import { api } from '../../lib/api.js'
import { asArray } from '../econometrics/util.js'

/* Identifiant réservé à la question libre : il n'existe dans aucune banque, donc
   aucune pastille ne peut s'allumer par erreur quand c'est elle qui répond. */
const FREE_ID = '__question_libre__'

export default function AiQuestionsCard({ step = null }) {
  const { sid } = useJourney()

  const [tab, setTab] = useState('ask') // ask | socratic
  const [status, setStatus] = useState(null)
  const [bank, setBank] = useState([])
  const [loading, setLoading] = useState(true)

  const [askId, setAskId] = useState(null)
  const [freeQ, setFreeQ] = useState('')
  const [askResult, setAskResult] = useState(null)
  const [askLoading, setAskLoading] = useState(false)
  const [askError, setAskError] = useState(null)

  const [socratic, setSocratic] = useState([])
  const [socLoading, setSocLoading] = useState(false)
  const [socError, setSocError] = useState(null)

  /* Chargement de l'état + de la banque. C'est le SEUL appel automatique, et il
     ne consomme rien : il lit des prédicats côté serveur, pas le modèle. */
  useEffect(() => {
    let alive = true
    async function load() {
      if (!sid) {
        setLoading(false)
        return
      }
      try {
        const [st, qs] = await Promise.all([
          api.ai.status().catch(() => null),
          api.ai.questions(sid, step).catch(() => null),
        ])
        if (!alive) return
        setStatus(st)
        setBank(asArray(qs?.questions))
      } catch {
        /* l'assistant reste simplement inactif */
      } finally {
        if (alive) setLoading(false)
      }
    }
    load()
    return () => {
      alive = false
    }
  }, [sid, step])

  const ask = useCallback(
    async (id) => {
      if (!sid) return
      setAskId(id)
      setAskLoading(true)
      setAskError(null)
      setAskResult(null)
      try {
        const r = await api.ai.answer({ sid, question_id: id })
        setAskResult(r)
      } catch (e) {
        setAskError(e?.message || 'La réponse n’a pas pu être obtenue.')
      } finally {
        setAskLoading(false)
      }
    },
    [sid],
  )

  /* Question LIBRE. Elle partage volontairement l'emplacement de réponse avec la
     banque : empiler deux réponses longues l'une sous l'autre est exactement ce
     qu'on cherche à éviter ici. `askId` passe à FREE_ID pour que la pastille de
     banque active se désélectionne. */
  const askFree = useCallback(
    async (e) => {
      e?.preventDefault?.()
      const q = freeQ.trim()
      if (!sid || !q) return
      setAskId(FREE_ID)
      setAskLoading(true)
      setAskError(null)
      setAskResult(null)
      try {
        const r = await api.ai.ask({ sid, question: q, step: step || undefined })
        setAskResult(r)
      } catch (e2) {
        setAskError(e2?.message || 'La réponse n’a pas pu être obtenue.')
      } finally {
        setAskLoading(false)
      }
    },
    [sid, step, freeQ],
  )

  const generate = useCallback(async () => {
    if (!sid || !step) return
    setSocLoading(true)
    setSocError(null)
    try {
      const r = await api.ai.socratic(sid, step)
      setSocratic(asArray(r?.questions))
    } catch (e) {
      setSocError(e?.message || 'La génération a échoué.')
    } finally {
      setSocLoading(false)
    }
  }, [sid, step])

  const llmOk = !!status?.available
  const hasBank = bank.length > 0
  // L'onglet « Poser une question » ne disparaît plus quand la banque est vide :
  // il porte désormais le champ de saisie libre, qui n'a besoin d'aucune banque.
  const activeTab = tab

  return (
    <section
      className="rounded-token-md border shadow-token-sm"
      style={{ borderColor: 'var(--accent-weak-border)', backgroundColor: 'var(--accent-weak)' }}
    >
      <header
        className="flex items-center justify-between gap-3 px-5 py-3.5 border-b"
        style={{ borderColor: 'var(--accent-weak-border)' }}
      >
        <div className="flex items-center gap-2.5 min-w-0">
          <span className="grid place-items-center w-7 h-7 rounded-token bg-surface text-accent shrink-0">
            <Sparkles size={15} strokeWidth={1.9} />
          </span>
          <div className="min-w-0">
            <h3 className="text-[14px] font-semibold text-fg">Assistant</h3>
            <p className="text-[12px] text-muted">
              {llmOk ? 'Facultatif · les résultats calculés font foi' : 'Facultatif · rédaction indisponible'}
            </p>
          </div>
        </div>

        {/* Deux fonctions symétriques : vous questionnez / on vous questionne */}
        <div className="flex items-center gap-1 rounded-token bg-surface p-0.5 shrink-0">
          {[
            { id: 'ask', label: 'Poser une question' },
            { id: 'socratic', label: 'Approfondir' },
          ].map((t) => (
            <button
              key={t.id}
              onClick={() => setTab(t.id)}
              className="text-[12px] px-2.5 py-1 rounded-[6px] transition-colors"
              style={
                activeTab === t.id
                  ? { backgroundColor: 'var(--accent)', color: 'var(--accent-fg)' }
                  : { color: 'var(--fg-muted)' }
              }
            >
              {t.label}
            </button>
          ))}
        </div>
      </header>

      <div className="p-5">
        {loading ? (
          <Skeleton height={72} />
        ) : activeTab === 'ask' ? (
          <div className="space-y-4">
            {hasBank && (
              <>
                <p className="text-[13px] text-muted leading-relaxed">
                  Ces questions portent sur <strong className="text-fg font-medium">votre</strong> analyse
                  et citent vos propres valeurs.
                </p>
                <div className="flex flex-wrap gap-2">
                  {bank.map((q) => (
                    <button
                      key={q.id}
                      onClick={() => ask(q.id)}
                      disabled={askLoading}
                      className="text-[12.5px] text-left px-3 py-1.5 rounded-full border bg-surface text-fg hover:border-[var(--accent)] transition-colors disabled:opacity-50"
                      style={{
                        borderColor: askId === q.id ? 'var(--accent)' : 'var(--border)',
                        color: askId === q.id ? 'var(--accent)' : undefined,
                      }}
                    >
                      {q.label_fr}
                    </button>
                  ))}
                </div>
              </>
            )}

            {/* Question LIBRE : la banque propose, elle ne dispose pas. */}
            <form
              onSubmit={askFree}
              className={hasBank ? 'pt-4 border-t' : ''}
              style={hasBank ? { borderColor: 'var(--accent-weak-border)' } : undefined}
            >
              <label htmlFor="ai-free-question" className="block text-[13px] text-muted leading-relaxed mb-2">
                {hasBank ? 'Ou posez la vôtre :' : 'Posez votre question sur cette analyse :'}
              </label>
              <div className="flex flex-wrap gap-2">
                <Input
                  id="ai-free-question"
                  className="flex-1 min-w-[16rem]"
                  value={freeQ}
                  onChange={(e) => setFreeQ(e.target.value)}
                  placeholder="Pourquoi ma série est-elle TS alors que les autres sont DS ?"
                  maxLength={500}
                  disabled={askLoading || !llmOk}
                />
                <Button
                  type="submit"
                  size="sm"
                  icon={CornerDownLeft}
                  loading={askLoading && askId === FREE_ID}
                  disabled={askLoading || !llmOk || !freeQ.trim()}
                >
                  Demander
                </Button>
              </div>
              {!llmOk && (
                <p className="mt-2 text-[12px] text-subtle leading-relaxed">
                  {status?.reason_fr || "L'assistant n'est pas configuré sur ce serveur."}{' '}
                  Une question libre a besoin du modèle pour être rédigée
                  {hasBank ? ' ; les questions ci-dessus, non : elles reposent sur vos résultats et sur des fiches méthodologiques.' : '.'}
                </p>
              )}
            </form>

            {askError && <Alert tone="danger">{askError}</Alert>}
            {askLoading && (
              <div className="space-y-2">
                <Skeleton height={16} />
                <Skeleton height={16} width="90%" />
                <Skeleton height={16} width="70%" />
              </div>
            )}
            {!askLoading && askResult && <AiAnswer result={askResult} />}
          </div>
        ) : (
          <div className="space-y-3">
            {socratic.length > 0 ? (
              <>
                <ul className="space-y-2.5">
                  {socratic.map((q, i) => (
                    <li key={i} className="flex items-start gap-2.5 text-[13px] text-fg leading-relaxed">
                      <span className="font-mono text-[11px] text-accent mt-0.5">
                        {String(i + 1).padStart(2, '0')}
                      </span>
                      <span>{q}</span>
                    </li>
                  ))}
                </ul>
                <p className="text-[11px] text-subtle pt-2 border-t" style={{ borderColor: 'var(--accent-weak-border)' }}>
                  Généré automatiquement, à considérer avec esprit critique.
                </p>
              </>
            ) : !llmOk ? (
              <div className="flex items-start gap-3">
                <MessageCircleQuestion size={18} strokeWidth={1.8} className="text-subtle mt-0.5 shrink-0" />
                <div>
                  <p className="text-[13px] text-fg font-medium">Rédaction automatique indisponible</p>
                  <p className="text-[13px] text-muted leading-relaxed mt-0.5">
                    {status?.reason_fr ||
                      "L'assistant n'est pas configuré sur ce serveur."}{' '}
                    Les questions pré-rédigées de l’onglet « Poser une question » restent utilisables :
                    elles s’appuient sur vos résultats et sur des fiches méthodologiques, pas sur un
                    modèle de langue. Seules la question libre et cet onglet-ci en dépendent.
                  </p>
                </div>
              </div>
            ) : (
              <>
                <p className="text-[13px] text-muted leading-relaxed">
                  Générez des questions qui font réfléchir aux constats de cette étape, avant de
                  passer à la suite.
                </p>
                {socError && <Alert tone="danger">{socError}</Alert>}
                <Button
                  variant="secondary"
                  size="sm"
                  icon={Sparkles}
                  loading={socLoading}
                  disabled={!step}
                  onClick={generate}
                >
                  Générer les questions
                </Button>
              </>
            )}
          </div>
        )}
      </div>
    </section>
  )
}
