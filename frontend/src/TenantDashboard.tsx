
import { useEffect, useState } from 'react'
import { Bell, Building2, CalendarDays, FileText, LogOut, Wrench } from 'lucide-react'
import { api, apiUrl, downloadFile } from './api'
import propakeepLogo from './assets/PropaKeep logo.png'

type TenantDashboardData = {
  profile: {
    first_name: string
    last_name: string
    email: string
    phone_number?: string | null
    tenant_reference?: string | null
  }
  tenancies: Array<{
    property: {
      name: string
      description?: string | null
      address: Record<string, string | null>
      photos: Array<{ id: string; caption?: string | null; position: number; download_url: string }>
    }
    premises: {
      unit: {
        unit_number?: string | null
        name?: string | null
        unit_type?: string | null
        bedrooms: number
        bathrooms: number
        floor_area?: number | string | null
      }
    }
    lease: {
      id: string
      status: string
      lease_type: string
      start_date: string
      end_date: string
      agreed_rent: { amount: number | string; currency: string }
      deposit_amount?: number | string | null
      notice_period_days: number
      terms_summary?: string | null
      shared_documents: Array<{ id: string; title: string; document_type: string; created_at: string }>
    }
  }>
  maintenance_requests: Array<{
    id: string
    title: string
    description?: string | null
    category?: string | null
    priority: string
    status: string
    submitted_at: string
    documents: Array<{
      id: string
      title: string
      document_type: string
      content_type?: string | null
      file_size_bytes?: number | null
      created_at: string
      download_url: string
    }>
    updates: Array<{
      id: string
      update_type: string
      body: string
      published_at: string
      scheduled_start_at?: string | null
      scheduled_end_at?: string | null
    }>
  }>
  renewal_proposals: Array<{
    id: string
    property_name: string
    status: string
    proposed_start_date: string
    proposed_end_date: string
    proposed_rent: { amount: number | string; currency: string }
    expires_at?: string | null
    shared_document?: { id: string; title: string; document_type: string } | null
  }>
  extension_requests: Array<{
    id: string
    lease_id: string
    property_name: string
    requested_end_date: string
    message?: string | null
    status: string
    created_at: string
    responded_at?: string | null
    response_notes?: string | null
    renewal_proposal_id?: string | null
  }>
  notifications: Array<{
    id: string
    notification_type: string
    title: string
    body: string
    created_at: string
    read_at?: string | null
  }>
}

type Props = {
  onSignOut: () => void
}

const maintenanceCategories = [
  'painting_decorating',
  'general_repairs',
  'plumbing_drainage',
  'electrical',
  'installations_replacements',
  'roofing_waterproofing',
  'structural_repairs',
  'fumigation_pest_control',
  'tree_pruning_landscaping',
  'cleaning_grounds_maintenance',
  'hvac_air_conditioning',
  'generator_pump_equipment_servicing',
  'security_systems',
  'compliance_safety',
  'preventative_maintenance',
  'improvements_upgrades',
  'other',
]

const priorities = ['low', 'medium', 'high', 'urgent']

const date = (value?: string | null) => value
  ? new Intl.DateTimeFormat(undefined, { dateStyle: 'medium' }).format(new Date(value))
  : 'Not set'

const amount = (value: number | string, currency: string) =>
  `${currency} ${Number(value).toLocaleString(undefined, { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`

const label = (value?: string | null) => value
  ? value.replace(/_/g, ' ')
  : 'Not recorded'

const errorMessage = (error: unknown, fallback: string) =>
  error instanceof Error ? error.message : fallback

