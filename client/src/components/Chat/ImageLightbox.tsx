import { useEffect } from 'react'
import { X, Download } from 'lucide-react'

interface Props {
  url:     string
  caption?: string
  sender?: string
  time?:   string
  onClose: () => void
}

export default function ImageLightbox({ url, caption, sender, time, onClose }: Props) {

  // Close on Escape
  useEffect(() => {
    const handler = (e: KeyboardEvent) => { if (e.key === 'Escape') onClose() }
    document.addEventListener('keydown', handler)
    document.body.style.overflow = 'hidden'
    return () => {
      document.removeEventListener('keydown', handler)
      document.body.style.overflow = ''
    }
  }, [onClose])

  return (
    <div
      className="fixed inset-0 z-50 flex flex-col items-center justify-center bg-black/90"
      onClick={e => e.target === e.currentTarget && onClose()}
    >
      {/* Top bar */}
      <div className="absolute top-0 left-0 right-0 flex items-center justify-between px-4 py-3 bg-gradient-to-b from-black/60 to-transparent">
        <div>
          {sender && <p className="text-white text-sm font-medium">@{sender}</p>}
          {time   && <p className="text-white/60 text-xs">{time}</p>}
        </div>
        <div className="flex items-center gap-2">
          <a href={url} download target="_blank" rel="noopener noreferrer"
            className="w-9 h-9 flex items-center justify-center rounded-lg bg-white/10 hover:bg-white/20 text-white transition-colors"
            title="Download">
            <Download size={18} />
          </a>
          <button onClick={onClose}
            className="w-9 h-9 flex items-center justify-center rounded-lg bg-white/10 hover:bg-white/20 text-white transition-colors">
            <X size={18} />
          </button>
        </div>
      </div>

      {/* Image */}
      <img
        src={url}
        alt="Full size"
        className="max-w-[90vw] max-h-[80vh] object-contain rounded-lg shadow-2xl"
        onClick={e => e.stopPropagation()}
      />

      {/* Caption */}
      {caption && caption.trim() && !caption.startsWith('![image]') && (
        <div className="absolute bottom-0 left-0 right-0 px-6 py-4 bg-gradient-to-t from-black/60 to-transparent">
          <p className="text-white text-sm text-center max-w-lg mx-auto">{caption}</p>
        </div>
      )}
    </div>
  )
}
