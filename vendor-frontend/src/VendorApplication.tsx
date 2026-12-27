import { useEffect, useState, type FormEvent } from 'react'
import { ArrowRight, BriefcaseBusiness, LogOut, ShieldCheck } from 'lucide-react'
import { api } from './api'
import './vendor-application.css'
import { VendorRegistrationForm } from './VendorRegistrationForm'
import { VendorBusinessProfilesWorkspace } from './VendorBusinessProfilesWorkspace'
import { VendorTeamWorkspace } from './VendorTeamWorkspace'
import { VendorTeamInvitationAcceptance } from './VendorTeamInvitationAcceptance'
import { VendorQuotesWorkspace } from './VendorQuotesWorkspace'
import { VendorWorkOrdersWorkspace } from './VendorWorkOrdersWorkspace'
import { VendorPortfolioWorkspace } from './VendorPortfolioWorkspace'
import { VendorAvailabilityWorkspace } from './VendorAvailabilityWorkspace'

type VendorBusiness = { id: string; name: string; slug: string; status: string; role: string; country?: { name: string }; currency: { id: string; code: string; symbol: string; decimal_places: number } }
type OnboardingBusiness = { id: string; name: string; status: string; registered_at: string; reviewed_at?: string | null; profile: { description_complete: boolean; website_complete: boolean; service_categories_complete: boolean; service_areas_complete: boolean; registration_details_complete: boolean }; readiness: { completed_steps: number; total_steps: number; percentage: number; complete: boolean }; next_steps: string[] }
type OnboardingResult = { account: { email: string; email_verified: boolean; email_verified_at?: string | null }; businesses: OnboardingBusiness[] }
type LoginResult = {
  token: string
  user: { id: string; email: string; first_name: string; last_name: string; workspace: 'vendor' }
  vendor_business: { id: string; name: string; slug: string; status: string; role: string }
}

export function VendorApplication() {
  if (typeof window !== 'undefined' && window.location.pathname === '/vendor/accept-invitation') return <VendorTeamInvitationAcceptance />
  return <VendorApplicationWorkspace />
}

