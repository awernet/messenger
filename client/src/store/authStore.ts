import { create } from 'zustand'
import { persist } from 'zustand/middleware'
import type { User } from '@/types'
import { authApi } from '@/services/api'
import { hubService } from '@/services/hub'

interface AuthState {
  user:         User | null
  accessToken:  string | null
  refreshToken: string | null
  isLoading:    boolean
  error:        string | null

  login:    (email: string, password: string) => Promise<boolean>
  register: (email: string, password: string, username: string, displayName: string) => Promise<boolean>
  logout:   () => Promise<void>
  setUser:  (user: User) => void
  clearError: () => void
}

export const useAuthStore = create<AuthState>()(
  persist(
    (set, get) => ({
      user:         null,
      accessToken:  null,
      refreshToken: null,
      isLoading:    false,
      error:        null,

      login: async (email, password) => {
        set({ isLoading: true, error: null })
        try {
          const { data } = await authApi.login(email, password)
          if (!data.success || !data.data) {
            set({ error: data.error ?? 'Login failed', isLoading: false })
            return false
          }
          const { accessToken, refreshToken, user } = data.data
          localStorage.setItem('access_token',  accessToken)
          localStorage.setItem('refresh_token', refreshToken)
          set({ user, accessToken, refreshToken, isLoading: false })
          // Connect SignalR in background - don't block login
          hubService.connect(accessToken).catch(() => {})
          return true
        } catch (e: any) {
          const msg = e.response?.data?.error ?? e.response?.data?.Error ?? null
          set({ error: msg || (e.response ? 'Invalid email or password' : 'Server unavailable, try again'), isLoading: false })
          return false
        }
      },

      register: async (email, password, username, displayName) => {
        set({ isLoading: true, error: null })
        try {
          const { data } = await authApi.register(email, password, username, displayName)
          if (!data.success || !data.data) {
            set({ error: data.error ?? 'Registration failed', isLoading: false })
            return false
          }
          const { accessToken, refreshToken, user } = data.data
          localStorage.setItem('access_token',  accessToken)
          localStorage.setItem('refresh_token', refreshToken)
          set({ user, accessToken, refreshToken, isLoading: false })
          hubService.connect(accessToken).catch(() => {})
          return true
        } catch (e: any) {
          const msg = e.response?.data?.error ?? e.response?.data?.Error ?? null
          set({ error: msg || (e.response ? 'Registration failed' : 'Server unavailable, try again'), isLoading: false })
          return false
        }
      },

      logout: async () => {
        const { refreshToken } = get()
        await hubService.disconnect()
        if (refreshToken) {
          try { await authApi.logout(refreshToken) } catch { /* ignore */ }
        }
        localStorage.removeItem('access_token')
        localStorage.removeItem('refresh_token')
        set({ user: null, accessToken: null, refreshToken: null, error: null })
      },

      setUser:     (user) => set({ user }),
      clearError:  ()     => set({ error: null }),
    }),
    {
      name: 'auth',
      partialize: s => ({ user: s.user, accessToken: s.accessToken, refreshToken: s.refreshToken })
    }
  )
)
