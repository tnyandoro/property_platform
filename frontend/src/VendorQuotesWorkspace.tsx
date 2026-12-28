import { useEffect, useState, type FormEvent } from 'react'
import { ArrowRight, CheckCircle2, Clock3, FileText, Plus, Send, X } from 'lucide-react'
import { api } from './api'
import './vendor-quotes.css'

type Vendor = {
  id: string
  name: string
  status: string
  role: string
  currency: { id: string; code: string; symbol: string; decimal_places: number }
}

type Enquiry = {
  id: string
  subject: string
  message: string
  status: string
  created_at: string
  contact?: { name: string; email: string; phone: string }
  service_category?: { id: string; name: string } | null
}

type Quote = {
  id: string
  vendor_enquiry_id: string
  vendor?: { id: string; name: string }
  enquiry_subject?: string
  amount_minor_units: number
  currency: { id: string; code: string; symbol: string; decimal_places: number }
  description: string
  terms?: string | null
  status: 'draft' | 'sent' | 'accepted' | 'rejected' | 'expired' | 'withdrawn'
  expires_at?: string | null
  sent_at?: string | null
  responded_at?: string | null
  response_note?: string | null
  created_at: string
}

type Props = { vendors: Vendor[]; onClose: () => void }

export function VendorQuotesWorkspace({ vendors, onClose }: Props) {
  const [vendorId, setVendorId] = useState(vendors[0]?.id || '')
  const [enquiries, setEnquiries] = useState<Enquiry[]>([])
  const [selectedEnquiryId, setSelectedEnquiryId] = useState('')
  const [quotes, setQuotes] = useState<Quote[]>([])
  const [amount, setAmount] = useState('')
  const [description, setDescription] = useState('')
  const [terms, setTerms] = useState('')
  const [expiresAt, setExpiresAt] = useState('')
  const [showComposer, setShowComposer] = useState(false)
  const [editingQuoteId, setEditingQuoteId] = useState<string | null>(null)
  const [editingCurrency, setEditingCurrency] = useState<Quote['currency'] | null>(null)
  const [loading, setLoading] = useState(false)
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState('')
  const [notice, setNotice] = useState('')

  const vendor = vendors.find((item) => item.id === vendorId) || vendors[0]
  const selectedEnquiry = enquiries.find((item) => item.id === selectedEnquiryId)
  const selectedQuoteCurrency = vendor?.currency

  useEffect(() => {
    if (!vendorId) return
    let active = true
    setLoading(true)
    setError('')
    setSelectedEnquiryId('')
    setQuotes([])
    api<{ data: Enquiry[] }>(`/marketplace/vendor_businesses/${vendorId}/enquiries`)
      .then((result) => { if (active) setEnquiries(result.data) })
      .catch((err) => { if (active) setError((err as Error).message) })
      .finally(() => { if (active) setLoading(false) })
    return () => { active = false }
  }, [vendorId])

  useEffect(() => {
    if (!vendorId || !selectedEnquiryId) {
      setQuotes([])
      return
    }
    let active = true
    setLoading(true)
    setError('')
    api<{ data: Quote[] }>(`/marketplace/vendor_businesses/${vendorId}/enquiries/${selectedEnquiryId}/quotes`)
      .then((result) => { if (active) setQuotes(result.data) })
      .catch((err) => { if (active) setError((err as Error).message) })
      .finally(() => { if (active) setLoading(false) })
    return () => { active = false }
  }, [vendorId, selectedEnquiryId])

  const currency = selectedQuoteCurrency
  function formatQuote(quote: Quote) {
    const decimals = quote.currency.decimal_places
    return new Intl.NumberFormat(undefined, {
      style: 'currency',
      currency: quote.currency.code,
      minimumFractionDigits: decimals,
      maximumFractionDigits: decimals,
    }).format(quote.amount_minor_units / (10 ** decimals))
  }

  async function createDraft(event: FormEvent) {
    event.preventDefault()
    if (!vendor || !selectedEnquiry || !currency) return
    const numericAmount = Number(amount)
    if (!Number.isFinite(numericAmount) || numericAmount <= 0) {
      setError('Enter a quotation amount greater than zero.')
      return
    }
    if (!description.trim()) {
      setError('Add a description of the work included in this quotation.')
      return
    }
    if (!expiresAt || new Date(expiresAt) <= new Date()) {
      setError('Choose an expiry date and time in the future.')
      return
    }

    setSaving(true)
    setError('')
    setNotice('')
    try {
      const result = await api<{ data: Quote }>(
        editingQuoteId
          ? `/marketplace/vendor_businesses/${vendor.id}/quotes/${editingQuoteId}`
          : `/marketplace/vendor_businesses/${vendor.id}/enquiries/${selectedEnquiry.id}/quotes`,
        {
          method: editingQuoteId ? 'PATCH' : 'POST',
          body: JSON.stringify({
            quote: {
              currency_id: editingCurrency?.id || currency.id,
              amount_minor_units: Math.round(numericAmount * (10 ** currency.decimal_places)),
              description: description.trim(),
              terms: terms.trim() || undefined,
              expires_at: new Date(expiresAt).toISOString(),
            },
          }),
        },
      )
      setQuotes((current) => editingQuoteId ? current.map((item) => item.id === editingQuoteId ? result.data : item) : [result.data, ...current])
      setAmount('')
      setDescription('')
      setTerms('')
      setExpiresAt('')
      setShowComposer(false)
      setEditingQuoteId(null)
      setEditingCurrency(null)
      setNotice(editingQuoteId ? 'Draft quotation updated.' : 'Draft quotation saved.')
    } catch (err) {
      setError((err as Error).message)
    } finally {
      setSaving(false)
    }
  }

  async function sendQuote(quote: Quote) {
    if (!vendor) return
    setSaving(true)
    setError('')
    setNotice('')
    try {
      const result = await api<{ data: Quote }>(
        `/marketplace/vendor_businesses/${vendor.id}/quotes/${quote.id}/send`,
        { method: 'POST', body: JSON.stringify({}) },
      )
      setQuotes((current) => current.map((item) => item.id === quote.id ? result.data : item))
      setNotice('Quotation sent to the customer by email.')
    } catch (err) {
      setError((err as Error).message)
    } finally {
      setSaving(false)
    }
  }

  function editDraft(quote: Quote) {
    const localExpiry = quote.expires_at ? new Date(new Date(quote.expires_at).getTime() - new Date(quote.expires_at).getTimezoneOffset() * 60000).toISOString().slice(0, 16) : ''
    setEditingQuoteId(quote.id)
    setEditingCurrency(quote.currency)
    setAmount((quote.amount_minor_units / (10 ** quote.currency.decimal_places)).toFixed(quote.currency.decimal_places))
    setDescription(quote.description)
    setTerms(quote.terms || '')
    setExpiresAt(localExpiry)
    setShowComposer(true)
    setError('')
    setNotice('')
  }

  async function withdrawQuote(quote: Quote) {
    if (!vendor) return
    setSaving(true)
    setError('')
    setNotice('')
    try {
      const result = await api<{ data: Quote }>(`/marketplace/vendor_businesses/${vendor.id}/quotes/${quote.id}/withdraw`, { method: 'POST', body: JSON.stringify({}) })
      setQuotes((current) => current.map((item) => item.id === quote.id ? result.data : item))
      setNotice('Quotation withdrawn. Its customer response link is no longer valid.')
    } catch (err) {
      setError((err as Error).message)
    } finally {
      setSaving(false)
    }
  }
  return <div className="vendor-quotes-overlay" role="dialog" aria-modal="true" aria-labelledby="vendor-quotes-title">
    <div className="vendor-quotes-shell">
      <header className="vendor-quotes-header">
        <div>
          <p className="eyebrow">Vendor network</p>
          <h1 id="vendor-quotes-title">Quotation workspace</h1>
          <p>Prepare and manage quotations for incoming customer enquiries.</p>
        </div>
        <button className="icon-button" type="button" aria-label="Close quotation workspace" onClick={onClose}><X size={18} /></button>
      </header>

      {vendors.length > 1 && <label className="vendor-quotes-vendor-select">Vendor business
        <select value={vendorId} onChange={(event) => setVendorId(event.target.value)}>
          {vendors.map((item) => <option key={item.id} value={item.id}>{item.name}</option>)}
        </select>
      </label>}

      {error && <div className="error-banner" role="alert">{error}<button type="button" onClick={() => setError('')}><X size={15} /></button></div>}
      {notice && <div className="success-banner" role="status">{notice}</div>}

      <div className="vendor-quotes-layout">
        <section className="vendor-quotes-enquiries">
          <div className="vendor-quotes-section-heading"><div><p className="eyebrow">Inbox</p><h2>Customer enquiries</h2></div><span>{enquiries.length}</span></div>
          {loading && !selectedEnquiryId ? <p className="vendor-quotes-empty">Loading enquiries…</p> : enquiries.length ? enquiries.map((enquiry) =>
            <button key={enquiry.id} type="button" className={`vendor-enquiry-option ${selectedEnquiryId === enquiry.id ? 'selected' : ''}`} onClick={() => { setSelectedEnquiryId(enquiry.id); setShowComposer(false); setNotice('') }}>
              <strong>{enquiry.subject}</strong>
              <span>{enquiry.contact?.name || 'Customer'} · {enquiry.service_category?.name || 'General enquiry'}</span>
              <small>{new Date(enquiry.created_at).toLocaleDateString()} · {enquiry.status.replace('_', ' ')}</small>
            </button>,
          ) : <p className="vendor-quotes-empty">No enquiries have been received yet.</p>}
        </section>

        <section className="vendor-quotes-detail">
          {!selectedEnquiry ? <div className="vendor-quotes-empty large"><FileText size={28} /><h2>Select an enquiry</h2><p>Choose a customer enquiry to review its details and prepare a quotation.</p></div> : <>
            <div className="vendor-quotes-section-heading">
              <div><p className="eyebrow">Selected enquiry</p><h2>{selectedEnquiry.subject}</h2></div>
              {vendor && ['owner', 'manager'].includes(vendor.role) && <button className="primary-button" type="button" onClick={() => { setEditingQuoteId(null); setEditingCurrency(null); setAmount(''); setDescription(''); setTerms(''); setExpiresAt(''); setShowComposer((value) => !value); setError('') }}><Plus size={16} /> New quotation</button>}
            </div>
            <div className="vendor-enquiry-summary">
              <div><span>Customer</span><strong>{selectedEnquiry.contact?.name || 'Customer'}</strong></div>
              <div><span>Email</span><strong>{selectedEnquiry.contact?.email || 'Not provided'}</strong></div>
              <div><span>Phone</span><strong>{selectedEnquiry.contact?.phone || 'Not provided'}</strong></div>
              <p>{selectedEnquiry.message}</p>
            </div>

            {showComposer && <form className="vendor-quote-composer" onSubmit={createDraft}>
              <div className="vendor-quotes-section-heading"><div><p className="eyebrow">Draft quotation</p><h3>{editingQuoteId ? 'Edit quotation' : 'Create quotation'}</h3></div><button type="button" className="text-link" onClick={() => { setShowComposer(false); setEditingQuoteId(null); setEditingCurrency(null) }}>Cancel</button></div>
              <label>Amount ({editingCurrency?.code || currency?.code || 'currency'})<input type="number" min="0.01" step={String(1 / (10 ** (currency?.decimal_places ?? 2)))} value={amount} onChange={(event) => setAmount(event.target.value)} required /></label>
              <label>Work included<textarea value={description} onChange={(event) => setDescription(event.target.value)} rows={3} maxLength={10000} required /></label>
              <label>Terms and conditions<textarea value={terms} onChange={(event) => setTerms(event.target.value)} rows={2} maxLength={10000} /></label>
              <label>Quotation expires<input type="datetime-local" value={expiresAt} onChange={(event) => setExpiresAt(event.target.value)} required /></label>
              <button className="primary-button" type="submit" disabled={saving}>{saving ? 'Saving…' : editingQuoteId ? 'Update draft quotation' : 'Save draft quotation'} <ArrowRight size={16} /></button>
            </form>}

            <div className="vendor-quotes-section-heading vendor-quotes-list-heading"><div><p className="eyebrow">Commercial response</p><h3>Quotations</h3></div><span>{quotes.length}</span></div>
            {loading && selectedEnquiryId ? <p className="vendor-quotes-empty">Loading quotations…</p> : quotes.length ? <div className="vendor-quote-list">{quotes.map((quote) =>
              <article className="vendor-quote-card" key={quote.id}>
                <div className="vendor-quote-card-top"><strong>{formatQuote(quote)}</strong><span className={`vendor-quote-status status-${quote.status}`}>{quote.status}</span></div>
                <p>{quote.description}</p>
                {quote.terms && <small>{quote.terms}</small>}
                <div className="vendor-quote-meta"><span><Clock3 size={13} /> {quote.expires_at ? `Expires ${new Date(quote.expires_at).toLocaleString()}` : 'Expiry not set'}</span>{quote.responded_at && <span><CheckCircle2 size={13} /> Responded {new Date(quote.responded_at).toLocaleDateString()}</span>}</div>
                {quote.response_note && <p className="vendor-quote-response">Customer response: {quote.response_note}</p>}
                {quote.status === 'draft' && <div className="vendor-quote-actions"><button className="secondary-button" type="button" disabled={saving} onClick={() => editDraft(quote)}>Edit draft</button><button className="secondary-button" type="button" disabled={saving} onClick={() => sendQuote(quote)}><Send size={14} /> {saving ? 'Sending…' : 'Send to customer'}</button></div>}{quote.status === 'sent' && vendor && ['owner', 'manager'].includes(vendor.role) && <button className="secondary-button" type="button" disabled={saving} onClick={() => withdrawQuote(quote)}>Withdraw quotation</button>}
              </article>,
            )}</div> : <p className="vendor-quotes-empty">No quotations have been prepared for this enquiry.</p>}
          </>}
        </section>
      </div>
    </div>
  </div>
}

