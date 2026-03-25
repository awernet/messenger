import { create } from 'zustand'
import { persist } from 'zustand/middleware'
import { translations, type Lang, type Translations } from './translations'

interface I18nState {
  lang: Lang
  setLang: (lang: Lang) => void
  t: Translations
}

export const useI18n = create<I18nState>()(
  persist(
    (set) => ({
      lang: 'ru',
      t:    translations['ru'],
      setLang: (lang: Lang) => set({ lang, t: translations[lang] }),
    }),
    { name: 'messenger-lang' }
  )
)
