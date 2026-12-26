import { useEffect, useState, type FormEvent } from 'react'
import { ImagePlus, Trash2, X } from 'lucide-react'
import { api } from './api'
import './vendor-portfolio.css'

type Vendor = { id: string; name: string; role: string }
type PortfolioItem = {
  id: string
  title: string
  description: string | null
  completed_on: string | null
  position: number
  published_at: string | null
  photo_url: string
}
type Props = { vendors: Vendor[]; onClose: () => void }

export function VendorPortfolioWorkspace({ vendors, onClose }: Props) {
  const [vendorId, setVendorId] = useState(vendors[0]?.id || '')
  const [items, setItems] = useState<PortfolioItem[]>([])
  const [title, setTitle] = useState('')
  const [description, setDescription] = useState('')
  const [completedOn, setCompletedOn] = useState('')
  const [file, setFile] = useState<File | null>(null)
  const [published, setPublished] = useState(true)
  const [loading, setLoading] = useState(false)
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState('')
  const [notice, setNotice] = useState('')

  async function loadItems(selectedId = vendorId) {
    if (!selectedId) return
    setLoading(true)
    setError('')
    try {
      const result = await api<{ data: PortfolioItem[] }>(`/marketplace/vendor_businesses/${selectedId}/portfolio`)
      setItems(result.data)
    } catch (err) {
      setError((err as Error).message)
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => { void loadItems(vendorId) }, [vendorId])

  async function createItem(event: FormEvent) {
    event.preventDefault()
    if (!file) { setError('Choose a project image.'); return }
    const body = new FormData()
    body.append('title', title)
    body.append('description', description)
    if (completedOn) body.append('completed_on', completedOn)
    body.append('published', String(published))
    body.append('file', file)
    setSaving(true); setError(''); setNotice('')
    try {
      await api(`/marketplace/vendor_businesses/${vendorId}/portfolio`, { method: 'POST', body })
      setTitle(''); setDescription(''); setCompletedOn(''); setFile(null)
      const input = document.getElementById('vendor-portfolio-file') as HTMLInputElement | null
      if (input) input.value = ''
      setNotice('Project added to your portfolio.')
      await loadItems()
    } catch (err) {
      setError((err as Error).message)
    } finally {
      setSaving(false)
    }
  }

  async function togglePublished(item: PortfolioItem) {
    setError(''); setNotice('')
    try {
      await api(`/marketplace/vendor_businesses/${vendorId}/portfolio/${item.id}`, {
        method: 'PATCH',
        body: JSON.stringify({ published: String(!item.published_at) }),
      })
      setNotice(item.published_at ? 'Project unpublished.' : 'Project published.')
      await loadItems()
    } catch (err) {
      setError((err as Error).message)
    }
  }

  async function deleteItem(item: PortfolioItem) {
    if (!window.confirm(`Delete “${item.title}” from your portfolio?`)) return
    try {
      await api(`/marketplace/vendor_businesses/${vendorId}/portfolio/${item.id}`, { method: 'DELETE' })
      setItems((current) => current.filter((entry) => entry.id !== item.id))
      setNotice('Project deleted.')
    } catch (err) {
      setError((err as Error).message)
    }
  }

  return <div className="vendor-portfolio-overlay" role="dialog" aria-modal="true" aria-labelledby="vendor-portfolio-title">
    <div className="vendor-portfolio-shell">
      <header className="vendor-portfolio-header">
        <div><p className="eyebrow">Vendor network · Showcase</p><h1 id="vendor-portfolio-title">Project portfolio</h1><p>Show customers the quality of your completed work.</p></div>
        <button className="icon-button" type="button" aria-label="Close portfolio" onClick={onClose}><X size={18} /></button>
      </header>
      {vendors.length > 1 && <label className="vendor-portfolio-select">Vendor business
        <select value={vendorId} onChange={(event) => setVendorId(event.target.value)}>
          {vendors.map((vendor) => <option key={vendor.id} value={vendor.id}>{vendor.name}</option>)}
        </select>
      </label>}
      {error && <div className="error-banner" role="alert">{error}</div>}
      {notice && <div className="success-banner" role="status">{notice}</div>}
      <form className="vendor-portfolio-form" onSubmit={(event) => void createItem(event)}>
        <h2><ImagePlus size={18} /> Add a completed project</h2>
        <div className="vendor-portfolio-fields">
          <label>Project title<input value={title} onChange={(event) => setTitle(event.target.value)} maxLength={160} required /></label>
          <label>Completion date<input type="date" value={completedOn} onChange={(event) => setCompletedOn(event.target.value)} /></label>
          <label className="vendor-portfolio-wide">Description<textarea rows={3} value={description} onChange={(event) => setDescription(event.target.value)} maxLength={3000} /></label>
          <label className="vendor-portfolio-wide">Project image<input id="vendor-portfolio-file" type="file" accept="image/jpeg,image/png,image/webp" onChange={(event) => setFile(event.target.files?.[0] || null)} required /><small>JPEG, PNG or WebP · maximum 10 MiB</small></label>
        </div>
        <label className="vendor-portfolio-publish"><input type="checkbox" checked={published} onChange={(event) => setPublished(event.target.checked)} /> Publish this project on the public vendor profile</label>
        <button className="primary-button" type="submit" disabled={saving}>{saving ? 'Uploading…' : 'Add project'}</button>
      </form>
      <section className="vendor-portfolio-list">
        <div className="vendor-portfolio-list-heading"><h2>Your projects</h2><span>{items.length} total</span></div>
        {loading ? <p className="vendor-portfolio-empty">Loading projects…</p> : items.length === 0 ? <p className="vendor-portfolio-empty">No projects yet. Add your first completed project above.</p> : <div className="vendor-portfolio-grid">
          {items.map((item) => <article className="vendor-portfolio-card" key={item.id}>
            <img src={item.photo_url} alt={item.title} />
            <div className="vendor-portfolio-card-copy"><strong>{item.title}</strong>{item.completed_on && <span>Completed {new Date(item.completed_on).toLocaleDateString()}</span>}{item.description && <p>{item.description}</p>}</div>
            <div className="vendor-portfolio-card-actions"><span className={item.published_at ? 'published' : 'draft'}>{item.published_at ? 'Published' : 'Draft'}</span><button type="button" className="secondary-button" onClick={() => void togglePublished(item)}>{item.published_at ? 'Unpublish' : 'Publish'}</button><button type="button" className="icon-button" aria-label={`Delete ${item.title}`} onClick={() => void deleteItem(item)}><Trash2 size={16} /></button></div>
          </article>)}
        </div>}
      </section>
    </div>
  </div>
}
