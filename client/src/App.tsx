import { BrowserRouter, Routes, Route, Navigate } from 'react-router-dom'
import { useEffect, useRef } from 'react'
import { useAuthStore }        from '@/store/authStore'
import { useChatStore }        from '@/store/chatStore'
import { hubService }          from '@/services/hub'
import { notificationService } from '@/services/notifications'
import LoginPage    from '@/pages/LoginPage'
import RegisterPage from '@/pages/RegisterPage'
import ChatPage     from '@/pages/ChatPage'
import VerifyEmail  from '@/pages/VerifyEmailPage'
import ProfilePage  from '@/pages/ProfilePage'

function PrivateRoute({ children }: { children: React.ReactNode }) {
  const user = useAuthStore(s => s.user)
  return user ? <>{children}</> : <Navigate to="/login" replace />
}

export default function App() {
  const { user, accessToken, logout, setUser }       = useAuthStore()
  const { loadChats, receiveMessage, setTyping, updateMemberOnline } = useChatStore()
  const initializedRef = useRef(false)
  const tokenRef       = useRef('')

  useEffect(() => {
    if (!user || !accessToken) {
      hubService.disconnect()
      initializedRef.current = false
      tokenRef.current = ''
      return
    }

    if (initializedRef.current && tokenRef.current === accessToken) return

    initializedRef.current = true
    tokenRef.current = accessToken

    const init = async () => {
      try {
        hubService.clearHandlers()
        await hubService.connect(accessToken)
        await loadChats()

        // Mark current user as online in store
        setUser({ ...user, isOnline: true })

        hubService.onMessage(msg => {
          receiveMessage(msg)
          if (msg.senderId !== user.id) {
            const preview = msg.content.includes('![image]') ? 'Photo' : msg.content
            notificationService.notify('@' + msg.senderUsername, preview)
          }
        })

        // Update member online status in chats
        hubService.onUserOnline(userId => {
          updateMemberOnline(userId, true)
        })
        hubService.onUserOffline(userId => {
          updateMemberOnline(userId, false)
        })

        hubService.onTyping((userId, chatId) => setTyping(chatId, userId, true))

      } catch (err: any) {
        initializedRef.current = false
        tokenRef.current = ''
        const msg = err?.message ?? ''
        if (msg.includes('401') || msg.includes('Unauthorized')) {
          await logout()
        }
      }
    }

    init()

    const onFocus = () => notificationService.clearUnread()
    window.addEventListener('focus', onFocus)

    const onVisible = async () => {
      if (!document.hidden && !hubService.isConnected && accessToken) {
        initializedRef.current = false
        tokenRef.current = ''
        init()
      }
    }
    document.addEventListener('visibilitychange', onVisible)

    return () => {
      window.removeEventListener('focus', onFocus)
      document.removeEventListener('visibilitychange', onVisible)
    }
  }, [user?.id, accessToken])

  return (
    <BrowserRouter>
      <Routes>
        <Route path="/login"        element={<LoginPage />} />
        <Route path="/register"     element={<RegisterPage />} />
        <Route path="/verify-email" element={<VerifyEmail />} />
        <Route path="/profile"      element={<PrivateRoute><ProfilePage /></PrivateRoute>} />
        <Route path="/*"            element={<PrivateRoute><ChatPage /></PrivateRoute>} />
      </Routes>
    </BrowserRouter>
  )
}
