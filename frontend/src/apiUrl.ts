export const DEFAULT_PRODUCTION_API_URL = 'https://property-platform-0iwe.onrender.com'

/**
 * Build a versioned Rails API URL from an API origin.
 *
 * VITE_API_URL is intentionally an origin, but accepting an origin that already
 * ends in /api/v1 keeps configuration mistakes from duplicating the path.
 */
export function buildApiUrl(
  path: string,
  configuredApiUrl?: string,
  isDevelopment = false,
): string {
  const configuredOrigin = configuredApiUrl?.trim()
  const apiOrigin = configuredOrigin || (isDevelopment ? '' : DEFAULT_PRODUCTION_API_URL)
  const normalizedOrigin = apiOrigin.replace(/\/+$/, '').replace(/\/api\/v1$/i, '')
  const normalizedPath = path.startsWith('/') ? path : `/${path}`

  return `${normalizedOrigin}/api/v1${normalizedPath}`
}
