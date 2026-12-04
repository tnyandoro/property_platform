import { buildApiUrl } from './apiUrl'

type ApiErrorBody = { error?: string; errors?: string[] }

// VITE_API_URL is the API origin (for example, https://api.example.com).
// In development, an empty origin lets Vite proxy /api/v1 to localhost:3000.
// Production has a safe Render fallback so a missing Vercel variable cannot
// silently send API requests to the frontend domain.
export function apiUrl(path: string): string {
  return buildApiUrl(path, import.meta.env.VITE_API_URL, import.meta.env.DEV)
}

export async function responseError(response: Response): Promise<string> {
  const body: ApiErrorBody = await response.json().catch(() => ({}))
  return body.error || body.errors?.join(', ') || 'Request failed'
}

export async function api<T>(path: string, options: RequestInit = {}): Promise<T> {
  const token = localStorage.getItem('property_platform_token')
  const isFormData = options.body instanceof FormData
  const response = await fetch(apiUrl(path), {
    ...options,
    headers: {
      ...(!isFormData ? { 'Content-Type': 'application/json' } : {}),
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
      ...options.headers,
    },
  })

  if (!response.ok) throw new Error(await responseError(response))
  return response.status === 204 ? (undefined as T) : response.json()
}

export async function downloadFile(path: string, filename: string): Promise<void> {
  const token = localStorage.getItem('property_platform_token')
  const response = await fetch(apiUrl(path), {
    headers: token ? { Authorization: `Bearer ${token}` } : {},
  })

  if (!response.ok) throw new Error(await responseError(response))

  const objectUrl = URL.createObjectURL(await response.blob())
  const anchor = document.createElement('a')
  anchor.href = objectUrl
  anchor.download = filename
  document.body.appendChild(anchor)
  anchor.click()
  anchor.remove()
  URL.revokeObjectURL(objectUrl)
}
