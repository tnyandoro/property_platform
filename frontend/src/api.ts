type ApiErrorBody = { error?: string; errors?: string[] }

// Use the local Rails API during development and Render in production.
// VITE_API_URL can override either default.
const DEFAULT_API_URL = import.meta.env.DEV
  ? 'http://localhost:3000'
  : 'https://property-platform-0iwe.onrender.com'
const API_BASE_URL = (import.meta.env.VITE_API_URL || DEFAULT_API_URL).replace(new RegExp('/+

export function apiUrl(path: string): string {
  return `${API_BASE_URL}/api/v1${path}`
}

export async function responseError(response: Response): Promise<string> {
  const body: ApiErrorBody = await response.json().catch(() => ({}))
  return body.error || body.errors?.join(', ') || 'Request failed'
}

function authorizationHeaders(): HeadersInit {
  const token = localStorage.getItem('property_platform_token')
  return token ? { Authorization: `Bearer ${token}` } : {}
}

export async function downloadCalendar(path: string, filename: string): Promise<void> {
  const response = await fetch(apiUrl(path), { headers: authorizationHeaders() })
  if (!response.ok) throw new Error(await responseError(response))

  const blob = await response.blob()
  const url = URL.createObjectURL(blob)
  const link = document.createElement('a')
  link.href = url
  link.download = filename
  document.body.appendChild(link)
  link.click()
  link.remove()
  window.setTimeout(() => URL.revokeObjectURL(url), 1000)
}

export async function api<T>(path: string, options: RequestInit = {}): Promise<T> {
  const isFormData = options.body instanceof FormData
  const response = await fetch(apiUrl(path), {
    ...options,
    headers: {
      ...(!isFormData ? { 'Content-Type': 'application/json' } : {}),
      ...authorizationHeaders(),
      ...options.headers,
    },
  })

  if (!response.ok) throw new Error(await responseError(response))
  return response.status === 204 ? (undefined as T) : response.json()
}
), '')

export function apiUrl(path: string): string {
  return `${API_BASE_URL}/api/v1${path}`
}

export async function responseError(response: Response): Promise<string> {
  const body: ApiErrorBody = await response.json().catch(() => ({}))
  return body.error || body.errors?.join(', ') || 'Request failed'
}

function authorizationHeaders(): HeadersInit {
  const token = localStorage.getItem('property_platform_token')
  return token ? { Authorization: `Bearer ${token}` } : {}
}

export async function downloadCalendar(path: string, filename: string): Promise<void> {
  const response = await fetch(apiUrl(path), { headers: authorizationHeaders() })
  if (!response.ok) throw new Error(await responseError(response))

  const blob = await response.blob()
  const url = URL.createObjectURL(blob)
  const link = document.createElement('a')
  link.href = url
  link.download = filename
  document.body.appendChild(link)
  link.click()
  link.remove()
  window.setTimeout(() => URL.revokeObjectURL(url), 1000)
}

export async function api<T>(path: string, options: RequestInit = {}): Promise<T> {
  const isFormData = options.body instanceof FormData
  const response = await fetch(apiUrl(path), {
    ...options,
    headers: {
      ...(!isFormData ? { 'Content-Type': 'application/json' } : {}),
      ...authorizationHeaders(),
      ...options.headers,
    },
  })

  if (!response.ok) throw new Error(await responseError(response))
  return response.status === 204 ? (undefined as T) : response.json()
}
