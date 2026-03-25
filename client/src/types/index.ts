export interface User {
  id:          string
  email:       string
  username:    string
  displayName: string
  avatarUrl?:  string
  isOnline:    boolean
  createdAt:   string
  lastSeenAt?: string
}

export interface Message {
  id:              string
  chatId:          string
  senderId:        string
  senderUsername:  string
  content:         string
  sentAt:          string
  isEdited:        boolean
  isRead:          boolean
}

export interface Chat {
  id:          string
  type:        'Direct' | 'Group'
  name?:       string
  members:     User[]
  lastMessage?: Message
  unreadCount: number
}

export interface AuthResponse {
  accessToken:  string
  refreshToken: string
  user:         User
}

export interface ApiResponse<T = void> {
  success: boolean
  data?:   T
  error?:  string
}

export interface PagedResult<T> {
  items:     T[]
  totalCount: number
  page:      number
  pageSize:  number
}
