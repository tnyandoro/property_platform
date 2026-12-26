import { useEffect, useState } from 'react'
import { CalendarClock, CheckCircle2, Clock3, RefreshCw, X, XCircle } from 'lucide-react'
import { api } from './api'
import './customer-work-orders.css'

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
        {orders.map((order) => <article className="customer-work-order-card" key={order.id}>
          <div className="customer-work-order-heading"><div><p className="eyebrow">{order.property?.name || 'Marketplace job'}</p><h2>{order.subject}</h2><p className="customer-work-order-vendor">Provided by <strong>{order.vendor.name}</strong></p></div><span className={`customer-work-order-status status-${order.status}`}>{order.status.replace('_', ' ')}</span></div>
          <div className="customer-work-order-meta"><span>Accepted quote: <strong>{formatAmount(order)}</strong></span><span><CalendarClock size={14} /> Scheduled: {formatDate(order.scheduled_for)}</span></div>
          <div className="customer-work-order-timeline">
            <span className={order.status !== 'cancelled' ? 'complete' : ''}><CheckCircle2 size={15} /> Quote accepted</span>
            <span className={order.started_at ? 'complete' : ''}><Clock3 size={15} /> {order.started_at ? `Started ${formatDate(order.started_at)}` : 'Work not started'}</span>
            {order.completed_at && <span className="complete"><CheckCircle2 size={15} /> Completed {formatDate(order.completed_at)}</span>}
            {order.cancelled_at && <span className="cancelled"><XCircle size={15} /> Cancelled {formatDate(order.cancelled_at)}</span>}
          </div>
          {order.completion_note && <section className="customer-work-order-note"><strong>Vendor completion note</strong><p>{order.completion_note}</p></section>}
        </article>)}
      </div> : <div className="customer-work-orders-empty"><Clock3 size={28} /><h2>No work orders yet</h2><p>When a vendor quotation you accepted becomes a job, it will appear here with its schedule and progress.</p></div>}
    </div>
  </div>
}
