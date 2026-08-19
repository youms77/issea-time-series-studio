/* =============================================================================
   ISSEA Time Series Studio — Routage
   -----------------------------------------------------------------------------
   - Pages hors parcours : accueil vitrine, à propos, connexion, inscription.
   - Parcours guidé (9 étapes) sous AppLayout, PROTÉGÉ : sans session, on est
     redirigé vers /login (la destination initiale est mémorisée).
   ========================================================================== */

import { Routes, Route, Outlet, Navigate, useLocation } from 'react-router-dom'

import { useSession } from './context/SessionContext.jsx'
import Navbar from './components/landing/Navbar.jsx'
import AppLayout from './components/shell/AppLayout.jsx'

import Home from './pages/Home.jsx'
import About from './pages/About.jsx'
import Login from './pages/Login.jsx'
import Register from './pages/Register.jsx'

import Import from './pages/journey/Import.jsx'
import Explore from './pages/journey/Explore.jsx'
import Prepare from './pages/journey/Prepare.jsx'
import Stationarity from './pages/journey/Stationarity.jsx'
import Econometrics from './pages/journey/Econometrics.jsx'
import MachineLearning from './pages/journey/MachineLearning.jsx'
import Forecast from './pages/journey/Forecast.jsx'
import Dynamics from './pages/journey/Dynamics.jsx'
import Report from './pages/journey/Report.jsx'

/* Coquille du site vitrine (navbar marketing + contenu). */
function MarketingLayout() {
  return (
    <>
      <Navbar />
      <Outlet />
    </>
  )
}

/* Garde de route : exige une session pour accéder au parcours. */
function ProtectedRoute() {
  const { isAuthenticated } = useSession()
  const location = useLocation()
  if (!isAuthenticated) {
    return <Navigate to="/login" state={{ from: location }} replace />
  }
  return <Outlet />
}

export default function App() {
  return (
    <Routes>
      {/* Hors parcours — public */}
      <Route element={<MarketingLayout />}>
        <Route path="/" element={<Home />} />
        <Route path="/about" element={<About />} />
      </Route>
      <Route path="/login" element={<Login />} />
      <Route path="/register" element={<Register />} />

      {/* Parcours guidé — protégé */}
      <Route element={<ProtectedRoute />}>
        <Route element={<AppLayout />}>
          <Route path="/import" element={<Import />} />
          <Route path="/explore" element={<Explore />} />
          <Route path="/prepare" element={<Prepare />} />
          <Route path="/stationarity" element={<Stationarity />} />
          <Route path="/econometrics" element={<Econometrics />} />
          <Route path="/ml" element={<MachineLearning />} />
          <Route path="/forecast" element={<Forecast />} />
          <Route path="/dynamics" element={<Dynamics />} />
          <Route path="/report" element={<Report />} />
        </Route>
      </Route>

      {/* Repli */}
      <Route path="*" element={<Navigate to="/" replace />} />
    </Routes>
  )
}
