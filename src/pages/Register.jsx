/* =============================================================================
   ISSEA Time Series Studio — Inscription
   ========================================================================== */

import { useState } from 'react'
import { Link, useNavigate } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import { UserPlus } from 'lucide-react'
import { useSession } from '../context/SessionContext.jsx'
import AuthShell from '../components/shared/AuthShell.jsx'
import { Button, Input, Label, Alert } from '../components/shared/ui.jsx'

export default function Register() {
  const { register } = useSession()
  const navigate = useNavigate()
  const { t } = useTranslation('auth')

  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [confirm, setConfirm] = useState('')
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState(null)

  async function handleSubmit(e) {
    e.preventDefault()
    setError(null)

    if (password.length < 8) {
      setError(t('register.passwordTooShort'))
      return
    }
    if (password !== confirm) {
      setError(t('register.passwordMismatch'))
      return
    }

    setLoading(true)
    try {
      await register(email.trim(), password)
      navigate('/import', { replace: true })
    } catch (err) {
      setError(err?.message || t('register.genericError'))
    } finally {
      setLoading(false)
    }
  }

  return (
    <AuthShell
      title={t('register.title')}
      subtitle={t('register.subtitle')}
    >
      <form onSubmit={handleSubmit} className="space-y-4">
        {error && <Alert tone="danger">{error}</Alert>}

        <div>
          <Label htmlFor="email">{t('register.email')}</Label>
          <Input
            id="email"
            type="email"
            autoComplete="email"
            required
            value={email}
            onChange={(e) => setEmail(e.target.value)}
            placeholder={t('register.emailPlaceholder')}
          />
        </div>

        <div>
          <Label htmlFor="password" hint={t('register.passwordHint')}>
            {t('register.password')}
          </Label>
          <Input
            id="password"
            type="password"
            autoComplete="new-password"
            required
            value={password}
            onChange={(e) => setPassword(e.target.value)}
            placeholder="••••••••"
          />
        </div>

        <div>
          <Label htmlFor="confirm">{t('register.confirmPassword')}</Label>
          <Input
            id="confirm"
            type="password"
            autoComplete="new-password"
            required
            value={confirm}
            onChange={(e) => setConfirm(e.target.value)}
            placeholder="••••••••"
          />
        </div>

        <Button type="submit" size="lg" icon={UserPlus} loading={loading} className="w-full">
          {t('register.submit')}
        </Button>
      </form>

      <p className="mt-6 text-center text-[13px] text-muted">
        {t('register.alreadyRegistered')}{' '}
        <Link to="/login" className="text-accent font-medium hover:underline">
          {t('register.login')}
        </Link>
      </p>
    </AuthShell>
  )
}
