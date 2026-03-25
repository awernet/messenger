import { useState, useRef } from 'react'
import { useAuthStore }  from '@/store/authStore'
import { useI18n }       from '@/i18n/useI18n'
import { usersApi }      from '@/services/api'
import { uploadImage }   from '@/services/upload'
import { Camera, X, Check, ArrowLeft } from 'lucide-react'
import { useNavigate }   from 'react-router-dom'

export default function ProfilePage() {
  const { user, setUser } = useAuthStore()
  const { lang }          = useI18n()
  const navigate          = useNavigate()

  const [displayName, setDisplayName] = useState(user?.displayName ?? '')
  const [avatarUrl,   setAvatarUrl]   = useState(user?.avatarUrl ?? '')
  const [avatarFile,  setAvatarFile]  = useState<File | null>(null)
  const [preview,     setPreview]     = useState<string | null>(null)
  const [saving,      setSaving]      = useState(false)
  const [uploading,   setUploading]   = useState(false)
  const [saved,       setSaved]       = useState(false)
  const [error,       setError]       = useState('')
  const fileRef = useRef<HTMLInputElement>(null)

  const labels = {
    profile:       lang === 'ru' ? 'Профиль'            : 'Profile',
    back:          lang === 'ru' ? 'Назад'               : 'Back',
    displayName:   lang === 'ru' ? 'Отображаемое имя'   : 'Display name',
    username:      lang === 'ru' ? 'Имя пользователя'   : 'Username',
    email:         lang === 'ru' ? 'Email'               : 'Email',
    avatar:        lang === 'ru' ? 'Аватар'              : 'Avatar',
    changeAvatar:  lang === 'ru' ? 'Изменить фото'       : 'Change photo',
    removeAvatar:  lang === 'ru' ? 'Удалить фото'        : 'Remove photo',
    save:          lang === 'ru' ? 'Сохранить'           : 'Save',
    saving:        lang === 'ru' ? 'Сохранение…'         : 'Saving…',
    saved:         lang === 'ru' ? 'Сохранено!'          : 'Saved!',
    uploading:     lang === 'ru' ? 'Загрузка фото…'      : 'Uploading photo…',
    memberSince:   lang === 'ru' ? 'Участник с'          : 'Member since',
    copyUsername:  lang === 'ru' ? 'Скопировано!'        : 'Copied!',
  }

  const handleAvatarChange = (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0]
    if (!file) return
    setAvatarFile(file)
    setPreview(URL.createObjectURL(file))
    e.target.value = ''
  }

  const handleRemoveAvatar = () => {
    setAvatarFile(null)
    setPreview(null)
    setAvatarUrl('')
  }

  const handleSave = async () => {
    if (!displayName.trim()) { setError(lang === 'ru' ? 'Имя не может быть пустым' : 'Name cannot be empty'); return }
    setSaving(true); setError('')
    try {
      let finalAvatarUrl = avatarUrl

      if (avatarFile) {
        setUploading(true)
        const { url } = await uploadImage(avatarFile)
        finalAvatarUrl = url
        setUploading(false)
      }

      const { data } = await usersApi.updateProfile(displayName.trim(), finalAvatarUrl || undefined)
      if (data.success && data.data) {
        setUser(data.data)
        setAvatarUrl(finalAvatarUrl)
        setAvatarFile(null)
        if (preview) { URL.revokeObjectURL(preview); setPreview(null) }
        setSaved(true)
        setTimeout(() => setSaved(false), 2000)
      }
    } catch {
      setError(lang === 'ru' ? 'Ошибка сохранения' : 'Save failed')
    } finally {
      setSaving(false); setUploading(false)
    }
  }

  const currentAvatar = preview ?? avatarUrl
  const initials      = (user?.displayName ?? user?.username ?? '?')[0].toUpperCase()

  return (
    <div className="min-h-screen bg-[#313338] flex flex-col">

      {/* Header */}
      <header className="bg-[#2b2d31] border-b border-black/20 px-4 py-3 flex items-center gap-3">
        <button onClick={() => navigate(-1)}
          className="w-8 h-8 flex items-center justify-center rounded-lg hover:bg-white/10 text-[#b5bac1] hover:text-white transition-colors">
          <ArrowLeft size={18} />
        </button>
        <h1 className="text-white font-semibold">{labels.profile}</h1>
      </header>

      <div className="flex-1 flex items-start justify-center p-6">
        <div className="w-full max-w-md space-y-6">

          {/* Avatar section */}
          <div className="bg-[#2b2d31] rounded-xl p-6 flex flex-col items-center gap-4">
            <div className="relative">
              <div className="w-24 h-24 rounded-full overflow-hidden bg-[#5865F2] flex items-center justify-center text-white text-3xl font-bold">
                {currentAvatar
                  ? <img src={currentAvatar} alt="avatar" className="w-full h-full object-cover" />
                  : initials
                }
              </div>
              {/* Upload overlay */}
              <button onClick={() => fileRef.current?.click()}
                className="absolute inset-0 rounded-full bg-black/50 flex flex-col items-center justify-center opacity-0 hover:opacity-100 transition-opacity cursor-pointer">
                <Camera size={20} className="text-white" />
              </button>
              {/* Remove button */}
              {currentAvatar && (
                <button onClick={handleRemoveAvatar}
                  className="absolute -top-1 -right-1 w-6 h-6 bg-red-500 rounded-full flex items-center justify-center text-white hover:bg-red-600 transition-colors">
                  <X size={12} />
                </button>
              )}
            </div>
            <input ref={fileRef} type="file" accept="image/*" className="hidden" onChange={handleAvatarChange} />

            <div className="text-center">
              <p className="text-white font-semibold text-lg">{user?.displayName}</p>
              <p className="text-[#87898c] text-sm">@{user?.username}</p>
            </div>

            <div className="flex gap-2">
              <button onClick={() => fileRef.current?.click()}
                className="text-xs text-[#5865F2] hover:underline px-3 py-1.5 rounded-lg hover:bg-[#5865F2]/10 transition-colors">
                {labels.changeAvatar}
              </button>
              {currentAvatar && (
                <button onClick={handleRemoveAvatar}
                  className="text-xs text-red-400 hover:underline px-3 py-1.5 rounded-lg hover:bg-red-500/10 transition-colors">
                  {labels.removeAvatar}
                </button>
              )}
            </div>
          </div>

          {/* Info section */}
          <div className="bg-[#2b2d31] rounded-xl p-6 space-y-4">

            {/* Display name */}
            <div>
              <label className="block text-xs font-semibold text-[#b5bac1] uppercase tracking-wide mb-1.5">
                {labels.displayName}
              </label>
              <input
                value={displayName}
                onChange={e => setDisplayName(e.target.value)}
                maxLength={128}
                className="w-full bg-[#1e1f22] text-white rounded-lg px-3 py-2.5 outline-none focus:ring-2 focus:ring-[#5865F2] text-sm"
              />
            </div>

            {/* Username (readonly) */}
            <div>
              <label className="block text-xs font-semibold text-[#b5bac1] uppercase tracking-wide mb-1.5">
                {labels.username}
              </label>
              <div className="w-full bg-[#1e1f22]/60 text-[#87898c] rounded-lg px-3 py-2.5 text-sm flex items-center justify-between">
                <span>@{user?.username}</span>
                <span className="text-xs text-[#4e5058]">{lang === 'ru' ? 'Нельзя изменить' : 'Cannot change'}</span>
              </div>
            </div>

            {/* Email (readonly) */}
            <div>
              <label className="block text-xs font-semibold text-[#b5bac1] uppercase tracking-wide mb-1.5">
                {labels.email}
              </label>
              <div className="w-full bg-[#1e1f22]/60 text-[#87898c] rounded-lg px-3 py-2.5 text-sm">
                {user?.email}
              </div>
            </div>

            {/* Member since */}
            {user?.createdAt && (
              <p className="text-xs text-[#4e5058]">
                {labels.memberSince}{' '}
                {new Date(user.createdAt).toLocaleDateString(lang === 'ru' ? 'ru-RU' : 'en-US', {
                  year: 'numeric', month: 'long', day: 'numeric'
                })}
              </p>
            )}
          </div>

          {/* Error */}
          {error && (
            <div className="bg-red-500/20 border border-red-500/40 text-red-300 rounded-lg px-4 py-3 text-sm">
              {error}
            </div>
          )}

          {/* Save button */}
          <button
            onClick={handleSave}
            disabled={saving || uploading}
            className="w-full py-3 rounded-xl font-medium text-white transition-colors disabled:opacity-60 disabled:cursor-not-allowed flex items-center justify-center gap-2"
            style={{ background: saved ? '#3ba55c' : '#5865F2' }}
          >
            {uploading ? (
              <><div className="w-4 h-4 border-2 border-white border-t-transparent rounded-full animate-spin" />{labels.uploading}</>
            ) : saving ? (
              <><div className="w-4 h-4 border-2 border-white border-t-transparent rounded-full animate-spin" />{labels.saving}</>
            ) : saved ? (
              <><Check size={16} />{labels.saved}</>
            ) : (
              labels.save
            )}
          </button>
        </div>
      </div>
    </div>
  )
}
