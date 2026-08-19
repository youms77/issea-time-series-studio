/* =============================================================================
   ISSEA Time Series Studio — Primitives partagées (design system)
   -----------------------------------------------------------------------------
   Une SEULE bibliothèque de composants pour toute l'app. Tout est piloté par les
   tokens (index.css), donc clair/sombre fonctionnent sans effort et rien n'est
   écrit « en dur ». Héritée de l'app sœur ISSEA Data Management, conservée à
   l'identique pour garantir la cohérence visuelle.
   ========================================================================== */

import {
  createContext,
  useContext,
  useEffect,
  useState,
  useCallback,
  useRef,
} from 'react'
import { ArrowRight, Loader2, Info, Check, X, AlertTriangle } from 'lucide-react'

/* Petit utilitaire pour assembler des classes conditionnelles proprement. */
export function cn(...parts) {
  return parts.filter(Boolean).join(' ')
}

/* Classe de focus clavier réutilisable (anneau d'accent). */
const focusRing =
  'focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[var(--ring)] focus-visible:ring-offset-2 focus-visible:ring-offset-[var(--bg)]'

/* =============================================================================
   SECTION — en-tête de section (titre clair, une tâche par écran)
   ========================================================================== */
export function Section({ id, num, total, eyebrow, title, subtitle, children, disabled = false, className = '' }) {
  return (
    <section
      id={id}
      className={cn(
        'relative scroll-mt-20 mb-14 lg:mb-20',
        disabled && 'opacity-40 pointer-events-none',
        className
      )}
    >
      <header className="mb-6">
        {(eyebrow || num != null) && (
          <div className="flex items-center gap-2 mb-2">
            {num != null && (
              <span className="font-mono text-[11px] text-accent">
                {String(num).padStart(2, '0')}
                {total != null && <span className="text-subtle"> / {String(total).padStart(2, '0')}</span>}
              </span>
            )}
            {eyebrow && <span className="eyebrow">{eyebrow}</span>}
          </div>
        )}
        <h2 className="text-fg text-2xl lg:text-[28px] font-semibold tracking-tight">{title}</h2>
        {subtitle && <p className="text-muted text-[14px] mt-2 max-w-2xl leading-relaxed">{subtitle}</p>}
      </header>
      {children}
    </section>
  )
}

/* =============================================================================
   CARD — surface avec un peu de profondeur (bordure fine + ombre légère).
   ========================================================================== */
export function Card({ children, className = '', elevated = false, ...rest }) {
  return (
    <div
      className={cn(
        'bg-surface border border-border rounded-token-md',
        elevated ? 'shadow-token-md' : 'shadow-token-sm',
        className
      )}
      {...rest}
    >
      {children}
    </div>
  )
}

export function CardHeader({ children, aside = null, className = '' }) {
  return (
    <div className={cn('flex items-start justify-between gap-4 px-5 py-3.5 border-b border-border', className)}>
      <div className="card-title">{children}</div>
      {aside && <div className="text-xs text-muted">{aside}</div>}
    </div>
  )
}

export function CardBody({ children, className = '' }) {
  return <div className={cn('p-5', className)}>{children}</div>
}

/* Alias de compatibilité (anciens noms). */
export const Panel = ({ children, className = '', ...rest }) => (
  <Card className={className} {...rest}>{children}</Card>
)
export const PanelHeader = CardHeader
export const PanelBody = CardBody

/* =============================================================================
   BUTTON — verbe d'action explicite. Micro-interaction discrète.
   variants : primary | secondary | ghost | danger
   ========================================================================== */
