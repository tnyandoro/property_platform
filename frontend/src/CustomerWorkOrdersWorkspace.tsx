import { useEffect, useState } from 'react'
import { CalendarClock, CheckCircle2, Clock3, RefreshCw, X, XCircle } from 'lucide-react'
import { api } from './api'
import './customer-work-orders.css'

type CustomerResponse = {
  id: string
  response_type: 'confirmed' | 'issue_reported'
  note: string | null
  responded_at: string
}

type VendorReview = { id: string; rating: number; comment: string | null; created_at: string }

type CustomerWorkOrder = {
  id: string
  subject: string
  vendor: { id: string; name: string }
  property: { id: string; name: string } | null
  quote: { amount_minor_units: number; currency: { code: string; symbol: string; decimal_places: number } }
  status: 'scheduled' | 'in_progress' | 'completed' | 'cancelled'
  scheduled_for: string | null
  started_at: string | null
  completed_at: string | null
  cancelled_at: string | null
  completion_note: string | null
  customer_responses: CustomerResponse[]
  review: VendorReview | null
  created_at: string
}

type Props = { onClose: () => void }

function formatDate(value: string | null) {
  return value ? new Date(value).toLocaleString() : 'Awaiting vendor schedule'
}

function formatAmount(order: CustomerWorkOrder) {
  const { amount_minor_units, currency } = order.quote
  const amount = amount_minor_units / (10 ** currency.decimal_places)
  return `${currency.symbol}${amount.toLocaleString(undefined, { minimumFractionDigits: currency.decimal_places, maximumFractionDigits: currency.decimal_places })} ${currency.code}`
}

