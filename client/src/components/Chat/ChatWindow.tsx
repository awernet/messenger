import { useChatStore }  from '@/store/chatStore'
import { useAuthStore }  from '@/store/authStore'
import { useI18n }       from '@/i18n/useI18n'
import MessageList       from './MessageList'
import MessageInput      from './MessageInput'
import ChatMenu          from './ChatMenu'
import { MessageSquare, ArrowLeft } from 'lucide-react'
import { formatDistanceToNow, differenceInMinutes, differenceInHours, differenceInDays } from 'date-fns'
import { ru, enUS } from 'date-fns/locale'

function LastSeen({ date, lang }: { date: string; lang: string }) {
  const locale = lang === 'ru' ? ru : enUS
  const d      = new Date(date)
  const now    = new Date()
  const mins   = differenceInMinutes(now, d)
  const hours  = differenceInHours(now, d)
  const days   = differenceInDays(now, d)

  const ago = formatDistanceToNow(d, { addSuffix: true, locale })

  let label: string
  if (mins < 1)        label = lang === 'ru' ? 'seychas' : 'just now'
  else if (mins < 60)  label = lang === 'ru' ? mins + ' min. nazad' : mins + 'm ago'
  else if (hours < 24) label = lang === 'ru' ? hours + ' ch. nazad' : hours + 'h ago'
  else                 label = ago

  const prefix = lang === 'ru' ? 'Byl(a) ' : 'Last seen '
  return <span>{prefix + label}</span>
}

export default function ChatWindow() {
  const { activeChatId, chats, clearHistory, deleteChat } = useChatStore()
  const { user: me } = useAuthStore()
  const { t, lang }  = useI18n()
  const activeChat   = chats.find(c => c.id === activeChatId)

  if (!activeChatId) {
    return (
      <div className="flex-1 flex flex-col items-center justify-center text-[#87898c] gap-4">
        <div className="w-20 h-20 rounded-full bg-[#2b2d31] flex items-center justify-center">
          <MessageSquare size={36} className="text-[#5865F2]" />
        </div>
        <div className="text-center">
          <p className="text-white text-lg font-medium mb-1">{t.chat.noChatSelected}</p>
          <p className="text-sm">{t.chat.noChatSubtitle}</p>
        </div>
      </div>
    )
  }

  // For direct chats get the other member
  const otherMember = activeChat?.type === 'Direct'
    ? activeChat.members.find(m => m.id !== me?.id)
    : null

  const isOnline    = otherMember?.isOnline ?? false
  const lastSeenAt  = (otherMember as any)?.lastSeenAt as string | undefined

  return (
    <div className="flex flex-col h-full">
      <header className="px-4 py-3 bg-[#313338] border-b border-black/20 flex items-center gap-3 flex-shrink-0">
        {/* Back button - mobile only */}
        <button
          onClick={() => useChatStore.getState().setActiveChat(null)}
          className="md:hidden w-8 h-8 flex items-center justify-center rounded-lg hover:bg-white/10 text-[#87898c] hover:text-white transition-colors flex-shrink-0">
          <ArrowLeft size={18} />
        </button>

        {/* Avatar */}
        <div className="w-8 h-8 rounded-full bg-[#5865F2] flex-shrink-0 overflow-hidden flex items-center justify-center text-white text-sm font-semibold uppercase relative">
          {otherMember?.avatarUrl
            ? <img src={otherMember.avatarUrl} alt="" className="w-full h-full object-cover" />
            : (activeChat?.name ?? '?')[0]}
          {/* Online dot */}
          {isOnline && (
            <span className="absolute bottom-0 right-0 w-2.5 h-2.5 bg-green-500 rounded-full border-2 border-[#313338]" />
          )}
        </div>

        <div className="flex-1 min-w-0">
          <p className="font-semibold text-white text-sm truncate">{activeChat?.name ?? 'Chat'}</p>
          {activeChat?.type === 'Direct' && (
            <p className="text-xs text-[#87898c]">
              {isOnline
                ? <span className="text-green-400">{t.sidebar.online}</span>
                : lastSeenAt
                  ? <LastSeen date={lastSeenAt} lang={lang} />
                  : t.sidebar.offline}
            </p>
          )}
        </div>

        <ChatMenu
          chatId={activeChatId}
          onClearHistory={() => clearHistory(activeChatId)}
          onDeleteChat={()   => deleteChat(activeChatId)}
        />
      </header>

      <MessageList chatId={activeChatId} />
      <MessageInput chatId={activeChatId} />
    </div>
  )
}