function VendorApplicationWorkspace() {
  const [token, setToken] = useState(() => localStorage.getItem('vendor_access_token') || '')
  const [businesses, setBusinesses] = useState<VendorBusiness[]>([])
  const [onboarding, setOnboarding] = useState<OnboardingResult | null>(null)
  const [onboardingError, setOnboardingError] = useState('')
  const [showBusinessProfile, setShowBusinessProfile] = useState(false)
  const [showTeamWorkspace, setShowTeamWorkspace] = useState(false)
  const [showQuotes, setShowQuotes] = useState(false)
  const [showWorkOrders, setShowWorkOrders] = useState(false)
  const [showPortfolio, setShowPortfolio] = useState(false)
  const [showAvailability, setShowAvailability] = useState(false)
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
    api<OnboardingResult>('/marketplace/vendor/onboarding')
      .then((result) => { if (!cancelled) setOnboarding(result) })
      .catch((err) => { if (!cancelled) setOnboardingError((err as Error).message) })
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
    setOnboarding(null)
    setOnboardingError('')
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
        {onboardingError && <div className="vendor-app-error" role="alert">{onboardingError}</div>}
        {onboarding && <section className="vendor-onboarding-panel" aria-labelledby="vendor-onboarding-heading">
          <div className="vendor-onboarding-heading"><div><p className="eyebrow">GETTING STARTED</p><h2 id="vendor-onboarding-heading">Your onboarding progress</h2></div><span className="vendor-onboarding-account">{onboarding.account.email_verified ? 'Email verified' : 'Email not verified'}</span></div>
          {onboarding.businesses.map((item) => <article className="vendor-onboarding-business" key={item.id}>
            <div className="vendor-onboarding-business-heading"><strong>{item.name}</strong><span className={'vendor-app-status ' + item.status}>{item.status === 'pending' ? 'Awaiting review' : item.status}</span></div>
            <p>{item.status === 'pending' ? 'Your registration has been received. Our team will review your business before it appears in public vendor search.' : item.status === 'verified' ? 'Your business is approved and can participate in the vendor network.' : item.status === 'rejected' ? 'Your business was not approved. Please contact support for the next steps.' : 'Vendor access is currently suspended. Please contact support.'}</p>
            <div className="vendor-onboarding-readiness" aria-label={`Profile readiness: ${item.readiness.percentage}%`}>
              <div><strong>Profile readiness</strong><span>{item.readiness.completed_steps} of {item.readiness.total_steps} steps complete · {item.readiness.percentage}%</span></div>
              <div className="vendor-onboarding-progress" role="progressbar" aria-valuemin={0} aria-valuemax={100} aria-valuenow={item.readiness.percentage}><span style={{ width: item.readiness.percentage + '%' }} /></div>
            </div>
            <ul className="vendor-onboarding-checklist">
              <li><span className={onboarding.account.email_verified ? 'complete' : ''}>{onboarding.account.email_verified ? '✓' : '○'}</span> Account email verified</li>
              <li><span className={item.profile.description_complete ? 'complete' : ''}>{item.profile.description_complete ? '✓' : '○'}</span> Business description added</li>
              <li><span className={item.profile.website_complete ? 'complete' : ''}>{item.profile.website_complete ? '✓' : '○'}</span> Business website added</li>
              <li><span className={item.profile.service_categories_complete ? 'complete' : ''}>{item.profile.service_categories_complete ? '✓' : '○'}</span> Services selected</li>
              <li><span className={item.profile.service_areas_complete ? 'complete' : ''}>{item.profile.service_areas_complete ? '✓' : '○'}</span> Operating areas added</li>
              <li><span className={item.profile.registration_details_complete ? 'complete' : ''}>{item.profile.registration_details_complete ? '✓' : '○'}</span> Business registration details added</li>
            </ul>
            {item.status === 'verified' && item.reviewed_at && <small>Approved {new Date(item.reviewed_at).toLocaleDateString()}</small>}
            {item.next_steps.length > 0 && <div className="vendor-onboarding-next"><strong>Next steps</strong><ul>{item.next_steps.map((step) => <li key={step}>{step}</li>)}</ul></div>}
          </article>)}
        </section>}
        {error && <div className="vendor-app-error" role="alert">{error}</div>}
        <div className="vendor-app-businesses">
          <div className="vendor-app-section-title"><h2>Your businesses</h2><span>{businesses.length} connected</span></div>
          {businesses.length === 0 ? <p className="vendor-app-empty">No active vendor business memberships are linked to this account.</p> : businesses.map((business) => <article key={business.id} className={selectedBusiness === business.id ? 'selected' : ''}>
            <div><strong>{business.name}</strong><span>{business.role} · {business.country?.name || 'Vendor network'}</span></div>
            <span className={'vendor-app-status ' + business.status}>{business.status}</span>
            <button type="button" onClick={() => setSelectedBusiness(business.id)} aria-pressed={selectedBusiness === business.id}>{selectedBusiness === business.id ? 'Selected' : 'Select'}</button>
          </article>)}
        </div>
        {selected && <div className="vendor-app-selection" role="status">
          <span>Selected workspace: <strong>{selected.name}</strong>.</span>
          {['owner', 'manager'].includes(selected.role) && <>
            <button type="button" onClick={() => setShowBusinessProfile(true)}>Edit business profile</button>
            <button type="button" onClick={() => setShowTeamWorkspace(true)}>Manage team</button>
            <button type="button" onClick={() => setShowQuotes(true)}>Quotations</button>
            <button type="button" onClick={() => setShowWorkOrders(true)}>Work orders</button>
            <button type="button" onClick={() => setShowPortfolio(true)}>Portfolio</button>
            <button type="button" onClick={() => setShowAvailability(true)}>Availability & appointments</button>
          </>}
        </div>}
      </section>
      {showBusinessProfile && selected && <VendorBusinessProfilesWorkspace vendors={[selected]} onClose={() => setShowBusinessProfile(false)} />}
      {showTeamWorkspace && selected && <VendorTeamWorkspace business={selected} onClose={() => setShowTeamWorkspace(false)} />}
      {showQuotes && selected && <VendorQuotesWorkspace vendors={[selected]} onClose={() => setShowQuotes(false)} />}
      {showWorkOrders && selected && <VendorWorkOrdersWorkspace vendors={[selected]} onClose={() => setShowWorkOrders(false)} />}
      {showPortfolio && selected && <VendorPortfolioWorkspace vendors={[selected]} onClose={() => setShowPortfolio(false)} />}
      {showAvailability && selected && <VendorAvailabilityWorkspace vendors={[selected]} onClose={() => setShowAvailability(false)} />}
      <footer className="vendor-app-footer"><ShieldCheck size={15} /> Secure access for vendor teams</footer>
    </main>
  }

  return <main className="vendor-app vendor-app-login">
    <header className="vendor-app-header"><a href="/vendor/login" className="vendor-app-brand"><BriefcaseBusiness size={21} /> PropaKeep <span>VENDOR NETWORK</span></a><a href="https://property-platform.vercel.app">Property management</a></header>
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
