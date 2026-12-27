import { useState } from 'react'
import propakeepLogo from './assets/PropaKeep logo.png'
import { ArrowRight, Building2, FileText, ShieldCheck, Wrench } from 'lucide-react'
import { api } from './api'

export function PublicLandingPage() {
  return (
    <div className="public-site">
      <header className="public-header">
        <a className="public-brand" href="/" aria-label="PropaKeep home">
          <img src={propakeepLogo} alt="PropaKeep" />
        </a>
        <nav className="public-nav" aria-label="Main navigation">
          <a href="#platform">Platform</a>
          <a href="#how-it-works">How it works</a>
          <a href="/marketplace/vendors">Find vendors</a>
          <a href="/pricing">Pricing</a>
        </nav>
        <div className="public-header-actions">
          <a className="public-login-link" href="/login">Sign in</a>
          <a className="public-button public-button-small" href="/register">
            Get started <ArrowRight size={15} />
          </a>
        </div>
      </header>

      <main>
        <section className="public-hero">
          <div className="public-hero-copy">
            <p className="eyebrow">PROPERTY OPERATIONS, IN ONE PLACE</p>
            <h1>Every property.<br />Every detail.<br /><em>In view.</em></h1>
            <p className="public-hero-description">
              Bring your property portfolio, people and day-to-day operations
              together. PropaKeep gives property teams a clearer way to manage
              what matters.
            </p>
            <div className="public-hero-actions">
              <a className="public-button" href="/register">
                Get started <ArrowRight size={16} />
              </a>
              <a className="public-secondary-link" href="/login">Already have an account? Sign in</a>
            </div>
            <div className="public-hero-note">
              <ShieldCheck size={16} />
              <span>A connected workspace for property teams and tenants.</span>
            </div>
          </div>
          <div className="public-hero-art" aria-label="Property portfolio illustration">
            <div className="public-orbit public-orbit-one" />
            <div className="public-orbit public-orbit-two" />
            <div className="public-visual-card">
              <div className="public-visual-top">
                <span>PROPakeep / OVERVIEW</span>
                <span className="public-live-dot">● LIVE</span>
              </div>
              <div className="public-visual-heading">Your portfolio</div>
              <div className="public-visual-subtitle">A clearer view of your properties.</div>
              <div className="public-visual-stat">
                <div><span>PROPERTY</span><strong>Portfolio</strong></div>
                <Building2 size={22} />
              </div>
              <div className="public-visual-lines">
                <span /><span /><span />
              </div>
              <div className="public-visual-bottom">
                <span>PROPERTY</span><span>OPERATIONS</span><span>PEOPLE</span>
              </div>
            </div>
            <div className="public-art-caption">01 — KNOW WHAT YOU MANAGE</div>
          </div>
        </section>

        <section className="public-platform" id="platform">
          <div className="public-section-intro">
            <p className="eyebrow">ONE CONNECTED WORKSPACE</p>
            <h2>Less scattered information.<br /><em>More control.</em></h2>
            <p>Keep the essential parts of property management connected, organised and easier to follow.</p>
          </div>
          <div className="public-feature-grid">
            <article className="public-feature">
              <Building2 size={23} />
              <p className="eyebrow">01 / PORTFOLIO</p>
              <h3>Know your properties</h3>
              <p>Keep property records, buildings, units and ownership information in one organised portfolio.</p>
            </article>
            <article className="public-feature">
              <Wrench size={23} />
              <p className="eyebrow">02 / OPERATIONS</p>
              <h3>Keep work moving</h3>
              <p>Coordinate maintenance requests, inspections, schedules and operational follow-through.</p>
            </article>
            <article className="public-feature">
              <FileText size={23} />
              <p className="eyebrow">03 / RECORDS</p>
              <h3>Keep details together</h3>
              <p>Bring leases, documents, property information and important records into a shared workspace.</p>
            </article>
          </div>
        </section>

        <section className="public-how" id="how-it-works">
          <div>
            <p className="eyebrow">A BETTER WAY TO WORK</p>
            <h2>Your properties.<br /><em>One point of view.</em></h2>
          </div>
          <div className="public-how-copy">
            <p>Whether you manage a growing portfolio or need a better connection between property teams and tenants, PropaKeep brings the work into one place.</p>
            <a className="public-button" href="/register">Explore access options <ArrowRight size={16} /></a>
          </div>
        </section>

        <section className="public-cta">
          <p className="eyebrow">MAKE THE WORK VISIBLE</p>
          <h2>Bring your property operations into view.</h2>
          <a className="public-button" href="/register">Get started <ArrowRight size={16} /></a>
        </section>
      </main>

      <footer className="public-footer">
        <a className="public-brand" href="/"><img src={propakeepLogo} alt="PropaKeep" /></a>
        <span>Property operations, made visible.</span>
        <div><a href="/pricing">Pricing</a><a href="/login">Sign in</a><a href="/register">Registration</a></div>
        <small>© {new Date().getFullYear()} PropaKeep</small>
      </footer>
    </div>
  )
}

