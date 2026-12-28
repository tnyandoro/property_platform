import { useEffect, useState, type FormEvent } from 'react'
import { CalendarClock, Download, FileSpreadsheet, Plus, X } from 'lucide-react'
import { api, downloadCalendar } from './api'
import './vendor-availability.css'

type Vendor = { id: string; name: string; role: string }
type Rule = { id: string; weekday: number; starts_at: string; ends_at: string; active: boolean }
type Exception = { id: string; exception_on: string; available: boolean; starts_at: string | null; ends_at: string | null; note: string | null }
type Appointment = { id: string; subject: string; message: string | null; starts_at: string; duration_minutes: number; status: string; vendor_response: string | null; cancellation_reason?: string | null; cancellation_initiator?: string | null; customer_rating?: number | null; customer_feedback?: string | null; vendor_feedback_response?: string | null; vendor_feedback_responded_at?: string | null; reschedule_request?: { starts_at: string; duration_minutes: number; requested_at: string } | null; customer?: { name: string; email: string; phone: string } }
type Props = { vendors: Vendor[]; onClose: () => void }
const weekdays = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday']

export function VendorAvailabilityWorkspace({ vendors, onClose }: Props) {
  const [vendorId, setVendorId] = useState(vendors[0]?.id || '')
  const [rules, setRules] = useState<Rule[]>([])
  const [exceptions, setExceptions] = useState<Exception[]>([])
  const [appointments, setAppointments] = useState<Appointment[]>([])
  const [vendorTimeZone, setVendorTimeZone] = useState('UTC')
  const [appointmentStatusFilter, setAppointmentStatusFilter] = useState('all')
  const [appointmentDateFrom, setAppointmentDateFrom] = useState('')
  const [appointmentDateTo, setAppointmentDateTo] = useState('')
  const [appointmentSort, setAppointmentSort] = useState('newest')
  const [appointmentSearch, setAppointmentSearch] = useState('')
  const [appointmentPage, setAppointmentPage] = useState(1)
  const [calendarMonth, setCalendarMonth] = useState(() => new Date(new Date().getFullYear(), new Date().getMonth(), 1))
  const [selectedCalendarDate, setSelectedCalendarDate] = useState('')
  const appointmentsPerPage = 10
  const [weekday, setWeekday] = useState('1')
  const [startsAt, setStartsAt] = useState('09:00')
  const [endsAt, setEndsAt] = useState('17:00')
  const [exceptionDate, setExceptionDate] = useState('')
  const [exceptionNote, setExceptionNote] = useState('')
  const [exceptionAvailable, setExceptionAvailable] = useState(false)
  const [exceptionStart, setExceptionStart] = useState('09:00')
  const [exceptionEnd, setExceptionEnd] = useState('13:00')
  const [response, setResponse] = useState('')
  const [loading, setLoading] = useState(false)
  const [exportingCalendar, setExportingCalendar] = useState(false)
  const [error, setError] = useState('')
  const [notice, setNotice] = useState('')
  const [feedbackResponse, setFeedbackResponse] = useState('')
  const [respondingToFeedbackId, setRespondingToFeedbackId] = useState('')
  const [cancellingAppointmentId, setCancellingAppointmentId] = useState('')
  const [cancellationReason, setCancellationReason] = useState('')

  async function load() {
    if (!vendorId) return
    setLoading(true); setError('')
    try {
      const [availability, bookings] = await Promise.all([
        api<{ data: { weekly_rules: Rule[]; exceptions: Exception[]; time_zone?: string } }>(`/marketplace/vendor_businesses/${vendorId}/availability`),
        api<{ data: Appointment[] }>(`/marketplace/vendor_businesses/${vendorId}/appointments`),
      ])
      setRules(availability.data.weekly_rules)
      setExceptions(availability.data.exceptions)
      setVendorTimeZone(availability.data.time_zone || 'UTC')
      setAppointments(bookings.data)
    } catch (err) { setError((err as Error).message) } finally { setLoading(false) }
  }
  useEffect(() => { setAppointmentPage(1); setSelectedCalendarDate(''); void load() }, [vendorId])
  useEffect(() => { setCalendarMonth(vendorCurrentMonth()) }, [vendorTimeZone])
  useEffect(() => { setAppointmentPage(1); setSelectedCalendarDate('') }, [appointmentStatusFilter, appointmentDateFrom, appointmentDateTo, appointmentSort, appointmentSearch])

  function exportAppointmentsCsv() {
    const columns = ['Appointment ID', 'Subject', 'Start (vendor local)', 'Start (UTC)', 'Vendor timezone', 'Duration (minutes)', 'Status', 'Customer', 'Customer email', 'Customer phone', 'Message', 'Vendor response', 'Cancellation initiator', 'Cancellation reason', 'Customer rating', 'Customer feedback', 'Vendor feedback response']
    const safeCell = (value: unknown) => {
      let text = String(value ?? '')
      if (/^[=+@\\-\\t\\r]/.test(text)) text = "'" + text
      return '"' + text.replace(/"/g, '""') + '"'
    }
    const rows = filteredAppointments.map((appointment) => [
      appointment.id, appointment.subject, formatAppointmentDateTime(appointment.starts_at), appointment.starts_at, vendorTimeZone, appointment.duration_minutes,
      appointment.status, appointment.customer?.name, appointment.customer?.email, appointment.customer?.phone,
      appointment.message, appointment.vendor_response, appointment.cancellation_initiator,
      appointment.cancellation_reason, appointment.customer_rating, appointment.customer_feedback,
      appointment.vendor_feedback_response,
    ])
    const csv = [columns, ...rows].map((row) => row.map(safeCell).join(',')).join('\\r\\n')
    const url = URL.createObjectURL(new Blob(['\\uFEFF', csv], { type: 'text/csv;charset=utf-8;' }))
    const link = document.createElement('a')
    link.href = url
    link.download = 'propakeep-vendor-appointments-' + new Date().toISOString().slice(0, 10) + '.csv'
    document.body.appendChild(link)
    link.click()
    link.remove()
    URL.revokeObjectURL(url)
    setNotice(rows.length + ' appointment' + (rows.length === 1 ? '' : 's') + ' exported to CSV.')
  }

  async function exportCalendar() {
    if (!vendorId) return
    setExportingCalendar(true)
    setError('')
    setNotice('')
    try {
      await downloadCalendar('/marketplace/vendor_businesses/' + vendorId + '/appointments/calendar', 'propakeep-vendor-' + vendorId + '-appointments.ics')
      setNotice('Your vendor appointment calendar has been downloaded.')
    } catch (err) {
      setError((err as Error).message || 'The calendar could not be downloaded.')
    } finally {
      setExportingCalendar(false)
    }
  }

  async function addRule(event: FormEvent) {
    event.preventDefault()
    try {
      await api(`/marketplace/vendor_businesses/${vendorId}/availability/rules`, { method: 'POST', body: JSON.stringify({ rule: { weekday: Number(weekday), starts_at: startsAt, ends_at: endsAt, active: true } }) })
      setNotice('Weekly availability added.')
      await load()
    } catch (err) { setError((err as Error).message) }
  }
  async function removeRule(id: string) {
    try { await api(`/marketplace/vendor_businesses/${vendorId}/availability/rules/${id}`, { method: 'DELETE' }); await load() }
    catch (err) { setError((err as Error).message) }
  }
  async function addException(event: FormEvent) {
    event.preventDefault()
    const exception = exceptionAvailable
      ? { exception_on: exceptionDate, available: true, starts_at: exceptionStart, ends_at: exceptionEnd, note: exceptionNote }
      : { exception_on: exceptionDate, available: false, note: exceptionNote }
    try {
      await api(`/marketplace/vendor_businesses/${vendorId}/availability/exceptions`, { method: 'POST', body: JSON.stringify({ exception }) })
      setNotice('Calendar exception saved.')
      setExceptionDate(''); setExceptionNote('')
      await load()
    } catch (err) { setError((err as Error).message) }
  }
  async function removeException(id: string) {
    try { await api(`/marketplace/vendor_businesses/${vendorId}/availability/exceptions/${id}`, { method: 'DELETE' }); await load() }
    catch (err) { setError((err as Error).message) }
  }
  async function decideReschedule(appointment: Appointment, decision: 'accepted' | 'declined') {
    try {
      await api(`/marketplace/vendor_businesses/${vendorId}/appointments/${appointment.id}/reschedule_response`, { method: 'POST', body: JSON.stringify({ decision }) })
      setNotice('Reschedule request ' + decision + '.')
      await load()
    } catch (err) { setError((err as Error).message) }
  }
  async function completeAppointment(appointment: Appointment) {
    try {
      await api(`/marketplace/vendor_businesses/${vendorId}/appointments/${appointment.id}/complete`, { method: 'POST' })
      setNotice('Appointment marked as completed.')
      await load()
    } catch (err) { setError((err as Error).message) }
  }

  async function cancelAppointment(appointment: Appointment, event: FormEvent) {
    event.preventDefault()
    setError('')
    setNotice('')
    try {
      await api(`/marketplace/vendor_businesses/${vendorId}/appointments/${appointment.id}/cancel`, {
        method: 'POST', body: JSON.stringify({ reason: cancellationReason.trim() }),
      })
      setCancellationReason('')
      setCancellingAppointmentId('')
      setNotice('Appointment cancelled and the customer has been notified.')
      await load()
    } catch (err) { setError((err as Error).message) }
  }

  async function respondToFeedback(appointment: Appointment, event: FormEvent) {
    event.preventDefault()
    setRespondingToFeedbackId(appointment.id)
    setError('')
    try {
      await api('/marketplace/vendor_businesses/' + vendorId + '/appointments/' + appointment.id + '/feedback_response', {
        method: 'POST', body: JSON.stringify({ feedback_response: { response: feedbackResponse } }),
      })
      setFeedbackResponse('')
      setNotice('Your response to the customer feedback has been published.')
      await load()
    } catch (err) { setError((err as Error).message) }
    finally { setRespondingToFeedbackId('') }
  }

  async function decide(appointment: Appointment, decision: 'confirmed' | 'declined') {
    try {
      await api(`/marketplace/vendor_businesses/${vendorId}/appointments/${appointment.id}/respond`, { method: 'POST', body: JSON.stringify({ decision, response }) })
      setResponse(''); setNotice(`Appointment ${decision}.`); await load()
    } catch (err) { setError((err as Error).message) }
  }

  function appointmentDateKey(value: string) {
    const parts = new Intl.DateTimeFormat('en-CA', { timeZone: vendorTimeZone, year: 'numeric', month: '2-digit', day: '2-digit' }).formatToParts(new Date(value))
    const part = (type: string) => parts.find((item) => item.type === type)?.value || ''
    return `${part('year')}-${part('month')}-${part('day')}`
  }
  function vendorTodayKey() {
    return appointmentDateKey(new Date().toISOString())
  }
  function dateFromCalendarKey(key: string) {
    const [year, month, day] = key.split('-').map(Number)
    return new Date(year, month - 1, day)
  }
  function vendorCurrentMonth() {
    const [year, month] = vendorTodayKey().split('-').map(Number)
    return new Date(year, month - 1, 1)
  }

  function formatAppointmentDateTime(value: string) {
    return new Intl.DateTimeFormat(undefined, { timeZone: vendorTimeZone, dateStyle: 'medium', timeStyle: 'short' }).format(new Date(value))
  }
  function formatAppointmentTime(value: string) {
    return new Intl.DateTimeFormat(undefined, { timeZone: vendorTimeZone, hour: '2-digit', minute: '2-digit' }).format(new Date(value))
  }

  const appointmentCounts = {
    all: appointments.length,
    requested: appointments.filter((appointment) => appointment.status === 'requested').length,
    confirmed: appointments.filter((appointment) => appointment.status === 'confirmed').length,
    completed: appointments.filter((appointment) => appointment.status === 'completed').length,
    cancelled: appointments.filter((appointment) => appointment.status === 'cancelled').length,
  }
  const now = Date.now()
  const appointmentOverview = {
    upcoming: appointments.filter((appointment) => ['requested', 'confirmed'].includes(appointment.status) && new Date(appointment.starts_at).getTime() >= now).length,
    awaitingResponse: appointmentCounts.requested,
    completed: appointmentCounts.completed,
    averageRating: (() => {
      const rated = appointments.filter((appointment) => appointment.customer_rating != null)
      return rated.length ? (rated.reduce((total, appointment) => total + Number(appointment.customer_rating), 0) / rated.length).toFixed(1) : '—'
    })(),
    ratingsCount: appointments.filter((appointment) => appointment.customer_rating != null).length,
  }
  const matchingAppointments = appointments
    .filter((appointment) => appointmentStatusFilter === 'all' || appointment.status === appointmentStatusFilter)
    .filter((appointment) => {
      const query = appointmentSearch.trim().toLocaleLowerCase()
      if (!query) return true
      const searchable = [appointment.subject, appointment.message, appointment.customer?.name, appointment.customer?.email, appointment.customer?.phone].filter(Boolean).join(' ').toLocaleLowerCase()
      return searchable.includes(query)
    })
    .filter((appointment) => {
      const appointmentDate = appointmentDateKey(appointment.starts_at)
      if (appointmentDateFrom && appointmentDate < appointmentDateFrom) return false
      if (appointmentDateTo && appointmentDate > appointmentDateTo) return false
      return true
    })
    .sort((left, right) => {
      const difference = new Date(left.starts_at).getTime() - new Date(right.starts_at).getTime()
      return appointmentSort === 'oldest' ? difference : -difference
    })
  const filteredAppointments = selectedCalendarDate
    ? matchingAppointments.filter((appointment) => {
      return appointmentDateKey(appointment.starts_at) === selectedCalendarDate
    })
    : matchingAppointments
  const appointmentPageCount = Math.max(1, Math.ceil(filteredAppointments.length / appointmentsPerPage))
  const currentAppointmentPage = Math.min(appointmentPage, appointmentPageCount)
  const paginatedAppointments = filteredAppointments.slice((currentAppointmentPage - 1) * appointmentsPerPage, currentAppointmentPage * appointmentsPerPage)
  const calendarMonthLabel = calendarMonth.toLocaleDateString(undefined, { month: 'long', year: 'numeric' })
  const calendarStart = new Date(calendarMonth.getFullYear(), calendarMonth.getMonth(), 1)
  calendarStart.setDate(calendarStart.getDate() - calendarStart.getDay())
  const calendarDays = Array.from({ length: 42 }, (_, index) => {
    const date = new Date(calendarStart.getFullYear(), calendarStart.getMonth(), calendarStart.getDate() + index)
    const key = date.getFullYear() + '-' + String(date.getMonth() + 1).padStart(2, '0') + '-' + String(date.getDate()).padStart(2, '0')
    return { date, key, inMonth: date.getMonth() === calendarMonth.getMonth(), appointments: matchingAppointments.filter((appointment) => {
      return appointmentDateKey(appointment.starts_at) === key
    }) }
  })

  return <div className="vendor-availability-overlay" role="dialog" aria-modal="true" aria-labelledby="vendor-availability-title">
    <div className="vendor-availability-shell">
      <header className="vendor-availability-header"><div><p className="eyebrow">Vendor network · Scheduling</p><h1 id="vendor-availability-title">Availability & appointments</h1><p>Set your working hours and manage customer appointment requests.</p></div><button className="icon-button" type="button" aria-label="Close availability" onClick={onClose}><X size={18} /></button></header>
      {vendors.length > 1 && <label className="vendor-availability-select">Vendor business<select value={vendorId} onChange={(event) => setVendorId(event.target.value)}>{vendors.map((vendor) => <option key={vendor.id} value={vendor.id}>{vendor.name}</option>)}</select></label>}
      {error && <div className="error-banner" role="alert">{error}</div>}{notice && <div className="success-banner" role="status">{notice}</div>}
      <div className="vendor-availability-columns">
        <section className="vendor-availability-panel"><h2>Weekly working hours</h2><form onSubmit={(event) => void addRule(event)} className="vendor-availability-form">
          <label>Day<select value={weekday} onChange={(event) => setWeekday(event.target.value)}>{weekdays.map((day, index) => <option key={day} value={index}>{day}</option>)}</select></label>
          <label>From<input type="time" value={startsAt} onChange={(event) => setStartsAt(event.target.value)} required /></label>
          <label>Until<input type="time" value={endsAt} onChange={(event) => setEndsAt(event.target.value)} required /></label>
          <button className="primary-button" type="submit"><Plus size={15} /> Add hours</button>
        </form>
        {rules.length === 0 ? <p className="vendor-availability-empty">No weekly hours configured.</p> : <ul className="vendor-availability-list">{rules.map((rule) => <li key={rule.id}><span><strong>{weekdays[rule.weekday]}</strong><small>{rule.starts_at}–{rule.ends_at}</small></span><button className="secondary-button" type="button" onClick={() => void removeRule(rule.id)}>Remove</button></li>)}</ul>}</section>
        <section className="vendor-availability-panel"><h2>Calendar exceptions</h2><form onSubmit={(event) => void addException(event)} className="vendor-availability-form">
          <label>Date<input type="date" value={exceptionDate} onChange={(event) => setExceptionDate(event.target.value)} required /></label>
          <label className="vendor-availability-check"><input type="checkbox" checked={exceptionAvailable} onChange={(event) => setExceptionAvailable(event.target.checked)} /> Offer special hours</label>
          {exceptionAvailable && <><label>From<input type="time" value={exceptionStart} onChange={(event) => setExceptionStart(event.target.value)} required /></label><label>Until<input type="time" value={exceptionEnd} onChange={(event) => setExceptionEnd(event.target.value)} required /></label></>}
          <label>Note<input value={exceptionNote} onChange={(event) => setExceptionNote(event.target.value)} maxLength={240} /></label>
          <button className="primary-button" type="submit">Save exception</button>
        </form>
        {exceptions.length === 0 ? <p className="vendor-availability-empty">No exceptions added.</p> : <ul className="vendor-availability-list">{exceptions.map((item) => <li key={item.id}><span><strong>{item.exception_on}</strong><small>{item.available ? `Special hours ${item.starts_at}–${item.ends_at}` : 'Unavailable'}{item.note ? ` · ${item.note}` : ''}</small></span><button className="secondary-button" type="button" onClick={() => void removeException(item.id)}>Remove</button></li>)}</ul>}</section>
      </div>
      <section className="vendor-availability-appointments"><div className="vendor-availability-section-heading"><h2><CalendarClock size={18} /> Appointment requests</h2><div className="vendor-availability-section-actions"><span>{filteredAppointments.length} of {appointments.length} shown · {vendorTimeZone}</span>{["owner", "manager"].includes(vendors.find((vendor) => vendor.id === vendorId)?.role || "") && <><button className="secondary-button" type="button" onClick={exportAppointmentsCsv} disabled={loading || filteredAppointments.length === 0}><FileSpreadsheet size={14} /> Export filtered CSV</button><button className="secondary-button" type="button" onClick={() => void exportCalendar()} disabled={exportingCalendar || loading || !vendorId}><Download size={14} /> {exportingCalendar ? "Preparing…" : "Export calendar"}</button></>}</div></div>
        <div className="vendor-appointment-overview" aria-label="Appointment overview">
          <article><span>Upcoming</span><strong>{loading ? '—' : appointmentOverview.upcoming}</strong><small>Requested or confirmed future bookings</small></article>
          <article><span>Awaiting response</span><strong>{loading ? '—' : appointmentOverview.awaitingResponse}</strong><small>Customer requests to review</small></article>
          <article><span>Completed</span><strong>{loading ? '—' : appointmentOverview.completed}</strong><small>Appointments marked complete</small></article>
          <article><span>Customer rating</span><strong>{loading ? '—' : appointmentOverview.averageRating}{!loading && appointmentOverview.ratingsCount > 0 ? ' / 5' : ''}</strong><small>{loading ? 'Loading feedback' : appointmentOverview.ratingsCount + ' customer ratings'}</small></article>
        </div>
        {!loading && appointments.length > 0 && <section className="vendor-appointment-calendar" aria-label="Monthly appointment calendar">
          <div className="vendor-appointment-calendar-heading"><div><h3>Calendar</h3><span>{calendarMonthLabel}</span></div><div><button className="secondary-button" type="button" aria-label="Previous month" onClick={() => setCalendarMonth((month) => new Date(month.getFullYear(), month.getMonth() - 1, 1))}>Previous</button><button className="secondary-button" type="button" aria-label="Next month" onClick={() => setCalendarMonth((month) => new Date(month.getFullYear(), month.getMonth() + 1, 1))}>Next</button><button className="secondary-button" type="button" onClick={() => setCalendarMonth(vendorCurrentMonth())}>Today</button></div></div>
          <div className="vendor-appointment-calendar-grid" role="grid" aria-label={calendarMonthLabel}>
            {weekdays.map((day) => <div className="vendor-appointment-calendar-weekday" role="columnheader" key={day}>{day.slice(0, 3)}</div>)}
            {calendarDays.map(({ date, key, inMonth, appointments: dayAppointments }) => <div className={'vendor-appointment-calendar-day' + (inMonth ? '' : ' outside-month') + (key === vendorTodayKey() ? ' today' : '') + (selectedCalendarDate === key ? ' selected' : '')} role="gridcell" key={key} aria-label={date.toLocaleDateString(undefined, { dateStyle: 'full' }) + ', ' + dayAppointments.length + ' appointments'}>
              <button type="button" className="vendor-appointment-calendar-date" aria-pressed={selectedCalendarDate === key} aria-label={'Show ' + dayAppointments.length + ' appointments on ' + date.toLocaleDateString(undefined, { dateStyle: 'full' })} onClick={() => { setSelectedCalendarDate((current) => current === key ? '' : key); setAppointmentPage(1) }}>{date.getDate()}</button>
              {dayAppointments.slice(0, 2).map((appointment) => <div className={'vendor-appointment-calendar-event ' + appointment.status} key={appointment.id} title={appointment.subject + ' · ' + formatAppointmentTime(appointment.starts_at)}><time>{formatAppointmentTime(appointment.starts_at)}</time> {appointment.subject}</div>)}
              {dayAppointments.length > 2 && <span className="vendor-appointment-calendar-more">+{dayAppointments.length - 2} more</span>}
            </div>)}
          </div>
        </section>}
        {selectedCalendarDate && <div className="vendor-appointment-day-selection"><span>Showing appointments for {dateFromCalendarKey(selectedCalendarDate).toLocaleDateString(undefined, { dateStyle: 'full' })}</span><button type="button" className="secondary-button" onClick={() => setSelectedCalendarDate('')}>Clear day selection</button></div>}
        {!loading && appointments.length > 0 && <div className="vendor-appointment-filters" role="group" aria-label="Filter appointments by status">{(['all', 'requested', 'confirmed', 'completed', 'cancelled'] as const).map((status) => <button key={status} type="button" className={appointmentStatusFilter === status ? 'active' : ''} aria-pressed={appointmentStatusFilter === status} onClick={() => setAppointmentStatusFilter(status)}>{status === 'all' ? 'All' : status.charAt(0).toUpperCase() + status.slice(1)} <span>{appointmentCounts[status]}</span></button>)}</div>}
        {!loading && appointments.length > 0 && <div className="vendor-appointment-search">
          <label htmlFor="vendor-appointment-search">Search appointments</label>
          <input id="vendor-appointment-search" type="search" value={appointmentSearch} onChange={(event) => setAppointmentSearch(event.target.value)} placeholder="Customer, email, phone, subject or details" />
          {appointmentSearch && <button className="secondary-button" type="button" onClick={() => setAppointmentSearch('')}>Clear search</button>}
        </div>}
        {!loading && appointments.length > 0 && <div className="vendor-appointment-date-filters">
          <label>From<input aria-label="Appointments from date" type="date" value={appointmentDateFrom} max={appointmentDateTo || undefined} onChange={(event) => setAppointmentDateFrom(event.target.value)} /></label>
          <label>To<input aria-label="Appointments to date" type="date" value={appointmentDateTo} min={appointmentDateFrom || undefined} onChange={(event) => setAppointmentDateTo(event.target.value)} /></label>
          <label>Sort by<select aria-label="Sort appointments" value={appointmentSort} onChange={(event) => setAppointmentSort(event.target.value)}><option value="newest">Latest first</option><option value="oldest">Earliest first</option></select></label>
          {(appointmentDateFrom || appointmentDateTo) && <button className="secondary-button" type="button" onClick={() => { setAppointmentDateFrom(''); setAppointmentDateTo('') }}>Clear dates</button>}
        </div>}
        {loading ? <p className="vendor-availability-empty">Loading schedule…</p> : appointments.length === 0 ? <p className="vendor-availability-empty">No appointment requests yet.</p> : filteredAppointments.length === 0 ? <p className="vendor-availability-empty">No appointments match the selected filters.</p> : <div className="vendor-availability-bookings">{paginatedAppointments.map((appointment) => <article key={appointment.id} className="vendor-availability-booking"><div><strong>{appointment.subject}</strong><span>{formatAppointmentDateTime(appointment.starts_at)} · {appointment.duration_minutes} min</span><span>{appointment.customer?.name} · {appointment.customer?.email} · {appointment.customer?.phone}</span>{appointment.message && <p>{appointment.message}</p>}<small className={`appointment-status ${appointment.status}`}>{appointment.status}</small>{appointment.vendor_response && <p>{appointment.vendor_response}</p>}{appointment.status === 'cancelled' && <p className="vendor-cancellation-detail"><strong>Cancelled by {appointment.cancellation_initiator || 'unknown'}</strong>{appointment.cancellation_reason ? ` · ${appointment.cancellation_reason}` : ''}</p>}{appointment.customer_rating && <section className="vendor-customer-feedback"><strong>Customer feedback · {appointment.customer_rating}/5</strong><p>{appointment.customer_feedback}</p>{appointment.vendor_feedback_response ? <div className="vendor-feedback-response"><strong>Your response</strong><p>{appointment.vendor_feedback_response}</p></div> : ["owner", "manager"].includes(vendors.find((vendor) => vendor.id === vendorId)?.role || "") && <form onSubmit={(event) => void respondToFeedback(appointment, event)}><label>Respond to customer<textarea value={feedbackResponse} onChange={(event) => setFeedbackResponse(event.target.value)} maxLength={2000} required placeholder="Thank the customer or address their feedback" /></label><button className="secondary-button" type="submit" disabled={respondingToFeedbackId === appointment.id || !feedbackResponse.trim()}>{respondingToFeedbackId === appointment.id ? "Publishing…" : "Publish response"}</button></form>}</section>}{appointment.reschedule_request && <div className="vendor-reschedule-request"><strong>Customer requested a new time</strong><span>{formatAppointmentDateTime(appointment.reschedule_request.starts_at)} · {appointment.reschedule_request.duration_minutes} min</span><div className="vendor-availability-booking-actions"><button className="primary-button" type="button" onClick={() => void decideReschedule(appointment, 'accepted')}>Accept new time</button><button className="secondary-button" type="button" onClick={() => void decideReschedule(appointment, 'declined')}>Decline new time</button></div></div>}</div>{appointment.status === 'confirmed' && new Date(appointment.starts_at).getTime() + appointment.duration_minutes * 60000 <= Date.now() && <div className="vendor-availability-booking-actions"><button className="primary-button" type="button" onClick={() => void completeAppointment(appointment)}>Mark completed</button></div>}{['owner', 'manager'].includes(vendors.find((vendor) => vendor.id === vendorId)?.role || '') && ['requested', 'confirmed'].includes(appointment.status) && <div className="vendor-availability-cancel-area">{cancellingAppointmentId === appointment.id ? <form onSubmit={(event) => void cancelAppointment(appointment, event)}><label>Reason for cancellation<input value={cancellationReason} onChange={(event) => setCancellationReason(event.target.value)} maxLength={500} placeholder="Explain why this appointment is being cancelled" /></label><div className="vendor-availability-booking-actions"><button className="secondary-button" type="button" onClick={() => { setCancellingAppointmentId(''); setCancellationReason('') }}>Keep appointment</button><button className="danger-button" type="submit">Confirm cancellation</button></div></form> : <button className="secondary-button" type="button" onClick={() => { setCancellingAppointmentId(appointment.id); setCancellationReason('') }}>Cancel appointment</button>}</div>}{appointment.status === 'requested' && <div className="vendor-availability-booking-actions"><input aria-label="Response to customer" placeholder="Optional message" value={response} onChange={(event) => setResponse(event.target.value)} /><button className="primary-button" type="button" onClick={() => void decide(appointment, 'confirmed')}>Confirm</button><button className="secondary-button" type="button" onClick={() => void decide(appointment, 'declined')}>Decline</button></div>}</article>)}</div>}{filteredAppointments.length > appointmentsPerPage && <nav className="vendor-appointment-pagination" aria-label="Appointment pages"><span>Page {currentAppointmentPage} of {appointmentPageCount} · {filteredAppointments.length} appointments</span><div><button className="secondary-button" type="button" onClick={() => setAppointmentPage((page) => Math.max(1, page - 1))} disabled={currentAppointmentPage === 1}>Previous</button><button className="secondary-button" type="button" onClick={() => setAppointmentPage((page) => Math.min(appointmentPageCount, page + 1))} disabled={currentAppointmentPage === appointmentPageCount}>Next</button></div></nav>}
      </section>
    </div>
  </div>
}

export function PublicVendorBookingPage() {
  const slug = window.location.pathname.split('/').filter(Boolean)[2] || ''
  const [availability, setAvailability] = useState<{ time_zone: string; weekly_rules: Rule[]; exceptions: Exception[] } | null>(null)
  const [selectedDate, setSelectedDate] = useState(() => new Date(Date.now() - new Date().getTimezoneOffset() * 60000).toISOString().slice(0, 10))
  const [selectedSlot, setSelectedSlot] = useState('')
  const [availableSlots, setAvailableSlots] = useState<string[]>([])
  const [duration, setDuration] = useState('60')
  const [name, setName] = useState('')
  const [email, setEmail] = useState('')
  const [phone, setPhone] = useState('')
  const [subject, setSubject] = useState('')
  const [message, setMessage] = useState('')
  const [error, setError] = useState('')
  const [notice, setNotice] = useState('')
  useEffect(() => { api<{ data: typeof availability }>(`/marketplace/vendors/${slug}/availability`).then((result) => setAvailability(result.data)).catch((err) => setError((err as Error).message)) }, [slug])
  useEffect(() => {
    if (!selectedDate) return
    setSelectedSlot('')
    setAvailableSlots([])
    api<{ data: { slots: string[] } }>(`/marketplace/vendors/${slug}/availability/slots?from=${selectedDate}&to=${selectedDate}&duration_minutes=${duration}`)
      .then((result) => setAvailableSlots(result.data.slots))
      .catch((err) => { setAvailableSlots([]); setError((err as Error).message) })
  }, [slug, selectedDate, duration])
  function formatVendorSlot(value: string) {
    return availability
      ? new Intl.DateTimeFormat('en-GB', { timeZone: availability.time_zone, hour: '2-digit', minute: '2-digit' }).format(new Date(value))
      : value
  }
  async function submit(event: FormEvent) {
    event.preventDefault(); setError(''); setNotice('')
    try {
      await api(`/marketplace/vendors/${slug}/appointments`, { method: 'POST', body: JSON.stringify({ appointment: { customer_name: name, customer_email: email, customer_phone: phone, subject, message, starts_at: selectedSlot, duration_minutes: Number(duration) } }) })
      setNotice('Your appointment request has been sent. The vendor will contact you to confirm.')
      setSelectedSlot(''); setSubject(''); setMessage('')
    } catch (err) { setError((err as Error).message) }
  }
  return <main className="public-vendor-booking"><a href="/">PropaKeep</a><section><p className="eyebrow">Vendor network</p><h1>Request an appointment</h1><p>Choose a time within the vendor’s published working hours. Your appointment is not confirmed until the vendor accepts it.</p>{availability && <div className="public-vendor-hours"><strong>Published hours · {availability.time_zone}</strong>{availability.weekly_rules.map((rule) => <span key={rule.id}>{weekdays[rule.weekday]} · {rule.starts_at}–{rule.ends_at}</span>)}</div>}{error && <div className="error-banner" role="alert">{error}</div>}{notice && <div className="success-banner" role="status">{notice}</div>}<form onSubmit={(event) => void submit(event)} className="public-vendor-booking-form"><label>Your name<input value={name} onChange={(event) => setName(event.target.value)} required maxLength={120} /></label><label>Email<input type="email" value={email} onChange={(event) => setEmail(event.target.value)} required /></label><label>Phone<input value={phone} onChange={(event) => setPhone(event.target.value)} required /></label><label>Appointment date<input type="date" min={new Date(Date.now() - new Date().getTimezoneOffset() * 60000).toISOString().slice(0, 10)} value={selectedDate} onChange={(event) => setSelectedDate(event.target.value)} required /></label><label>Duration<select value={duration} onChange={(event) => setDuration(event.target.value)}>{[15,30,45,60,90,120,180,240].map((value) => <option key={value} value={value}>{value} minutes</option>)}</select></label><label>Available time<select value={selectedSlot} onChange={(event) => setSelectedSlot(event.target.value)} required><option value="">Choose an available time</option>{availableSlots.map((slot) => <option key={slot} value={slot}>{formatVendorSlot(slot)}</option>)}</select></label>{availableSlots.length === 0 && <p className="vendor-availability-empty">No available times for this date and duration. Try another date.</p>}<label>What do you need?<input value={subject} onChange={(event) => setSubject(event.target.value)} required maxLength={180} /></label><label>Additional details<textarea rows={3} value={message} onChange={(event) => setMessage(event.target.value)} maxLength={3000} /></label><button className="primary-button" type="submit" disabled={!availability || !selectedSlot}>Request appointment</button></form></section></main>
}
