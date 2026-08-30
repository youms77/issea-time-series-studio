/* =============================================================================
   ISSEA Time Series Studio — Plan du rapport (P9 / TS-100)
   -----------------------------------------------------------------------------
   Colonne gauche : sommaire du document avec badge de complétude par section et
   case inclure/exclure, puis titre et auteur.

   Une section « non couverte » reste cochée par défaut : l'exclure est un choix
   de l'utilisateur, pas le nôtre. Un rapport qui dit « l'analyse dynamique n'a
   pas été menée » est plus honnête qu'un rapport où elle a discrètement disparu.
   ========================================================================== */

import { useTranslation } from 'react-i18next'
import { FileText } from 'lucide-react'
import { Card, CardHeader, CardBody, Badge, Input, Label } from '../shared/ui.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import reportInfo from '../../content/reportInfo.js'

/* « na » (sans objet) est distinct de « absent » (non couverte) : une analyse
   dynamique sur une série unique n'a pas été omise, elle est impossible. */
const TONE = { done: 'success', partial: 'warning', absent: 'neutral', na: 'neutral' }

export default function PlanPanel({
  sections = [],
  included = {},
  onToggle,
  title,
  author,
  onTitleChange,
  onAuthorChange,
  disabled = false,
}) {
  const { t } = useTranslation('report')
  const nIncluded = sections.filter((s) => included[s.id]).length

  return (
    <div className="space-y-5">
      <Card>
        <CardHeader
          aside={
            <div className="flex items-center gap-2">
              <span className="text-[12px] text-muted tabular-nums">
                {nIncluded} / {sections.length}
              </span>
              <InfoPopover entry={reportInfo.completude} />
            </div>
          }
        >
          <span className="inline-flex items-center gap-2">
            <FileText size={14} strokeWidth={1.9} className="text-accent" />
            {t('plan.title')}
          </span>
        </CardHeader>
        {/* Liste posée directement dans la Card, sans CardBody : ses rangées
            portent leur propre padding (zone cliquable pleine largeur), et
            cn() ne résout pas les conflits Tailwind — un `p-0` passé à
            CardBody perdrait face à son `p-5`. */}
        <ul>
          {sections.map((s, i) => (
            <li key={s.id} className="border-b border-border last:border-b-0">
              <label
                className="flex items-start gap-3 px-5 py-3 cursor-pointer hover:bg-surface-2 transition-colors"
                style={disabled ? { cursor: 'not-allowed', opacity: 0.6 } : undefined}
              >
                <input
                  type="checkbox"
                  className="mt-1 accent-[var(--accent)]"
                  checked={!!included[s.id]}
                  disabled={disabled}
                  onChange={() => onToggle(s.id)}
                />
                <span className="min-w-0 flex-1">
                  <span className="flex items-center gap-2 flex-wrap">
                    <span className="font-mono text-[11px] text-subtle">
                      {String(i + 1).padStart(2, '0')}
                    </span>
                    <span className="text-[13.5px] text-fg">{s.title_fr}</span>
                    <Badge tone={TONE[s.completeness] || 'neutral'}>{s.completeness_fr}</Badge>
                  </span>
                </span>
              </label>
            </li>
          ))}
        </ul>
      </Card>

      <Card>
        <CardHeader>
          <span className="inline-flex items-center gap-2">{t('plan.headerTitle')}</span>
        </CardHeader>
        <CardBody className="space-y-4">
          <div>
            <Label htmlFor="rep-title" hint={t('plan.titleHint')}>
              {t('plan.titleLabel')}
            </Label>
            <Input
              id="rep-title"
              value={title}
              disabled={disabled}
              placeholder={t('plan.titlePlaceholder')}
              onChange={(e) => onTitleChange(e.target.value)}
            />
          </div>
          <div>
            <Label htmlFor="rep-author" hint={t('plan.authorHint')}>
              {t('plan.authorLabel')}
            </Label>
            <Input
              id="rep-author"
              value={author}
              disabled={disabled}
              placeholder={t('plan.authorPlaceholder')}
              onChange={(e) => onAuthorChange(e.target.value)}
            />
          </div>
        </CardBody>
      </Card>
    </div>
  )
}
