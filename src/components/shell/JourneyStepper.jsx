/* =============================================================================
   ISSEA Time Series Studio — JourneyStepper (navigation principale guidée)
   -----------------------------------------------------------------------------
   Remplace la sidebar de modules de l'app sœur. C'est l'élément SIGNATURE de
   l'ADN guidé : un stepper VERTICAL de 9 étapes, relié par une ligne de
   progression, avec 4 états visuellement distincts :
     - locked      : grisé + cadenas discret, inaccessible (info-bulle du prérequis)
     - available   : disponible, cliquable
     - in_progress : étape courante, accentuée
     - done        : coche verte douce

   Repliable (icônes seules) comme la sidebar du modèle. Sous le stepper : lien
   discret « À propos ». Fond bleu en clair (--sidebar-bg), surface sombre en
   sombre — piloté par les tokens.
   ========================================================================== */

import { Link, useLocation } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import { Check, Lock, PanelLeftClose, PanelLeftOpen, Info } from 'lucide-react'
import { useJourney } from '../../context/JourneyContext.jsx'
import { cn } from '../shared/ui.jsx'

export default function JourneyStepper({ collapsed, onToggle }) {
  const { pathname } = useLocation()
  const { steps, stateOf, requestGoTo } = useJourney()
  const { t } = useTranslation()

  return (
    <aside
      className="shrink-0 flex flex-col border-r border-white/10 transition-[width] duration-token"
      style={{
        width: collapsed ? 68 : 264,
        backgroundColor: 'var(--sidebar-bg)',
        color: 'var(--sidebar-fg)',
      }}
    >
      {/* Marque + retour à l'accueil */}
      <div className="h-14 flex items-center gap-2.5 px-3.5 border-b border-white/10 shrink-0">
        <Link
          to="/"
          title={t('sidebar.home')}
          className="flex items-center gap-2.5 rounded-token px-1 py-1 hover:opacity-90 min-w-0"
          style={{ color: 'var(--sidebar-fg)' }}
        >
          <span className="grid place-items-center w-8 h-8 rounded-token overflow-hidden ring-1 ring-white/20 shrink-0">
            <img src="/logo.jpeg" alt="ISSEA" className="w-full h-full object-cover" />
          </span>
          {!collapsed && (
            <span className="flex flex-col leading-tight min-w-0">
              <span className="font-semibold tracking-tight text-[14px]">{t('brand')}</span>
              <span className="text-[10px] uppercase tracking-[0.14em]" style={{ color: 'var(--sidebar-fg-muted)' }}>
                ISSEA
              </span>
            </span>
          )}
        </Link>
      </div>

      {/* Titre de section (masqué en replié) */}
      {!collapsed && (
        <div className="px-4 pt-4 pb-2">
          <span className="text-[10px] uppercase tracking-[0.14em]" style={{ color: 'var(--sidebar-fg-muted)' }}>
            {t('sidebar.sectionTitle')}
          </span>
        </div>
      )}

      {/* Stepper */}
      <nav className={cn('flex-1 overflow-y-auto py-2', collapsed ? 'px-2' : 'px-3')}>
        <ol className="relative">
          {steps.map((step, i) => {
            const state = stateOf(step.id)
            const isActive = pathname === step.route || pathname.startsWith(step.route + '/')
            const effectiveState = isActive && state !== 'locked' ? 'in_progress' : state
            return (
              <StepRow
                key={step.id}
                step={step}
                state={effectiveState}
                isLast={i === steps.length - 1}
                collapsed={collapsed}
                onGo={() => requestGoTo(step)}
              />
            )
          })}
        </ol>
      </nav>

      {/* Pied : À propos + repli */}
      <div className="border-t border-white/10 p-2 space-y-1 shrink-0">
        <Link
          to="/about"
          title={t('sidebar.about')}
          className={cn(
            'flex items-center gap-3 rounded-token px-2.5 h-9 text-[13px] transition-colors duration-token hover:bg-white/10',
            collapsed && 'justify-center',
          )}
          style={{ color: 'var(--sidebar-fg-muted)' }}
        >
          <Info size={17} strokeWidth={1.75} className="shrink-0" />
          {!collapsed && <span>{t('sidebar.about')}</span>}
        </Link>
        <button
          onClick={onToggle}
          aria-label={collapsed ? t('sidebar.expandMenu') : t('sidebar.collapseMenu')}
          title={collapsed ? t('sidebar.expandMenu') : t('sidebar.collapseMenu')}
          className={cn(
            'flex items-center gap-3 rounded-token px-2.5 h-9 w-full text-[13px] transition-colors duration-token hover:bg-white/10',
            collapsed && 'justify-center',
          )}
          style={{ color: 'var(--sidebar-fg-muted)' }}
        >
          {collapsed ? <PanelLeftOpen size={17} strokeWidth={1.75} /> : <PanelLeftClose size={17} strokeWidth={1.75} />}
          {!collapsed && <span>{t('sidebar.collapse')}</span>}
        </button>
      </div>
    </aside>
  )
}

