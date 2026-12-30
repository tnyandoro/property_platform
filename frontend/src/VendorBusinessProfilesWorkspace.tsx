import { useEffect, useState, type FormEvent } from 'react'
import { Building2, Save, X } from 'lucide-react'
import { api } from './api'
import './vendor-business-profiles.css'

type Vendor = { id: string; name: string; role: string }
type Profile = {
  id: string
  business_name: string
  legal_name: string | null
  slug: string
  description: string | null
  business_type: string
  contact_email: string
  contact_phone: string
  website_url: string | null
  registration_number: string | null
  registration_country: { id: string; iso_code: string; name: string } | null
  registration_countries: Array<{ id: string; iso_code: string; name: string }>
  status: string
  country: { id: string; iso_code: string; name: string }
  service_categories: Array<{ id: string; name: string; slug: string }>
  service_areas: Array<{ id: string; country_name: string; region: string | null; city: string | null; suburb: string | null; postal_code: string | null; coverage_radius_km: number | null }>
}
type Category = { id: string; name: string; subcategories?: Category[] }
type ServiceArea = { id?: string; region: string; city: string; suburb: string; postal_code: string; coverage_radius_km: string }
type Props = { vendors: Vendor[]; onClose: () => void }
type Draft = Pick<Profile, 'business_name' | 'legal_name' | 'description' | 'contact_email' | 'contact_phone' | 'website_url' | 'registration_number'> & { registration_country_iso_code: string }

const blankDraft: Draft = {
  business_name: '', legal_name: '', description: '', contact_email: '', contact_phone: '', website_url: '',
  registration_number: '', registration_country_iso_code: '',
}

