import { useEffect, useState } from 'react'
import { CalendarClock, RefreshCw, X } from 'lucide-react'
import { api } from './api'
import './customer-appointments.css'

type CustomerAppointment = {
  id: string
  vendor_business: { id: string; name: string; slug: string }
  subject: string
  message: string | null
  starts_at: string
  duration_minutes: number
  status: 'requested' | 'confirmed' | 'declined' | 'cancelled' | 'completed'
  vendor_response: string | null
  created_at: string
}

type Props = { onClose: () => void }

function formatAppointmentDate(value: string) {
  return new Date(value).toLocaleString(undefined, {
    weekday: 'short', year: 'numeric', month: 'short', day: 'numeric',
    hour: 'numeric', minute: '2-digit',
  })
}

export function CustomerAppointmentsWorkspace({ onClose }: Props) {
  const [appointments, setAppointments] = useState<CustomerAppointment[]>([])
  const [loading, setLoading] = useState(true)
  const [cancellingId, setCancellingId] = useState('')
  const [error, setError] = useState('')
  const [notice, setNotice] = useState('')

  async function refresh() {
    setLoading(true)
    setError('')
    try {
      const result = await api<{ data: CustomerAppointment[] }>('/marketplace/customer/appointments')
      setAppointments(result.data)
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Your appointments could not be loaded.')
    } finally {
      setLoading(false)
    }
  }

  async function cancel(appointment: CustomerAppointment) {
    if (!window.confirm(`Cancel your appointment with ${appointment.vendor_business.name}?`)) return
    setCancellingId(appointment.id)
    setError('')
    setNotice('')
    try {
      await api(`/marketplace/customer/appointments/${appointment.id}/cancel`, { method: 'POST' })
      setNotice('Your appointment has been cancelled.')
      await refresh()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'The appointment could not be cancelled.')
    } finally {
      setCancellingId('')
    }
  }

  useEffect(() => { void refresh() }, [])

  const counts = {
    total: appointments.length,
    upcoming: appointments.filter((item) => ['requested', 'confirmed'].includes(item.status) && new Date(item.starts_at) >= new Date()).length,
    completed: appointments.filter((item) => item.status === 'completed').length,
  }

  return <div className="customer-appointments-overlay" role="dialog" aria-modal="true" aria-labelledby="customer-appointments-title">
    <div className="customer-appointments-shell">
      <header className="customer-appointments-header">
        <div><p className="eyebrow">PropaKeep · Vendor network</p><h1 id="customer-appointments-title">My appointments</h1><p>Track appointment requests and manage upcoming visits with vendors.</p></div>
        <button className="icon-button" type="button" aria-label="Close appointments" onClick={onClose}><X size={18} /></button>
      </header>
      <section className="customer-appointment-stats" aria-label="Appointment summary">
        <div><span>Total appointments</span><strong>{counts.total}</strong></div>
        <div><span>Upcoming</span><strong>{counts.upcoming}</strong></div>
        <div><span>Completed</span><strong>{counts.completed}</strong></div>
      </section>
      {error && <div className="error-banner" role="alert">{error}</div>}
      {notice && <div className="success-banner" role="status">{notice}</div>}
      <div className="customer-appointment-toolbar"><span>Bookings linked to your account</span><button className="secondary-button" type="button" onClick={() => void refresh()} disabled={loading}><RefreshCw size={14} /> Refresh</button></div>
      {loading ? <div className="customer-appointments-empty"><span className="spinner" /> Loading your appointments…</div> : appointments.length ? <div className="customer-appointment-list">
        {appointments.map((appointment) => <article className="customer-appointment-card" key={appointment.id}>
          <div className="customer-appointment-heading"><div><p className="eyebrow">Vendor appointment</p><h2>{appointment.subject}</h2><p>With <strong>{appointment.vendor_business.name}</strong></p></div><span className={`customer-appointment-status status-${appointment.status}`}>{appointment.status}</span></div>
          <div className="customer-appointment-meta"><span><CalendarClock size={15} /> {formatAppointmentDate(appointment.starts_at)}</span><span>{appointment.duration_minutes} minutes</span></div>
          {appointment.message && <p className="customer-appointment-message">{appointment.message}</p>}
          {appointment.vendor_response && <section className="customer-appointment-response"><strong>Vendor response</strong><p>{appointment.vendor_response}</p></section>}
          {['requested', 'confirmed'].includes(appointment.status) && <div className="customer-appointment-actions"><button className="secondary-button" type="button" disabled={cancellingId === appointment.id} onClick={() => void cancel(appointment)}>{cancellingId === appointment.id ? 'Cancelling…' : 'Cancel appointment'}</button></div>}
        </article>)}
      </div> : <div className="customer-appointments-empty"><CalendarClock size={28} /><h2>No appointments yet</h2><p>When you request an appointment with a PropaKeep vendor, it will appear here.</p></div>}
    </div>
  </div>
}
