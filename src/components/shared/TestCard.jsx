/* =============================================================================
   ISSEA Time Series Studio — TestCard (test statistique : H0 / H1 / verdict)
   -----------------------------------------------------------------------------
   Présentation homogène d'un test d'hypothèse (UX §6 : chaque résultat expliqué,
   H0/H1 et verdict en clair). Réutilisable par toutes les étapes.

   Props :
     - name      : nom du test (ex. « Test de Kruskal-Wallis »)
     - h0, h1    : formulations des hypothèses (français)
     - stats     : [{ label, value }] — statistiques chiffrées (mono, tabular)
     - pValue    : nombre (affiché à part, mis en avant)
     - reject    : bool — H0 rejetée ? (pilote la couleur du verdict)
     - verdict   : phrase de conclusion en français
     - info      : node facultatif (ex. <InfoPopover/>) posé près du titre
     - testId    : identifiant stable du test (ex. l'`id` renvoyé par le backend :
                   "ljung_box", "jarque_bera"…) — sert de namespace de cache à
                   l'interprétation IA. Facultatif : à défaut, dérivé de `name`.
     - aiInterpret : false pour désactiver le bouton ⓘ✨ (par défaut affiché dès
                   que le test a un verdict à expliquer).

   L'interprétation IA (P10 · TS-110) est branchée ICI, une fois pour toutes :
   chaque TestCard de l'application porte désormais le bouton ⓘ✨, sans qu'aucun
   appelant n'ait à s'en soucier. Les FAITS transmis au backend sont ceux-là
   mêmes affichés à l'écran (name/h0/h1/stats/pValue/verdict) — jamais de
   données brutes, jamais rien que l'utilisateur ne puisse déjà vérifier au-
   dessus du bouton (TS-001 §4.10 : le résultat calculé prime, toujours affiché
   en premier, le bouton n'apparaît qu'À CÔTÉ de lui).
   ========================================================================== */

import { useTranslation } from 'react-i18next'
import { FlaskConical } from 'lucide-react'
import { cn } from './ui.jsx'
import AiInterpretButton from './AiInterpretButton.jsx'

function fmtP(p) {
  /* `isFinite` COERCE : isFinite('0.05') vaut true, et `.toFixed` explose alors
     sur une chaine. Le backend peut servir un nombre en chaine (piege jsonlite),
     donc on convertit avant de tester, au lieu de faire confiance au type. */
  const n = typeof p === 'number' ? p : Number(p)
  if (p == null || p === '' || !Number.isFinite(n)) return '—'
  if (n < 0.001) return n.toExponential(2)
  return n.toFixed(3)
}

/* Identifiant lisible et stable dérivé du nom du test (repli si `testId`
   n'est pas fourni par l'appelant). Ne sert qu'au NAMESPACE du cache backend
   (ai_cache_key combine id + empreinte des faits) — pas besoin d'unicité
   absolue, seulement de stabilité d'un rendu à l'autre. */
function slugify(s) {
  return String(s || 'test')
    .normalize('NFD').replace(/[̀-ͯ]/g, '') // diacritiques (é → e…)
    .toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/(^-|-$)/g, '') || 'test'
}

export default function TestCard({
  name, h0, h1, stats = [], pValue, reject, verdict, info = null,
  testId = null, aiInterpret = true,
}) {
  const { t } = useTranslation('common')
  const tone = reject ? 'var(--danger)' : 'var(--success)'

  // Faits transmis à l'assistant : EXACTEMENT ce que la carte affiche déjà, mis
  // en forme identique (mêmes arrondis de p-value que l'écran) — aucune donnée
  // que l'utilisateur ne pourrait déjà lire au-dessus du bouton.
  const aiFacts = [
    h0 && { label_fr: 'H0', value_fr: h0 },
    h1 && { label_fr: 'H1', value_fr: h1 },
    ...stats.map((s) => ({ label_fr: s.label, value_fr: String(s.value) })),
    pValue != null && { label_fr: 'p-value', value_fr: fmtP(pValue) },
    reject != null && { label_fr: t('test.verdictLabel'),
                        value_fr: reject ? t('test.h0Rejected') : t('test.h0NotRejected') },
    verdict && { label_fr: t('test.readingLabel'), value_fr: verdict },
  ].filter(Boolean)

  // Rien à interpréter sur une carte sans verdict ni hypothèses (ex. squelette
  // vide en attente de calcul) : le bouton ne s'affiche que si le test a
  // réellement produit quelque chose.
  const canInterpret = aiInterpret && (h0 || verdict) && aiFacts.length > 0

  return (
    <section className="rounded-token-md border border-border bg-surface shadow-token-sm overflow-hidden">
      <header className="flex items-center gap-2 px-4 py-3 border-b border-border">
        <span className="grid place-items-center w-6 h-6 rounded-token bg-surface-2 text-muted shrink-0">
          <FlaskConical size={14} strokeWidth={1.9} />
        </span>
        <h3 className="text-[13.5px] font-semibold text-fg flex-1">{name}</h3>
        {info}
        {canInterpret && (
          <AiInterpretButton
            kind="test"
            id={testId || slugify(name)}
            facts={aiFacts}
            label={t('test.interpret', { name: name || t('test.thisTest') })}
          />
        )}
      </header>

      <div className="p-4 space-y-3">
        <dl className="grid grid-cols-[auto_1fr] gap-x-3 gap-y-1.5 text-[12.5px]">
          <dt className="font-mono text-subtle">H0</dt>
          <dd className="text-muted leading-snug">{h0}</dd>
          <dt className="font-mono text-subtle">H1</dt>
          <dd className="text-muted leading-snug">{h1}</dd>
        </dl>

        {(stats.length > 0 || pValue != null) && (
          <div className="flex flex-wrap gap-x-5 gap-y-2 pt-1">
            {stats.map((s, i) => (
              <div key={i}>
                <div className="text-[10.5px] uppercase tracking-wide text-subtle">{s.label}</div>
                <div className="font-mono tabular-nums text-[14px] text-fg">{s.value}</div>
              </div>
            ))}
            {pValue != null && (
              <div>
                <div className="text-[10.5px] uppercase tracking-wide text-subtle">p-value</div>
                <div className="font-mono tabular-nums text-[14px]" style={{ color: tone }}>{fmtP(pValue)}</div>
              </div>
            )}
          </div>
        )}

        {verdict && (
          <div
            className="flex items-start gap-2 rounded-token bg-surface-2 px-3 py-2 text-[12.5px] text-fg leading-relaxed"
            style={{ borderLeft: `3px solid ${tone}` }}
          >
            <span className={cn('font-semibold shrink-0')} style={{ color: tone }}>
              {/* Le deux-points est précédé d'une espace fine en français, de rien
                  en anglais : la ponctuation fait partie de la traduction. */}
              {reject ? t('test.h0Rejected') : t('test.h0NotRejected')}{t('test.labelSeparator')}
            </span>
            <span className="text-muted">{verdict}</span>
          </div>
        )}
      </div>
    </section>
  )
}
