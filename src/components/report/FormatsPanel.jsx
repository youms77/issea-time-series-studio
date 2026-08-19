/* =============================================================================
   ISSEA Time Series Studio — Formats & génération du rapport (P9 / TS-100)
   -----------------------------------------------------------------------------
   Colonne droite : une carte par format. Un format indisponible n'est pas
   masqué — il est grisé AVEC SA RAISON (TS-001 §7 : jamais de plantage, toujours
   un message honnête). Masquer le PDF laisserait croire qu'il n'existe pas ;
   l'afficher grisé avec « Edge ou Chrome n'a pas été trouvé » est actionnable.

   La génération peut prendre plusieurs secondes (les figures sont rendues à cet
   instant) : le bouton passe en chargement et les autres cartes se verrouillent,
   pour éviter deux générations concurrentes sur la même session.
   ========================================================================== */

import { Download, FileCode2, FileType2, FileText, Sparkles } from 'lucide-react'
import { Card, CardBody, Button, Badge, Alert } from '../shared/ui.jsx'
import InfoPopover from '../shared/InfoPopover.jsx'
import reportInfo from '../../content/reportInfo.js'

const ICONS = { html: FileCode2, docx: FileType2, pdf: FileText }

function fmtSize(bytes) {
  if (!Number.isFinite(bytes)) return null
  if (bytes < 1024) return `${bytes} o`
  if (bytes < 1024 * 1024) return `${Math.round(bytes / 1024)} Ko`
  return `${(bytes / (1024 * 1024)).toFixed(1)} Mo`
}

export default function FormatsPanel({
  formats = [],
  building = null, // id du format en cours de génération
  results = {}, // { [format]: { filename, size_bytes } }
  onBuild,
  onDownload,
  downloading = null,
  disabled = false,
}) {
  return (
    <div className="space-y-5">
      <div className="flex items-center justify-between gap-3">
        <h3 className="text-[14px] font-semibold text-fg">Générer le rapport</h3>
        <InfoPopover entry={reportInfo.formats} />
      </div>

      {formats.map((f) => {
        const Icon = ICONS[f.id] || FileText
        const ready = results[f.id]
        const isBuilding = building === f.id
        const locked = disabled || (building !== null && !isBuilding)

        return (
          <Card key={f.id} elevated={f.recommended}>
            <CardBody className="space-y-3.5">
              <div className="flex items-start gap-3">
                <span
                  className="grid place-items-center w-9 h-9 rounded-token shrink-0"
                  style={{
                    backgroundColor: f.available ? 'var(--accent-weak)' : 'var(--surface-2)',
                    color: f.available ? 'var(--accent)' : 'var(--fg-subtle)',
                  }}
                >
                  <Icon size={17} strokeWidth={1.9} />
                </span>
                <div className="min-w-0 flex-1">
                  <div className="flex items-center gap-2 flex-wrap">
                    <span className="text-[14px] font-semibold text-fg">{f.label_fr}</span>
                    {f.recommended && <Badge tone="accent">Recommandé</Badge>}
                    {!f.available && <Badge tone="neutral">Indisponible</Badge>}
                  </div>
                  <p className="text-[13px] text-muted leading-relaxed mt-1">{f.detail_fr}</p>
                </div>
              </div>

              {!f.available && f.reason_fr && (
                <Alert tone="neutral">{f.reason_fr}</Alert>
              )}

              {f.available && (
                <div className="flex items-center gap-2.5 flex-wrap">
                  <Button
                    variant={f.recommended ? 'primary' : 'secondary'}
                    size="sm"
                    icon={Sparkles}
                    loading={isBuilding}
                    disabled={locked}
                    onClick={() => onBuild(f.id)}
                  >
                    {ready ? 'Régénérer' : 'Générer le rapport'}
                  </Button>

                  {ready && (
                    <Button
                      variant="ghost"
                      size="sm"
                      icon={Download}
                      loading={downloading === f.id}
                      onClick={() => onDownload(f.id)}
                    >
                      Télécharger
                    </Button>
                  )}

                  {ready && (
                    <span className="text-[12px] text-subtle tabular-nums">
                      {ready.filename}
                      {fmtSize(ready.size_bytes) ? ` · ${fmtSize(ready.size_bytes)}` : ''}
                    </span>
                  )}
                </div>
              )}

              {isBuilding && (
                <p className="text-[12px] text-muted">
                  Rendu des graphiques en cours ; cela peut prendre quelques secondes.
                </p>
              )}
            </CardBody>
          </Card>
        )
      })}
    </div>
  )
}
