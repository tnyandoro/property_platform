import propakeepLogo from './assets/PropaKeep logo.png'
import { ArrowRight, Building2, FileText, ShieldCheck, Wrench } from 'lucide-react'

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

export function RegistrationPage() {
  return (
    <div className="public-access-page">
      <header className="public-header">
        <a className="public-brand" href="/"><img src={propakeepLogo} alt="PropaKeep" /></a>
        <a className="public-login-link" href="/login">Already have access? Sign in</a>
      </header>
      <main className="public-access-content">
        <p className="eyebrow">GET STARTED WITH PROPAKEEP</p>
        <h1>Your workspace<br /><em>starts here.</em></h1>
        <p className="public-access-lead">
          PropaKeep access is currently set up through your organisation.
          Choose the route that applies to you.
        </p>
        <div className="public-access-options">
          <article>
            <Building2 size={25} />
            <h2>Property teams</h2>
            <p>Ask your organisation administrator to arrange your PropaKeep account and workspace access.</p>
            <a href="/login">Already have an account? Sign in <ArrowRight size={15} /></a>
          </article>
          <article>
            <FileText size={25} />
            <h2>Tenants</h2>
            <p>Your property team can invite you. Use the secure invitation link sent to your email to activate your tenant account.</p>
            <a href="/login">Have you activated your account? Sign in <ArrowRight size={15} /></a>
          </article>
        </div>
        <a className="public-back-link" href="/">← Back to PropaKeep</a>
      </main>
      <footer className="public-access-footer">© {new Date().getFullYear()} PropaKeep</footer>
    </div>
  )
}
