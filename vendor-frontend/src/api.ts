type ApiErrorBody = { error?: string; errors?: string[] }

const API_BASE_URL = (import.meta.env.VITE_API_URL || (import.meta.env.DEV ? '' : 'https://property-platform-0iwe.onrender.com')).replace(/\\/+$/, '')

export function apiUrl(path: string): string {
  return `${API_BASE_URL}/api/v1${path}`
}

function authorizationHeaders(): HeadersInit {
  const token = localStorage.getItem('vendor_access_token')
  return token ? { Authorization: `Bearer ${token}` } : {}
}

async function responseError(response: Response): Promise<string> {
  const body: ApiErrorBody = await response.json().catch(() => ({}))
  return body.error || body.errors?.join(', ') || 'Request failed'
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
