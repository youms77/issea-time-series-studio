/* =============================================================================
   ISSEA Time Series Studio — Connexion
   ========================================================================== */

import { useState } from 'react'
import { Link, useLocation, useNavigate } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import { LogIn } from 'lucide-react'
import { useSession } from '../context/SessionContext.jsx'
import AuthShell from '../components/shared/AuthShell.jsx'
import { Button, Input, Label, Alert } from '../components/shared/ui.jsx'

export default function Login() {
  const { login } = useSession()
  const navigate = useNavigate()
  const location = useLocation()
  const { t } = useTranslation('auth')
  const from = location.state?.from?.pathname || '/import'

  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState(null)
  const sessionExpired = Boolean(location.state?.sessionExpired)

  async function handleSubmit(e) {
    e.preventDefault()
    setLoading(true)
    setError(null)
    try {
      await login(email.trim(), password)
      navigate(from, { replace: true })
    } catch (err) {
      setError(err?.message || t('login.genericError'))
    } finally {
      setLoading(false)
    }
  }

  return (
    <AuthShell
      title={t('login.title')}
      subtitle={t('login.subtitle')}
    >
      <form onSubmit={handleSubmit} className="space-y-4">
        {sessionExpired && (
          <Alert tone="warning">
            {t('login.sessionExpired')}
          </Alert>
        )}
        {error && <Alert tone="danger">{error}</Alert>}

        <div>
          <Label htmlFor="email">{t('login.email')}</Label>
          <Input
            id="email"
            type="email"
            autoComplete="email"
            required
            value={email}
            onChange={(e) => setEmail(e.target.value)}
            placeholder={t('login.emailPlaceholder')}
          />
        </div>

        <div>
          <Label htmlFor="password">{t('login.password')}</Label>
          <Input
            id="password"
            type="password"
            autoComplete="current-password"
            required
            value={password}
            onChange={(e) => setPassword(e.target.value)}
            placeholder="••••••••"
          />
        </div>

        <Button type="submit" size="lg" icon={LogIn} loading={loading} className="w-full">
          {t('login.submit')}
        </Button>
      </form>

      <p className="mt-6 text-center text-[13px] text-muted">
        {t('login.noAccount')}{' '}
        <Link to="/register" className="text-accent font-medium hover:underline">
          {t('login.createAccount')}
        </Link>
      </p>
    </AuthShell>
  )
}
