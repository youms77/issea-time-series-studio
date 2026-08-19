import React from 'react'
import ReactDOM from 'react-dom/client'
import { BrowserRouter } from 'react-router-dom'
import App from './App.jsx'
import { ThemeProvider } from './context/ThemeContext.jsx'
import { SessionProvider } from './context/SessionContext.jsx'
import { JourneyProvider } from './context/JourneyContext.jsx'
import { ToastProvider } from './components/shared/ui.jsx'
import './index.css'

/*
  Ordre des fournisseurs :
    ThemeProvider        → thème clair/sombre (hors routeur)
    BrowserRouter        → routage
      ToastProvider      → notifications (utilisées par les contextes ci-dessous)
        SessionProvider  → authentification (useNavigate)
          JourneyProvider→ états du parcours (useSession + useToast + useNavigate)
*/
ReactDOM.createRoot(document.getElementById('root')).render(
  <React.StrictMode>
    <ThemeProvider>
      <BrowserRouter>
        <ToastProvider>
          <SessionProvider>
            <JourneyProvider>
              <App />
            </JourneyProvider>
          </SessionProvider>
        </ToastProvider>
      </BrowserRouter>
    </ThemeProvider>
  </React.StrictMode>,
)
