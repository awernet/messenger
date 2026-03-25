import { useState, useRef, useCallback } from 'react'
import { useChatStore } from '@/store/chatStore'
import { useI18n }      from '@/i18n/useI18n'
import { hubService }   from '@/services/hub'
import { uploadImage }  from '@/services/upload'
import EmojiPicker      from './EmojiPicker'
import { Send, Smile, Image, X } from 'lucide-react'

interface Props { chatId: string }

export default function MessageInput({ chatId }: Props) {
  const [text, setText]             = useState('')
  const [sending, setSending]       = useState(false)
  const [showEmoji, setShowEmoji]   = useState(false)
  const [imagePreview, setPreview]  = useState<{ url: string; file: File } | null>(null)
  const [uploading, setUploading]   = useState(false)
  const { t } = useI18n()
  const typingTimerRef              = useRef<ReturnType<typeof setTimeout> | null>(null)
  const isTypingRef                 = useRef(false)
  const fileInputRef                = useRef<HTMLInputElement>(null)
  const textareaRef                 = useRef<HTMLTextAreaElement>(null)
  const { sendMessage, typingUsers } = useChatStore()

  const stopTyping = useCallback(async () => {
    if (isTypingRef.current) {
      isTypingRef.current = false
      await hubService.stopTyping(chatId)
    }
  }, [chatId])

  const handleChange = async (e: React.ChangeEvent<HTMLTextAreaElement>) => {
    setText(e.target.value)
    if (!isTypingRef.current) { isTypingRef.current = true; await hubService.startTyping(chatId) }
    if (typingTimerRef.current) clearTimeout(typingTimerRef.current)
    typingTimerRef.current = setTimeout(stopTyping, 2000)
  }

  const handleKeyDown = (e: React.KeyboardEvent<HTMLTextAreaElement>) => {
    if (e.key === 'Enter' && !e.shiftKey) { e.preventDefault(); handleSend() }
  }

  const insertEmoji = (emoji: string) => {
    const ta = textareaRef.current
    if (!ta) { setText(prev => prev + emoji); return }
    const start = ta.selectionStart
    const end   = ta.selectionEnd
    setText(text.slice(0, start) + emoji + text.slice(end))
    setTimeout(() => {
      ta.focus()
      ta.setSelectionRange(start + emoji.length, start + emoji.length)
    }, 0)
  }

  const handleImageSelect = (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0]
    if (!file) return
    setPreview({ url: URL.createObjectURL(file), file })
    e.target.value = ''
  }

  const handlePaste = (e: React.ClipboardEvent) => {
    const item = Array.from(e.clipboardData.items).find(i => i.type.startsWith('image/'))
    if (!item) return
    const file = item.getAsFile()
    if (!file) return
    e.preventDefault()
    setPreview({ url: URL.createObjectURL(file), file })
  }

  const handleDrop = (e: React.DragEvent) => {
    e.preventDefault()
    const file = e.dataTransfer.files[0]
    if (!file || !file.type.startsWith('image/')) return
    setPreview({ url: URL.createObjectURL(file), file })
  }

  const handleSend = async () => {
    const content = text.trim()
    if ((!content && !imagePreview) || sending) return
    setSending(true)
    await stopTyping()
    try {
      if (imagePreview) {
        setUploading(true)
        const { url } = await uploadImage(imagePreview.file)
        setUploading(false)
        const msgContent = content ? content + '\n![image](' + url + ')' : '![image](' + url + ')'
        await sendMessage(chatId, msgContent)
        URL.revokeObjectURL(imagePreview.url)
        setPreview(null)
      } else {
        await sendMessage(chatId, content)
      }
      setText('')
    } finally {
      setSending(false)
      setUploading(false)
    }
  }

  const typing = typingUsers[chatId] ?? []

  return (
    <div className="px-4 pb-4 flex-shrink-0 relative"
      onDragOver={e => e.preventDefault()} onDrop={handleDrop}>

      {showEmoji && (
        <EmojiPicker onSelect={insertEmoji} onClose={() => setShowEmoji(false)} />
      )}

      {typing.length > 0 && (
        <p className="text-xs text-[#87898c] mb-1 px-1">
          {typing.length === 1 ? t.chat.typing : typing.length + ' ' + t.chat.typingMultiple}
        </p>
      )}

      {imagePreview && (
        <div className="mb-2 relative inline-block">
          <img src={imagePreview.url} alt="preview"
            className="max-h-32 max-w-xs rounded-lg border border-white/20 object-cover" />
          <button onClick={() => { URL.revokeObjectURL(imagePreview.url); setPreview(null) }}
            className="absolute -top-2 -right-2 w-5 h-5 bg-red-500 rounded-full flex items-center justify-center text-white hover:bg-red-600">
            <X size={10} />
          </button>
          {uploading && (
            <div className="absolute inset-0 bg-black/50 rounded-lg flex items-center justify-center">
              <div className="w-5 h-5 border-2 border-white border-t-transparent rounded-full animate-spin" />
            </div>
          )}
        </div>
      )}

      <div className="flex items-end gap-2 bg-[#383a40] rounded-xl px-3 py-2">
        <button onClick={() => setShowEmoji(v => !v)}
          className={'w-8 h-8 flex items-center justify-center rounded-lg transition-colors flex-shrink-0 ' + (showEmoji ? 'text-[#5865F2]' : 'text-[#87898c] hover:text-white')}>
          <Smile size={18} />
        </button>

        <button onClick={() => fileInputRef.current?.click()}
          className="w-8 h-8 flex items-center justify-center rounded-lg text-[#87898c] hover:text-white transition-colors flex-shrink-0">
          <Image size={18} />
        </button>
        <input ref={fileInputRef} type="file" accept="image/*" className="hidden" onChange={handleImageSelect} />

        <textarea ref={textareaRef} value={text}
          onChange={handleChange} onKeyDown={handleKeyDown} onPaste={handlePaste}
          placeholder={t.chat.messagePlaceholder} rows={1}
          className="flex-1 bg-transparent text-white text-sm resize-none outline-none placeholder-[#87898c] max-h-40 overflow-y-auto scrollbar-thin leading-6 py-1"
          style={{ height: 'auto', minHeight: '28px' }}
          onInput={e => {
            const ta = e.currentTarget; ta.style.height = 'auto'
            ta.style.height = Math.min(ta.scrollHeight, 160) + 'px'
          }} />

        <button onClick={handleSend} disabled={(!text.trim() && !imagePreview) || sending}
          className="w-8 h-8 flex items-center justify-center rounded-lg bg-[#5865F2] hover:bg-[#4752C4] disabled:opacity-40 disabled:cursor-not-allowed text-white transition-colors flex-shrink-0">
          {sending
            ? <div className="w-4 h-4 border-2 border-white border-t-transparent rounded-full animate-spin" />
            : <Send size={15} />}
        </button>
      </div>
      <p className="text-[11px] text-[#4e5058] mt-1 px-1">{t.chat.sendHint}</p>
    </div>
  )
}
