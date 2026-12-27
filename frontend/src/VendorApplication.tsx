import { useEffect, useState, type FormEvent } from 'react'
import { ArrowRight, BriefcaseBusiness, LogOut, ShieldCheck } from 'lucide-react'
import { api } from './api'
import './vendor-application.css'
import { VendorRegistrationForm } from './VendorRegistrationForm'

type VendorBusiness = { id: string; name: string; slug: string; status: string; role: string; country?: { name: string } }
type LoginResult = {
  token: string
  user: { id: string; email: string; first_name: string; last_name: string; workspace: 'vendor' }
  vendor_business: { id: string; name: string; slug: string; status: string; role: string }
}

export function VendorApplication() {
  const [token, setToken] = useState(() => localStorage.getItem('vendor_access_token') || '')
  const [businesses, setBusinesses] = useState<VendorBusiness[]>([])
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState('')
  const [selectedBusiness, setSelectedBusiness] = useState('')
  const [showRegistration, setShowRegistration] = useState(() => typeof window !== 'undefined' && window.location.pathname === '/vendor/register')

  function showVendorLogin() {
    window.history.replaceState({}, '', '/vendor/login')
    setShowRegistration(false)
  }

  useEffect(() => {
    if (!token) return
    let cancelled = false
    api<{ data: VendorBusiness[] }>('/marketplace/vendor_businesses/mine')
      .then((result) => { if (!cancelled) { setBusinesses(result.data); setSelectedBusiness((current) => current || result.data[0]?.id || '') } })
      .catch((err) => { if (!cancelled) { setError((err as Error).message); localStorage.removeItem('vendor_access_token'); setToken('') } })
    return () => { cancelled = true }
  }, [token])

  async function signIn(event: FormEvent) {
    event.preventDefault()
    setLoading(true)
    setError('')
    try {
      const result = await api<LoginResult>('/marketplace/vendor/login', {
        method: 'POST',
        body: JSON.stringify({ email: email.trim(), password }),
      })
      localStorage.setItem('vendor_access_token', result.token)
      setToken(result.token)
      window.history.replaceState({}, '', '/vendor/dashboard')
      setPassword('')
    } catch (err) {
      setError((err as Error).message)
    } finally {
      setLoading(false)
    }
  }

  function signOut() {
    void api('/logout', { method: 'DELETE' }).catch(() => undefined)
    localStorage.removeItem('vendor_access_token')
    window.history.replaceState({}, '', '/vendor/login')
    setToken('')
    setBusinesses([])
    setSelectedBusiness('')
    setPassword('')
    setError('')
  }

  if (token) {
    const selected = businesses.find((business) => business.id === selectedBusiness)
    return <main className="vendor-app">
      <header className="vendor-app-header"><a href="/vendor/login" className="vendor-app-brand"><BriefcaseBusiness size={21} /> PropaKeep <span>VENDOR NETWORK</span></a><button type="button" onClick={signOut}><LogOut size={16} /> Sign out</button></header>
      <section className="vendor-app-dashboard">
        <p className="eyebrow">VENDOR WORKSPACE</p>
        <h1>Your business.<br /><em>Your work, in view.</em></h1>
        <p className="vendor-app-lead">Manage your vendor network access and the businesses connected to your account.</p>
        {error && <div className="vendor-app-error" role="alert">{error}</div>}
        <div className="vendor-app-businesses">
          <div className="vendor-app-section-title"><h2>Your businesses</h2><span>{businesses.length} connected</span></div>
          {businesses.length === 0 ? <p className="vendor-app-empty">No active vendor business memberships are linked to this account.</p> : businesses.map((business) => <article key={business.id} className={selectedBusiness === business.id ? 'selected' : ''}>
            <div><strong>{business.name}</strong><span>{business.role} · {business.country?.name || 'Vendor network'}</span></div>
            <span className={'vendor-app-status ' + business.status}>{business.status}</span>
            <button type="button" onClick={() => setSelectedBusiness(business.id)} aria-pressed={selectedBusiness === business.id}>{selectedBusiness === business.id ? 'Selected' : 'Select'}</button>
          </article>)}
        </div>
        {selected && <p className="vendor-app-selection" role="status">Selected workspace: <strong>{selected.name}</strong>. Vendor tools will open here as the workspace is completed.</p>}
      </section>
      <footer className="vendor-app-footer"><ShieldCheck size={15} /> Secure access for vendor teams</footer>
    </main>
  }

  return <main className="vendor-app vendor-app-login">
    <header className="vendor-app-header"><a href="/vendor/login" className="vendor-app-brand"><BriefcaseBusiness size={21} /> PropaKeep <span>VENDOR NETWORK</span></a><a href="/">Property management</a></header>
    <section className="vendor-app-login-layout">
      <div className="vendor-app-intro"><p className="eyebrow">THE PROPAKEEP VENDOR NETWORK</p><h1>Good work<br /><em>starts here.</em></h1><p>One workspace for your business, customer enquiries, quotations, work orders and appointments.</p><div className="vendor-app-trust"><ShieldCheck size={17} /> Access is limited to your active vendor membership.</div></div>
      {showRegistration ? <VendorRegistrationForm onBackToLogin={showVendorLogin} /> : <form className="vendor-app-login-card" onSubmit={signIn}>
        <p className="eyebrow">VENDOR ACCESS</p><h2>Welcome back</h2><p>Sign in to manage your vendor business.</p>
        <label>Email address<input type="email" autoComplete="username" value={email} onChange={(event) => setEmail(event.target.value)} required /></label>
        <label>Password<input type="password" autoComplete="current-password" value={password} onChange={(event) => setPassword(event.target.value)} required /></label>
        {error && <div className="vendor-app-error" role="alert">{error}</div>}
        <button type="submit" disabled={loading}>{loading ? 'Signing in…' : 'Sign in to vendor workspace'} <ArrowRight size={16} /></button>
        <small>Need vendor access? Register your business or ask an existing business owner to add you.</small>
        <button type="button" className="vendor-app-text-button" onClick={() => { window.history.replaceState({}, '', '/vendor/register'); setShowRegistration(true) }}>New to the network? Register your business</button>
      </form>}
    </section>
    <footer className="vendor-app-footer"><ShieldCheck size={15} /> A separate workspace for vendor businesses</footer>
  </main>
}