export function VendorBusinessProfilesWorkspace({ vendors, onClose }: Props) {
  const [vendorId, setVendorId] = useState(vendors[0]?.id || '')
  const [profile, setProfile] = useState<Profile | null>(null)
  const [draft, setDraft] = useState<Draft>(blankDraft)
  const [loading, setLoading] = useState(false)
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState('')
  const [notice, setNotice] = useState('')
  const [categories, setCategories] = useState<Category[]>([])
  const [selectedCategoryIds, setSelectedCategoryIds] = useState<string[]>([])
  const [serviceAreas, setServiceAreas] = useState<ServiceArea[]>([])
  const [newArea, setNewArea] = useState<ServiceArea>({ region: '', city: '', suburb: '', postal_code: '', coverage_radius_km: '' })

  async function loadProfile(selectedId = vendorId) {
    if (!selectedId) return
    setLoading(true)
    setError('')
    setNotice('')
    try {
      const [result, categoryResult] = await Promise.all([
        api<{ data: Profile }>(`/marketplace/vendor_businesses/${selectedId}/profile`),
        api<Category[]>('/marketplace/service_categories'),
      ])
      setProfile(result.data)
      setCategories(categoryResult)
      setSelectedCategoryIds(result.data.service_categories.map((category) => category.id))
      setServiceAreas(result.data.service_areas.map((area) => ({
        id: area.id, region: area.region || '', city: area.city || '', suburb: area.suburb || '',
        postal_code: area.postal_code || '', coverage_radius_km: area.coverage_radius_km?.toString() || '',
      })))
      setDraft({
        business_name: result.data.business_name || '',
        legal_name: result.data.legal_name || '',
        description: result.data.description || '',
        contact_email: result.data.contact_email || '',
        contact_phone: result.data.contact_phone || '',
        website_url: result.data.website_url || '',
        registration_number: result.data.registration_number || '',
        registration_country_iso_code: result.data.registration_country?.iso_code || '',
      })
    } catch (err) {
      setProfile(null)
      setError((err as Error).message)
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => {
    void loadProfile(vendorId)
    // Reload only when the selected vendor changes.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [vendorId])

  function updateField(field: keyof Draft, value: string) {
    setDraft((current) => ({ ...current, [field]: value }))
  }

  async function saveProfile(event: FormEvent) {
    event.preventDefault()
    if (!profile) return
    setSaving(true)
    setError('')
    setNotice('')
    try {
      const result = await api<{ data: Profile }>(
        `/marketplace/vendor_businesses/${vendorId}/profile`,
        { method: 'PATCH', body: JSON.stringify({ vendor_business: draft, service_category_ids: selectedCategoryIds, service_areas: serviceAreas.map(({ region, city, suburb, postal_code, coverage_radius_km }) => ({ region, city, suburb, postal_code, coverage_radius_km: coverage_radius_km || null })) }) },
      )
      setProfile(result.data)
      setDraft({
        business_name: result.data.business_name || '',
        legal_name: result.data.legal_name || '',
        description: result.data.description || '',
        contact_email: result.data.contact_email || '',
        contact_phone: result.data.contact_phone || '',
        website_url: result.data.website_url || '',
        registration_number: result.data.registration_number || '',
        registration_country_iso_code: result.data.registration_country?.iso_code || '',
      })
      setSelectedCategoryIds(result.data.service_categories.map((category) => category.id))
      setServiceAreas(result.data.service_areas.map((area) => ({
        id: area.id, region: area.region || '', city: area.city || '', suburb: area.suburb || '',
        postal_code: area.postal_code || '', coverage_radius_km: area.coverage_radius_km?.toString() || '',
      })))
      setNotice('Business profile and service coverage updated.')
    } catch (err) {
      setError((err as Error).message)
    } finally {
      setSaving(false)
    }
  }

  const fields: Array<{ key: keyof Draft; label: string; type?: string; required?: boolean }> = [
    { key: 'business_name', label: 'Public business name', required: true },
    { key: 'legal_name', label: 'Registered legal name' },
    { key: 'contact_email', label: 'Business contact email', type: 'email', required: true },
    { key: 'contact_phone', label: 'Business contact phone', required: true },
    { key: 'website_url', label: 'Website', type: 'url' },
  ]

  return <div className="vendor-profile-overlay" role="dialog" aria-modal="true" aria-labelledby="vendor-profile-title">
    <div className="vendor-profile-shell">
      <header className="vendor-profile-header">
        <div><p className="eyebrow">Vendor network · Settings</p><h1 id="vendor-profile-title">Business profile</h1><p>Keep your public business information accurate and up to date.</p></div>
        <button className="icon-button" type="button" aria-label="Close business profile" onClick={onClose}><X size={18} /></button>
      </header>

      {vendors.length > 1 && <label className="vendor-profile-select">Vendor business
        <select value={vendorId} onChange={(event) => setVendorId(event.target.value)}>
          {vendors.map((vendor) => <option key={vendor.id} value={vendor.id}>{vendor.name}</option>)}
        </select>
      </label>}

      {error && <div className="error-banner" role="alert">{error}</div>}
      {notice && <div className="success-banner" role="status">{notice}</div>}
      {loading ? <div className="vendor-profile-empty">Loading business profile…</div> : profile && <form className="vendor-profile-form" onSubmit={(event) => void saveProfile(event)}>
        <section className="vendor-profile-summary">
          <Building2 size={22} />
          <div><strong>{profile.business_name}</strong><span>{profile.country.name} · {profile.business_type.replace('_', ' ')} · {profile.status}</span></div>
        </section>
        <div className="vendor-profile-fields">
          {fields.map((field) => <label key={field.key}>{field.label}
            <input
              type={field.type || 'text'}
              value={draft[field.key] || ''}
              onChange={(event) => updateField(field.key, event.target.value)}
              required={field.required}
              maxLength={field.key === 'business_name' ? 120 : field.key === 'contact_email' ? 254 : 255}
            />
          </label>)}
          <label>Business registration number
            <input
              type="text"
              value={draft.registration_number || ''}
              onChange={(event) => updateField('registration_number', event.target.value)}
              maxLength={100}
              autoComplete="off"
            />
          </label>
          <label>Registration country
            <select
              value={draft.registration_country_iso_code}
              onChange={(event) => updateField('registration_country_iso_code', event.target.value)}
            >
              <option value="">Select the country that issued the registration</option>
              {profile.registration_countries.map((country) => (
                <option key={country.id} value={country.iso_code}>{country.name}</option>
              ))}
            </select>
            <small>Choose the jurisdiction where this business registration number was issued.</small>
          </label>
          <label className="vendor-profile-description">Business description
            <textarea rows={5} maxLength={5000} value={draft.description || ''} onChange={(event) => updateField('description', event.target.value)} />
            <small>{(draft.description || '').length}/5000 characters</small>
          </label>
        </div>
        <section className="vendor-coverage-section">
          <div className="vendor-coverage-heading"><h2>Services offered</h2><p>Select the services customers can find your business for.</p></div>
          <div className="vendor-category-grid">
            {categories.flatMap((category) => [category, ...(category.subcategories || [])]).map((category) => (
              <label key={category.id} className="vendor-category-option">
                <input type="checkbox" checked={selectedCategoryIds.includes(category.id)} onChange={(event) => setSelectedCategoryIds((current) => event.target.checked ? [...current, category.id] : current.filter((id) => id !== category.id))} />
                <span>{category.name}</span>
              </label>
            ))}
          </div>
        </section>
        <section className="vendor-coverage-section">
          <div className="vendor-coverage-heading"><h2>Operating areas</h2><p>Add the cities, suburbs or postal areas where you accept work in {profile.country.name}.</p></div>
          {serviceAreas.map((area, index) => (
            <div className="vendor-area-row" key={area.id || index}>
              {(['city', 'suburb', 'region', 'postal_code', 'coverage_radius_km'] as const).map((field) => (
                <label key={field}>{field === 'coverage_radius_km' ? 'Radius (km)' : field.replace('_', ' ')}
                  <input type={field === 'coverage_radius_km' ? 'number' : 'text'} min={field === 'coverage_radius_km' ? 1 : undefined} value={area[field]} onChange={(event) => setServiceAreas((current) => current.map((item, itemIndex) => itemIndex === index ? { ...item, [field]: event.target.value } : item))} />
                </label>
              ))}
              <button type="button" className="vendor-area-remove" onClick={() => setServiceAreas((current) => current.filter((_, itemIndex) => itemIndex !== index))}>Remove</button>
            </div>
          ))}
          <div className="vendor-area-add">
            {(['city', 'suburb', 'region', 'postal_code', 'coverage_radius_km'] as const).map((field) => (
              <label key={field}>{field === 'coverage_radius_km' ? 'Radius (km)' : field.replace('_', ' ')}
                <input type={field === 'coverage_radius_km' ? 'number' : 'text'} min={field === 'coverage_radius_km' ? 1 : undefined} value={newArea[field]} onChange={(event) => setNewArea((current) => ({ ...current, [field]: event.target.value }))} />
              </label>
            ))}
            <button type="button" className="secondary-button" onClick={() => { if (newArea.city.trim() || newArea.suburb.trim() || newArea.postal_code.trim()) { setServiceAreas((current) => [...current, newArea]); setNewArea({ region: '', city: '', suburb: '', postal_code: '', coverage_radius_km: '' }) } }}>Add operating area</button>
          </div>
        </section>
        <div className="vendor-profile-protected"><strong>Protected details</strong><span>Marketplace URL: /vendors/{profile.slug}</span><span>Verification status and operating country are managed by PropaKeep.</span></div>
        <div className="vendor-profile-actions">
          <button className="primary-button" type="submit" disabled={saving}><Save size={15} /> {saving ? 'Saving…' : 'Save profile'}</button>
          <button className="secondary-button" type="button" onClick={() => void loadProfile()} disabled={saving || loading}>Discard changes</button>
        </div>
      </form>}
    </div>
  </div>
}
