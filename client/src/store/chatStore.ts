import { create } from 'zustand'
import type { Chat, Message } from '@/types'
import { chatsApi, chatActionsApi } from '@/services/api'
import { hubService } from '@/services/hub'

interface ChatState {
  chats:          Chat[]
  activeChatId:   string | null
  messages:       Record<string, Message[]>
  typingUsers:    Record<string, string[]>   // chatId -> userIds
  isLoadingChats: boolean
  isLoadingMsgs:  boolean

  loadChats:      () => Promise<void>
  setActiveChat:  (chatId: string | null) => Promise<void>
  loadMessages:   (chatId: string, before?: string) => Promise<void>
  sendMessage:    (chatId: string, content: string) => Promise<void>
  receiveMessage: (msg: Message) => void
  createDirect:   (targetUserId: string) => Promise<Chat | null>
  setTyping:      (chatId: string, userId: string, isTyping: boolean) => void
  clearHistory:   (chatId: string) => void
  deleteChat:          (chatId: string) => void
  updateMemberOnline:  (userId: string, isOnline: boolean) => void
}

export const useChatStore = create<ChatState>((set, get) => ({
  chats:          [],
  activeChatId:   null,
  messages:       {},
  typingUsers:    {},
  isLoadingChats: false,
  isLoadingMsgs:  false,

  loadChats: async () => {
    set({ isLoadingChats: true })
    try {
      const { data } = await chatsApi.getAll()
      if (data.success && data.data) set({ chats: data.data })
    } finally {
      set({ isLoadingChats: false })
    }
  },

  setActiveChat: async (chatId) => {
    if (!chatId) { set({ activeChatId: null }); return }
    set({ activeChatId: chatId })
    await hubService.joinChat(chatId)
    if (!get().messages[chatId]) {
      await get().loadMessages(chatId)
    }
  },

  loadMessages: async (chatId, before) => {
    set({ isLoadingMsgs: true })
    try {
      const { data } = await chatsApi.getMessages(chatId, 50, before)
      if (data.success && data.data) {
        const sorted = [...data.data!].sort(
          (a, b) => new Date(a.sentAt).getTime() - new Date(b.sentAt).getTime()
        )
        set(s => ({
          messages: {
            ...s.messages,
            [chatId]: before
              ? [...sorted, ...(s.messages[chatId] ?? [])]
              : sorted
          }
        }))
      }
    } finally {
      set({ isLoadingMsgs: false })
    }
  },

  sendMessage: async (chatId, content) => {
    await hubService.sendMessage(chatId, content)
  },

  receiveMessage: (msg) => {
    set(s => {
      // Add message to list
      const existing = s.messages[msg.chatId] ?? []
      const updated  = [...existing, msg]

      // Update last message in chat list
      const chats = s.chats.map(c =>
        c.id === msg.chatId
          ? { ...c, lastMessage: msg, unreadCount: c.id === s.activeChatId ? 0 : c.unreadCount + 1 }
          : c
      )
      // Bubble active chat to top
      chats.sort((a, b) => {
        const ta = a.lastMessage?.sentAt ?? a.id
        const tb = b.lastMessage?.sentAt ?? b.id
        return tb > ta ? 1 : -1
      })

      return { messages: { ...s.messages, [msg.chatId]: updated }, chats }
    })
  },

  createDirect: async (targetUserId) => {
    try {
      const { data } = await chatsApi.createDirect(targetUserId)
      if (data.success && data.data) {
        set(s => {
          const exists = s.chats.find(c => c.id === data.data!.id)
          return exists ? {} : { chats: [data.data!, ...s.chats] }
        })
        return data.data
      }
    } catch { /* handle */ }
    return null
  },

  updateMemberOnline: (userId, isOnline) => {
    set(s => ({
      chats: s.chats.map(chat => ({
        ...chat,
        members: chat.members.map(m =>
          m.id === userId ? { ...m, isOnline } : m
        )
      }))
    }))
  },

  clearHistory: async (chatId) => {
    try { await chatActionsApi.clearHistory(chatId) } catch { /* ignore */ }
    set(s => ({ messages: { ...s.messages, [chatId]: [] } }))
  },

  deleteChat: async (chatId) => {
    try { await chatActionsApi.deleteChat(chatId) } catch { /* ignore */ }
    set(s => ({
      chats:        s.chats.filter(c => c.id !== chatId),
      activeChatId: s.activeChatId === chatId ? null : s.activeChatId,
      messages:     Object.fromEntries(Object.entries(s.messages).filter(([k]) => k !== chatId))
    }))
  },

  setTyping: (chatId, userId, isTyping) => {
    set(s => {
      const prev = s.typingUsers[chatId] ?? []
      const next = isTyping
        ? [...new Set([...prev, userId])]
        : prev.filter(id => id !== userId)
      return { typingUsers: { ...s.typingUsers, [chatId]: next } }
    })
  },
}))
