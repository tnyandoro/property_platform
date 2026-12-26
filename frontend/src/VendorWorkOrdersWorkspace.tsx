import { useEffect, useMemo, useState, type FormEvent } from 'react'
import { CalendarClock, CheckCircle2, Clock3, Play, RefreshCw, X, XCircle } from 'lucide-react'
import { api } from './api'
import './vendor-work-orders.css'

type Vendor = {
  id: string
  name: string
  status: string
  role: string
}

type WorkOrder = {
  id: string
  vendor_quote_id: string
  vendor_enquiry_id: string
  subject: string
  status: 'scheduled' | 'in_progress' | 'completed' | 'cancelled'
  scheduled_for: string | null
  started_at: string | null
  completed_at: string | null
  cancelled_at: string | null
  completion_note: string | null
  created_at: string
}

type Filter = 'all' | WorkOrder['status']
type Props = { vendors: Vendor[]; onClose: () => void }

const filters: Array<{ value: Filter; label: string }> = [
  { value: 'all', label: 'All jobs' },
  { value: 'scheduled', label: 'Scheduled' },
  { value: 'in_progress', label: 'In progress' },
  { value: 'completed', label: 'Completed' },
  { value: 'cancelled', label: 'Cancelled' },
]

function toLocalDateTime(value: string | null) {
  if (!value) return ''
  const date = new Date(value)
  return new Date(date.getTime() - date.getTimezoneOffset() * 60000).toISOString().slice(0, 16)
}

function formatDate(value: string | null) {
  return value ? new Date(value).toLocaleString() : 'Not scheduled'
}