type RegistrationResponse = {
  message: string
  email: string
}

function VerificationResendForm({ initialEmail }: { initialEmail: string }) {
  const [email, setEmail] = useState(initialEmail)
  const [sending, setSending] = useState(false)
  const [sent, setSent] = useState(false)
  const [error, setError] = useState('')

  async function resend(event: React.FormEvent<HTMLFormElement>) {
    event.preventDefault()
    setError('')
    setSent(false)
    setSending(true)
    try {
      await api<{ message: string }>('/email/verification/resend', {
        method: 'POST',
        body: JSON.stringify({ email }),
      })
      setSent(true)
    } catch (err) {
      setError((err as Error).message)
    } finally {
      setSending(false)
    }
  }

  return (
    <form className="registration-form" onSubmit={resend}>
      <section className="registration-section">
        <label>
          Email address
          <input
            type="email"
            value={email}
            onChange={(event) => setEmail(event.target.value)}
            autoComplete="email"
            maxLength={255}
            required
          />
        </label>
        {sent && <p className="login-success" role="status">If an unverified account exists for this address, a new verification email will be sent.</p>}
        {error && <div className="form-error" role="alert">{error}</div>}
        <button className="public-button registration-submit" type="submit" disabled={sending}>
          {sending ? 'Sending...' : 'Resend verification email'}
        </button>
      </section>
    </form>
  )
}

