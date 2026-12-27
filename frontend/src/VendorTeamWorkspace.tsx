import { useEffect, useState, type FormEvent } from 'react'
import { UserPlus, Users, X } from 'lucide-react'
import { api } from './api'
import './vendor-business-profiles.css'

type Business = { id: string; name: string; role: string }
type Member = { id: string; user_id: string; name: string; email: string; role: string; status: string; added_at: string }
type Props = { business: Business; onClose: () => void }

export function VendorTeamWorkspace({ business, onClose }: Props) {
  const [members, setMembers] = useState<Member[]>([])
  const [email, setEmail] = useState('')
  const [role, setRole] = useState<'staff' | 'manager'>('staff')
  const [loading, setLoading] = useState(true)
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState('')
  const [notice, setNotice] = useState('')

  async function loadMembers() {
    setLoading(true)
    setError('')
    try {
      const result = await api<{ data: Member[] }>(`/marketplace/vendor_businesses/${business.id}/team`)
      setMembers(result.data)
    } catch (err) {
      setError((err as Error).message)
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => { void loadMembers() }, [business.id])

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
          <div className="vendor-coverage-heading"><h2><UserPlus size={17} /> Add a team member</h2><p>They must already have a verified PropaKeep account. Invitations for people without an account will be supported separately.</p></div>
          <div className="vendor-profile-fields">
            <label>Account email<input type="email" required maxLength={254} value={email} onChange={(event) => setEmail(event.target.value)} placeholder="teammate@example.com" /></label>
            <label>Access role<select value={role} onChange={(event) => setRole(event.target.value as 'staff' | 'manager')}><option value="staff">Staff</option>{isOwner && <option value="manager">Manager</option>}</select></label>
          </div>
          <button className="primary-button" type="submit" disabled={saving || !email.trim()}><UserPlus size={15} /> {saving ? 'Adding…' : 'Add team member'}</button>
        </section>
      </form>}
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