export function VendorWorkOrdersWorkspace({ vendors, onClose }: Props) {
  const [vendorId, setVendorId] = useState(vendors[0]?.id || '')
  const [workOrders, setWorkOrders] = useState<WorkOrder[]>([])
  const [filter, setFilter] = useState<Filter>('all')
  const [loading, setLoading] = useState(false)
  const [savingId, setSavingId] = useState('')
  const [editingId, setEditingId] = useState('')
  const [schedule, setSchedule] = useState('')
  const [completionNote, setCompletionNote] = useState('')
  const [completingId, setCompletingId] = useState('')
  const [error, setError] = useState('')
  const [notice, setNotice] = useState('')

  const vendor = vendors.find((item) => item.id === vendorId) || vendors[0]
  const canManage = Boolean(vendor && ['owner', 'manager'].includes(vendor.role))
  const visibleOrders = useMemo(
    () => workOrders.filter((order) => filter === 'all' || order.status === filter),
    [filter, workOrders],
  )
  const counts = useMemo(() => ({
    all: workOrders.length,
    scheduled: workOrders.filter((order) => order.status === 'scheduled').length,
    in_progress: workOrders.filter((order) => order.status === 'in_progress').length,
    completed: workOrders.filter((order) => order.status === 'completed').length,
    cancelled: workOrders.filter((order) => order.status === 'cancelled').length,
  }), [workOrders])

  async function loadWorkOrders(selectedVendorId = vendorId) {
    if (!selectedVendorId) return
    setLoading(true)
    setError('')
    try {
      const result = await api<{ data: WorkOrder[] }>(`/marketplace/vendor_businesses/${selectedVendorId}/work_orders`)
      setWorkOrders(result.data)
    } catch (err) {
      setError((err as Error).message)
      setWorkOrders([])
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => {
    setWorkOrders([])
    setFilter('all')
    void loadWorkOrders(vendorId)
    // loadWorkOrders is intentionally keyed to the selected vendor.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [vendorId])

  function replaceOrder(updated: WorkOrder) {
    setWorkOrders((current) => current.map((order) => order.id === updated.id ? updated : order))
  }

  async function runAction(order: WorkOrder, action: 'start' | 'cancel') {
    if (!vendor) return
    setSavingId(order.id)
    setError('')
    setNotice('')
    try {
      const result = await api<{ data: WorkOrder }>(
        `/marketplace/vendor_businesses/${vendor.id}/work_orders/${order.id}/${action}`,
        { method: 'POST', body: JSON.stringify({}) },
      )
      replaceOrder(result.data)
      setNotice(action === 'start' ? 'Work order marked as in progress.' : 'Work order cancelled.')
    } catch (err) {
      setError((err as Error).message)
    } finally {
      setSavingId('')
    }
  }

  async function saveSchedule(event: FormEvent, order: WorkOrder) {
    event.preventDefault()
    if (!vendor || !schedule || new Date(schedule) <= new Date()) {
      setError('Choose a future date and time for this work order.')
      return
    }
    setSavingId(order.id)
    setError('')
    setNotice('')
    try {
      const result = await api<{ data: WorkOrder }>(
        `/marketplace/vendor_businesses/${vendor.id}/work_orders/${order.id}`,
        { method: 'PATCH', body: JSON.stringify({ scheduled_for: new Date(schedule).toISOString() }) },
      )
      replaceOrder(result.data)
      setEditingId('')
      setNotice('Work order schedule updated.')
    } catch (err) {
      setError((err as Error).message)
    } finally {
      setSavingId('')
    }
  }

  async function completeOrder(event: FormEvent, order: WorkOrder) {
    event.preventDefault()
    if (!vendor) return
    setSavingId(order.id)
    setError('')
    setNotice('')
    try {
      const result = await api<{ data: WorkOrder }>(
        `/marketplace/vendor_businesses/${vendor.id}/work_orders/${order.id}/complete`,
        { method: 'POST', body: JSON.stringify({ completion_note: completionNote.trim() }) },
      )
      replaceOrder(result.data)
      setCompletingId('')
      setCompletionNote('')
      setNotice('Work order marked as completed.')
    } catch (err) {
      setError((err as Error).message)
    } finally {
      setSavingId('')
    }
  }

  return <div className="vendor-work-orders-overlay" role="dialog" aria-modal="true" aria-labelledby="vendor-work-orders-title">
    <div className="vendor-work-orders-shell">
      <header className="vendor-work-orders-header">
        <div>
          <p className="eyebrow">Vendor network · Operations</p>
          <h1 id="vendor-work-orders-title">Work orders</h1>
          <p>Plan scheduled jobs, track work in progress and keep a record of completed work.</p>
        </div>
        <button className="icon-button" type="button" aria-label="Close work orders workspace" onClick={onClose}><X size={18} /></button>
      </header>

      {vendors.length > 1 && <label className="vendor-work-orders-vendor-select">Vendor business
        <select value={vendorId} onChange={(event) => setVendorId(event.target.value)}>
          {vendors.map((item) => <option key={item.id} value={item.id}>{item.name}</option>)}
        </select>
      </label>}

      {error && <div className="error-banner" role="alert">{error}<button type="button" onClick={() => setError('')}><X size={15} /></button></div>}
      {notice && <div className="success-banner" role="status">{notice}</div>}

      <section className="vendor-work-order-stats" aria-label="Work order summary">
        <div><span>Total jobs</span><strong>{counts.all}</strong></div>
        <div><span>Scheduled</span><strong>{counts.scheduled}</strong></div>
        <div><span>In progress</span><strong>{counts.in_progress}</strong></div>
        <div><span>Completed</span><strong>{counts.completed}</strong></div>
      </section>

      <div className="vendor-work-order-toolbar">
        <div className="vendor-work-order-filters" aria-label="Filter work orders">
          {filters.map((item) => <button key={item.value} type="button" className={filter === item.value ? 'active' : ''} aria-pressed={filter === item.value} onClick={() => setFilter(item.value)}>{item.label}<span>{counts[item.value]}</span></button>)}
        </div>
        <button className="secondary-button" type="button" onClick={() => void loadWorkOrders()} disabled={loading}><RefreshCw size={14} /> Refresh</button>
      </div>

      {loading ? <div className="vendor-work-orders-empty"><span className="spinner" /> Loading work orders…</div> : visibleOrders.length ? <div className="vendor-work-order-list">
        {visibleOrders.map((order) => <article className="vendor-work-order-card" key={order.id}>
          <div className="vendor-work-order-card-heading">
            <div><p className="eyebrow">Work order</p><h2>{order.subject}</h2></div>
            <span className={`vendor-work-order-status status-${order.status}`}>{order.status.replace('_', ' ')}</span>
          </div>
          <div className="vendor-work-order-dates">
            <span><CalendarClock size={15} /> Scheduled: {formatDate(order.scheduled_for)}</span>
            {order.started_at && <span><Play size={14} /> Started: {formatDate(order.started_at)}</span>}
            {order.completed_at && <span><CheckCircle2 size={14} /> Completed: {formatDate(order.completed_at)}</span>}
            {order.cancelled_at && <span><XCircle size={14} /> Cancelled: {formatDate(order.cancelled_at)}</span>}
          </div>
          {order.completion_note && <p className="vendor-work-order-note">{order.completion_note}</p>}

          {editingId === order.id && <form className="vendor-work-order-inline-form" onSubmit={(event) => void saveSchedule(event, order)}>
            <label>New scheduled date and time<input type="datetime-local" value={schedule} onChange={(event) => setSchedule(event.target.value)} required /></label>
            <button className="primary-button" type="submit" disabled={savingId === order.id}>{savingId === order.id ? 'Saving…' : 'Save schedule'}</button>
            <button className="text-link" type="button" onClick={() => setEditingId('')}>Cancel</button>
          </form>}

          {completingId === order.id && <form className="vendor-work-order-inline-form" onSubmit={(event) => void completeOrder(event, order)}>
            <label>Completion notes (optional)<textarea rows={3} maxLength={2000} value={completionNote} onChange={(event) => setCompletionNote(event.target.value)} placeholder="Summarise the work completed, materials used or follow-up required." /></label>
            <button className="primary-button" type="submit" disabled={savingId === order.id}>{savingId === order.id ? 'Saving…' : 'Confirm completion'}</button>
            <button className="text-link" type="button" onClick={() => { setCompletingId(''); setCompletionNote('') }}>Cancel</button>
          </form>}

          {canManage && <div className="vendor-work-order-actions">
            {order.status === 'scheduled' && <>
              <button className="secondary-button" type="button" onClick={() => { setEditingId(order.id); setSchedule(toLocalDateTime(order.scheduled_for)); setCompletingId('') }}><CalendarClock size={14} /> Reschedule</button>
              <button className="primary-button" type="button" disabled={savingId === order.id} onClick={() => void runAction(order, 'start')}><Play size={14} /> Start work</button>
            </>}
            {order.status === 'in_progress' && <>
              <button className="primary-button" type="button" onClick={() => { setCompletingId(order.id); setEditingId('') }}><CheckCircle2 size={14} /> Complete work</button>
              <button className="secondary-button danger-button" type="button" disabled={savingId === order.id} onClick={() => void runAction(order, 'cancel')}><XCircle size={14} /> Cancel job</button>
            </>}
            {order.status === 'scheduled' && <button className="secondary-button danger-button" type="button" disabled={savingId === order.id} onClick={() => void runAction(order, 'cancel')}><XCircle size={14} /> Cancel job</button>}
          </div>}
        </article>)}
      </div> : <div className="vendor-work-orders-empty">
        <Clock3 size={28} />
        <h2>{filter === 'all' ? 'No work orders yet' : `No ${filter.replace('_', ' ')} work orders`}</h2>
        <p>{filter === 'all' ? 'When a customer accepts one of your quotations, the resulting job will appear here.' : 'Try another status filter or refresh to check for updates.'}</p>
      </div>}
    </div>
  </div>
}
