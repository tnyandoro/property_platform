import { useState, type FormEvent } from 'react'
import { ArrowRight } from 'lucide-react'
import { api } from './api'

type Props = { onBackToLogin: () => void }

export function VendorRegistrationForm({ onBackToLogin }: Props) {
  const [owner, setOwner] = useState({ first_name: '', last_name: '', email: '', password: '', password_confirmation: '' })
  const [business, setBusiness] = useState({
    business_name: '', business_type: 'company', country_iso_code: 'ZA',
    contact_email: '', contact_phone: '', legal_name: '', registration_number: '',
    registration_country_iso_code: '', website_url: '', description: '',
  })
  const [submitting, setSubmitting] = useState(false)
  const [error, setError] = useState('')
  const [registeredEmail, setRegisteredEmail] = useState('')

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    setError('')
    if (new TextEncoder().encode(owner.password).length > 72) {
      setError('Password must not exceed 72 bytes.')
      return
    }
    if (owner.password !== owner.password_confirmation) {
      setError('Password confirmation does not match.')
      return
    }
    setSubmitting(true)
    try {
      const result = await api<{ email: string }>('/marketplace/vendor/registrations', {
        method: 'POST',
        body: JSON.stringify({
          owner,
          business: {
            ...business,
            contact_email: business.contact_email || owner.email,
            registration_country_iso_code: business.registration_number
              ? business.registration_country_iso_code || business.country_iso_code
              : '',
          },
        }),
      })
      setRegisteredEmail(result.email)
    } catch (err) {
      setError((err as Error).message)
    } finally {
      setSubmitting(false)
    }
  }

  if (registeredEmail) {
    return <section className="vendor-app-login-card">
      <p className="eyebrow">ONE MORE STEP</p>
      <h2>Check your email</h2>
      <p>Verification instructions have been sent to <strong>{registeredEmail}</strong>. Verify your email before signing in. Your business will remain pending review until approved.</p>
      <button type="button" onClick={onBackToLogin}>Return to vendor sign in</button>
    </section>
  }

  return <form className="vendor-app-login-card vendor-app-register-card" onSubmit={submit}>
    <p className="eyebrow">JOIN THE NETWORK</p>
    <h2>Register your business</h2>
    <p>Create a vendor account. New businesses enter the network pending verification.</p>
    <div className="vendor-registration-grid">
      <label>First name<input value={owner.first_name} onChange={(e) => setOwner({ ...owner, first_name: e.target.value })} autoComplete="given-name" required /></label>
      <label>Last name<input value={owner.last_name} onChange={(e) => setOwner({ ...owner, last_name: e.target.value })} autoComplete="family-name" required /></label>
    </div>
    <label>Account email<input type="email" value={owner.email} onChange={(e) => setOwner({ ...owner, email: e.target.value })} autoComplete="email" required /></label>
    <div className="vendor-registration-grid">
      <label>Password<input type="password" value={owner.password} onChange={(e) => setOwner({ ...owner, password: e.target.value })} autoComplete="new-password" minLength={8} required /></label>
      <label>Confirm password<input type="password" value={owner.password_confirmation} onChange={(e) => setOwner({ ...owner, password_confirmation: e.target.value })} autoComplete="new-password" minLength={8} required /></label>
    </div>
    <label>Business name<input value={business.business_name} onChange={(e) => setBusiness({ ...business, business_name: e.target.value })} autoComplete="organization" required /></label>
    <div className="vendor-registration-grid">
      <label>Business type<select value={business.business_type} onChange={(e) => setBusiness({ ...business, business_type: e.target.value })}><option value="company">Company</option><option value="sole_trader">Sole trader</option><option value="partnership">Partnership</option><option value="informal">Informal business</option></select></label>
      <label>Operating country<select value={business.country_iso_code} onChange={(e) => setBusiness({ ...business, country_iso_code: e.target.value })}><option value="ZA">South Africa</option><option value="ZW">Zimbabwe</option></select></label>
    </div>
    <label>Business contact email<input type="email" value={business.contact_email} onChange={(e) => setBusiness({ ...business, contact_email: e.target.value })} placeholder={owner.email || 'contact@example.com'} /></label>
    <label>Business contact phone<input type="tel" value={business.contact_phone} onChange={(e) => setBusiness({ ...business, contact_phone: e.target.value })} autoComplete="tel" required /></label>
    <label>Legal name (optional)<input value={business.legal_name} onChange={(e) => setBusiness({ ...business, legal_name: e.target.value })} /></label>
    <label>Registration number (optional)<input value={business.registration_number} onChange={(e) => setBusiness({ ...business, registration_number: e.target.value })} /></label>
    <label>Registration country<select value={business.registration_country_iso_code || business.country_iso_code} onChange={(e) => setBusiness({ ...business, registration_country_iso_code: e.target.value })}><option value="ZA">South Africa</option><option value="ZW">Zimbabwe</option></select></label>
    <label>Website (optional)<input type="url" value={business.website_url} onChange={(e) => setBusiness({ ...business, website_url: e.target.value })} placeholder="https://" /></label>
    <label>Business description (optional)<textarea value={business.description} onChange={(e) => setBusiness({ ...business, description: e.target.value })} rows={3} /></label>
    {error && <div className="vendor-app-error" role="alert">{error}</div>}
    <button type="submit" disabled={submitting}>{submitting ? 'Submitting registration…' : 'Create vendor account'} <ArrowRight size={16} /></button>
    <small>By registering, you confirm you are authorised to represent this business. Your business must be verified before appearing in public vendor search.</small>
    <button type="button" className="vendor-app-text-button" onClick={onBackToLogin}>Already registered? Sign in</button>
  </form>
}
