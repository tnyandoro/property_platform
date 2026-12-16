import { useEffect, useState } from 'react'
import { ArrowLeft, CalendarClock, CheckCircle2, CreditCard, ExternalLink, LoaderCircle, RefreshCw, ShieldCheck, X } from 'lucide-react'
import { api } from './api'
import { PRICING_PLANS } from './billing/plans'
import './billing-settings.css'

type Payment = { reference: string; receipt_id?: string | null; amount_cents: number; currency: string; status: 'pending' | 'paid' | 'review'; paid_at?: string | null; created_at: string }
type Subscription = {
  id: string; plan_code: string; status: 'trialing' | 'active' | 'past_due' | 'expired' | 'cancelled'
  billing_interval: 'monthly' | 'annual'; currency: string; price_cents: number
  trial_started_at?: string | null; trial_ends_at?: string | null; trial_expired: boolean; access_granted: boolean
  active_units: number; unit_limit: number | null; units_remaining: number | null
  grace_period_ends_at?: string | null; current_period_starts_at?: string | null; current_period_ends_at?: string | null
  payment_provider?: string | null; can_manage_billing: boolean; payments: Payment[]
}
function dateLabel(value?: string | null) {
  if (!value) return '—'
  return new Intl.DateTimeFormat(undefined, { day: 'numeric', month: 'short', year: 'numeric' }).format(new Date(value))
}
function money(cents: number, currency: string) {
  return new Intl.NumberFormat(undefined, { style: 'currency', currency }).format(cents / 100)
}
function statusLabel(status: string) {
  return status.replace('_', ' ').replace(/\b\w/g, (letter) => letter.toUpperCase())
}

