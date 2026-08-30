/* =============================================================================
   ISSEA Time Series Studio — Bandeau « Modèles recommandés » (P5 / TS-060)
   -----------------------------------------------------------------------------
   En tête de la page : cartes cliquables portant le NOM du modèle et son type.
   Cliquer ouvre le bon type avec le modèle présélectionné et ses paramètres
   pré-remplis. C'est LA matérialisation du principe « l'analyse guide le modèle ».
   Les recommandations viennent du moteur de règles backend, qui lit la mémoire
   d'analyse (verdict, d/D, p/q, ruptures) — rien n'est inventé ici.

   Les RAISONS de chaque recommandation ne sont plus ici : trois listes à puces
   côte à côte formaient un mur de texte à l'endroit exact où l'on ne fait que
   choisir. Elles reparaissent en entier dans « Description du modèle », une fois
   le choix fait, là où on les lit vraiment.
   ========================================================================== */

import { useTranslation } from 'react-i18next'
import { Sparkles, ArrowRight, Lock } from 'lucide-react'
import { Card, CardBody, Badge, cn } from '../shared/ui.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import { econometricsInfo } from '../../content/econometricsInfo.js'
import { asArray } from './util.js'

// Identifiants de module figés (ils viennent du registre backend) ; seul leur
// libellé affiché suit la langue.
const MODULE_IDS = ['lissage', 'univarie', 'multivarie', 'volatilite', 'avance']

/* Une carte de recommandation. Extraite pour que les deux sections (système et
   série par série) partagent exactement le meme rendu. */
function RecoCard({ r, highlight, onPick }) {
  const { t } = useTranslation('econometrics')
  return (
    <button
      onClick={() => r.available && onPick(r)}
      disabled={!r.available}
      className={cn(
        'group text-left rounded-token-md border p-3.5 transition-all duration-token',
        r.available ? 'border-border bg-surface hover:border-[var(--accent)] hover:shadow-token-sm' : 'border-border bg-surface-2 opacity-60 cursor-not-allowed',
        highlight && r.available && 'border-[var(--accent-weak-border)] bg-accent-weak',
      )}
      title={r.available ? '' : (r.unavailable_reason_fr || '')}
    >
      <div className="flex items-center justify-between gap-2">
        <span className="text-[13.5px] font-semibold text-fg flex items-center gap-1.5 min-w-0">
          <span className="truncate">{r.label}</span>
          {!r.available && <Lock size={12} className="text-subtle shrink-0" />}
        </span>
        <Badge tone={highlight ? 'accent' : 'neutral'}>{MODULE_IDS.includes(r.module) ? t(`modules.${r.module}`) : r.module}</Badge>
      </div>
      {r.available && (
        <div className="mt-2 inline-flex items-center gap-1 text-[12px] font-medium text-accent group-hover:gap-2 transition-all">
          {t('reco.openModel')} <ArrowRight size={13} strokeWidth={2} />
        </div>
      )}
    </button>
  )
}

export default function RecommendationBanner({ data, onPick }) {
  const { t } = useTranslation('econometrics')
  const recs = asArray(data?.recommendations)
  /* DEUX TIERS quand plusieurs séries ont été retenues : le système d'abord, les
     modèles série par série ensuite. Analyser trois variables ensemble est un
     choix, pas un hasard ; les recommander une à une revenait à l'ignorer. Le
     choix reste ouvert, d'où la seconde section plutôt qu'un masquage. */
  const multivar = data?.multivariate === true
  const system = multivar ? recs.filter((r) => r.tier === 'systeme') : []
  const single = multivar ? recs.filter((r) => r.tier !== 'systeme') : recs

  return (
    <Card className="mb-6" elevated>
      <div className="flex items-center gap-2.5 px-5 py-3.5 border-b border-border">
        <span className="grid place-items-center w-7 h-7 rounded-token bg-accent text-[var(--accent-fg)]">
          <Sparkles size={15} strokeWidth={1.9} />
        </span>
        <div className="min-w-0 flex-1">
          <h3 className="text-[14px] font-semibold text-fg flex items-center gap-1.5">
            {multivar ? t('reco.titleMulti') : t('reco.titleSingle')}
            <InfoPopover entry={econometricsInfo.recommendations} />
          </h3>
          {data?.headline_fr && <p className="text-[12px] text-muted truncate">{data.headline_fr}</p>}
        </div>
      </div>
      <CardBody>
        {recs.length === 0 ? (
          <p className="text-[13px] text-muted leading-relaxed">
            {data?.headline_fr || t('reco.none')}
          </p>
        ) : system.length > 0 ? (
          <div className="space-y-5">
            <div>
              <div className="flex flex-wrap items-baseline gap-x-2 mb-2">
                <span className="eyebrow">{t('reco.systemFirst')}</span>
                <span className="text-[12px] text-subtle">
                  {t('reco.systemNote', { count: data?.n_series })}
                </span>
              </div>
              <div className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-3">
                {system.map((r, i) => (
                  <RecoCard key={`${r.model_id}-sys-${i}`} r={r} highlight={i === 0} onPick={onPick} />
                ))}
              </div>
            </div>
            {single.length > 0 && (
              <div>
                <div className="flex flex-wrap items-baseline gap-x-2 mb-2 pt-4 border-t border-border">
                  <span className="eyebrow">{t('reco.oneAtATime')}</span>
                </div>
                <div className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-3">
                  {single.map((r, i) => (
                    <RecoCard key={`${r.model_id}-uni-${i}`} r={r} highlight={false} onPick={onPick} />
                  ))}
                </div>
              </div>
            )}
          </div>
        ) : (
          <>
            {/* Plusieurs séries, mais aucun modèle de système proposé : on dit
                pourquoi, au lieu de laisser croire que la question ne s'est pas posée. */}
            {multivar && data?.system_note_fr && (
              <p className="mb-3 text-[12.5px] text-muted leading-relaxed">{data.system_note_fr}</p>
            )}
            <div className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-3">
              {single.map((r, i) => (
                <RecoCard key={`${r.model_id}-${i}`} r={r} highlight={i === 0} onPick={onPick} />
              ))}
            </div>
          </>
        )}
      </CardBody>
    </Card>
  )
}
