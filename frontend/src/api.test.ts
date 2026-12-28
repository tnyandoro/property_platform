import { afterEach, describe, expect, it, vi } from 'vitest'

describe('apiUrl', () => {
  afterEach(() => {
    vi.unstubAllEnvs()
    vi.unstubAllGlobals()
    vi.resetModules()
  })

  it('uses the deployed API URL when VITE_API_URL is missing in production', async () => {
    vi.stubEnv('DEV', false)
    vi.stubEnv('VITE_API_URL', '')

    const { apiUrl } = await import('./api')

    expect(apiUrl('/properties/property-id/photos')).toBe(
      'https://property-platform-0iwe.onrender.com/api/v1/properties/property-id/photos'
    )
  })

  it('allows VITE_API_URL to override the deployed API URL', async () => {
    vi.stubEnv('DEV', false)
    vi.stubEnv('VITE_API_URL', 'https://custom-api.example.com/')

    const { apiUrl } = await import('./api')

    expect(apiUrl('/properties/property-id/photos')).toBe(
      'https://custom-api.example.com/api/v1/properties/property-id/photos'
    )
  })
})

describe('downloadCalendar', () => {
  it('downloads the authenticated calendar response with the requested filename', async () => {
    vi.stubEnv('DEV', false)
    vi.stubEnv('VITE_API_URL', '')
    const { downloadCalendar } = await import('./api')
    const click = vi.fn()
    const remove = vi.fn()
    const link = { href: '', download: '', click, remove }
    const appendChild = vi.fn()
    const createObjectURL = vi.fn(() => 'blob:calendar')
    const revokeObjectURL = vi.fn()
    const setTimeout = vi.fn((callback: () => void) => {
      callback()
      return 0
    })
    vi.stubGlobal('localStorage', { getItem: vi.fn(() => 'customer-token') })
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue(new Response('BEGIN:VCALENDAR', { status: 200 })))
    vi.stubGlobal('URL', { createObjectURL, revokeObjectURL })
    vi.stubGlobal('document', { createElement: vi.fn(() => link), body: { appendChild } })
    vi.stubGlobal('window', { setTimeout })

    await downloadCalendar('/marketplace/customer/appointments/calendar', 'propakeep-appointments.ics')

    expect(fetch).toHaveBeenCalledWith(
      'https://property-platform-0iwe.onrender.com/api/v1/marketplace/customer/appointments/calendar',
      { headers: { Authorization: 'Bearer customer-token' } }
    )
    expect(link.download).toBe('propakeep-appointments.ics')
    expect(appendChild).toHaveBeenCalledWith(link)
    expect(click).toHaveBeenCalledOnce()
    expect(remove).toHaveBeenCalledOnce()
    expect(setTimeout).toHaveBeenCalledOnce()
    expect(revokeObjectURL).toHaveBeenCalledWith('blob:calendar')
  })

  it('surfaces API errors instead of downloading an error response', async () => {
    vi.stubEnv('DEV', false)
    vi.stubEnv('VITE_API_URL', '')
    const { downloadCalendar } = await import('./api')
    vi.stubGlobal('localStorage', { getItem: vi.fn(() => null) })
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue(new Response(JSON.stringify({ error: 'Forbidden' }), {
      status: 403,
      headers: { 'Content-Type': 'application/json' },
    })))

    await expect(downloadCalendar('/marketplace/vendor_businesses/vendor-id/appointments/calendar', 'calendar.ics'))
      .rejects.toThrow('Forbidden')
  })
})
