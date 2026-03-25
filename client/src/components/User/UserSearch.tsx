import { useState, useEffect, useRef } from 'react'
import { useChatStore } from '@/store/chatStore'
import { useI18n }      from '@/i18n/useI18n'
import { usersApi }     from '@/services/api'
import { Search, X, User as UserIcon } from 'lucide-react'
import type { User } from '@/types'

interface Props { onClose: () => void }

export default function UserSearch({ onClose }: Props) {
  const [query,   setQuery]   = useState('')
  const [results, setResults] = useState<User[]>([])
  const [loading, setLoading] = useState(false)
  const [error,   setError]   = useState('')
  const inputRef              = useRef<HTMLInputElement>(null)
  const { t } = useI18n()
  const { createDirect, setActiveChat } = useChatStore()
  const timerRef = useRef<ReturnType<typeof setTimeout> | null>(null)

  useEffect(() => { inputRef.current?.focus() }, [])

  const search = async (q: string) => {
    if (q.length < 2) { setResults([]); return }
    setLoading(true); setError('')
    try {
      const { data } = await usersApi.search(q)
      if (data.success && data.data) setResults(data.data.items)
      else setError(data.error ?? 'Search failed')
    } catch { setError(t.errors.networkError) }
    finally { setLoading(false) }
  }

  const handleChange = (e: React.ChangeEvent<HTMLInputElement>) => {
    const q = e.target.value; setQuery(q)
    if (timerRef.current) clearTimeout(timerRef.current)
    timerRef.current = setTimeout(() => search(q), 300)
  }

  const startChat = async (user: User) => {
    const chat = await createDirect(user.id)
    if (chat) { await setActiveChat(chat.id); onClose() }
  }

  return (
    <div className="fixed inset-0 bg-black/60 flex items-start justify-center pt-20 z-50 p-4"
      onClick={e => e.target === e.currentTarget && onClose()}>
      <div className="bg-[#2b2d31] rounded-xl shadow-2xl w-full max-w-lg overflow-hidden">
        <div className="flex items-center gap-3 px-4 py-3 border-b border-black/20">
          <Search size={16} className="text-[#87898c] flex-shrink-0" />
          <input ref={inputRef} value={query} onChange={handleChange}
            placeholder={t.search.placeholder}
            className="flex-1 bg-transparent text-white outline-none placeholder-[#87898c] text-sm" />
          <button onClick={onClose} className="text-[#87898c] hover:text-white transition-colors"><X size={18} /></button>
        </div>
        <div className="max-h-80 overflow-y-auto scrollbar-thin">
          {loading && (
            <div className="flex items-center justify-center py-8 text-[#87898c] text-sm gap-2">
              <div className="w-4 h-4 border-2 border-[#5865F2] border-t-transparent rounded-full animate-spin" />
              {t.search.searching}
            </div>
          )}
          {!loading && error && <p className="text-red-400 text-sm text-center py-6">{error}</p>}
          {!loading && !error && results.length === 0 && query.length >= 2 && (
            <div className="text-center py-8 text-[#87898c]">
              <UserIcon size={32} className="mx-auto mb-2 opacity-40" />
              <p className="text-sm">{t.search.notFound} <strong className="text-white">@{query.replace('@', '')}</strong></p>
            </div>
          )}
          {!loading && results.map(user => (
            <button key={user.id} onClick={() => startChat(user)}
              className="w-full flex items-center gap-3 px-4 py-3 hover:bg-[#35373c] transition-colors text-left">
              <div className="w-10 h-10 rounded-full bg-[#5865F2] flex items-center justify-center text-white font-semibold text-sm uppercase flex-shrink-0">
                {user.displayName[0]}
              </div>
              <div className="flex-1 min-w-0">
                <p className="text-white text-sm font-medium">{user.displayName}</p>
                <p className="text-[#87898c] text-xs">@{user.username}</p>
              </div>
              {user.isOnline && <span className="w-2 h-2 rounded-full bg-green-400 flex-shrink-0" title={t.status.online} />}
            </button>
          ))}
        </div>
        <div className="px-4 py-2 border-t border-black/20">
          <p className="text-xs text-[#4e5058]">
            {t.search.tryUsername} <span className="text-[#87898c]">@awernet</span> {t.search.toFindUsers}
          </p>
        </div>
      </div>
    </div>
  )
}
