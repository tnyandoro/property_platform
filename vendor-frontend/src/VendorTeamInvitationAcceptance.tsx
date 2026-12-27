import { useState, type FormEvent } from 'react'
import { ArrowRight, BriefcaseBusiness, ShieldCheck } from 'lucide-react'
import { api } from './api'

export function VendorTeamInvitationAcceptance() {
  const token = new URLSearchParams(window.location.search).get('token') || ''
  const [firstName, setFirstName] = useState('')
  const [lastName, setLastName] = useState('')
  const [password, setPassword] = useState('')
  const [confirmation, setConfirmation] = useState('')
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState('')
  const [success, setSuccess] = useState('')

  async function accept(event: FormEvent) {
    event.preventDefault()
    setLoading(true)
    setError('')
    try {
      const result = await api<{ message: string }>('/marketplace/vendor/team_invitations/accept', {
        method: 'POST',
        body: JSON.stringify({
          token,
          user: { first_name: firstName.trim(), last_name: lastName.trim(), password, password_confirmation: confirmation },
        }),
      })
      setSuccess(result.message)
    } catch (err) {
      setError((err as Error).message)
    } finally {
      setLoading(false)
    }
  }

  return <main className="vendor-app vendor-app-login">
    <header className="vendor-app-header"><a href="/vendor/login" className="vendor-app-brand"><BriefcaseBusiness size={21} /> PropaKeep <span>VENDOR NETWORK</span></a></header>
    <section className="vendor-app-login-layout">
      <div className="vendor-app-intro"><p className="eyebrow">TEAM INVITATION</p><h1>Work better<br /><em>together.</em></h1><p>Create your account to join the vendor business that invited you.</p><div className="vendor-app-trust"><ShieldCheck size={17} /> This secure invitation can only be used once.</div></div>
      <form className="vendor-app-login-card" onSubmit={(event) => void accept(event)}>
        <p className="eyebrow">ACCEPT INVITATION</p><h2>Create your account</h2><p>Use your invited email address to activate vendor access.</p>
        {!token && <div className="vendor-app-error" role="alert">This invitation link is missing its token.</div>}
        <label>First name<input autoComplete="given-name" value={firstName} onChange={(event) => setFirstName(event.target.value)} required /></label>
        <label>Last name<input autoComplete="family-name" value={lastName} onChange={(event) => setLastName(event.target.value)} required /></label>
        <label>Password<input type="password" autoComplete="new-password" minLength={8} value={password} onChange={(event) => setPassword(event.target.value)} required /></label>
        <label>Confirm password<input type="password" autoComplete="new-password" minLength={8} value={confirmation} onChange={(event) => setConfirmation(event.target.value)} required /></label>
        {error && <div className="vendor-app-error" role="alert">{error}</div>}
        {success ? <div className="success-banner" role="status">{success} <a href="/vendor/login">Sign in</a></div> : <button type="submit" disabled={loading || !token}>{loading ? 'Activating…' : 'Accept invitation'} <ArrowRight size={16} /></button>}
      </form>
    </section>
    <footer className="vendor-app-footer"><ShieldCheck size={15} /> A separate workspace for vendor businesses</footer>
  </main>
}