export function Button({
  children,
  variant = 'primary',
  size = 'md',
  loading = false,
  icon: Icon,
  iconRight = false,
  className = '',
  ...rest
}) {
  const base = cn(
    'inline-flex items-center justify-center gap-2 font-medium rounded-token',
    'transition-all duration-token active:scale-[0.98]',
    'disabled:opacity-50 disabled:cursor-not-allowed disabled:active:scale-100',
    focusRing
  )

  const sizes = {
    sm: 'text-[12px] px-2.5 py-1.5 min-h-[32px]',
    md: 'text-[13px] px-3.5 py-2 min-h-[36px]',
    lg: 'text-[14px] px-4 py-2.5 min-h-[40px]',
  }

  const variants = {
    primary: 'bg-accent text-[var(--accent-fg)] shadow-token-sm hover:bg-accent-hover',
    accent: 'bg-accent text-[var(--accent-fg)] shadow-token-sm hover:bg-accent-hover',
    secondary: 'bg-surface text-fg border border-border hover:bg-surface-2 hover:border-border-strong',
    ghost: 'text-muted hover:text-fg hover:bg-surface-2',
    danger: 'bg-surface text-[var(--danger)] border border-border hover:border-[var(--danger)]',
  }

  const iconEl = loading ? (
    <Loader2 size={15} className="animate-spin" strokeWidth={2} />
  ) : Icon ? (
    <Icon size={15} strokeWidth={1.9} />
  ) : null

  return (
    <button
      className={cn(base, sizes[size], variants[variant] || variants.primary, className)}
      disabled={loading || rest.disabled}
      {...rest}
    >
      {!iconRight && iconEl}
      {children}
      {iconRight && iconEl}
    </button>
  )
}

/* =============================================================================
   FORMULAIRES — Label, Input, Textarea, Select
   ========================================================================== */
export function Label({ children, htmlFor, hint }) {
  return (
    <label htmlFor={htmlFor} className="flex items-center gap-1.5 text-[12px] font-medium text-muted mb-1.5">
      {children}
      {hint && <span title={hint} className="text-subtle cursor-help"><Info size={13} strokeWidth={1.8} /></span>}
    </label>
  )
}

const fieldBase = cn(
  'w-full bg-surface text-fg text-[13px] rounded-token border border-border',
  'px-3 py-2 transition-colors duration-token placeholder:text-subtle',
  'hover:border-border-strong',
  'focus:outline-none focus:border-[var(--accent)] focus:ring-2 focus:ring-[var(--accent-weak)]',
  'disabled:opacity-50 disabled:cursor-not-allowed'
)

export function Input({ className = '', ...rest }) {
  return <input className={cn(fieldBase, className)} {...rest} />
}

export function Textarea({ className = '', rows = 4, ...rest }) {
  return <textarea rows={rows} className={cn(fieldBase, 'resize-y leading-relaxed', className)} {...rest} />
}

export function Select({ children, className = '', ...rest }) {
  return (
    <select
      className={cn(fieldBase, 'appearance-none pr-9 bg-no-repeat cursor-pointer', className)}
      style={{
        backgroundImage:
          "url(\"data:image/svg+xml;charset=UTF-8,%3csvg xmlns='http://www.w3.org/2000/svg' width='12' height='12' viewBox='0 0 24 24' fill='none' stroke='%23928c82' stroke-width='2'%3e%3cpolyline points='6 9 12 15 18 9'/%3e%3c/svg%3e\")",
        backgroundPosition: 'right 10px center',
        backgroundSize: '12px 12px',
      }}
      {...rest}
    >
      {children}
    </select>
  )
}

/* =============================================================================
   BADGE / PILL — petite étiquette de statut. Couleurs sémantiques douces.
   ========================================================================== */
export function Badge({ children, tone = 'neutral', className = '' }) {
  const tones = {
    neutral: 'border-border text-muted',
    accent: 'border-[var(--accent-weak-border)] text-accent bg-accent-weak',
    success: 'border-transparent text-[var(--success)] bg-[color-mix(in_srgb,var(--success)_12%,transparent)]',
    warning: 'border-transparent text-[var(--warning)] bg-[color-mix(in_srgb,var(--warning)_14%,transparent)]',
    danger: 'border-transparent text-[var(--danger)] bg-[color-mix(in_srgb,var(--danger)_12%,transparent)]',
    info: 'border-transparent text-[var(--info)] bg-[color-mix(in_srgb,var(--info)_12%,transparent)]',
  }
  return (
    <span
      className={cn(
        'inline-flex items-center gap-1.5 px-2 py-0.5 rounded-full border',
        'text-[11px] font-mono tracking-wide',
        tones[tone] || tones.neutral,
        className
      )}
    >
      {children}
    </span>
  )
}