export function BillingSettings({ onClose }: { onClose: () => void }) {
  const [pricingSelection] = useState(() => {
    const params = new URLSearchParams(window.location.search)
    return params.has('plan') || params.has('interval')
  })
  const [subscription, setSubscription] = useState<Subscription | null>(null)
  const [interval, setInterval] = useState<'monthly' | 'annual'>(() => new URLSearchParams(window.location.search).get('interval') === 'annual' ? 'annual' : 'monthly')
  const [selectedPlanCode, setSelectedPlanCode] = useState(() => new URLSearchParams(window.location.search).get('plan') || '')
  const [loading, setLoading] = useState(true)
  const [checkoutLoading, setCheckoutLoading] = useState(false)
  const [trialStarting, setTrialStarting] = useState(false)
  const [error, setError] = useState('')
  const [notice, setNotice] = useState('')

  async function loadSubscription() {
    setLoading(true); setError('')
    try {
      const response = await api<{ subscription: Subscription | null }>('/subscription')
      setSubscription(response.subscription)
      if (response.subscription) {
        if (!pricingSelection) {
          setInterval(response.subscription.billing_interval)
          setSelectedPlanCode(response.subscription.plan_code)
        }
      }
    } catch (err) { setError(err instanceof Error ? err.message : 'Billing details could not be loaded.') }
    finally { setLoading(false) }
  }
  useEffect(() => { void loadSubscription() }, [])
  useEffect(() => {
    const params = new URLSearchParams(window.location.search)
    if (params.get('billing') !== 'return') return

    const checkoutId = params.get('checkout_id')
    const shortUrl = params.get('short_url')
    const paymentReference = params.get('payment_reference')

    const cleanReturnParams = () => {
      const current = new URLSearchParams(window.location.search)
      ;['billing', 'checkout_id', 'short_url', 'payment_reference'].forEach((key) => current.delete(key))
      const query = current.toString()
      window.history.replaceState(
        {},
        '',
        window.location.pathname + (query ? `?${query}` : '') + window.location.hash,
      )
    }

    if (!checkoutId || !shortUrl || !paymentReference) {
      setNotice('Linkwa returned you to PropaKeep, but the payment details were incomplete. Your payment has not been confirmed. Please contact support if you were charged.')
      cleanReturnParams()
      return
    }

    setNotice('Checking your Linkwa payment securely…')

    void (async () => {
      try {
        const result = await api<{ status: 'verified' | 'pending' | 'manual_review' }>(
          '/subscription/linkwa_verify',
          {
            method: 'POST',
            body: JSON.stringify({
              checkout_id: checkoutId,
              short_url: shortUrl,
              payment_reference: paymentReference,
            }),
          },
        )

        if (result.status === 'verified') {
          setNotice('Payment verified successfully. Your subscription has been updated.')
        } else if (result.status === 'manual_review') {
          setNotice('Linkwa reports a payment, but it needs manual verification. Your subscription has not been activated automatically.')
        } else {
          setNotice('Your payment is not yet confirmed by Linkwa. Please refresh billing details shortly.')
        }

        await loadSubscription()
      } catch (err) {
        setError(err instanceof Error ? err.message : 'Payment verification could not be completed.')
        setNotice('We could not confirm your Linkwa payment yet. Please try refreshing your billing details.')
      } finally {
        cleanReturnParams()
      }
    })()
  }, [])

  async function startTrial() {
    const planCode = selectedPlanCode || 'starter'
    if (planCode === 'enterprise') return
    setTrialStarting(true); setError('')
    try {
      const response = await api<{ subscription: Subscription }>('/subscription/start_trial', {
        method: 'POST',
        body: JSON.stringify({ plan_code: planCode }),
      })
      setSubscription(response.subscription)
      setSelectedPlanCode(response.subscription.plan_code)
    } catch (err) {
      setError(err instanceof Error ? err.message : 'The free trial could not be started.')
    } finally {
      setTrialStarting(false)
    }
  }

  async function beginCheckout() {
    if (!subscription || !subscription.can_manage_billing) return
    setCheckoutLoading(true); setError('')
    try {
      const result = await api<{ checkout_url: string }>('/subscription/linkwa_checkout', {
        method: 'POST',
        body: JSON.stringify({ plan_code: selectedPlanCode || subscription.plan_code, billing_interval: interval }),
      })
      window.location.assign(result.checkout_url)
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Checkout could not be started.')
      setCheckoutLoading(false)
    }
  }
  const plan = subscription ? PRICING_PLANS.find((item) => item.id === subscription.plan_code) : null
  const renewalNotDue = Boolean(subscription?.status === 'active' && subscription.current_period_ends_at && new Date(subscription.current_period_ends_at) > new Date())

  return <div className="billing-settings-backdrop" onMouseDown={(event) => { if (event.target === event.currentTarget) onClose() }}>
    <section className="billing-settings-panel" role="dialog" aria-modal="true" aria-labelledby="billing-settings-title">
      <header className="billing-settings-header">
        <div><span className="billing-settings-eyebrow"><CreditCard size={14} /> Organisation</span><h2 id="billing-settings-title">Billing & subscription</h2><p>Manage your PropaKeep plan and review payments.</p></div>
        <button className="billing-close-button" type="button" onClick={onClose} aria-label="Close billing"><X size={19} /></button>
      </header>
      {loading ? <div className="billing-loading"><LoaderCircle size={20} className="billing-spinner" /> Loading billing details…</div> : error && !subscription ? <div className="billing-error" role="alert">{error}<button type="button" onClick={() => void loadSubscription()}>Try again</button></div> : !subscription ? <div className="billing-empty"><CreditCard size={30} /><h3>Choose your PropaKeep plan</h3><p>Start your 45-day free trial. No payment is taken today.</p>{error && <div className="billing-error" role="alert">{error}</div>}<label htmlFor="trial-plan">Plan</label><select id="trial-plan" value={selectedPlanCode || 'starter'} onChange={(event) => setSelectedPlanCode(event.target.value)} disabled={trialStarting}><option value="starter">Starter — up to 5 units</option><option value="growth">Growth — up to 30 units</option><option value="professional">Professional — up to 100 units</option></select><button type="button" onClick={() => void startTrial()} disabled={trialStarting}>{trialStarting ? <LoaderCircle size={16} className="billing-spinner" /> : <CheckCircle2 size={16} />}{trialStarting ? 'Starting trial…' : 'Start 45-day free trial'}</button><a href="/pricing">Compare plans <ExternalLink size={14} /></a></div> : <>
        {notice && <div className="billing-notice" role="status"><CheckCircle2 size={17} />{notice}</div>}
        {error && <div className="billing-error" role="alert">{error}</div>}
        <div className="billing-overview">
          <div className="billing-plan-heading"><div><span className="billing-label">Current plan</span><h3>{plan?.name || subscription.plan_code}</h3><p>{subscription.unit_limit == null ? 'Custom unit allowance' : 'Up to ' + subscription.unit_limit + ' active units'}</p></div><span className={'billing-status billing-status-' + subscription.status}>{statusLabel(subscription.status)}</span></div>
          <div className="billing-metrics">
            <div><span>Plan price</span><strong>{money(subscription.price_cents, subscription.currency)}<small> / {subscription.billing_interval === 'annual' ? 'year' : 'month'}</small></strong></div>
            <div><span>Managed units</span><strong>{subscription.active_units}{subscription.unit_limit == null ? ' / Unlimited' : ' / ' + subscription.unit_limit}</strong></div>
            <div><span>Payment provider</span><strong>{subscription.payment_provider ? 'Linkwa' : 'Not set'}</strong></div>
          </div>
          <div className="billing-dates">
            {subscription.status === 'trialing' ? <div><CalendarClock size={17} /><span>Trial ends</span><strong>{dateLabel(subscription.trial_ends_at)}</strong></div> : <div><CalendarClock size={17} /><span>Current period ends</span><strong>{dateLabel(subscription.current_period_ends_at)}</strong></div>}
            {subscription.status === 'past_due' && <div><RefreshCw size={17} /><span>Grace period ends</span><strong>{dateLabel(subscription.grace_period_ends_at)}</strong></div>}
          </div>
          <div className="billing-usage"><div><span>Unit allowance used</span><strong>{subscription.unit_limit == null ? 'No fixed limit' : subscription.active_units + ' of ' + subscription.unit_limit}</strong></div>{subscription.unit_limit != null && <div className="billing-usage-track"><span style={{ width: Math.min(100, subscription.active_units / Math.max(1, subscription.unit_limit) * 100) + '%' }} /></div>}</div>
        </div>
        <section className="billing-renewal">
          <div><span className="billing-label">Manual payment</span><h3>{subscription.status === 'trialing' ? 'Continue with a paid plan' : 'Renew your subscription'}</h3><p>Choose a plan and billing period, then continue to Linkwa's secure checkout. PropaKeep does not automatically charge you.</p></div>
          <div className="billing-renewal-controls"><label htmlFor="billing-plan">Plan</label><select id="billing-plan" value={selectedPlanCode || subscription.plan_code} onChange={(event) => setSelectedPlanCode(event.target.value)} disabled={!subscription.can_manage_billing || checkoutLoading || subscription.status !== 'trialing'}>{PRICING_PLANS.filter((item) => item.id !== 'enterprise').map((item) => <option key={item.id} value={item.id}>{item.name} — up to {item.unitLimit} units</option>)}</select><label htmlFor="billing-interval">Billing period</label><select id="billing-interval" value={interval} onChange={(event) => setInterval(event.target.value as 'monthly' | 'annual')} disabled={!subscription.can_manage_billing || checkoutLoading || (subscription.status !== 'trialing')}><option value="monthly">Monthly</option><option value="annual">Annual — 2 months free</option></select><button type="button" onClick={() => void beginCheckout()} disabled={!subscription.can_manage_billing || checkoutLoading || renewalNotDue}>{checkoutLoading ? <LoaderCircle size={16} className="billing-spinner" /> : <CreditCard size={16} />}{checkoutLoading ? 'Opening checkout…' : subscription.status === 'trialing' ? 'Pay with Linkwa' : renewalNotDue ? 'Renewal not due yet' : 'Renew with Linkwa'}</button></div>
          {!subscription.can_manage_billing && <p className="billing-admin-note"><ShieldCheck size={15} /> Only an organisation administrator can manage billing.</p>}{renewalNotDue && <p className="billing-admin-note">Your current paid period runs until {dateLabel(subscription.current_period_ends_at)}. Renewal opens when that period ends.</p>}
        </section>
        <section className="billing-history">
          <div className="billing-history-heading"><div><span className="billing-label">Transactions</span><h3>Payment history</h3></div><span>{subscription.payments.length} recent</span></div>
          {subscription.payments.length ? <div className="billing-table-wrap"><table><thead><tr><th>Date</th><th>Reference</th><th>Status</th><th>Amount</th></tr></thead><tbody>{subscription.payments.map((payment) => <tr key={payment.reference}><td>{dateLabel(payment.paid_at || payment.created_at)}</td><td>{payment.reference}</td><td><span className={'billing-payment-status billing-payment-' + payment.status}>{statusLabel(payment.status)}</span></td><td>{money(payment.amount_cents, payment.currency)}</td></tr>)}</tbody></table></div> : <p className="billing-no-payments">No payments recorded yet. Completed Linkwa payments will appear here.</p>}
        </section>
        <footer className="billing-settings-footer"><span><ShieldCheck size={15} /> Payments are verified securely by Linkwa webhooks.</span><button type="button" onClick={onClose}><ArrowLeft size={15} /> Back to portfolio</button></footer>
      </>}
    </section>
  </div>
}