/* --------------------------------------------------------------------------
   Une ligne du stepper : pastille d'état + libellé + segment de progression.
   -------------------------------------------------------------------------- */
function StepRow({ step, state, isLast, collapsed, onGo }) {
  const { t } = useTranslation()
  const Icon = step.icon
  const locked = state === 'locked'
  const done = state === 'done'
  const inProgress = state === 'in_progress'

  // Pastille (28px) — couleurs sur la surface colorée de la sidebar.
  const marker = (
    <span className="relative shrink-0" style={{ width: 28, height: 28 }}>
      {/* Segment vertical vers l'étape suivante */}
      {!isLast && (
        <span
          aria-hidden
          className="absolute left-1/2 -translate-x-1/2 top-[28px] w-[2px]"
          style={{
            height: collapsed ? 12 : 20,
            backgroundColor: done ? 'var(--success)' : 'rgba(255,255,255,0.16)',
          }}
        />
      )}
      <span
        className={cn(
          'grid place-items-center w-7 h-7 rounded-full text-[12px] font-mono transition-colors duration-token',
        )}
        style={
          done
            ? { backgroundColor: 'var(--success)', color: '#fff' }
            : inProgress
              ? { backgroundColor: '#fff', color: 'var(--sidebar-bg)' }
              : locked
                ? { border: '1px solid rgba(255,255,255,0.18)', color: 'var(--sidebar-fg-muted)' }
                : { border: '1px solid rgba(255,255,255,0.45)', color: 'var(--sidebar-fg)' }
        }
      >
        {done ? (
          <Check size={15} strokeWidth={2.4} />
        ) : locked ? (
          <Lock size={12} strokeWidth={2} />
        ) : collapsed ? (
          <Icon size={14} strokeWidth={1.9} />
        ) : (
          step.num
        )}
      </span>
    </span>
  )

  return (
    <li className="relative">
      <button
        type="button"
        onClick={onGo}
        aria-current={inProgress ? 'step' : undefined}
        title={collapsed ? `${step.label}${locked ? ` : ${step.prereq}` : ''}` : locked ? step.prereq : undefined}
        className={cn(
          'group w-full flex items-center gap-3 rounded-token px-2 py-1.5 text-left transition-colors duration-token',
          collapsed && 'justify-center',
          locked ? 'cursor-not-allowed' : 'hover:bg-white/10',
          inProgress && 'bg-white/12',
        )}
      >
        {marker}
        {!collapsed && (
          <span className="min-w-0 flex-1" style={{ opacity: locked ? 0.55 : 1 }}>
            <span
              className={cn('block text-[13px] truncate', inProgress ? 'font-semibold' : 'font-medium')}
              style={{ color: 'var(--sidebar-fg)' }}
            >
              {step.label}
            </span>
            <span className="block text-[11px] truncate" style={{ color: 'var(--sidebar-fg-muted)' }}>
              {t('step.short', { num: step.num })}
            </span>
          </span>
        )}
      </button>
    </li>
  )
}
