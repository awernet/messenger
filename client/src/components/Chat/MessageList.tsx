import { useEffect, useRef, useState } from 'react'
import { useChatStore } from '@/store/chatStore'
import { useAuthStore } from '@/store/authStore'
import { useI18n }      from '@/i18n/useI18n'
import { format, isToday, isYesterday } from 'date-fns'
import { ru, enUS } from 'date-fns/locale'
import clsx from 'clsx'
import type { Message } from '@/types'
import ImageLightbox from './ImageLightbox'

interface Props { chatId: string }

interface LightboxState {
  url:     string
  caption: string
  sender:  string
  time:    string
}

// Extract image URL and text from message content
function parseContent(content: string): { text: string; imageUrl: string | null } {
  const imgRegex = /!\[image\]\((https?:\/\/[^\)]+)\)/
  const match    = imgRegex.exec(content)
  if (!match) return { text: content, imageUrl: null }
  const text = content.replace(match[0], '').trim()
  return { text, imageUrl: match[1] }
}

function MessageContent({
  content,
  onImageClick
}: {
  content: string
  onImageClick: (url: string) => void
}) {
  const { text, imageUrl } = parseContent(content)

  return (
    <div>
      {text && <p className="break-words whitespace-pre-wrap">{text}</p>}
      {imageUrl && (
        <div className={text ? 'mt-2' : ''}>
          <img
            src={imageUrl}
            alt="image"
            className="max-w-xs max-h-64 rounded-lg object-cover border border-white/10 cursor-zoom-in hover:opacity-90 transition-opacity"
            onClick={() => onImageClick(imageUrl)}
            onError={e => { (e.target as HTMLImageElement).style.display = 'none' }}
          />
        </div>
      )}
    </div>
  )
}

function groupByDate(messages: Message[], todayLabel: string, yesterdayLabel: string, lang: string) {
  const locale = lang === 'ru' ? ru : enUS
  const groups: { label: string; messages: Message[] }[] = []
  let currentDate = ''
  for (const msg of messages) {
    const d     = new Date(msg.sentAt)
    const label = isToday(d)
      ? todayLabel
      : isYesterday(d)
        ? yesterdayLabel
        : format(d, 'MMMM d, yyyy', { locale })
    if (label !== currentDate) { groups.push({ label, messages: [] }); currentDate = label }
    groups[groups.length - 1].messages.push(msg)
  }
  return groups
}

export default function MessageList({ chatId }: Props) {
  const { messages, loadMessages, isLoadingMsgs } = useChatStore()
  const { user }    = useAuthStore()
  const { t, lang } = useI18n()
  const bottomRef   = useRef<HTMLDivElement>(null)
  const msgs        = messages[chatId] ?? []
  const groups      = groupByDate(msgs, t.chat.today, t.chat.yesterday, lang)

  const [lightbox, setLightbox] = useState<LightboxState | null>(null)

  useEffect(() => {
    bottomRef.current?.scrollIntoView({ behavior: 'smooth' })
  }, [msgs.length])

  const openLightbox = (url: string, msg: Message) => {
    const { text } = parseContent(msg.content)
    setLightbox({
      url,
      caption: text,
      sender:  msg.senderUsername,
      time:    format(new Date(msg.sentAt), 'HH:mm'),
    })
  }

  return (
    <>
      {lightbox && (
        <ImageLightbox
          url={lightbox.url}
          caption={lightbox.caption}
          sender={lightbox.sender}
          time={lightbox.time}
          onClose={() => setLightbox(null)}
        />
      )}

      <div className="flex-1 overflow-y-auto scrollbar-thin px-4 py-4 flex flex-col">
        {msgs.length >= 50 && (
          <button
            onClick={() => loadMessages(chatId, msgs[0]?.sentAt)}
            disabled={isLoadingMsgs}
            className="self-center text-xs text-[#5865F2] hover:underline mb-4 disabled:opacity-50"
          >
            {isLoadingMsgs ? t.chat.loading : t.chat.loadOlder}
          </button>
        )}

        {msgs.length === 0 && !isLoadingMsgs && (
          <div className="flex-1 flex items-center justify-center text-[#87898c] text-sm">
            {t.chat.noMessages}
          </div>
        )}

        {groups.map(group => (
          <div key={group.label}>
            <div className="flex items-center gap-3 my-4">
              <div className="flex-1 h-px bg-white/10" />
              <span className="text-xs text-[#87898c] font-medium">{group.label}</span>
              <div className="flex-1 h-px bg-white/10" />
            </div>

            {group.messages.map((msg, i) => {
              const isMine  = msg.senderId === user?.id
              const prev    = group.messages[i - 1]
              const grouped = prev?.senderId === msg.senderId &&
                (new Date(msg.sentAt).getTime() - new Date(prev.sentAt).getTime()) < 5 * 60 * 1000

              return (
                <div
                  key={msg.id}
                  className={clsx(
                    'flex gap-2.5',
                    isMine ? 'justify-end' : 'justify-start',
                    grouped ? 'mt-0.5' : 'mt-3'
                  )}
                >
                  {!isMine && (
                    <div className={clsx(
                      'w-8 h-8 rounded-full bg-[#5865F2] flex-shrink-0 flex items-center justify-center text-white text-xs font-semibold uppercase mt-0.5',
                      grouped && 'invisible'
                    )}>
                      {msg.senderUsername[0]}
                    </div>
                  )}

                  <div className={clsx('max-w-[65%] flex flex-col', isMine ? 'items-end' : 'items-start')}>

                    <div className={clsx(
                      'px-3 py-2 rounded-2xl text-sm leading-relaxed',
                      isMine
                        ? 'bg-[#5865F2] text-white rounded-tr-sm'
                        : 'bg-[#2b2d31] text-[#dcddde] rounded-tl-sm'
                    )}>
                      <MessageContent
                        content={msg.content}
                        onImageClick={url => openLightbox(url, msg)}
                      />
                    </div>

                    <span className="text-[11px] text-[#4e5058] mt-0.5 px-1">
                      {format(new Date(msg.sentAt), 'HH:mm')}
                      {isMine && (
                        <span className="ml-1">{msg.isRead ? t.chat.read : t.chat.sent}</span>
                      )}
                    </span>
                  </div>
                </div>
              )
            })}
          </div>
        ))}

        <div ref={bottomRef} />
      </div>
    </>
  )
}