export function Pill({ children, tone = 'neutral' }) {
  const map = { neutral: 'neutral', success: 'success', warn: 'warning', danger: 'danger' }
  return <Badge tone={map[tone] || 'neutral'}>{children}</Badge>
}

/* =============================================================================
   SKELETON — bloc de chargement (shimmer discret).
   ========================================================================== */
export function Skeleton({ className = '', width, height }) {
  return <div className={cn('skeleton', className)} style={{ width, height }} aria-hidden="true" />
}

/* =============================================================================
   TOOLTIP — info-bulle légère (survol + focus), sans dépendance.
   ========================================================================== */
export function Tooltip({ label, children, side = 'top' }) {
  const pos = {
    top: 'bottom-full left-1/2 -translate-x-1/2 mb-2',
    bottom: 'top-full left-1/2 -translate-x-1/2 mt-2',
    left: 'right-full top-1/2 -translate-y-1/2 mr-2',
    right: 'left-full top-1/2 -translate-y-1/2 ml-2',
  }
  return (
    <span className="relative inline-flex group">
      {children}
      <span
        role="tooltip"
        className={cn(
          'pointer-events-none absolute z-50 whitespace-nowrap max-w-[240px]',
          'px-2 py-1 rounded-token text-[11px] leading-tight',
          'glass border text-fg shadow-token-md',
          'opacity-0 group-hover:opacity-100 group-focus-within:opacity-100',
          'transition-opacity duration-token',
          pos[side]
        )}
      >
        {label}
      </span>
    </span>
  )
}

/* =============================================================================
   TABS — onglets simples (contrôlés).
   ========================================================================== */
export function Tabs({ items = [], value, onChange, className = '' }) {
  return (
    <div className={cn('inline-flex items-center gap-1 p-1 rounded-token bg-surface-2 border border-border', className)} role="tablist">
      {items.map((it) => {
        const active = it.value === value
        const Icon = it.icon
        return (
          <button
            key={it.value}
            role="tab"
            aria-selected={active}
            onClick={() => onChange?.(it.value)}
            className={cn(
              'inline-flex items-center gap-1.5 px-3 py-1.5 rounded-[6px] text-[13px] font-medium',
              'transition-all duration-token',
              focusRing,
              active ? 'bg-surface text-fg shadow-token-sm' : 'text-muted hover:text-fg'
            )}
          >
            {Icon && <Icon size={14} strokeWidth={1.9} />}
            {it.label}
          </button>
        )
      })}
    </div>
  )
}

/* =============================================================================
   MODAL — boîte de dialogue centrée, overlay en verre, Échap pour fermer.
   ========================================================================== */
export function Modal({ open, onClose, title, children, footer, className = '' }) {
  useEffect(() => {
    if (!open) return
    const onKey = (e) => e.key === 'Escape' && onClose?.()
    window.addEventListener('keydown', onKey)
    return () => window.removeEventListener('keydown', onKey)
  }, [open, onClose])

  if (!open) return null
  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center p-4">
      <div className="absolute inset-0 glass border-0" onClick={onClose} aria-hidden="true" />
      <div
        role="dialog"
        aria-modal="true"
        aria-label={title}
        className={cn(
          'relative w-full max-w-lg bg-surface border border-border rounded-token-lg shadow-token-lg',
          'reveal',
          className
        )}
      >
        <div className="flex items-center justify-between px-5 py-4 border-b border-border">
          <h3 className="text-fg text-[15px] font-semibold">{title}</h3>
          <button onClick={onClose} aria-label="Fermer" className={cn('text-subtle hover:text-fg rounded-token p-1', focusRing)}>
            <X size={16} strokeWidth={2} />
          </button>
        </div>
        <div className="p-5 text-[14px] text-fg">{children}</div>
        {footer && <div className="flex justify-end gap-2 px-5 py-4 border-t border-border">{footer}</div>}
      </div>
    </div>
  )
}

/* =============================================================================
   EMPTY — écran vide = invitation à agir.
   ========================================================================== */
export function Empty({ title, description, action, icon: Icon }) {
  return (
    <div className="border border-dashed border-border rounded-token-md bg-surface py-14 px-8 text-center">
      {Icon && (
        <div className="inline-flex items-center justify-center w-11 h-11 rounded-full bg-surface-2 text-subtle mb-3">
          <Icon size={20} strokeWidth={1.7} />
        </div>
      )}
      <div className="text-fg text-[16px] font-semibold mb-1">{title}</div>
      {description && <p className="text-muted text-[13px] max-w-md mx-auto mb-4 leading-relaxed">{description}</p>}
      {action}
    </div>
  )
}

