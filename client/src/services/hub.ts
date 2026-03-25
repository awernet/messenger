import * as signalR from '@microsoft/signalr'
import type { Message } from '@/types'

type MessageHandler = (msg: Message) => void
type StatusHandler  = (userId: string) => void
type TypingHandler  = (userId: string, chatId: string) => void

class HubService {
  private connection: signalR.HubConnection | null = null

  private messageHandlers: MessageHandler[] = []
  private onlineHandlers:  StatusHandler[]  = []
  private offlineHandlers: StatusHandler[]  = []
  private typingHandlers:  TypingHandler[]  = []

  async connect(token: string) {
    if (this.connection) {
      try { await this.connection.stop() } catch { /* ignore */ }
      this.connection = null
    }

    const url = '/hubs/chat?access_token=' + encodeURIComponent(token)

    this.connection = new signalR.HubConnectionBuilder()
      .withUrl(url)
      .withAutomaticReconnect([0, 2000, 5000, 10000, 30000])
      .configureLogging(signalR.LogLevel.None)
      .build()

    this.connection.on('ReceiveMessage', (msg: Message) =>
      this.messageHandlers.forEach(h => h(msg)))
    this.connection.on('UserOnline',  (id: string) =>
      this.onlineHandlers.forEach(h => h(id)))
    this.connection.on('UserOffline', (id: string) =>
      this.offlineHandlers.forEach(h => h(id)))
    this.connection.on('TypingStarted', (userId: string, chatId: string) =>
      this.typingHandlers.forEach(h => h(userId, chatId)))
    this.connection.on('TypingStopped', (userId: string, chatId: string) =>
      this.typingHandlers.forEach(h => h(userId, chatId)))

    await this.connection.start()
  }

  async disconnect() {
    try { await this.connection?.stop() } catch { /* ignore */ }
    this.connection = null
  }

  clearHandlers() {
    this.messageHandlers = []
    this.onlineHandlers  = []
    this.offlineHandlers = []
    this.typingHandlers  = []
  }

  async joinChat(chatId: string) {
    if (this.isConnected) await this.connection?.invoke('JoinChat', chatId)
  }

  async sendMessage(chatId: string, content: string) {
    if (this.isConnected) await this.connection?.invoke('SendMessage', { chatId, content })
  }

  async markRead(chatId: string, messageId: string) {
    if (this.isConnected) await this.connection?.invoke('MarkRead', chatId, messageId)
  }

  async startTyping(chatId: string) {
    if (this.isConnected) await this.connection?.invoke('StartTyping', chatId)
  }

  async stopTyping(chatId: string) {
    if (this.isConnected) await this.connection?.invoke('StopTyping', chatId)
  }

  onMessage(handler: MessageHandler)    { this.messageHandlers.push(handler) }
  onUserOnline(handler: StatusHandler)  { this.onlineHandlers.push(handler)  }
  onUserOffline(handler: StatusHandler) { this.offlineHandlers.push(handler) }
  onTyping(handler: TypingHandler)      { this.typingHandlers.push(handler)  }

  get isConnected() {
    return this.connection?.state === signalR.HubConnectionState.Connected
  }
}

export const hubService = new HubService()