export function CustomerWorkOrdersWorkspace({ onClose }: Props) {
  const [orders, setOrders] = useState<CustomerWorkOrder[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [responseNotes, setResponseNotes] = useState<Record<string, string>>({})
  const [submittingId, setSubmittingId] = useState('')
  const [reviewRatings, setReviewRatings] = useState<Record<string, number>>({})
  const [reviewComments, setReviewComments] = useState<Record<string, string>>({})

  async function refresh() {
    setLoading(true)
    setError('')
    try {
      const result = await api<{ data: CustomerWorkOrder[] }>('/marketplace/customer/work_orders')
      setOrders(result.data)
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Your work orders could not be loaded.')
    } finally {
      setLoading(false)
    }
  }

  async function respond(order: CustomerWorkOrder, responseType: CustomerResponse['response_type']) {
    const note = responseNotes[order.id]?.trim() || ''
    if (responseType === 'issue_reported' && !note) {
      setError('Please describe the issue before submitting your report.')
      return
    }

    setSubmittingId(order.id)
    setError('')
    try {
      await api(`/marketplace/customer/work_orders/${order.id}/responses`, {
        method: 'POST',
        body: JSON.stringify({ response_type: responseType, note }),
      })
      setResponseNotes((current) => ({ ...current, [order.id]: '' }))
      await refresh()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Your response could not be submitted.')
    } finally {
      setSubmittingId('')
    }
  }

  async function submitReview(order: CustomerWorkOrder) {
    const rating = reviewRatings[order.id]
    if (!rating) { setError('Choose a star rating before submitting your review.'); return }
    setSubmittingId(order.id)
    setError('')
    try {
      await api(`/marketplace/customer/work_orders/${order.id}/review`, { method: 'POST', body: JSON.stringify({ review: { rating, comment: reviewComments[order.id]?.trim() || '' } }) })
      await refresh()
    } catch (err) { setError(err instanceof Error ? err.message : 'Your review could not be submitted.') }
    finally { setSubmittingId('') }
  }

  useEffect(() => { void refresh() }, [])

  const counts = {
    total: orders.length,
    active: orders.filter((order) => ['scheduled', 'in_progress'].includes(order.status)).length,
    completed: orders.filter((order) => order.status === 'completed').length,
  }

  return <div className="customer-work-orders-overlay" role="dialog" aria-modal="true" aria-labelledby="customer-work-orders-title">
    <div className="customer-work-orders-shell">
      <header className="customer-work-orders-header">
        <div><p className="eyebrow">PropaKeep · Vendor network</p><h1 id="customer-work-orders-title">My work orders</h1><p>Follow jobs from accepted quotations through to completion.</p></div>
        <button className="icon-button" type="button" aria-label="Close customer work orders" onClick={onClose}><X size={18} /></button>
      </header>
      <section className="customer-work-order-stats" aria-label="Work order summary">
        <div><span>Total jobs</span><strong>{counts.total}</strong></div>
        <div><span>Active jobs</span><strong>{counts.active}</strong></div>
        <div><span>Completed</span><strong>{counts.completed}</strong></div>
      </section>
      {error && <div className="error-banner" role="alert">{error}</div>}
      <div className="customer-work-order-toolbar"><span>Jobs linked to your account and organisation</span><button className="secondary-button" type="button" onClick={() => void refresh()} disabled={loading}><RefreshCw size={14} /> Refresh</button></div>
      {loading ? <div className="customer-work-orders-empty"><span className="spinner" /> Loading your work orders…</div> : orders.length ? <div className="customer-work-order-list">
        {orders.map((order) => {
          const latestResponse = order.customer_responses[order.customer_responses.length - 1]
          const alreadyConfirmed = latestResponse?.response_type === 'confirmed'
          return <article className="customer-work-order-card" key={order.id}>
            <div className="customer-work-order-heading"><div><p className="eyebrow">{order.property?.name || 'Marketplace job'}</p><h2>{order.subject}</h2><p className="customer-work-order-vendor">Provided by <strong>{order.vendor.name}</strong></p></div><span className={`customer-work-order-status status-${order.status}`}>{order.status.replace('_', ' ')}</span></div>
            <div className="customer-work-order-meta"><span>Accepted quote: <strong>{formatAmount(order)}</strong></span><span><CalendarClock size={14} /> Scheduled: {formatDate(order.scheduled_for)}</span></div>
            <div className="customer-work-order-timeline">
              <span className={order.status !== 'cancelled' ? 'complete' : ''}><CheckCircle2 size={15} /> Quote accepted</span>
              <span className={order.started_at ? 'complete' : ''}><Clock3 size={15} /> {order.started_at ? `Started ${formatDate(order.started_at)}` : 'Work not started'}</span>
              {order.completed_at && <span className="complete"><CheckCircle2 size={15} /> Completed {formatDate(order.completed_at)}</span>}
              {order.cancelled_at && <span className="cancelled"><XCircle size={15} /> Cancelled {formatDate(order.cancelled_at)}</span>}
            </div>
            {order.completion_note && <section className="customer-work-order-note"><strong>Vendor completion note</strong><p>{order.completion_note}</p></section>}
            {order.customer_responses.length > 0 && <section className="customer-work-order-note customer-work-order-response-history">
              <strong>Customer response history</strong>
              {order.customer_responses.map((response) => <p key={response.id}><b>{response.response_type === 'confirmed' ? 'Completion confirmed' : 'Issue reported'}</b> · {formatDate(response.responded_at)}{response.note ? ` — ${response.note}` : ''}</p>)}
            </section>}
            {order.status === 'completed' && !alreadyConfirmed && <section className="customer-work-order-feedback">
              <h3>Has the vendor finished the work satisfactorily?</h3>
              <label htmlFor={`response-note-${order.id}`}>Optional note, or describe what still needs attention</label>
              <textarea id={`response-note-${order.id}`} rows={2} maxLength={2000} value={responseNotes[order.id] || ''} onChange={(event) => setResponseNotes((current) => ({ ...current, [order.id]: event.target.value }))} />
              <div className="customer-work-order-feedback-actions">
                <button type="button" className="primary-button" disabled={submittingId === order.id} onClick={() => void respond(order, 'confirmed')}>Confirm completion</button>
                <button type="button" className="secondary-button" disabled={submittingId === order.id || !(responseNotes[order.id] || '').trim()} onClick={() => void respond(order, 'issue_reported')}>Report an issue</button>
              </div>
            </section>}
            {alreadyConfirmed && <p className="customer-work-order-confirmed"><CheckCircle2 size={15} /> You confirmed this work order.</p>}
            {alreadyConfirmed && order.review && <section className="customer-work-order-note"><strong>Your review · {'★'.repeat(order.review.rating)}{'☆'.repeat(5 - order.review.rating)}</strong><p>{order.review.comment || 'No written feedback provided.'}</p></section>}
            {alreadyConfirmed && !order.review && <section className="customer-work-order-feedback customer-work-order-review">
              <h3>Rate your experience with {order.vendor.name}</h3>
              <label>Overall rating</label>
              <div className="customer-work-order-feedback-actions" role="group" aria-label="Vendor rating from one to five stars">
                {[1, 2, 3, 4, 5].map((rating) => <button key={rating} type="button" className={reviewRatings[order.id] === rating ? 'primary-button' : 'secondary-button'} aria-pressed={reviewRatings[order.id] === rating} onClick={() => setReviewRatings((current) => ({ ...current, [order.id]: rating }))}>{'★'.repeat(rating)}</button>)}
              </div>
              <label htmlFor={`review-comment-${order.id}`}>Written feedback (optional)</label>
              <textarea id={`review-comment-${order.id}`} rows={3} maxLength={2000} value={reviewComments[order.id] || ''} onChange={(event) => setReviewComments((current) => ({ ...current, [order.id]: event.target.value }))} />
              <div className="customer-work-order-feedback-actions"><button type="button" className="primary-button" disabled={submittingId === order.id || !reviewRatings[order.id]} onClick={() => void submitReview(order)}>{submittingId === order.id ? 'Submitting…' : 'Submit review'}</button></div>
            </section>}
          </article>
        })}
      </div> : <div className="customer-work-orders-empty"><Clock3 size={28} /><h2>No work orders yet</h2><p>When a vendor quotation you accepted becomes a job, it will appear here with its schedule and progress.</p></div>}
    </div>
  </div>
}
