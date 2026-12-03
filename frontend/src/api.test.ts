import { afterEach, describe, expect, it, vi } from 'vitest'

describe('apiUrl', () => {
  afterEach(() => {
    vi.unstubAllEnvs()
    vi.resetModules()
  })

  it('uses the deployed API URL when VITE_API_URL is missing in production', async () => {
    vi.stubEnv('PROD', true)
    vi.stubEnv('VITE_API_URL', '')

    const { apiUrl } = await import('./api')

    expect(apiUrl('/properties/property-id/photos')).toBe(
      'https://property-platform-0iwe.onrender.com/api/v1/properties/property-id/photos'
    )
  })

  it('allows VITE_API_URL to override the deployed API URL', async () => {
    vi.stubEnv('PROD', true)
    vi.stubEnv('VITE_API_URL', 'https://custom-api.example.com/')

    const { apiUrl } = await import('./api')

    expect(apiUrl('/properties/property-id/photos')).toBe(
      'https://custom-api.example.com/api/v1/properties/property-id/photos'
    )
  })
})
