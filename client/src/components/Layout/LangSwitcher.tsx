import { useI18n } from '@/i18n/useI18n'

export default function LangSwitcher({ className = '' }: { className?: string }) {
  const { lang, setLang } = useI18n()

  return (
    <div className={`flex items-center gap-1 ${className}`}>
      <button
        onClick={() => setLang('ru')}
        className={`px-2 py-0.5 rounded text-xs font-medium transition-colors ${
          lang === 'ru'
            ? 'bg-[#5865F2] text-white'
            : 'text-[#87898c] hover:text-white'
        }`}
      >
        RU
      </button>
      <span className="text-[#4e5058] text-xs">|</span>
      <button
        onClick={() => setLang('en')}
        className={`px-2 py-0.5 rounded text-xs font-medium transition-colors ${
          lang === 'en'
            ? 'bg-[#5865F2] text-white'
            : 'text-[#87898c] hover:text-white'
        }`}
      >
        EN
      </button>
    </div>
  )
}
