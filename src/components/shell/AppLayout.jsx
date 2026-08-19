/* =============================================================================
   ISSEA Time Series Studio — AppLayout (coquille du parcours)
   -----------------------------------------------------------------------------
   Ossature commune aux 9 étapes :
     - JourneyStepper (navigation guidée, repliable) à gauche ;
     - AppTopbar (étape courante, thème, compte) en haut ;
     - zone de contenu large au centre.
   Aucune logique métier ici : uniquement l'assemblage visuel.
   ========================================================================== */

import { useEffect, useState } from 'react'
import { Outlet } from 'react-router-dom'
import JourneyStepper from './JourneyStepper.jsx'
import AppTopbar from './AppTopbar.jsx'

const COLLAPSE_KEY = 'issea-ts-stepper-collapsed'

export default function AppLayout() {
  const [collapsed, setCollapsed] = useState(() => {
    if (typeof window === 'undefined') return false
    const saved = window.localStorage.getItem(COLLAPSE_KEY)
    if (saved === '1') return true
    if (saved === '0') return false
    return window.matchMedia('(max-width: 1024px)').matches
  })

  useEffect(() => {
    const mq = window.matchMedia('(max-width: 1024px)')
    const onChange = (e) => {
      if (e.matches) setCollapsed(true)
    }
    mq.addEventListener('change', onChange)
    return () => mq.removeEventListener('change', onChange)
  }, [])

  const toggle = () => {
    setCollapsed((c) => {
      const next = !c
      window.localStorage.setItem(COLLAPSE_KEY, next ? '1' : '0')
      return next
    })
  }

  return (
    <div className="h-screen flex overflow-hidden bg-canvas">
      <JourneyStepper collapsed={collapsed} onToggle={toggle} />
      <div className="flex-1 flex flex-col min-w-0">
        <AppTopbar onToggleSidebar={toggle} />
        <main className="flex-1 overflow-auto">
          <Outlet />
        </main>
      </div>
    </div>
  )
}
