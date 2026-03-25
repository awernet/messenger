// Browser notifications + sound + favicon badge

class NotificationService {
  private audio: HTMLAudioElement | null = null
  private originalTitle = document.title
  private unreadCount   = 0
  private faviconEl: HTMLLinkElement | null = null

  constructor() {
    // Create notification sound (short beep via Web Audio API - no file needed)
    this.requestPermission()
  }

  async requestPermission() {
    if ('Notification' in window && Notification.permission === 'default') {
      await Notification.requestPermission()
    }
  }

  notify(title: string, body: string, icon?: string) {
    // 1. Browser notification
    if ('Notification' in window && Notification.permission === 'granted') {
      const n = new Notification(title, {
        body,
        icon: icon ?? '/logo.svg',
        badge: '/logo.svg',
        silent: false,
      })
      n.onclick = () => { window.focus(); n.close() }
    }

    // 2. Sound
    this.playSound()

    // 3. Favicon badge + title
    this.unreadCount++
    this.updateTitle()
    this.updateFavicon()
  }

  clearUnread() {
    this.unreadCount   = 0
    document.title     = this.originalTitle
    this.restoreFavicon()
  }

  private playSound() {
    try {
      const ctx  = new AudioContext()
      const osc  = ctx.createOscillator()
      const gain = ctx.createGain()

      osc.connect(gain)
      gain.connect(ctx.destination)

      osc.type      = 'sine'
      osc.frequency.setValueAtTime(880, ctx.currentTime)
      osc.frequency.exponentialRampToValueAtTime(440, ctx.currentTime + 0.1)

      gain.gain.setValueAtTime(0.3, ctx.currentTime)
      gain.gain.exponentialRampToValueAtTime(0.001, ctx.currentTime + 0.2)

      osc.start(ctx.currentTime)
      osc.stop(ctx.currentTime + 0.2)
    } catch { /* AudioContext blocked, silently ignore */ }
  }

  private updateTitle() {
    document.title = `(${this.unreadCount}) ${this.originalTitle}`
  }

  private updateFavicon() {
    try {
      const canvas  = document.createElement('canvas')
      canvas.width  = 32
      canvas.height = 32
      const ctx     = canvas.getContext('2d')!

      // Draw M letter
      ctx.fillStyle = '#5865F2'
      ctx.beginPath()
      ctx.roundRect(0, 0, 32, 32, 6)
      ctx.fill()

      ctx.fillStyle = '#ffffff'
      ctx.font      = 'bold 20px Arial'
      ctx.textAlign = 'center'
      ctx.textBaseline = 'middle'
      ctx.fillText('M', 16, 17)

      // Badge
      if (this.unreadCount > 0) {
        ctx.fillStyle = '#ED4245'
        ctx.beginPath()
        ctx.arc(26, 6, 8, 0, Math.PI * 2)
        ctx.fill()

        ctx.fillStyle = '#ffffff'
        ctx.font      = 'bold 10px Arial'
        ctx.textAlign = 'center'
        ctx.textBaseline = 'middle'
        ctx.fillText(this.unreadCount > 9 ? '9+' : String(this.unreadCount), 26, 6)
      }

      if (!this.faviconEl) {
        this.faviconEl = document.querySelector("link[rel='icon']") as HTMLLinkElement
        if (!this.faviconEl) {
          this.faviconEl = document.createElement('link')
          this.faviconEl.rel = 'icon'
          document.head.appendChild(this.faviconEl)
        }
      }
      this.faviconEl.href = canvas.toDataURL('image/png')
    } catch { /* canvas unsupported */ }
  }

  private restoreFavicon() {
    if (this.faviconEl) this.faviconEl.href = '/logo.svg'
  }
}

export const notificationService = new NotificationService()