export function TenantDashboard({ onSignOut }: Props) {
  const [dashboard, setDashboard] = useState<TenantDashboardData | null>(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')

  const [selectedLeaseId, setSelectedLeaseId] = useState('')
  const [description, setDescription] = useState('')
  const [category, setCategory] = useState('general_repairs')
  const [priority, setPriority] = useState('medium')
  const [submitting, setSubmitting] = useState(false)
  const [formError, setFormError] = useState('')
  const [formSuccess, setFormSuccess] = useState('')
  const [extensionDate, setExtensionDate] = useState('')
  const [extensionMessage, setExtensionMessage] = useState('')
  const [renewalMessage, setRenewalMessage] = useState('')
  const [renewalError, setRenewalError] = useState('')
  const [uploadingRequestId, setUploadingRequestId] = useState('')
  const [uploadError, setUploadError] = useState('')
  const [downloadError, setDownloadError] = useState('')
  const [notificationError, setNotificationError] = useState('')
  const [markingNotificationId, setMarkingNotificationId] = useState('')

  useEffect(() => {
    let active = true

    api<TenantDashboardData>('/tenant/dashboard')
      .then((data) => {
        if (active) setDashboard(data)
      })
      .catch((err: unknown) => {
        if (active) setError(errorMessage(err, 'Your dashboard could not be loaded.'))
      })
      .finally(() => {
        if (active) setLoading(false)
      })

    return () => {
      active = false
    }
  }, [])

  const submitMaintenanceRequest = async (event: React.FormEvent<HTMLFormElement>) => {
    event.preventDefault()

    const leaseId = selectedLeaseId || dashboard?.tenancies[0]?.lease.id

    if (!leaseId) {
      setFormError('No active tenancy is available for this request.')
      return
    }

    if (!description.trim()) {
      setFormError('Please describe the maintenance issue.')
      return
    }

    setSubmitting(true)
    setFormError('')
    setFormSuccess('')

    try {
      await api('/tenant/maintenance_requests', {
        method: 'POST',
        body: JSON.stringify({
          maintenance_request: {
            lease_id: leaseId,
            description: description.trim(),
            category,
            priority,
          },
        }),
      })

      setDescription('')
      setCategory('general_repairs')
      setPriority('medium')
      setFormSuccess('Your maintenance request has been submitted.')

      try {
        const updatedDashboard = await api<TenantDashboardData>('/tenant/dashboard')
        setDashboard(updatedDashboard)
      } catch {
        setFormError('Your request was submitted, but the dashboard could not refresh. Reload the page to see it.')
      }
    } catch (err: unknown) {
      setFormError(errorMessage(err, 'Your maintenance request could not be submitted. Please try again.'))
    } finally {
      setSubmitting(false)
    }
  }

  const submitExtensionRequest = async (event: React.FormEvent<HTMLFormElement>, leaseId: string) => {
    event.preventDefault()
    const leaseId = selectedLeaseId || dashboard?.tenancies[0]?.lease.id
    if (!leaseId || !extensionDate) return

    try {
      await api(`/tenant/leases/${leaseId}/extension_requests`, {
        method: 'POST',
        body: JSON.stringify({
          extension_request: {
            requested_end_date: extensionDate,
            message: extensionMessage.trim() || null,
          },
        }),
      })
      setRenewalMessage('Your lease extension request has been submitted.')
      setExtensionDate('')
      setExtensionMessage('')
      setRenewalError('')
    } catch (err: unknown) {
      setRenewalError(errorMessage(err, 'The extension request could not be submitted.'))
    }
  }

  const markNotificationRead = async (notificationId: string) => {
    setNotificationError('')
    setMarkingNotificationId(notificationId)
    try {
      await api(`/tenant/notifications/${notificationId}/read`, { method: 'PATCH' })
      setDashboard((current) => current ? {
        ...current,
        notifications: current.notifications.map((notification) =>
          notification.id === notificationId
            ? { ...notification, read_at: new Date().toISOString() }
            : notification,
        ),
      } : current)
    } catch (err: unknown) {
      setNotificationError(errorMessage(err, 'This notification could not be marked as read.'))
    } finally {
      setMarkingNotificationId('')
    }
  }

  const respondToRenewal = async (proposalId: string, decision: 'accept' | 'reject') => {
    setRenewalError('')
    setRenewalMessage('')
    try {
      await api(`/tenant/renewal_proposals/${proposalId}/${decision}`, {
        method: 'POST',
        body: JSON.stringify({ renewal: { response_notes: null } }),
      })
      setRenewalMessage(decision === 'accept'
        ? 'You accepted the renewal proposal.'
        : 'You rejected the renewal proposal.')
      const updatedDashboard = await api<TenantDashboardData>('/tenant/dashboard')
      setDashboard(updatedDashboard)
    } catch (err: unknown) {
      setRenewalError(errorMessage(err, 'The renewal response could not be submitted.'))
    }
  }

  const uploadMaintenanceDocument = async (requestId: string, file: File) => {
    setUploadError('')
    setUploadingRequestId(requestId)
    try {
      const form = new FormData()
      form.append('file', file)
      await api(`/tenant/maintenance_requests/${requestId}/documents`, {
        method: 'POST',
        body: form,
      })
      const updatedDashboard = await api<TenantDashboardData>('/tenant/dashboard')
      setDashboard(updatedDashboard)
      setRenewalMessage('Your supporting document was uploaded and is now listed below.')
    } catch (err: unknown) {
      setUploadError(errorMessage(err, 'The supporting document could not be uploaded.'))
    } finally {
      setUploadingRequestId('')
    }
  }

  const downloadTenantDocument = async (document: TenantDashboardData['maintenance_requests'][number]['documents'][number]) => {
    setDownloadError('')
    try {
      await downloadFile(document.download_url, document.title || 'tenant-evidence')
    } catch (err: unknown) {
      setDownloadError(errorMessage(err, 'The evidence file could not be downloaded.'))
    }
  }

  const openRequests = dashboard?.maintenance_requests.filter(
    (request) => !['completed', 'closed'].includes(request.status),
  ).length ?? 0

  const unreadNotifications = dashboard?.notifications.filter(
    (notification) => !notification.read_at,
  ).length ?? 0

  return <div className="tenant-shell">
    <header className="tenant-header">
      <div className="brand"><img className="brand-logo" src={propakeepLogo} alt="PropaKeep" /></div>
      <button className="tenant-signout" type="button" onClick={onSignOut}><LogOut size={15} /> Sign out</button>
    </header>

    <main className="tenant-main">
      {loading ? <div className="tenant-loading"><div className="spinner" /> Loading your dashboard</div> : error ? <div className="error-banner" role="alert">{error}</div> : dashboard && <>
        <section className="tenant-welcome">
          <div>
            <p className="eyebrow">Tenant workspace</p>
            <h1>Welcome, {dashboard.profile.first_name}</h1>
            <p>Keep track of your home, lease details and maintenance updates in one place.</p>
          </div>
          {dashboard.profile.tenant_reference && <div className="tenant-reference"><span>Tenant reference</span><strong>{dashboard.profile.tenant_reference}</strong></div>}
        </section>

        <section className="tenant-summary" aria-label="Tenancy summary">
          <div><span>Current homes</span><strong>{dashboard.tenancies.length.toString().padStart(2, '0')}</strong></div>
          <div><span>Open maintenance</span><strong>{openRequests.toString().padStart(2, '0')}</strong></div>
          <div><span>Unread updates</span><strong>{unreadNotifications.toString().padStart(2, '0')}</strong></div>
        </section>

        {renewalError && <div className="error-banner" role="alert">{renewalError}</div>}
        {renewalMessage && <div className="success-banner" role="status">{renewalMessage}</div>}

        <section className="tenant-section">
          <div className="tenant-section-heading"><div><p className="eyebrow">Your tenancy</p><h2>Your home</h2></div></div>
          {dashboard.tenancies.length ? <div className="tenant-home-grid">{dashboard.tenancies.map((tenancy) => {
            const unit = tenancy.premises.unit
            const documents = tenancy.lease.shared_documents

            return <article className="tenant-home-card" key={tenancy.lease.id}>
              <div className="tenant-home-title"><span className="tenant-home-icon"><Building2 size={21} /></span><div><h3>{tenancy.property.name}</h3><p>{[tenancy.property.address.line_1, tenancy.property.address.suburb, tenancy.property.address.city, tenancy.property.address.province].filter(Boolean).join(', ') || 'Address not provided'}</p></div></div>
              <div className="tenant-facts">
                <div><span>Unit</span><strong>{unit.unit_number || unit.name || 'Not specified'}</strong></div>
                <div><span>Lease dates</span><strong>{date(tenancy.lease.start_date)} – {date(tenancy.lease.end_date)}</strong></div>
                <div><span>Monthly rent</span><strong>{amount(tenancy.lease.agreed_rent.amount, tenancy.lease.agreed_rent.currency)}</strong></div>
                <div><span>Premises</span><strong>{unit.bedrooms} bed · {unit.bathrooms} bath</strong></div>
              </div>
              {tenancy.property.description && <p className="tenant-property-description">{tenancy.property.description}</p>}
              {tenancy.property.photos.length > 0 && <div className="tenant-property-photos">
                {tenancy.property.photos.map((photo) =>
                  <img key={photo.id} src={apiUrl(photo.download_url)} alt={photo.caption || tenancy.property.name} />)}
              </div>}
              {tenancy.lease.terms_summary && <p className="tenant-property-description">{tenancy.lease.terms_summary}</p>}
              <form className="tenant-extension-form" onSubmit={(event) => void submitExtensionRequest(event, tenancy.lease.id)}>
                <h3>Request a lease extension</h3>
                <label className="tenant-form-field">
                  <span>Requested end date</span>
                  <input type="date" value={extensionDate} min={tenancy.lease.end_date} onChange={(event) => setExtensionDate(event.target.value)} required />
                </label>
                <label className="tenant-form-field">
                  <span>Message</span>
                  <textarea value={extensionMessage} onChange={(event) => setExtensionMessage(event.target.value)} rows={3} />
                </label>
                <button className="primary-button" type="submit">Submit extension request</button>
              </form>
              <div className="tenant-home-footer"><span><CalendarDays size={14} /> {label(tenancy.lease.lease_type)}</span><span><FileText size={14} /> {documents.length} shared {documents.length === 1 ? 'document' : 'documents'}</span></div>
              {documents.length > 0 && <ul className="tenant-document-list">{documents.map((document) => <li key={document.id}>{document.title}</li>)}</ul>}
            </article>
          })}</div> : <div className="tenant-empty"><Building2 size={24} /><h3>No current tenancy linked</h3><p>Contact your property manager if you expected to see a home here.</p></div>}
        </section>

        <div className="tenant-dashboard-grid">
          <section className="tenant-section">
            <div className="tenant-section-heading"><div><p className="eyebrow">Requests you submitted</p><h2>Maintenance</h2></div><Wrench size={19} /></div>

            {dashboard.tenancies.length > 0 && <form className="tenant-maintenance-form" onSubmit={submitMaintenanceRequest}>
              <h3>Report a maintenance issue</h3>
              <p>Tell your property team what needs attention. They will review your request and provide updates here.</p>

              {dashboard.tenancies.length > 1 && <label className="tenant-form-field">
                <span>Property / tenancy</span>
                <select
                  value={selectedLeaseId || dashboard.tenancies[0].lease.id}
                  onChange={(event) => setSelectedLeaseId(event.target.value)}
                  required
                >
                  {dashboard.tenancies.map((tenancy) => {
                    const unit = tenancy.premises.unit
                    const unitName = unit.unit_number || unit.name || 'Unit'

                    return <option key={tenancy.lease.id} value={tenancy.lease.id}>
                      {tenancy.property.name} — {unitName}
                    </option>
                  })}
                </select>
              </label>}

              <label className="tenant-form-field">
                <span>Category</span>
                <select value={category} onChange={(event) => setCategory(event.target.value)} required>
                  {maintenanceCategories.map((value) => <option value={value} key={value}>{label(value)}</option>)}
                </select>
              </label>

              <label className="tenant-form-field">
                <span>Priority</span>
                <select value={priority} onChange={(event) => setPriority(event.target.value)} required>
                  {priorities.map((value) => <option value={value} key={value}>{label(value)}</option>)}
                </select>
              </label>

              <label className="tenant-form-field">
                <span>Describe the issue</span>
                <textarea
                  value={description}
                  onChange={(event) => setDescription(event.target.value)}
                  placeholder="Describe what is happening, where the issue is, and when you first noticed it..."
                  rows={5}
                  maxLength={10000}
                  required
                />
                <small>{description.length.toLocaleString()} / 10,000 characters</small>
              </label>

              {formError && <div className="error-banner" role="alert">{formError}</div>}
              {formSuccess && <div className="success-banner" role="status">{formSuccess}</div>}

              <div className="tenant-form-actions">
                <button className="primary-button" type="submit" disabled={submitting || !description.trim()}>
                  {submitting ? 'Submitting...' : 'Submit maintenance request'}
                </button>
              </div>
            </form>}

            {dashboard.maintenance_requests.length ? <div className="tenant-feed">{dashboard.maintenance_requests.map((request) => <article className="tenant-feed-item" key={request.id}>
              <div className="tenant-feed-heading"><div><h3>{request.title}</h3><p>{label(request.category)} · Submitted {date(request.submitted_at)}</p></div><span className={`tenant-status status-${request.status}`}>{label(request.status)}</span></div>
              {request.description && <p className="tenant-feed-body">{request.description}</p>}
              {request.updates[0] && <div className="tenant-published-update"><strong>Latest update</strong><p>{request.updates[0].body}</p>{request.updates[0].scheduled_start_at && <small>Visit planned for {date(request.updates[0].scheduled_start_at)}. </small>}<small>{date(request.updates[0].published_at)}</small></div>}
              <label className="tenant-form-field">
                <span>Upload supporting evidence</span>
                <input
                  type="file"
                  accept=".pdf,image/jpeg,image/png,image/webp"
                  disabled={uploadingRequestId === request.id}
                  onChange={(event) => {
                    const file = event.target.files?.[0]
                    if (file) void uploadMaintenanceDocument(request.id, file)
                  }}
                />
              </label>
              {uploadError && <div className="error-banner" role="alert">{uploadError}</div>}
              {downloadError && <div className="error-banner" role="alert">{downloadError}</div>}
              {request.documents.length > 0 && <div className="tenant-request-documents">
                <h4>Supporting evidence</h4>
                <ul className="tenant-document-list">
                  {request.documents.map((document) => <li key={document.id}>
                    <FileText size={15} />
                    <button type="button" className="tenant-document-download" onClick={() => void downloadTenantDocument(document)}>
                      {document.title || 'Uploaded evidence'}
                    </button>
                    <small>{date(document.created_at)}</small>
                  </li>)}
                </ul>
              </div>}
            </article>)}</div> : <div className="tenant-empty compact"><p>You have no maintenance requests to show.</p></div>}

            {!dashboard.tenancies.length && <div className="tenant-empty compact"><p>You need an active tenancy before you can submit a maintenance request.</p></div>}
          </section>

          <section className="tenant-section">
            <div className="tenant-section-heading"><div><p className="eyebrow">From your property team</p><h2>Notifications</h2></div><Bell size={19} /></div>
            {notificationError && <div className="error-banner" role="alert">{notificationError}</div>}
            {dashboard.notifications.length ? <div className="tenant-feed">{dashboard.notifications.map((notification) => <article className={`tenant-notification${notification.read_at ? '' : ' unread'}`} key={notification.id}>
              <div className="tenant-feed-heading"><h3>{notification.title}</h3>{!notification.read_at && <span className="tenant-unread">New</span>}</div>
              <p>{notification.body}</p>
              <div className="tenant-notification-footer"><small>{date(notification.created_at)}</small>{!notification.read_at && <button type="button" className="tenant-mark-read" disabled={markingNotificationId === notification.id} onClick={() => void markNotificationRead(notification.id)}>{markingNotificationId === notification.id ? 'Saving…' : 'Mark as read'}</button>}</div>
            </article>)}</div> : <div className="tenant-empty compact"><p>You’re all caught up.</p></div>}
          </section>
        </div>


        {dashboard.extension_requests.length > 0 && <section className="tenant-section">
          <div className="tenant-section-heading"><div><p className="eyebrow">Lease updates</p><h2>Extension requests</h2></div></div>
          <div className="tenant-feed">{dashboard.extension_requests.map((request) => <article className="tenant-feed-item" key={request.id}>
            <div className="tenant-feed-heading"><div><h3>{request.property_name}</h3><p>Requested end date: {date(request.requested_end_date)}</p></div><span className="tenant-status">{label(request.status)}</span></div>
            {request.message && <p className="tenant-feed-body">{request.message}</p>}
            {request.response_notes && <p className="tenant-published-update">{request.response_notes}</p>}
            <small>Submitted {date(request.created_at)}{request.responded_at ? ` · Reviewed ${date(request.responded_at)}` : ''}</small>
          </article>)}</div>
        </section>}
        {dashboard.renewal_proposals.length > 0 && <section className="tenant-section">
          <div className="tenant-section-heading"><div><p className="eyebrow">Lease updates</p><h2>Renewal proposals</h2></div></div>
          <div className="tenant-feed">{dashboard.renewal_proposals.map((proposal) => <article className="tenant-feed-item" key={proposal.id}>
            <div className="tenant-feed-heading"><div><h3>{proposal.property_name}</h3><p>{date(proposal.proposed_start_date)} – {date(proposal.proposed_end_date)}</p></div><span className="tenant-status">{label(proposal.status)}</span></div>
            <p className="tenant-feed-body">Proposed monthly rent: {amount(proposal.proposed_rent.amount, proposal.proposed_rent.currency)}</p>
            {proposal.expires_at && <small>Respond by {date(proposal.expires_at)}</small>}
            {proposal.shared_document && <p className="tenant-shared-document"><FileText size={14} /> {proposal.shared_document.title}</p>}
            {proposal.status === 'offered' && <div className="tenant-form-actions">
              <button className="primary-button" type="button" onClick={() => void respondToRenewal(proposal.id, 'accept')}>Accept proposal</button>
              <button className="tenant-signout" type="button" onClick={() => void respondToRenewal(proposal.id, 'reject')}>Reject proposal</button>
            </div>}
          </article>)}</div>
        </section>}
      </>}
    </main>
  </div>
}
