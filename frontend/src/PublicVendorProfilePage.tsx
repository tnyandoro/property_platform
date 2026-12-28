import { useEffect, useState, type FormEvent } from 'react'
import { ArrowLeft, ArrowRight, CalendarClock, MapPin, Star } from 'lucide-react'
import { api } from './api'
import './customer-vendor-profile.css'

type PublicVendorProfile = {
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
  reviews: Array<{ id: string; rating: number; comment: string | null; created_at: string }>
}
type PortfolioItem = { id: string; title: string; description: string | null; completed_on: string | null; photo_url: string | null; service_category: { name: string } | null }
type EnquiryDraft = { service_category_id: string; contact_name: string; contact_email: string; contact_phone: string; subject: string; message: string }

export function PublicVendorProfilePage() {
  const slug = window.location.pathname.split('/').filter(Boolean)[2] || ''
  const [profile, setProfile] = useState<PublicVendorProfile | null>(null)
  const [portfolio, setPortfolio] = useState<PortfolioItem[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [enquiry, setEnquiry] = useState<EnquiryDraft>({ service_category_id: '', contact_name: '', contact_email: '', contact_phone: '', subject: '', message: '' })
  const [submittingEnquiry, setSubmittingEnquiry] = useState(false)
  const [enquiryError, setEnquiryError] = useState('')
  const [enquiryNotice, setEnquiryNotice] = useState('')

  useEffect(() => {
    setLoading(true)
    setError('')
    Promise.all([
      api<{ data: PublicVendorProfile }>(`/marketplace/vendors/${encodeURIComponent(slug)}`),
      api<{ data: PortfolioItem[] }>(`/marketplace/vendors/${encodeURIComponent(slug)}/portfolio`)
    ]).then(([vendor, work]) => {
      setProfile(vendor.data)
      setPortfolio(work.data)
    }).catch((err) => setError(err instanceof Error ? err.message : 'This vendor profile could not be loaded.'))
      .finally(() => setLoading(false))
  }, [slug])

  async function submitEnquiry(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    setSubmittingEnquiry(true)
    setEnquiryError('')
    setEnquiryNotice('')
    try {
      await api('/marketplace/vendors/' + encodeURIComponent(slug) + '/enquiries', {
        method: 'POST',
        body: JSON.stringify({ enquiry: { ...enquiry, service_category_id: enquiry.service_category_id || null } })
      })
      setEnquiry({ service_category_id: '', contact_name: '', contact_email: '', contact_phone: '', subject: '', message: '' })
      setEnquiryNotice('Your quote request has been sent. The vendor will review it and get back to you.')
    } catch (err) {
      setEnquiryError(err instanceof Error ? err.message : 'Your quote request could not be sent.')
    } finally {
      setSubmittingEnquiry(false)
    }
  }

  if (loading) return <main className="customer-vendor-profile"><a className="customer-vendor-profile-back" href="/marketplace/vendors"><ArrowLeft size={15} /> All vendors</a><div className="customer-vendor-profile-state">Loading vendor profile…</div></main>
  if (error || !profile) return <main className="customer-vendor-profile"><a className="customer-vendor-profile-back" href="/marketplace/vendors"><ArrowLeft size={15} /> All vendors</a><div className="customer-vendor-profile-state" role="alert">{error || 'This vendor profile is unavailable.'}</div></main>

  const serviceAreas = profile.service_areas.map((area) => ({
    label: [area.suburb, area.city, area.region, area.country.name].filter(Boolean).join(', '),
    radius: area.coverage_radius_km
  }))

  return <main className="customer-vendor-profile">
    <a className="customer-vendor-profile-back" href="/marketplace/vendors"><ArrowLeft size={15} /> Back to vendor directory</a>
    <header className="customer-vendor-profile-hero">
      <div><p className="eyebrow">VERIFIED SERVICE PROVIDER · {profile.country.name.toUpperCase()}</p><h1>{profile.name}</h1><p className="customer-vendor-profile-type">{profile.business_type.replace('_', ' ')}</p>
        {profile.description && <p className="customer-vendor-profile-description">{profile.description}</p>}
        <div className="customer-vendor-profile-rating"><Star size={17} /> {profile.rating_average == null ? 'No customer reviews yet' : `${profile.rating_average.toFixed(1)} out of 5`} <span>{profile.review_count ? `· ${profile.review_count} verified reviews` : ''}</span></div>
      </div>
      <a className="customer-vendor-profile-book" href={`/marketplace/vendors/${encodeURIComponent(profile.slug)}/book`}><CalendarClock size={16} /> Request an appointment <ArrowRight size={15} /></a>
    </header>
    <section className="customer-vendor-profile-section">
      <p className="eyebrow">WHAT THEY DO</p><h2>Services offered</h2>
      {profile.service_categories.length ? <div className="customer-vendor-profile-tags">{profile.service_categories.map((category) => <span key={category.id}>{category.name}</span>)}</div> : <p className="customer-vendor-profile-muted">Service categories have not been listed.</p>}
    </section>
    <section className="customer-vendor-profile-section">
      <p className="eyebrow">WHERE THEY WORK</p><h2>Service areas</h2>
      {serviceAreas.length ? <div className="customer-vendor-profile-areas">{serviceAreas.map((area, index) => <div key={`${area.label}-${index}`}><MapPin size={15} /><span>{area.label}{area.radius ? ` · ${area.radius} km coverage` : ''}</span></div>)}</div> : <p className="customer-vendor-profile-muted">No service areas have been published.</p>}
    </section>
    <section className="customer-vendor-profile-section">
      <p className="eyebrow">RECENT WORK</p><h2>Project portfolio</h2>
      {portfolio.length ? <div className="customer-vendor-profile-portfolio">{portfolio.map((item) => <article key={item.id}>{item.photo_url && <img src={item.photo_url} alt={item.title} loading="lazy" />}<div>{item.service_category && <span className="eyebrow">{item.service_category.name}</span>}<h3>{item.title}</h3>{item.description && <p>{item.description}</p>}{item.completed_on && <small>Completed {new Date(item.completed_on).toLocaleDateString()}</small>}</div></article>)}</div> : <p className="customer-vendor-profile-muted">This vendor has not published portfolio projects yet.</p>}
    </section>
    <section className="customer-vendor-profile-section customer-vendor-enquiry-section">
      <p className="eyebrow">START A CONVERSATION</p><h2>Request a quote</h2>
      <p className="customer-vendor-profile-muted">Tell the vendor what you need. Your contact details will be shared with this verified business so they can respond.</p>
      {enquiryError && <div className="error-banner" role="alert">{enquiryError}</div>}
      {enquiryNotice && <div className="success-banner" role="status">{enquiryNotice}</div>}
      <form className="customer-vendor-enquiry-form" onSubmit={(event) => void submitEnquiry(event)}>
        <label>Your name<input value={enquiry.contact_name} onChange={(event) => setEnquiry((current) => ({ ...current, contact_name: event.target.value }))} required maxLength={120} /></label>
        <label>Email address<input type="email" value={enquiry.contact_email} onChange={(event) => setEnquiry((current) => ({ ...current, contact_email: event.target.value }))} required maxLength={254} /></label>
        <label>Phone number<input type="tel" value={enquiry.contact_phone} onChange={(event) => setEnquiry((current) => ({ ...current, contact_phone: event.target.value }))} required maxLength={40} /></label>
        <label>Service needed<select value={enquiry.service_category_id} onChange={(event) => setEnquiry((current) => ({ ...current, service_category_id: event.target.value }))}><option value="">Choose a service (optional)</option>{profile.service_categories.map((category) => <option key={category.id} value={category.id}>{category.name}</option>)}</select></label>
        <label className="customer-vendor-enquiry-subject">Subject<input value={enquiry.subject} onChange={(event) => setEnquiry((current) => ({ ...current, subject: event.target.value }))} required maxLength={180} placeholder="Briefly describe the work" /></label>
        <label className="customer-vendor-enquiry-message">Project details<textarea rows={5} value={enquiry.message} onChange={(event) => setEnquiry((current) => ({ ...current, message: event.target.value }))} required minLength={10} maxLength={5000} placeholder="Describe the property, the work required and any useful details (at least 10 characters)." /></label>
        <button type="submit" disabled={submittingEnquiry}>{submittingEnquiry ? 'Sending request…' : 'Send quote request'} <ArrowRight size={15} /></button>
      </form>
    </section>
    <section className="customer-vendor-profile-section">
      <p className="eyebrow">CUSTOMER EXPERIENCE</p><h2>Recent reviews</h2>
      {profile.reviews.length ? <div className="customer-vendor-profile-reviews">{profile.reviews.map((review) => <article key={review.id}><div><strong>{'★'.repeat(review.rating)}{'☆'.repeat(5 - review.rating)}</strong><time>{new Date(review.created_at).toLocaleDateString()}</time></div><p>{review.comment || 'No written comment was provided.'}</p></article>)}</div> : <p className="customer-vendor-profile-muted">No reviews have been published yet. Reviews are submitted by customers after confirmed work orders.</p>}
    </section>
    <footer className="customer-vendor-profile-footer"><a href="/marketplace/vendors"><ArrowLeft size={14} /> Browse other vendors</a><a href={`/marketplace/vendors/${encodeURIComponent(profile.slug)}/book`}>Request an appointment <ArrowRight size={14} /></a></footer>
  </main>
}
