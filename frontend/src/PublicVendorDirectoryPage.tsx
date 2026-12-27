import { useEffect, useMemo, useState, type FormEvent } from 'react'
import { ArrowLeft, ArrowRight, Heart, MapPin, Search, Star } from 'lucide-react'
import { api } from './api'
import './customer-vendor-directory.css'

type Category = { id: string; name: string; slug: string; subcategories: Category[] }
type Vendor = {
  id: string
  name: string
  slug: string
  description: string | null
  business_type: string
  website_url: string | null
  country: { iso_code: string; name: string }
  service_categories: Array<{ id: string; name: string; slug: string }>
  rating_average: number | null
  review_count: number
  service_areas: Array<{ country: { iso_code: string; name: string }; region: string | null; city: string | null; suburb: string | null; postal_code: string | null; coverage_radius_km: number | null }>
}
type VendorPage = { data: Vendor[]; meta: { page: number; per_page: number; total_count: number; total_pages: number } }
type SavedVendor = { id: string }
type Filters = { q: string; category: string; country: string; city: string }

const emptyFilters: Filters = { q: '', category: '', country: '', city: '' }

export function PublicVendorDirectoryPage() {
  const [categories, setCategories] = useState<Category[]>([])
  const [filters, setFilters] = useState<Filters>(emptyFilters)
  const [appliedFilters, setAppliedFilters] = useState<Filters>(emptyFilters)
  const [page, setPage] = useState(1)
  const [sortBy, setSortBy] = useState('name')
  const [vendors, setVendors] = useState<Vendor[]>([])
  const [meta, setMeta] = useState<VendorPage['meta']>({ page: 1, per_page: 20, total_count: 0, total_pages: 0 })
  const [savedIds, setSavedIds] = useState<Set<string>>(new Set())
  const [coordinates, setCoordinates] = useState<{ latitude: number; longitude: number } | null>(null)
  const [radiusKm, setRadiusKm] = useState('25')
  const [locating, setLocating] = useState(false)
  const [loading, setLoading] = useState(true)
  const [savingId, setSavingId] = useState('')
  const [error, setError] = useState('')
  const [notice, setNotice] = useState('')

  const categoryOptions = useMemo(() => categories.flatMap((category) => [
    { slug: category.slug, name: category.name },
    ...category.subcategories.map((child) => ({ slug: child.slug, name: `${category.name} · ${child.name}` }))
  ]), [categories])

  useEffect(() => {
    api<Category[]>('/marketplace/service_categories')
      .then(setCategories)
      .catch(() => setCategories([]))

    if (localStorage.getItem('property_platform_token')) {
      api<{ data: SavedVendor[] }>('/marketplace/customer/saved_vendors')
        .then((result) => setSavedIds(new Set(result.data.map((item) => item.id))))
        .catch(() => setSavedIds(new Set()))
    }
  }, [])

  useEffect(() => {
    const params = new URLSearchParams({ page: String(page), per_page: '20', sort: sortBy })
    Object.entries(appliedFilters).forEach(([key, value]) => {
      if (value.trim()) params.set(key, value.trim())
    })
    if (coordinates) {
      params.set('latitude', String(coordinates.latitude))
      params.set('longitude', String(coordinates.longitude))
      params.set('radius_km', radiusKm)
    }
    setLoading(true)
    setError('')
    api<VendorPage>(`/marketplace/vendors?${params.toString()}`)
      .then((result) => { setVendors(result.data); setMeta(result.meta) })
      .catch((err) => { setVendors([]); setMeta({ page, per_page: 20, total_count: 0, total_pages: 0 }); setError(err instanceof Error ? err.message : 'Vendors could not be loaded.') })
      .finally(() => setLoading(false))
  }, [appliedFilters, page, coordinates, radiusKm, sortBy])

  function findNearby() {
    if (!navigator.geolocation) {
      setError('Location search is not available in this browser. You can still search by city or country.')
      return
    }
    setLocating(true)
    setError('')
    navigator.geolocation.getCurrentPosition(
      (position) => {
        setCoordinates({ latitude: position.coords.latitude, longitude: position.coords.longitude })
        setPage(1)
        setLocating(false)
      },
      (locationError) => {
        setError(locationError.code === locationError.PERMISSION_DENIED
          ? 'Location permission was denied. You can still search by city or country.'
          : 'Your location could not be determined. Please try again or search by city.')
        setLocating(false)
      },
      { enableHighAccuracy: false, timeout: 10000, maximumAge: 300000 }
    )
  }

  function submitSearch(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    setPage(1)
    setAppliedFilters({ ...filters })
  }

  async function toggleSaved(vendor: Vendor) {
    if (!localStorage.getItem('property_platform_token')) {
      window.location.assign('/login')
      return
    }
    setSavingId(vendor.id)
    setError('')
    setNotice('')
    try {
      if (savedIds.has(vendor.id)) {
        await api(`/marketplace/customer/saved_vendors/${vendor.id}`, { method: 'DELETE' })
        setSavedIds((current) => { const next = new Set(current); next.delete(vendor.id); return next })
        setNotice(`${vendor.name} was removed from your saved vendors.`)
      } else {
        await api('/marketplace/customer/saved_vendors', { method: 'POST', body: JSON.stringify({ vendor_business_id: vendor.id }) })
        setSavedIds((current) => new Set(current).add(vendor.id))
        setNotice(`${vendor.name} was added to your saved vendors.`)
      }
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Your saved vendors could not be updated.')
    } finally {
      setSavingId('')
    }
  }

  return <main className="customer-vendor-directory">
    <header className="customer-vendor-directory-header">
      <a className="customer-vendor-directory-back" href="/"><ArrowLeft size={15} /> PropaKeep</a>
      <div><p className="eyebrow">PROPakeep · VENDOR NETWORK</p><h1>Find a trusted vendor.</h1><p>Discover verified service providers for your properties, by trade and service area.</p></div>
      <a className="customer-vendor-directory-account" href={localStorage.getItem('property_platform_token') ? '/dashboard' : '/login'}>{localStorage.getItem('property_platform_token') ? 'My workspace' : 'Sign in'}</a>
    </header>
    <section className="customer-vendor-directory-search" aria-label="Search vendors">
      <form onSubmit={submitSearch}>
        <label className="customer-vendor-search-query"><span>Search vendors</span><div><Search size={16} /><input value={filters.q} onChange={(event) => setFilters((current) => ({ ...current, q: event.target.value }))} placeholder="Business name or service" /></div></label>
        <label><span>Service category</span><select value={filters.category} onChange={(event) => setFilters((current) => ({ ...current, category: event.target.value }))}><option value="">All services</option>{categoryOptions.map((category) => <option key={category.slug} value={category.slug}>{category.name}</option>)}</select></label>
        <label><span>Country code</span><input value={filters.country} onChange={(event) => setFilters((current) => ({ ...current, country: event.target.value.toUpperCase().slice(0, 2) }))} placeholder="e.g. ZA" maxLength={2} /></label>
        <label><span>City</span><input value={filters.city} onChange={(event) => setFilters((current) => ({ ...current, city: event.target.value }))} placeholder="e.g. Johannesburg" /></label>
        <button className="customer-vendor-search-button" type="submit"><Search size={15} /> Search vendors</button>
      </form>
      <div className="customer-vendor-nearby-search">
        <div><strong>Search near me</strong><span>{coordinates ? 'Using your device location. Your coordinates are only used to find matching service areas.' : 'Allow location access to find vendors serving your area.'}</span></div>
        <label>Search radius<select value={radiusKm} onChange={(event) => setRadiusKm(event.target.value)} disabled={!coordinates}><option value="5">5 km</option><option value="10">10 km</option><option value="25">25 km</option><option value="50">50 km</option><option value="100">100 km</option><option value="250">250 km</option><option value="500">500 km</option></select></label>
        <button type="button" onClick={findNearby} disabled={locating}>{locating ? 'Finding location…' : 'Use my location'}</button>
        {coordinates && <button type="button" className="customer-vendor-nearby-clear" onClick={() => setCoordinates(null)}>Clear location</button>}
      </div>
    </section>
    {error && <div className="error-banner" role="alert">{error}</div>}
    {notice && <div className="success-banner" role="status">{notice}</div>}
    <section className="customer-vendor-directory-results">
      <div className="customer-vendor-directory-results-heading"><div><p className="eyebrow">VERIFIED SERVICE PROVIDERS</p><h2>{loading ? 'Finding vendors…' : `${meta.total_count.toLocaleString()} vendors found`}</h2></div><label className="customer-vendor-sort">Sort by<select value={sortBy} onChange={(event) => { setSortBy(event.target.value); setPage(1) }}><option value="name">Business name</option><option value="rating">Highest rated</option><option value="reviews">Most reviewed</option></select></label></div>
      {loading ? <div className="customer-vendor-directory-empty">Loading verified vendors…</div> : vendors.length ? <div className="customer-vendor-directory-grid">
        {vendors.map((vendor) => {
          const areas = vendor.service_areas.map((area) => [area.city, area.region, area.country.name].filter(Boolean).join(', '))
          return <article className="customer-vendor-directory-card" key={vendor.id}>
            <div className="customer-vendor-directory-card-top"><span className="customer-vendor-verified">Verified</span><button type="button" className={savedIds.has(vendor.id) ? 'customer-vendor-save is-saved' : 'customer-vendor-save'} onClick={() => void toggleSaved(vendor)} disabled={savingId === vendor.id} aria-pressed={savedIds.has(vendor.id)} aria-label={savedIds.has(vendor.id) ? `Remove ${vendor.name} from saved vendors` : `Save ${vendor.name}`}><Heart size={17} fill={savedIds.has(vendor.id) ? 'currentColor' : 'none'} />{savingId === vendor.id ? 'Saving…' : savedIds.has(vendor.id) ? 'Saved' : 'Save'}</button></div>
            <h3>{vendor.name}</h3>
            <p className="customer-vendor-directory-country"><MapPin size={14} /> {vendor.country.name}</p>
            <div className="customer-vendor-directory-rating"><Star size={14} /> {vendor.rating_average == null ? 'No reviews yet' : `${vendor.rating_average.toFixed(1)} / 5`} <span>{vendor.review_count ? `· ${vendor.review_count} reviews` : ''}</span></div>
            {vendor.description && <p className="customer-vendor-directory-description">{vendor.description}</p>}
            <div className="customer-vendor-directory-categories">{vendor.service_categories.map((category) => <span key={category.id}>{category.name}</span>)}</div>
            {areas.length > 0 && <p className="customer-vendor-directory-areas"><strong>Service areas</strong>{areas.slice(0, 3).join(' · ')}{areas.length > 3 ? ` · +${areas.length - 3} more` : ''}</p>}
            <div className="customer-vendor-directory-card-actions"><a className="customer-vendor-profile-link" href={`/marketplace/vendors/${encodeURIComponent(vendor.slug)}`}>View profile</a><a className="customer-vendor-book-link" href={`/marketplace/vendors/${encodeURIComponent(vendor.slug)}/book`}>Book <ArrowRight size={15} /></a></div>
          </article>
        })}
      </div> : <div className="customer-vendor-directory-empty"><Search size={26} /><h2>No vendors match those filters</h2><p>Try a broader search, another category or a different service area.</p><button type="button" onClick={() => { setFilters(emptyFilters); setAppliedFilters(emptyFilters); setCoordinates(null); setRadiusKm('25'); setPage(1) }}>Clear filters</button></div>}
      {meta.total_pages > 1 && <nav className="customer-vendor-directory-pagination" aria-label="Vendor result pages"><span>Page {meta.page} of {meta.total_pages}</span><div><button type="button" onClick={() => setPage((current) => Math.max(1, current - 1))} disabled={loading || page <= 1}><ArrowLeft size={14} /> Previous</button><button type="button" onClick={() => setPage((current) => Math.min(meta.total_pages, current + 1))} disabled={loading || page >= meta.total_pages}>Next <ArrowRight size={14} /></button></div></nav>}
    </section>
    <footer className="customer-vendor-directory-footer"><a href="/">PropaKeep</a><span>Verified providers for better-managed properties.</span><a href="/login">Customer workspace</a></footer>
  </main>
}
