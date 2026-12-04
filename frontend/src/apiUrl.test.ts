import { describe, expect, it } from 'vitest'
import { buildApiUrl, DEFAULT_PRODUCTION_API_URL } from './apiUrl'

describe('buildApiUrl', () => {
  it('uses the configured API origin and appends the Rails API path', () => {
    expect(buildApiUrl('/login', 'https://api.example.com')).toBe(
      'https://api.example.com/api/v1/login',
    )
  })

  it('uses the existing Render API origin when production configuration is missing', () => {
    expect(buildApiUrl('/login')).toBe(
      `${DEFAULT_PRODUCTION_API_URL}/api/v1/login`,
    )
  })

  it('returns a relative API path in development so Vite can proxy it', () => {
    expect(buildApiUrl('/login', undefined, true)).toBe('/api/v1/login')
  })

  it('normalizes paths without a leading slash', () => {
    expect(buildApiUrl('login', 'https://api.example.com/')).toBe(
      'https://api.example.com/api/v1/login',
    )
  })

  it('does not duplicate /api/v1 when it is already present in configuration', () => {
    expect(buildApiUrl('/login', 'https://api.example.com/api/v1/')).toBe(
      'https://api.example.com/api/v1/login',
    )
  })
})
