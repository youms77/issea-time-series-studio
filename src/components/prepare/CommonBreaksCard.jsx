/* =============================================================================
   ISSEA Time Series Studio — Ruptures communes à plusieurs séries (k ≥ 2)
   -----------------------------------------------------------------------------
   Les tests de rupture se font série par série. Quand plusieurs séries partagent
   une date, la lecture change du tout au tout : ce n'est plus une accumulation
   d'accidents indépendants, c'est le signe d'un choc commun (une crise, un
   changement de régime de politique économique).

   Ce que ce tableau n'est pas : un test de rupture EN SYSTÈME. Bai (2000) et Qu
   et Perron (2007) estiment conjointement des dates communes, avec leur propre
   machinerie. Ici on rapproche des résultats obtenus séparément, et la carte le
   dit plutôt que de laisser croire à davantage.
   ========================================================================== */

import { useCallback, useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { Layers, Users } from 'lucide-react'
import { Card, Badge, Skeleton } from '../shared/ui.jsx'
import { asArray, asText } from '../../lib/normalize.js'
import { api } from '../../lib/api.js'

export default function CommonBreaksCard({ sid, refreshKey }) {
  const { t } = useTranslation('prepare')
  const [data, setData] = useState(null)
  const [loading, setLoading] = useState(true)

  const load = useCallback(() => {
    if (!sid) return
    setLoading(true)
    api.prepare.commonBreaks({ sid })
      .then(setData)
      .catch(() => setData(null))
      .finally(() => setLoading(false))
  }, [sid])
  useEffect(() => { load() }, [load, refreshKey])

  if (loading) return <Skeleton className="w-full rounded-token-md" height={140} />
  if (!data || data.available === false) return null
  const groups = asArray(data.groups)

  return (
    <Card className="p-5 mt-4">
      <div className="flex flex-wrap items-center gap-2 mb-1">
        <span className="grid place-items-center w-6 h-6 rounded-token bg-accent-weak text-accent shrink-0">
          <Users size={13} strokeWidth={2} />
        </span>
        <span className="eyebrow flex-1">{t('commonBreaks.eyebrow')}</span>
        {data.n_common > 0 && (
          <Badge tone="warning">{t('commonBreaks.sharedDates', { count: data.n_common })}</Badge>
        )}
      </div>

      {groups.length === 0 ? (
        <p className="mt-2 text-[13px] text-muted leading-relaxed">{asText(data.message_fr)}</p>
      ) : (
        <>
          <ul className="mt-3 divide-y divide-border">
            {groups.map((g, i) => (
              <li key={i} className="flex flex-wrap items-baseline gap-x-3 gap-y-1 py-2">
                <span className="font-mono text-[12.5px] text-fg">
                  {g.date_max !== g.date_min ? t('commonBreaks.dateRange', { from: g.date_min, to: g.date_max }) : g.date_min}
                </span>
                {g.common
                  ? <Badge tone="warning"><Layers size={11} strokeWidth={2} /> {t('commonBreaks.common', { count: g.n_series })}</Badge>
                  : <Badge tone="neutral">{t('commonBreaks.ownSeries')}</Badge>}
                <span className="text-[12.5px] text-muted flex-1 min-w-0">
                  {asArray(g.series).join(', ')}
                </span>
                <span className="text-[11.5px] text-subtle">
                  {asArray(g.kinds).map((k) => (k === 'trend' ? t('commonBreaks.kindTrend') : t('commonBreaks.kindLevel'))).join(', ')}
                </span>
              </li>
            ))}
          </ul>
          <p className="mt-3 text-[12px] text-subtle leading-relaxed">{asText(data.message_fr)}</p>
        </>
      )}
    </Card>
  )
}