export function QuoteResponsePage() {
  const pathParts = window.location.pathname.split('/')
  const quoteId = pathParts[pathParts.length - 2]
  const token = new URLSearchParams(window.location.search).get('token') || ''
  const [quote, setQuote] = useState<Quote | null>(null)
  const [loading, setLoading] = useState(true)
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState('')
  const [complete, setComplete] = useState(false)

  useEffect(() => {
    let active = true
    if (!quoteId || !token) {
      setError('This quotation response link is incomplete.')
      setLoading(false)
      return
    }
    api<{ data: Quote }>(`/marketplace/quotes/${quoteId}/respond?token=${encodeURIComponent(token)}`)
      .then((result) => { if (active) setQuote(result.data) })
      .catch((err) => { if (active) setError((err as Error).message) })
      .finally(() => { if (active) setLoading(false) })
    return () => { active = false }
  }, [quoteId, token])

  async function decide(decision: 'accepted' | 'rejected') {
    setSaving(true)
    setError('')
    try {
      await api(`/marketplace/quotes/${quoteId}/decision`, {
        method: 'POST',
        body: JSON.stringify({ token, decision }),
      })
      setComplete(true)
      setQuote((current) => current ? { ...current, status: decision } : current)
    } catch (err) {
      setError((err as Error).message)
    } finally {
      setSaving(false)
    }
  }

  const decimals = quote?.currency.decimal_places ?? 2
  const amountLabel = quote ? new Intl.NumberFormat(undefined, {
    style: 'currency',
    currency: quote.currency.code,
    minimumFractionDigits: decimals,
    maximumFractionDigits: decimals,
  }).format(quote.amount_minor_units / (10 ** decimals)) : ''

  return <main className="quote-response-page">
    <section className="quote-response-card">
      <p className="eyebrow">PropaKeep · Vendor quotation</p>
      {loading ? <p>Loading your quotation…</p> : error && !quote ? <div className="form-error" role="alert">{error}</div> : quote && <>
        <h1>{complete ? 'Thank you for responding.' : 'Your quotation'}</h1>
        <p className="quote-response-vendor">{quote.vendor?.name} · {quote.enquiry_subject}</p>
        <p className="quote-response-vendor">{quote.description}</p>
        <strong className="quote-response-amount">{amountLabel}</strong>
        {quote.terms && <div className="quote-response-terms"><strong>Terms</strong><p>{quote.terms}</p></div>}
        <p className="quote-response-expiry">{quote.expires_at ? `Valid until ${new Date(quote.expires_at).toLocaleString()}` : ''}</p>
        {complete ? <p className="success-banner">Your response has been recorded.</p> : quote.status !== 'sent' ? <p className="quote-response-expiry">This quotation is no longer awaiting a response.</p> : <div className="quote-response-actions">
          <button type="button" className="primary-button" disabled={saving} onClick={() => decide('accepted')}>{saving ? 'Submitting…' : 'Accept quotation'}</button>
          <button type="button" className="secondary-button" disabled={saving} onClick={() => decide('rejected')}>Decline quotation</button>
        </div>}
        {error && <div className="form-error" role="alert">{error}</div>}
      </>}
    </section>
  </main>
}
