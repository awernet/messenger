import { useState } from 'react'
import Sidebar    from '@/components/Chat/Sidebar'
import ChatWindow from '@/components/Chat/ChatWindow'
import UserSearch from '@/components/User/UserSearch'
import { useChatStore } from '@/store/chatStore'

export default function ChatPage() {
  const [showSearch, setShowSearch] = useState(false)
  const { activeChatId } = useChatStore()

  return (
    <div className="flex h-screen overflow-hidden bg-[#313338]">
      {/* Sidebar - hidden on mobile when chat is open */}
      <div className={`
        flex-shrink-0
        ${activeChatId ? 'hidden md:flex' : 'flex'}
        w-full md:w-72
      `}>
        <Sidebar onNewChat={() => setShowSearch(true)} />
      </div>

      {/* Chat window - hidden on mobile when no chat selected */}
      <main className={`
        flex-1 flex flex-col min-w-0
        ${!activeChatId ? 'hidden md:flex' : 'flex'}
      `}>
        <ChatWindow />
      </main>

      {showSearch && (
        <UserSearch onClose={() => setShowSearch(false)} />
      )}
    </div>
  )
}
