import { useState, useRef, useEffect } from 'react'
import { MoreVertical, Trash2, RefreshCw } from 'lucide-react'
import { useI18n } from '@/i18n/useI18n'

interface Props {
  chatId:       string
  onClearHistory: () => void
  onDeleteChat:   () => void
}

export default function ChatMenu({ onClearHistory, onDeleteChat }: Props) {
  const [open, setOpen] = useState(false)
  const ref             = useRef<HTMLDivElement>(null)
  const { lang }        = useI18n()

  const labels = {
    clearHistory: lang === 'ru' ? 'Очистить историю' : 'Clear history',
    deleteChat:   lang === 'ru' ? 'Удалить чат'      : 'Delete chat',
    confirm:      lang === 'ru' ? 'Вы уверены?'      : 'Are you sure?',
  }

  useEffect(() => {
    const handler = (e: MouseEvent) => {
      if (ref.current && !ref.current.contains(e.target as Node)) setOpen(false)
    }
    document.addEventListener('mousedown', handler)
    return () => document.removeEventListener('mousedown', handler)
  }, [])

  const handleClear = () => {
    if (window.confirm(labels.confirm)) { onClearHistory(); setOpen(false) }
  }

  const handleDelete = () => {
    if (window.confirm(labels.confirm)) { onDeleteChat(); setOpen(false) }
  }

  return (
    <div ref={ref} className="relative">
      <button onClick={() => setOpen(v => !v)}
        className="w-8 h-8 flex items-center justify-center rounded-lg hover:bg-white/10 text-[#87898c] hover:text-white transition-colors">
        <MoreVertical size={18} />
      </button>

      {open && (
        <div className="absolute right-0 top-10 bg-[#2b2d31] rounded-xl shadow-2xl border border-black/30 z-50 overflow-hidden min-w-44">
          <button onClick={handleClear}
            className="w-full flex items-center gap-3 px-4 py-3 hover:bg-[#35373c] transition-colors text-left text-sm text-[#dcddde]">
            <RefreshCw size={15} className="text-[#87898c]" />
            {labels.clearHistory}
          </button>
          <div className="h-px bg-black/20 mx-2" />
          <button onClick={handleDelete}
            className="w-full flex items-center gap-3 px-4 py-3 hover:bg-red-500/20 transition-colors text-left text-sm text-red-400">
            <Trash2 size={15} />
            {labels.deleteChat}
          </button>
        </div>
      )}
    </div>
  )
}