/* =============================================================================
   ALERT — message contextuel. Visible sans être alarmant.
   ========================================================================== */
export function Alert({ children, tone = 'neutral', title, onClose }) {
  const conf = {
    neutral: { color: 'var(--fg-subtle)', Icon: Info },
    info: { color: 'var(--info)', Icon: Info },
    success: { color: 'var(--success)', Icon: Check },
    warning: { color: 'var(--warning)', Icon: AlertTriangle },
    danger: { color: 'var(--danger)', Icon: AlertTriangle },
  }
  const { color, Icon } = conf[tone] || conf.neutral
  return (
    <div
      className="relative flex items-start gap-3 rounded-token-md border border-border bg-surface px-4 py-3 text-[13px]"
      style={{ borderLeft: `3px solid ${color}` }}
    >
      <Icon size={16} strokeWidth={1.9} style={{ color, marginTop: 1, flexShrink: 0 }} />
      <div className="flex-1 text-fg leading-relaxed">
        {title && <div className="font-medium mb-0.5">{title}</div>}
        <div className="text-muted">{children}</div>
      </div>
      {onClose && (
        <button onClick={onClose} aria-label="Fermer" className="text-subtle hover:text-fg">
          <X size={14} strokeWidth={2} />
        </button>
      )}
    </div>
  )
}

/* =============================================================================
   TOAST — notification brève. Provider léger + hook useToast().
   ========================================================================== */
const ToastContext = createContext(null)

export function ToastProvider({ children }) {
  const [toasts, setToasts] = useState([])
  const idRef = useRef(0)

  const remove = useCallback((id) => setToasts((t) => t.filter((x) => x.id !== id)), [])

  const show = useCallback(
    (message, { tone = 'neutral', duration = 3000 } = {}) => {
      const id = ++idRef.current
      setToasts((t) => [...t, { id, message, tone }])
      if (duration) setTimeout(() => remove(id), duration)
      return id
    },
    [remove]
  )

  return (
    <ToastContext.Provider value={{ show }}>
      {children}
      <div className="fixed bottom-4 right-4 z-[60] flex flex-col gap-2 w-[320px] max-w-[calc(100vw-2rem)]">
        {toasts.map((t) => {
          const color =
            t.tone === 'success' ? 'var(--success)' :
            t.tone === 'danger' ? 'var(--danger)' :
            t.tone === 'warning' ? 'var(--warning)' : 'var(--accent)'
          return (
            <div
              key={t.id}
              className="reveal glass border rounded-token-md shadow-token-lg px-4 py-3 text-[13px] text-fg flex items-start gap-2"
              style={{ borderLeft: `3px solid ${color}` }}
            >
              <span className="flex-1">{t.message}</span>
              <button onClick={() => remove(t.id)} aria-label="Fermer" className="text-subtle hover:text-fg">
                <X size={14} strokeWidth={2} />
              </button>
            </div>
          )
        })}
      </div>
    </ToastContext.Provider>
  )
}

export function useToast() {
  const ctx = useContext(ToastContext)
  // Repli silencieux si le provider n'est pas encore branché (évite un crash).
  return ctx || { show: () => {} }
}

/* =============================================================================
   ARROW LINK — lien inline avec flèche (micro-interaction au survol).
   ========================================================================== */
export function ArrowLink({ href, children, onClick }) {
  return (
    <a
      href={href}
      onClick={onClick}
      className={cn(
        'group inline-flex items-center gap-1.5 text-[13px] font-medium text-accent',
        'hover:gap-2.5 transition-all duration-token rounded-token', focusRing
      )}
    >
      {children}
      <ArrowRight size={14} strokeWidth={2} />
    </a>
  )
}

/* =============================================================================
   SPINNER — indicateur de chargement discret.
   ========================================================================== */
export function Spinner({ size = 16 }) {
  return <Loader2 size={size} strokeWidth={2} className="animate-spin text-muted" />
}
