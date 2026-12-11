import { useState } from 'react'
import { ArrowRight, Check, ChevronDown, Clock3, ShieldCheck, Sparkles } from 'lucide-react'
import propakeepLogo from './assets/PropaKeep logo.png'
import { BillingCycle, PRICING_PLANS, TRIAL_DAYS, formatPlanPrice } from './billing/plans'
import './pricing.css'

type PricingPageProps = { isManagementUser?: boolean }

export function PricingPage({ isManagementUser = false }: PricingPageProps) {
  const [cycle, setCycle] = useState<BillingCycle>('monthly')
  const returnHref = isManagementUser ? '/?billing=open' : '/'
  const returnLabel = isManagementUser ? 'Back to Billing' : 'Sign in'

  return (
    <main className="pricing-page">
      <header className="pricing-nav">
        <a className="pricing-brand" href="/" aria-label="PropaKeep home">
          <img src={propakeepLogo} alt="PropaKeep" />
        </a>
        <nav aria-label="Main navigation">
          <a href="#plans">Pricing</a>
          <a href="#how-trial-works">Free trial</a>
          <a className="pricing-signin" href={returnHref}>{returnLabel} <ArrowRight size={15} /></a>
        </nav>
      </header>

      <section className="pricing-hero">
        <span className="pricing-eyebrow"><Sparkles size={14} /> Simple, transparent pricing</span>
        <h1>Property management that grows <em>with you.</em></h1>
        <p>One workspace for your properties, tenants, leases and maintenance. Start with the portfolio you have and upgrade as you grow.</p>
        <div className="trial-promise"><Clock3 size={17} /><strong>{TRIAL_DAYS} days free</strong><span>No credit card required to start</span></div>
      </section>

      <section className="pricing-plans-section" id="plans">
        <div className="pricing-section-heading">
          <div><span className="pricing-eyebrow">Choose your plan</span><h2>Clear pricing. No surprises.</h2></div>
          <div className="billing-switch" role="group" aria-label="Billing frequency">
            <button className={cycle === 'monthly' ? 'selected' : ''} onClick={() => setCycle('monthly')} aria-pressed={cycle === 'monthly'}>Monthly</button>
            <button className={cycle === 'annual' ? 'selected' : ''} onClick={() => setCycle('annual')} aria-pressed={cycle === 'annual'}>Annually <span>2 months free</span></button>
          </div>
        </div>

        <div className="pricing-grid">
          {PRICING_PLANS.map((plan) => (
            <article className={`pricing-card ${plan.highlighted ? 'featured' : ''}`} key={plan.id}>
              {plan.highlighted && <div className="popular-ribbon">Most popular</div>}
              <div className="pricing-card-top">
                <span className="plan-audience">{plan.audience}</span>
                <h3>{plan.name}</h3>
                <p>{plan.description}</p>
                <div className="plan-price">
                  <strong>{formatPlanPrice(plan, cycle)}</strong>
                  {plan.monthlyPrice !== null && <span>/ {cycle === 'annual' ? 'year' : 'month'}</span>}
                </div>
                {plan.unitLimit === null
                  ? <div className="plan-limit">Custom portfolio size</div>
                  : <div className="plan-limit">Up to {plan.unitLimit} active units</div>}
              </div>
              <div className="pricing-card-features">
                <span className="features-label">What's included</span>
                <ul>{plan.features.map((feature) => <li key={feature}><Check size={16} />{feature}</li>)}</ul>
              </div>
              <a className={`plan-cta ${plan.highlighted ? 'primary' : ''}`} href={isManagementUser && plan.id !== 'enterprise' ? `/?billing=open&plan=${encodeURIComponent(plan.id)}&interval=${cycle}` : returnHref}>{isManagementUser ? 'Continue to Billing' : plan.id === 'enterprise' ? 'Sign in to enquire' : 'Sign in to get started'} <ArrowRight size={16} /></a>
            </article>
          ))}
        </div>
        <p className="pricing-footnote">Prices are in USD. Annual billing is charged upfront. Enterprise pricing is agreed based on portfolio requirements.</p>
      </section>

      <section className="trial-explainer" id="how-trial-works">
        <div className="trial-icon"><ShieldCheck size={25} /></div>
        <div className="trial-copy">
          <span className="pricing-eyebrow">Try PropaKeep before you commit</span>
          <h2>Get the full experience for 45 days.</h2>
          <p>Explore the features in your chosen plan, organise your portfolio and invite your team. You won't be asked for a payment card to begin the trial.</p>
        </div>
        <div className="trial-details">
          <div><strong>45 days</strong><span>Full-feature access</span></div>
          <div><strong>$0 today</strong><span>No upfront payment</span></div>
          <div><strong>Your choice</strong><span>Choose when to subscribe</span></div>
        </div>
      </section>

      <section className="pricing-faq">
        <span className="pricing-eyebrow">Good to know</span>
        <h2>Questions, answered.</h2>
        <details><summary>What counts as an active unit? <ChevronDown size={17} /></summary><p>An active unit is a rental unit your organisation currently manages in PropaKeep. The plan limits will be enforced against active managed units, not the number of properties.</p></details>
        <details><summary>Can I change plans later? <ChevronDown size={17} /></summary><p>Yes. The intended subscription experience will let you upgrade or downgrade as your managed portfolio changes.</p></details>
        <details><summary>What happens after the free trial? <ChevronDown size={17} /></summary><p>You'll be able to choose a paid plan to continue. PropaKeep will not automatically charge you when the trial ends.</p></details>
        <details><summary>Do tenants need their own subscription? <ChevronDown size={17} /></summary><p>No. Tenant portal access is included as part of the property manager's subscription.</p></details>
      </section>

      <footer className="pricing-footer">
        <img src={propakeepLogo} alt="PropaKeep" />
        <span>Property management, kept simple.</span>
        <a href={returnHref}>{returnLabel} <ArrowRight size={14} /></a>
      </footer>
    </main>
  )
}
