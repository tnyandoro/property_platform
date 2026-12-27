import { useEffect, useState, type FormEvent } from 'react'
import { UserPlus, Users, X } from 'lucide-react'
import { api, downloadCalendar } from './api'
import './vendor-business-profiles.css'

type Business = { id: string; name: string; role: string }
type Member = { id: string; user_id: string; name: string; email: string; role: string; status: string; added_at: string }
type Invitation = { id: string; email: string; role: string; status: string; created_at: string; expires_at: string }
type Activity = { id: string; event_type: string; subject_type: string | null; subject_id: string | null; actor_name: string; metadata: Record<string, string>; occurred_at: string }
type ActivityPagination = { current_page: number; per_page: number; total_count: number; total_pages: number }
type Props = { business: Business; onClose: () => void }

const activityTypes = [
  ['all', 'All activity'],
  ['member_added', 'Member added'],
  ['member_reactivated', 'Member reactivated'],
  ['member_role_changed', 'Role changed'],
  ['member_access_revoked', 'Access revoked'],
  ['invitation_sent', 'Invitation sent'],
  ['invitation_resent', 'Invitation resent'],
  ['invitation_revoked', 'Invitation revoked'],
  ['invitation_accepted', 'Invitation accepted'],
]

export function VendorTeamWorkspace({ business, onClose }: Props) {
  const [members, setMembers] = useState<Member[]>([])
  const [invitations, setInvitations] = useState<Invitation[]>([])
  const [activity, setActivity] = useState<Activity[]>([])
  const [activityPagination, setActivityPagination] = useState<ActivityPagination>({ current_page: 1, per_page: 25, total_count: 0, total_pages: 0 })
  const [activityFilter, setActivityFilter] = useState('all')
  const [activitySearch, setActivitySearch] = useState('')
  const [activityStartDate, setActivityStartDate] = useState('')
  const [activityEndDate, setActivityEndDate] = useState('')
  const [inviteEmail, setInviteEmail] = useState('')
  const [inviteRole, setInviteRole] = useState<'staff' | 'manager'>('staff')
  const [email, setEmail] = useState('')
  const [role, setRole] = useState<'staff' | 'manager'>('staff')
  const [loading, setLoading] = useState(true)
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState('')
  const [notice, setNotice] = useState('')

  async function loadActivity(filter = activityFilter, search = activitySearch, page = activityPagination.current_page, startDate = activityStartDate, endDate = activityEndDate) {
    const query = new URLSearchParams()
    if (filter !== 'all') query.set('event_type', filter)
    if (search.trim()) query.set('query', search.trim())
    if (startDate) query.set('start_date', startDate)
    if (endDate) query.set('end_date', endDate)
    query.set('page', String(page))
    query.set('per_page', '25')
    const suffix = `?${query.toString()}`
    const result = await api<{ data: Activity[]; pagination: ActivityPagination }>(`/marketplace/vendor_businesses/${business.id}/team_activity${suffix}`)
    setActivity(result.data)
    setActivityPagination(result.pagination)
  }

  async function loadMembers() {
    setLoading(true)
    setError('')
    try {
      const result = await api<{ data: Member[] }>(`/marketplace/vendor_businesses/${business.id}/team`)
      setMembers(result.data)
      const invitationResult = await api<{ data: Invitation[] }>(`/marketplace/vendor_businesses/${business.id}/team_invitations`)
      setInvitations(invitationResult.data)
      await loadActivity()
    } catch (err) {
      setError((err as Error).message)
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => { void loadMembers() }, [business.id])

  async function exportActivity() {
    const query = new URLSearchParams()
    if (activityFilter !== 'all') query.set('event_type', activityFilter)
    if (activitySearch.trim()) query.set('query', activitySearch.trim())
    if (activityStartDate) query.set('start_date', activityStartDate)
    if (activityEndDate) query.set('end_date', activityEndDate)
    const suffix = query.toString()
    const filename = business.name.toLowerCase().replace(/[^a-z0-9]+/g, '-') + '-team-activity.csv'
    await downloadCalendar(
      '/marketplace/vendor_businesses/' + business.id + '/team_activity/export' + (suffix ? '?' + suffix : ''),
      filename,
    )
  }

  async function applyActivityFilters(event: FormEvent) {
    event.preventDefault()
    setError('')
    try {
      await loadActivity(activityFilter, activitySearch, 1, activityStartDate, activityEndDate)
    } catch (err) {
      setError((err as Error).message)
    }
  }

  async function addMember(event: FormEvent) {
    event.preventDefault()
    setSaving(true)
    setError('')
    setNotice('')
    try {
      await api<{ data: Member }>(`/marketplace/vendor_businesses/${business.id}/team`, {
        method: 'POST', body: JSON.stringify({ email: email.trim(), role }),
      })
      setEmail('')
      setNotice('Team member added. They can sign in with their existing verified PropaKeep account.')
      await loadMembers()
    } catch (err) {
      setError((err as Error).message)
    } finally {
      setSaving(false)
    }
  }

  async function inviteMember(event: FormEvent) {
    event.preventDefault()
    setSaving(true)
    setError('')
    setNotice('')
    try {
      await api(`/marketplace/vendor_businesses/${business.id}/team_invitations`, {
        method: 'POST', body: JSON.stringify({ email: inviteEmail.trim(), role: inviteRole }),
      })
      setInviteEmail('')
      setNotice(`Invitation sent to ${inviteEmail.trim()}. It expires in seven days.`)
      await loadMembers()
    } catch (err) {
      setError((err as Error).message)
    } finally {
      setSaving(false)
    }
  }

  async function manageInvitation(invitation: Invitation, action: 'resend' | 'revoke') {
    setError('')
    try {
      await api(`/marketplace/vendor_businesses/${business.id}/team_invitations/${invitation.id}${action === 'resend' ? '/resend' : ''}`, {
        method: action === 'resend' ? 'POST' : 'DELETE',
      })
      setNotice(action === 'resend' ? `Invitation resent to ${invitation.email}.` : `Invitation to ${invitation.email} revoked.`)
      await loadMembers()
    } catch (err) {
      setError((err as Error).message)
    }
  }

  async function updateRole(member: Member, nextRole: 'staff' | 'manager') {
    setError('')
    try {
      await api(`/marketplace/vendor_businesses/${business.id}/team/${member.id}`, {
        method: 'PATCH', body: JSON.stringify({ role: nextRole }),
      })
      await loadMembers()
    } catch (err) {
      setError((err as Error).message)
    }
  }

  async function revoke(member: Member) {
    setError('')
    try {
      await api(`/marketplace/vendor_businesses/${business.id}/team/${member.id}`, { method: 'DELETE' })
      setNotice(`${member.name}'s access has been revoked.`)
      await loadMembers()
    } catch (err) {
      setError((err as Error).message)
    }
  }

  const canManage = ['owner', 'manager'].includes(business.role)
  const isOwner = business.role === 'owner'

  return <div className="vendor-profile-overlay" role="dialog" aria-modal="true" aria-labelledby="vendor-team-title">
    <div className="vendor-profile-shell">
      <header className="vendor-profile-header">
        <div><p className="eyebrow">Vendor network · Access</p><h1 id="vendor-team-title">Team members</h1><p>Manage who can access {business.name}.</p></div>
        <button className="icon-button" type="button" aria-label="Close team management" onClick={onClose}><X size={18} /></button>
      </header>
      {error && <div className="error-banner" role="alert">{error}</div>}
      {notice && <div className="success-banner" role="status">{notice}</div>}
      {canManage && <form className="vendor-profile-form" onSubmit={(event) => void addMember(event)}>
        <section className="vendor-coverage-section">
          <div className="vendor-coverage-heading"><h2><UserPlus size={17} /> Add a team member</h2><p>Add an existing verified PropaKeep account directly. Use the invitation section below for someone who is new to PropaKeep.</p></div>
          <div className="vendor-profile-fields">
            <label>Account email<input type="email" required maxLength={254} value={email} onChange={(event) => setEmail(event.target.value)} placeholder="teammate@example.com" /></label>
            <label>Access role<select value={role} onChange={(event) => setRole(event.target.value as 'staff' | 'manager')}><option value="staff">Staff</option>{isOwner && <option value="manager">Manager</option>}</select></label>
          </div>
          <button className="primary-button" type="submit" disabled={saving || !email.trim()}><UserPlus size={15} /> {saving ? 'Adding…' : 'Add team member'}</button>
        </section>
      </form>}
      <section className="vendor-coverage-section">
        <div className="vendor-coverage-heading"><h2><UserPlus size={17} /> Invite someone new</h2><p>Send a secure seven-day invitation. The recipient creates an account when accepting.</p></div>
        <form className="vendor-profile-form" onSubmit={(event) => void inviteMember(event)}>
          <div className="vendor-profile-fields">
            <label>Email address<input type="email" required maxLength={254} value={inviteEmail} onChange={(event) => setInviteEmail(event.target.value)} placeholder="new-teammate@example.com" /></label>
            <label>Access role<select value={inviteRole} onChange={(event) => setInviteRole(event.target.value as 'staff' | 'manager')}><option value="staff">Staff</option>{isOwner && <option value="manager">Manager</option>}</select></label>
          </div>
          <button className="primary-button" type="submit" disabled={saving || !inviteEmail.trim()}><UserPlus size={15} /> {saving ? 'Sending…' : 'Send invitation'}</button>
        </form>
      </section>
      <section className="vendor-coverage-section">
        <div className="vendor-coverage-heading"><h2>Invitations</h2><p>Pending invitations can be resent or revoked. Expired and accepted invitations remain visible.</p></div>
        {invitations.length === 0 ? <div className="vendor-profile-empty">No invitations yet.</div> : <div className="vendor-team-list">
          {invitations.map((invitation) => <article className="vendor-team-member" key={invitation.id}>
            <div><strong>{invitation.email}</strong><span>{invitation.role} · expires {new Date(invitation.expires_at).toLocaleString()}</span></div>
            <span className={'vendor-app-status ' + invitation.status}>{invitation.status}</span>
            {invitation.status === 'pending' && <><button type="button" onClick={() => void manageInvitation(invitation, 'resend')}>Resend</button><button className="vendor-area-remove" type="button" onClick={() => void manageInvitation(invitation, 'revoke')}>Revoke</button></>}
          </article>)}
        </div>}
      </section>
      <section className="vendor-coverage-section">
        <div className="vendor-coverage-heading"><h2>Recent team activity</h2><p>Changes to team access and invitations are recorded here.</p></div>
        <form className="vendor-profile-form" onSubmit={(event) => void applyActivityFilters(event)}>
          <div className="vendor-profile-fields vendor-team-activity-filters">
            <label>Search activity<input type="search" maxLength={100} value={activitySearch} onChange={(event) => setActivitySearch(event.target.value)} placeholder="Search email, actor or event" /></label>
            <label>Event type<select value={activityFilter} onChange={(event) => setActivityFilter(event.target.value)}>{activityTypes.map(([value, label]) => <option key={value} value={value}>{label}</option>)}</select></label>
            <label>From date<input type="date" value={activityStartDate} max={activityEndDate || undefined} onChange={(event) => setActivityStartDate(event.target.value)} /></label>
            <label>To date<input type="date" value={activityEndDate} min={activityStartDate || undefined} onChange={(event) => setActivityEndDate(event.target.value)} /></label>
          </div>
          <div className="vendor-team-activity-actions">
            <button className="primary-button" type="submit">Apply filters</button>
            <button className="secondary-button" type="button" onClick={() => void exportActivity()}>Export CSV</button>
          </div>
        </form>
        {activity.length === 0 ? <div className="vendor-profile-empty">No matching team activity.</div> : <div className="vendor-team-list">
          {activity.map((event) => <article className="vendor-team-member" key={event.id}>
            <div><strong>{event.event_type.replace(/_/g, ' ')}</strong><span>{event.actor_name} · {event.subject_type ? `${event.subject_type} #${event.subject_id}` : 'No linked record'}</span></div>
            <details className="vendor-team-activity-details"><summary>Event details</summary><dl>{Object.entries(event.metadata || {}).map(([key, value]) => <div key={key}><dt>{key.replace(/_/g, ' ')}</dt><dd>{String(value)}</dd></div>)}</dl></details>
            <span>{new Date(event.occurred_at).toLocaleString()}</span>
          </article>)}
        </div>}
        <div className="vendor-team-activity-pagination" aria-label="Activity pagination">
          <span>Page {activityPagination.current_page} of {Math.max(activityPagination.total_pages, 1)} · {activityPagination.total_count} events</span>
          <div>
            <button type="button" disabled={activityPagination.current_page <= 1} onClick={() => void loadActivity(activityFilter, activitySearch, activityPagination.current_page - 1)}>Previous</button>
            <button type="button" disabled={activityPagination.current_page >= activityPagination.total_pages} onClick={() => void loadActivity(activityFilter, activitySearch, activityPagination.current_page + 1)}>Next</button>
          </div>
        </div>
      </section>
      <section className="vendor-coverage-section">
        <div className="vendor-coverage-heading"><h2><Users size={17} /> Business access</h2><p>Revoked memberships remain in the access history.</p></div>
        {loading ? <div className="vendor-profile-empty">Loading team…</div> : members.length === 0 ? <div className="vendor-profile-empty">No team members found.</div> : <div className="vendor-team-list">
          {members.map((member) => <article className="vendor-team-member" key={member.id}>
            <div><strong>{member.name}</strong><span>{member.email}</span></div>
            <span className={'vendor-app-status ' + member.status}>{member.status}</span>
            {member.role === 'owner' ? <strong className="vendor-team-role">Owner</strong> : isOwner && member.status === 'active' ? <select aria-label={`Role for ${member.name}`} value={member.role} onChange={(event) => void updateRole(member, event.target.value as 'staff' | 'manager')}><option value="staff">Staff</option><option value="manager">Manager</option></select> : <strong className="vendor-team-role">{member.role}</strong>}
            {canManage && member.role !== 'owner' && member.status === 'active' && (isOwner || member.role === 'staff') && <button className="vendor-area-remove" type="button" onClick={() => void revoke(member)}>Revoke access</button>}
          </article>)}
        </div>}
      </section>
    </div>
  </div>
}