export function RegistrationPage() {
  const [organizationName, setOrganizationName] = useState('')
  const [firstName, setFirstName] = useState('')
  const [lastName, setLastName] = useState('')
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [passwordConfirmation, setPasswordConfirmation] = useState('')
  const [planCode, setPlanCode] = useState('growth')
  const [submitting, setSubmitting] = useState(false)
  const [error, setError] = useState('')
  const [registeredEmail, setRegisteredEmail] = useState('')

  async function submit(event: React.FormEvent<HTMLFormElement>) {
    event.preventDefault()
    setError('')

    if (password.length < 8) {
      setError('Use a password with at least 8 characters.')
      return
    }

    if (new TextEncoder().encode(password).length > 72) {
      setError('Your password must not exceed 72 bytes.')
      return
    }

    if (password !== passwordConfirmation) {
      setError('Your password confirmation does not match.')
      return
    }

    setSubmitting(true)

    try {
      const result = await api<RegistrationResponse>('/registrations', {
        method: 'POST',
        body: JSON.stringify({
          organization: { name: organizationName },
          administrator: {
            first_name: firstName,
            last_name: lastName,
            email,
            password,
            password_confirmation: passwordConfirmation,
          },
          plan_code: planCode,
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
    return (
      <div className="public-access-page">
        <header className="public-header">
          <a className="public-brand" href="/" aria-label="PropaKeep home">
            <img src={propakeepLogo} alt="PropaKeep" />
          </a>
        </header>
        <main className="public-access-content registration-content">
          <p className="eyebrow">ONE MORE STEP</p>
          <h1>Check your<br /><em>email.</em></h1>
          <p className="public-access-lead">
            Your organisation has been created. We sent a verification link to <strong>{registeredEmail}</strong>.
            Verify your email address before signing in. The link expires after 24 hours.
          </p>
          <VerificationResendForm initialEmail={registeredEmail} />
          <a className="public-back-link" href="/login">Return to sign in</a>
        </main>
        <footer className="public-access-footer">© {new Date().getFullYear()} PropaKeep</footer>
      </div>
    )
  }

  return (
    <div className="public-access-page">
      <header className="public-header">
        <a className="public-brand" href="/" aria-label="PropaKeep home">
          <img src={propakeepLogo} alt="PropaKeep" />
        </a>
        <a className="public-login-link" href="/login">Already have access? Sign in</a>
      </header>

      <main className="public-access-content registration-content">
        <p className="eyebrow">GET STARTED WITH PROPAKEEP</p>
        <h1>Your workspace<br /><em>starts here.</em></h1>
        <p className="public-access-lead">
          Create your organisation and administrator account. Your workspace
          includes a 45-day trial of your selected plan.
        </p>

        <form className="registration-form" onSubmit={submit}>
          <section className="registration-section">
            <div className="registration-section-heading">
              <Building2 size={21} />
              <div>
                <h2>Your organisation</h2>
                <p>Set up the property workspace.</p>
              </div>
            </div>
            <label>
              Organisation name
              <input
                value={organizationName}
                onChange={(event) => setOrganizationName(event.target.value)}
                autoComplete="organization"
                maxLength={150}
                required
              />
            </label>
          </section>

          <section className="registration-section">
            <div className="registration-section-heading">
              <ShieldCheck size={21} />
              <div>
                <h2>Administrator account</h2>
                <p>You'll be the first administrator of this workspace.</p>
              </div>
            </div>
            <div className="registration-fields">
              <label>
                First name
                <input value={firstName} onChange={(event) => setFirstName(event.target.value)} autoComplete="given-name" maxLength={100} required />
              </label>
              <label>
                Last name
                <input value={lastName} onChange={(event) => setLastName(event.target.value)} autoComplete="family-name" maxLength={100} required />
              </label>
            </div>
            <label>
              Work email
              <input type="email" value={email} onChange={(event) => setEmail(event.target.value)} autoComplete="email" maxLength={255} required />
            </label>
            <div className="registration-fields">
              <label>
                Password
                <input type="password" value={password} onChange={(event) => setPassword(event.target.value)} autoComplete="new-password" minLength={8} required />
              </label>
              <label>
                Confirm password
                <input type="password" value={passwordConfirmation} onChange={(event) => setPasswordConfirmation(event.target.value)} autoComplete="new-password" minLength={8} required />
              </label>
            </div>
            <p className="registration-hint">At least 8 characters. Maximum 72 bytes.</p>
          </section>

          <section className="registration-section">
            <div className="registration-section-heading">
              <FileText size={21} />
              <div>
                <h2>Choose your plan</h2>
                <p>Start with a 45-day trial. No payment is collected during registration.</p>
              </div>
            </div>
            <label>
              Subscription plan
              <select value={planCode} onChange={(event) => setPlanCode(event.target.value)}>
                <option value="starter">Starter</option>
                <option value="growth">Growth</option>
                <option value="professional">Professional</option>
              </select>
            </label>
          </section>

          {error && <div className="form-error" role="alert">{error}</div>}

          <button className="public-button registration-submit" type="submit" disabled={submitting}>
            {submitting ? 'Creating your workspace...' : 'Create organisation and start trial'}
            {!submitting && <ArrowRight size={16} />}
          </button>
          <p className="registration-terms">
            By creating an account, you confirm that you are authorised to register
            this organisation and agree to use PropaKeep responsibly.
          </p>
        </form>

        <a className="public-back-link" href="/">← Back to PropaKeep</a>
      </main>

      <footer className="public-access-footer">© {new Date().getFullYear()} PropaKeep</footer>
    </div>
  )
}

export function EmailVerificationPage() {
  const token = new URLSearchParams(window.location.search).get('token') || ''
  const [submitting, setSubmitting] = useState(false)
  const [success, setSuccess] = useState(false)
  const [error, setError] = useState('')

  async function confirm(event: React.FormEvent<HTMLFormElement>) {
    event.preventDefault()
    setError('')
    if (!token) {
      setError('This verification link is missing its security token.')
      return
    }

    setSubmitting(true)
    try {
      await api('/email/verification/confirm', {
        method: 'POST',
        body: JSON.stringify({ token }),
      })
      setSuccess(true)
    } catch (err) {
      setError((err as Error).message)
    } finally {
      setSubmitting(false)
    }
  }

  return (
    <div className="public-access-page">
      <header className="public-header">
        <a className="public-brand" href="/" aria-label="PropaKeep home">
          <img src={propakeepLogo} alt="PropaKeep" />
        </a>
      </header>
      <main className="public-access-content registration-content">
        {success ? <>
          <p className="eyebrow">EMAIL VERIFIED</p>
          <h1>You’re all<br /><em>set.</em></h1>
          <p className="public-access-lead">Your email address is verified. You can now sign in to your PropaKeep organisation workspace.</p>
          <a className="public-button" href="/login">Continue to sign in <ArrowRight size={16} /></a>
        </> : <>
          <p className="eyebrow">ACCOUNT VERIFICATION</p>
          <h1>Verify your<br /><em>email.</em></h1>
          <p className="public-access-lead">Confirm your email address to activate access to your PropaKeep organisation workspace. This action only happens when you press the button below.</p>
          <form className="registration-form" onSubmit={confirm}>
            {error && <div className="form-error" role="alert">{error}</div>}
            <button className="public-button registration-submit" type="submit" disabled={submitting || !token}>
              {submitting ? 'Verifying...' : 'Verify email address'}
            </button>
          </form>
          {error && <VerificationResendForm initialEmail="" />}
        </>}
        <a className="public-back-link" href="/">← Back to PropaKeep</a>
      </main>
      <footer className="public-access-footer">© {new Date().getFullYear()} PropaKeep</footer>
    </div>
  )
}
