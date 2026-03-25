import axios from 'axios'
import type { AuthResponse, Chat, Message, User, ApiResponse, PagedResult } from '@/types'

const api = axios.create({ baseURL: '/api' })

// Inject access token on every request
api.interceptors.request.use(cfg => {
  const token = localStorage.getItem('access_token')
  if (token) cfg.headers.Authorization = `Bearer ${token}`
  return cfg
})

// Auto-refresh on 401
api.interceptors.response.use(
  r => r,
  async err => {
    const original = err.config
    if (err.response?.status === 401 && !original._retry) {
      original._retry = true
      try {
        const refresh = localStorage.getItem('refresh_token')
        const { data } = await axios.post<ApiResponse<AuthResponse>>(
          '/api/auth/refresh', { refreshToken: refresh })
        if (data.data) {
          localStorage.setItem('access_token',  data.data.accessToken)
          localStorage.setItem('refresh_token', data.data.refreshToken)
          original.headers.Authorization = `Bearer ${data.data.accessToken}`
          return api(original)
        }
      } catch {
        localStorage.clear()
        window.location.href = '/login'
      }
    }
    return Promise.reject(err)
  }
)

// ── Auth ──────────────────────────────────────────────────
export const authApi = {
  register: (email: string, password: string, username: string, displayName: string) =>
    api.post<ApiResponse<AuthResponse>>('/auth/register', { email, password, username, displayName }),

  login: (email: string, password: string) =>
    api.post<ApiResponse<AuthResponse>>('/auth/login', { email, password }),

  logout: (refreshToken: string) =>
    api.post('/auth/logout', { refreshToken }),

  verifyEmail: (token: string) =>
    api.get<ApiResponse>(`/auth/verify-email?token=${token}`),

  resendVerification: (email: string) =>
    api.post('/auth/resend-verification', { email }),
}

// ── Users ─────────────────────────────────────────────────
export const usersApi = {
  me: () =>
    api.get<ApiResponse<User>>('/users/me'),

  getById: (id: string) =>
    api.get<ApiResponse<User>>(`/users/${id}`),

  getByUsername: (username: string) =>
    api.get<ApiResponse<User>>(`/users/@${username.replace('@', '')}`),

  search: (q: string, page = 1) =>
    api.get<ApiResponse<PagedResult<User>>>(`/users/search?q=${encodeURIComponent(q)}&page=${page}`),

  updateProfile: (displayName: string, avatarUrl?: string) =>
    api.put<ApiResponse<User>>('/users/me', { displayName, avatarUrl }),
}

// ── Chats ─────────────────────────────────────────────────
export const chatsApi = {
  getAll: () =>
    api.get<ApiResponse<Chat[]>>('/chats'),

  createDirect: (targetUserId: string) =>
    api.post<ApiResponse<Chat>>('/chats/direct', { targetUserId }),

  getMessages: (chatId: string, limit = 50, before?: string) =>
    api.get<ApiResponse<Message[]>>(
      `/chats/${chatId}/messages?limit=${limit}${before ? `&before=${before}` : ''}`),

  markRead: (chatId: string, messageId: string) =>
    api.post(`/chats/${chatId}/messages/${messageId}/read`),
}

// ── Chats extra ──────────────────────────────────────────
export const chatActionsApi = {
  clearHistory: (chatId: string) =>
    api.delete(`/chats/${chatId}/messages`),

  deleteChat: (chatId: string) =>
    api.delete(`/chats/${chatId}`),
}

export default api
