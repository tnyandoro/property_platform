import { useEffect, useState, type FormEvent } from 'react'
import { CalendarClock, Download, RefreshCw, X } from 'lucide-react'
import { api, downloadCalendar } from './api'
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
  cancellation_reason?: string | null
  cancellation_initiator?: string | null
  customer_rating?: number | null
  customer_feedback?: string | null
  created_at: string
  reschedule_request?: { starts_at: string; duration_minutes: number; requested_at: string } | null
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
  const [cancellationPromptId, setCancellationPromptId] = useState('')
  const [cancellationReason, setCancellationReason] = useState('')
  const [exportingCalendar, setExportingCalendar] = useState(false)
  const [exportingCsv, setExportingCsv] = useState(false)
  const [reschedulingId, setReschedulingId] = useState('')
  const [rescheduleStart, setRescheduleStart] = useState('')
  const [rescheduleDuration, setRescheduleDuration] = useState(60)
  const [error, setError] = useState('')
  const [notice, setNotice] = useState('')
  const [feedbackRating, setFeedbackRating] = useState(5)
  const [feedbackText, setFeedbackText] = useState('')
  const [feedbackId, setFeedbackId] = useState('')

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

  async function exportCalendar() {
    setExportingCalendar(true)
    setError('')
    setNotice('')
    try {
      await downloadCalendar('/marketplace/customer/appointments/calendar', 'propakeep-appointments.ics')
      setNotice('Your appointment calendar has been downloaded.')
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Your calendar could not be downloaded.')
    } finally {
      setExportingCalendar(false)
    }
  }

  function exportAppointmentsCsv() {
    setExportingCsv(true)
    setError('')
    setNotice('')
    try {
      const columns = [
        'Appointment ID', 'Vendor', 'Subject', 'Start date', 'Duration (minutes)',
        'Status', 'Customer message', 'Vendor response', 'Cancellation initiator',
        'Cancellation reason', 'Customer rating', 'Customer feedback', 'Booked at',
      ]
      const escapeCell = (value: unknown) => {
        let text = value == null ? '' : String(value)
        if (/^[=+@\\-\\t\\r]/.test(text)) text = `'${text}`
        return `"${text.replace(/"/g, '""')}"`
      }
      const rows = appointments.map((appointment) => [
        appointment.id,
        appointment.vendor_business.name,
        appointment.subject,
        new Date(appointment.starts_at).toISOString(),
        appointment.duration_minutes,
        appointment.status,
        appointment.message,
        appointment.vendor_response,
        appointment.cancellation_initiator,
        appointment.cancellation_reason,
        appointment.customer_rating,
        appointment.customer_feedback,
        appointment.created_at,
      ])
      const csv = [columns, ...rows].map((row) => row.map(escapeCell).join(',')).join('\\r\\n')
      const blob = new Blob(['\\uFEFF', csv], { type: 'text/csv;charset=utf-8;' })
      const url = URL.createObjectURL(blob)
      const link = document.createElement('a')
      link.href = url
      link.download = `propakeep-my-appointments-${new Date().toISOString().slice(0, 10)}.csv`
      document.body.appendChild(link)
      link.click()
      link.remove()
      URL.revokeObjectURL(url)
      setNotice('Your appointment records have been exported.')
    } catch {
      setError('Your appointment records could not be exported.')
    } finally {
      setExportingCsv(false)
    }
  }

  async function requestReschedule(appointment: CustomerAppointment) {
    if (!rescheduleStart) {
      setError('Choose a proposed date and time.')
      return
    }
    setReschedulingId(appointment.id)
    setError('')
    setNotice('')
    try {
      await api(`/marketplace/customer/appointments/${appointment.id}/reschedule`, {
        method: 'POST',
        body: JSON.stringify({ reschedule: { starts_at: new Date(rescheduleStart).toISOString(), duration_minutes: rescheduleDuration } }),
      })
      setNotice('Your rescheduling request has been sent to the vendor. Your current booking remains in place until they respond.')
      setRescheduleStart('')
      await refresh()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Your rescheduling request could not be sent.')
    } finally {
      setReschedulingId('')
    }
  }
  async function submitFeedback(appointment: CustomerAppointment) {
    setFeedbackId(appointment.id)
    setError('')
    setNotice('')
    try {
      await api(`/marketplace/customer/appointments/${appointment.id}/feedback`, {
        method: 'POST',
        body: JSON.stringify({ feedback: { rating: feedbackRating, feedback: feedbackText } }),
      })
      setFeedbackText('')
      setNotice('Thank you for sharing your appointment feedback.')
      await refresh()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Your feedback could not be submitted.')
    } finally {
      setFeedbackId('')
    }
  }

  async function cancel(appointment: CustomerAppointment, event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    setCancellingId(appointment.id)
    setError('')
    setNotice('')
    try {
      await api(`/marketplace/customer/appointments/${appointment.id}/cancel`, {
        method: 'POST',
        body: JSON.stringify({ reason: cancellationReason.trim() }),
      })
      setCancellationPromptId('')
      setCancellationReason('')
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
      <div className="customer-appointment-toolbar"><span>Bookings linked to your account</span><div className="customer-appointment-toolbar-actions"><button className="secondary-button" type="button" onClick={() => void exportCalendar()} disabled={exportingCalendar || loading}><Download size={14} /> {exportingCalendar ? "Preparing…" : "Export calendar"}</button><button className="secondary-button" type="button" onClick={exportAppointmentsCsv} disabled={exportingCsv || loading || appointments.length === 0}><Download size={14} /> {exportingCsv ? "Preparing…" : "Export CSV"}</button><button className="secondary-button" type="button" onClick={() => void refresh()} disabled={loading}><RefreshCw size={14} /> Refresh</button></div></div>
      {loading ? <div className="customer-appointments-empty"><span className="spinner" /> Loading your appointments…</div> : appointments.length ? <div className="customer-appointment-list">
        {appointments.map((appointment) => <article className="customer-appointment-card" key={appointment.id}>
          <div className="customer-appointment-heading"><div><p className="eyebrow">Vendor appointment</p><h2>{appointment.subject}</h2><p>With <strong>{appointment.vendor_business.name}</strong></p></div><span className={`customer-appointment-status status-${appointment.status}`}>{appointment.status}</span></div>
          <div className="customer-appointment-meta"><span><CalendarClock size={15} /> {formatAppointmentDate(appointment.starts_at)}</span><span>{appointment.duration_minutes} minutes</span></div>
          {appointment.message && <p className="customer-appointment-message">{appointment.message}</p>}
          {appointment.vendor_response && <section className="customer-appointment-response"><strong>Vendor response</strong><p>{appointment.vendor_response}</p></section>}
          {appointment.status === 'cancelled' && <section className="customer-appointment-response customer-cancellation-detail"><strong>Cancelled by {appointment.cancellation_initiator || 'unknown'}</strong>{appointment.cancellation_reason && <p>Reason: {appointment.cancellation_reason}</p>}</section>}
          {appointment.customer_rating ? <section className="customer-appointment-response"><strong>Your rating: {appointment.customer_rating}/5</strong><p>{appointment.customer_feedback}</p></section> : appointment.status === 'completed' && <form className="customer-reschedule-form" onSubmit={(event) => { event.preventDefault(); void submitFeedback(appointment) }}><strong>Rate this appointment</strong><label>Rating<select value={feedbackRating} onChange={(event) => setFeedbackRating(Number(event.target.value))}><option value={5}>5 – Excellent</option><option value={4}>4 – Good</option><option value={3}>3 – Average</option><option value={2}>2 – Poor</option><option value={1}>1 – Very poor</option></select></label><label>Your feedback<textarea value={feedbackText} onChange={(event) => setFeedbackText(event.target.value)} maxLength={2000} required placeholder="Share your experience with this vendor" /></label><button className="secondary-button" type="submit" disabled={feedbackId === appointment.id || !feedbackText.trim()}>{feedbackId === appointment.id ? 'Submitting…' : 'Submit feedback'}</button></form>}
          {appointment.reschedule_request && <section className="customer-appointment-response"><strong>Reschedule request pending</strong><p>Proposed: {formatAppointmentDate(appointment.reschedule_request.starts_at)} · {appointment.reschedule_request.duration_minutes} minutes</p><p>Your current booking remains unchanged until the vendor responds.</p></section>}
          {appointment.status === 'confirmed' && new Date(appointment.starts_at) > new Date() && !appointment.reschedule_request && <form className="customer-reschedule-form" onSubmit={(event) => { event.preventDefault(); void requestReschedule(appointment) }}>
            <strong>Request a new time</strong>
            <label>Proposed date and time<input type="datetime-local" value={reschedulingId === appointment.id ? rescheduleStart : ''} onChange={(event) => { setReschedulingId(appointment.id); setRescheduleStart(event.target.value) }} required /></label>
            <label>Duration<select value={rescheduleDuration} onChange={(event) => setRescheduleDuration(Number(event.target.value))}><option value={15}>15 minutes</option><option value={30}>30 minutes</option><option value={45}>45 minutes</option><option value={60}>1 hour</option><option value={90}>90 minutes</option><option value={120}>2 hours</option><option value={180}>3 hours</option><option value={240}>4 hours</option><option value={480}>8 hours</option></select></label>
            <button className="secondary-button" type="submit" disabled={reschedulingId === appointment.id && !rescheduleStart}>{reschedulingId === appointment.id ? 'Sending…' : 'Request reschedule'}</button>
          </form>}
          {['requested', 'confirmed'].includes(appointment.status) && <div className="customer-appointment-actions">{cancellationPromptId === appointment.id ? <form className="customer-cancellation-form" onSubmit={(event) => void cancel(appointment, event)}><label>Reason for cancellation (optional)<textarea value={cancellationReason} onChange={(event) => setCancellationReason(event.target.value)} maxLength={500} placeholder="Let the vendor know why you need to cancel" /></label><div><button className="secondary-button" type="button" onClick={() => { setCancellationPromptId(''); setCancellationReason('') }}>Keep appointment</button><button className="customer-cancel-confirm" type="submit" disabled={cancellingId === appointment.id}>{cancellingId === appointment.id ? 'Cancelling…' : 'Confirm cancellation'}</button></div></form> : <button className="secondary-button" type="button" disabled={cancellingId === appointment.id} onClick={() => { setCancellationPromptId(appointment.id); setCancellationReason('') }}>{cancellingId === appointment.id ? 'Cancelling…' : 'Cancel appointment'}</button>}</div>}
        </article>)}
      </div> : <div className="customer-appointments-empty"><CalendarClock size={28} /><h2>No appointments yet</h2><p>When you request an appointment with a PropaKeep vendor, it will appear here.</p></div>}
    </div>
  </div>
}
