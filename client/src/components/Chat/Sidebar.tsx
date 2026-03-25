import { useChatStore } from '@/store/chatStore'
import { useAuthStore } from '@/store/authStore'
import { useI18n }      from '@/i18n/useI18n'
import { formatDistanceToNow } from 'date-fns'
import { ru, enUS }     from 'date-fns/locale'
import { Search, Plus, LogOut, UserCircle } from 'lucide-react'
import { useNavigate }  from 'react-router-dom'
import LangSwitcher     from '@/components/Layout/LangSwitcher'
import clsx             from 'clsx'

interface Props { onNewChat: () => void }

function ChatAvatar({ chatId, chatType, chatName, members }: {
  chatId:   string
  chatType: string
  chatName: string
  members:  { id: string; avatarUrl?: string; displayName: string }[]
}) {
  const currentUserId = useAuthStore(s => s.user?.id)
  const other = chatType === 'Direct'
    ? members.find(m => m.id !== currentUserId)
    : null
  const avatarUrl = other?.avatarUrl
  const letter    = (chatName ?? '?')[0].toUpperCase()

  return (
    <div className="w-10 h-10 rounded-full bg-[#5865F2] flex-shrink-0 overflow-hidden flex items-center justify-center text-white font-semibold text-sm">
      {avatarUrl
        ? <img src={avatarUrl} alt={letter} className="w-full h-full object-cover" />
        : letter}
    </div>
  )
}

export default function Sidebar({ onNewChat }: Props) {
  const { chats, activeChatId, setActiveChat, isLoadingChats } = useChatStore()
  const { user, logout } = useAuthStore()
  const { t, lang }      = useI18n()
  const locale           = lang === 'ru' ? ru : enUS
  const navigate         = useNavigate()

  return (
    <aside className="w-72 bg-[#2b2d31] flex flex-col border-r border-black/20 flex-shrink-0">
      <div className="px-4 pt-4 pb-2">
        <div className="flex items-center justify-between mb-3">
          <h1 className="font-semibold text-white text-lg">{t.sidebar.messages}</h1>
          <div className="flex items-center gap-1">
            <LangSwitcher />
            <button onClick={onNewChat}
              className="w-8 h-8 flex items-center justify-center rounded-lg hover:bg-white/10 text-[#b5bac1] hover:text-white transition-colors"
              title={t.sidebar.newChat}>
              <Plus size={18} />
            </button>
          </div>
        </div>
        <div className="relative">
          <Search size={14} className="absolute left-2.5 top-1/2 -translate-y-1/2 text-[#87898c]" />
          <input placeholder={t.sidebar.findConversation}
            className="w-full bg-[#1e1f22] text-white text-sm rounded-lg pl-8 pr-3 py-2 outline-none placeholder-[#4e5058] focus:ring-1 focus:ring-[#5865F2]" />
        </div>
      </div>

      <div className="flex-1 overflow-y-auto scrollbar-thin px-2 py-1">
        {isLoadingChats ? (
          <div className="flex items-center justify-center py-12 text-[#87898c] text-sm">
            {t.chat.loading}
          </div>
        ) : chats.length === 0 ? (
          <div className="text-center py-12 text-[#87898c] text-sm">
            <p>{t.sidebar.noChats}</p>
            <button onClick={onNewChat} className="text-[#5865F2] hover:underline mt-1">
              {t.sidebar.startOne}
            </button>
          </div>
        ) : (
          chats.map(chat => (
            <button key={chat.id} onClick={() => setActiveChat(chat.id)}
              className={clsx(
                'w-full flex items-center gap-3 px-3 py-2.5 rounded-lg text-left transition-colors mb-0.5',
                activeChatId === chat.id
                  ? 'bg-[#404249] text-white'
                  : 'hover:bg-[#35373c] text-[#949ba4] hover:text-white'
              )}>
              <ChatAvatar
                chatId={chat.id}
                chatType={chat.type}
                chatName={chat.name ?? '?'}
                members={chat.members}
              />
              <div className="flex-1 min-w-0">
                <div className="flex items-center justify-between">
                  <span className="font-medium text-sm truncate text-white">
                    {chat.name ?? 'Unknown'}
                  </span>
                  {chat.lastMessage && (
                    <span className="text-xs text-[#87898c] ml-2 flex-shrink-0">
                      {formatDistanceToNow(new Date(chat.lastMessage.sentAt), { addSuffix: false, locale })}
                    </span>
                  )}
                </div>
                <p className="text-xs truncate mt-0.5 flex items-center gap-1">
                  {chat.lastMessage
                    ? chat.lastMessage.content.includes('![image]')
                      ? <><span>[img]</span><span className="truncate">Photo</span></>
                      : chat.lastMessage.content
                    : t.sidebar.noMessages}
                </p>
              </div>
              {chat.unreadCount > 0 && (
                <span className="w-5 h-5 rounded-full bg-[#5865F2] text-white text-xs flex items-center justify-center flex-shrink-0 font-medium">
                  {chat.unreadCount > 9 ? '9+' : chat.unreadCount}
                </span>
              )}
            </button>
          ))
        )}
      </div>

      <div className="px-3 py-3 bg-[#232428] flex items-center gap-2 border-t border-black/20">
        <div className="w-8 h-8 rounded-full bg-[#5865F2] flex-shrink-0 overflow-hidden flex items-center justify-center text-white text-sm font-semibold uppercase">
          {user?.avatarUrl
            ? <img src={user.avatarUrl} alt="avatar" className="w-full h-full object-cover" />
            : (user?.displayName?.[0] ?? user?.username?.[0] ?? '?')}
        </div>
        <div className="flex-1 min-w-0">
          <p className="text-white text-sm font-medium truncate">{user?.displayName}</p>
          <p className="text-[#87898c] text-xs truncate">@{user?.username}</p>
        </div>
        <button onClick={() => navigate('/profile')}
          title={lang === 'ru' ? 'Profile' : 'Profile'}
          className="w-8 h-8 flex items-center justify-center rounded-lg hover:bg-white/10 text-[#87898c] hover:text-white transition-colors">
          <UserCircle size={16} />
        </button>
        <button onClick={logout} title={t.sidebar.logout}
          className="w-8 h-8 flex items-center justify-center rounded-lg hover:bg-white/10 text-[#87898c] hover:text-white transition-colors">
          <LogOut size={16} />
        </button>
      </div>
    </aside>
  )
}
