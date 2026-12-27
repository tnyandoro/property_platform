import { useEffect, useState } from 'react'
import { Heart, MapPin, RefreshCw, Star, Trash2, X } from 'lucide-react'
import { api } from './api'
import './customer-saved-vendors.css'

type SavedVendor = {
  id: string
  name: string
  slug: string
  description: string | null
  country: { iso_code: string; name: string }
  service_categories: Array<{ id: string; name: string; slug: string }>
  rating_average: number | null
  review_count: number
  saved_at: string
}

type Props = { onClose: () => void }

function formatSavedDate(value: string) {
  const date = new Date(value)
  return Number.isNaN(date.getTime()) ? 'Saved recently' : `Saved ${date.toLocaleDateString(undefined, { day: 'numeric', month: 'short', year: 'numeric' })}`
}

export function CustomerSavedVendorsWorkspace({ onClose }: Props) {
  const [vendors, setVendors] = useState<SavedVendor[]>([])
  const [loading, setLoading] = useState(true)
  const [removingId, setRemovingId] = useState('')
  const [error, setError] = useState('')
  const [notice, setNotice] = useState('')

  async function refresh() {
    setLoading(true)
    setError('')
    try {
      const result = await api<{ data: SavedVendor[] }>('/marketplace/customer/saved_vendors')
      setVendors(result.data)
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Your saved vendors could not be loaded.')
    } finally {
      setLoading(false)
    }
  }

  async function remove(vendor: SavedVendor) {
    setRemovingId(vendor.id)
    setError('')
    setNotice('')
    try {
      await api(`/marketplace/customer/saved_vendors/${vendor.id}`, { method: 'DELETE' })
      setVendors((current) => current.filter((item) => item.id !== vendor.id))
      setNotice(`${vendor.name} was removed from your saved vendors.`)
    } catch (err) {
      setError(err instanceof Error ? err.message : 'This vendor could not be removed.')
    } finally {
      setRemovingId('')
    }
  }

  useEffect(() => { void refresh() }, [])

  return <div className="customer-saved-vendors-overlay" role="dialog" aria-modal="true" aria-labelledby="customer-saved-vendors-title">
    <div className="customer-saved-vendors-shell">
      <header className="customer-saved-vendors-header">
        <div><p className="eyebrow">PropaKeep · Vendor network</p><h1 id="customer-saved-vendors-title">Saved vendors</h1><p>Keep trusted service providers close at hand for your next property project.</p></div>
        <button className="icon-button" type="button" aria-label="Close saved vendors" onClick={onClose}><X size={18} /></button>
      </header>
      <section className="customer-saved-vendors-summary" aria-label="Saved vendor summary">
        <div><span>Saved vendors</span><strong>{vendors.length}</strong></div>
        <p>Only verified vendors appear in your saved list.</p>
      </section>
      {error && <div className="error-banner" role="alert">{error}</div>}
      {notice && <div className="success-banner" role="status">{notice}</div>}
      <div className="customer-saved-vendors-toolbar"><span>Your personal vendor shortlist</span><button className="secondary-button" type="button" onClick={() => void refresh()} disabled={loading}><RefreshCw size={14} /> Refresh</button></div>
      {loading ? <div className="customer-saved-vendors-empty"><span className="spinner" /> Loading your saved vendors…</div> : vendors.length ? <div className="customer-saved-vendors-list">
        {vendors.map((vendor) => <article className="customer-saved-vendor-card" key={vendor.id}>
          <div className="customer-saved-vendor-heading">
            <div><p className="eyebrow">Verified vendor</p><h2>{vendor.name}</h2><p className="customer-saved-vendor-location"><MapPin size={14} /> {vendor.country.name}</p></div>
            <span className="customer-saved-vendor-rating" aria-label={vendor.rating_average == null ? 'No reviews yet' : `${vendor.rating_average.toFixed(1)} out of 5 from ${vendor.review_count} reviews`}>
              <Star size={14} /> {vendor.rating_average == null ? 'New' : vendor.rating_average.toFixed(1)}{vendor.rating_average != null && <small>({vendor.review_count})</small>}
            </span>
          </div>
          {vendor.description && <p className="customer-saved-vendor-description">{vendor.description}</p>}
          {vendor.service_categories.length > 0 && <div className="customer-saved-vendor-categories" aria-label="Services offered">{vendor.service_categories.map((category) => <span key={category.id}>{category.name}</span>)}</div>}
          <div className="customer-saved-vendor-footer"><span>{formatSavedDate(vendor.saved_at)}</span><button type="button" className="customer-saved-vendor-remove" onClick={() => void remove(vendor)} disabled={removingId === vendor.id}><Trash2 size={14} /> {removingId === vendor.id ? 'Removing…' : 'Remove'}</button></div>
        </article>)}
      </div> : <div className="customer-saved-vendors-empty"><Heart size={30} /><h2>No saved vendors yet</h2><p>When you save a verified vendor from the marketplace, they will be collected here for easy access.</p></div>}
    </div>
  </div>
}
