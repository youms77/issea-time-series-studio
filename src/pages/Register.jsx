/* =============================================================================
   ISSEA Time Series Studio — Inscription
   ========================================================================== */

import { useState } from 'react'
import { Link, useNavigate } from 'react-router-dom'
import { UserPlus } from 'lucide-react'
import { useSession } from '../context/SessionContext.jsx'
import AuthShell from '../components/shared/AuthShell.jsx'
import { Button, Input, Label, Alert } from '../components/shared/ui.jsx'

export default function Register() {
  const { register } = useSession()
  const navigate = useNavigate()

  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [confirm, setConfirm] = useState('')
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState(null)

  async function handleSubmit(e) {
    e.preventDefault()
    setError(null)

    if (password.length < 8) {
      setError('Le mot de passe doit contenir au moins 8 caractères.')
      return
    }
    if (password !== confirm) {
      setError('Les deux mots de passe ne correspondent pas.')
      return
    }

    setLoading(true)
    try {
      await register(email.trim(), password)
      navigate('/import', { replace: true })
    } catch (err) {
      setError(err?.message || 'Inscription impossible pour le moment.')
    } finally {
      setLoading(false)
    }
  }

  return (
    <AuthShell
      title="Créer un compte"
      subtitle="Un compte léger pour suivre vos analyses et affiner les recommandations."
    >
      <form onSubmit={handleSubmit} className="space-y-4">
        {error && <Alert tone="danger">{error}</Alert>}

        <div>
          <Label htmlFor="email">Adresse e-mail</Label>
          <Input
            id="email"
            type="email"
            autoComplete="email"
            required
            value={email}
            onChange={(e) => setEmail(e.target.value)}
            placeholder="vous@exemple.org"
          />
        </div>

        <div>
          <Label htmlFor="password" hint="Au moins 8 caractères.">
            Mot de passe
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
          <Label htmlFor="confirm">Confirmer le mot de passe</Label>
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
          Créer mon compte
        </Button>
      </form>

      <p className="mt-6 text-center text-[13px] text-muted">
        Déjà inscrit ?{' '}
        <Link to="/login" className="text-accent font-medium hover:underline">
          Se connecter
        </Link>
      </p>
    </AuthShell>
  )
}
