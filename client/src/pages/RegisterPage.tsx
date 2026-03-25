import { useForm } from 'react-hook-form'
import { zodResolver } from '@hookform/resolvers/zod'
import { z } from 'zod'
import { Link, useNavigate } from 'react-router-dom'
import { useAuthStore } from '@/store/authStore'
import { useI18n } from '@/i18n/useI18n'
import LangSwitcher from '@/components/Layout/LangSwitcher'

export default function RegisterPage() {
  const { t } = useI18n()
  const { register: reg, isLoading, error, clearError } = useAuthStore()
  const navigate = useNavigate()

  const schema = z.object({
    email:       z.string().email(t.errors.invalidEmail),
    username:    z.string().min(5, t.errors.minUsername).max(32, t.errors.maxUsername)
                   .regex(/^[a-z0-9_]+$/, t.errors.usernameFormat),
    displayName: z.string().min(2, t.errors.minDisplay).max(128, t.errors.maxDisplay),
    password:    z.string().min(8, t.errors.minPassword),
    confirm:     z.string(),
  }).refine(d => d.password === d.confirm, { message: t.errors.passwordMatch, path: ['confirm'] })
  type Form = z.infer<typeof schema>

  const { register, handleSubmit, formState: { errors } } = useForm<Form>({ resolver: zodResolver(schema) })

  const onSubmit = async (data: Form) => {
    const ok = await reg(data.email, data.password, data.username, data.displayName)
    if (ok) navigate('/')
  }

  return (
    <div className="min-h-screen bg-[#313338] flex items-center justify-center p-4">
      <div className="w-full max-w-md bg-[#2b2d31] rounded-xl p-8 shadow-2xl">
        <div className="flex justify-end mb-2">
          <LangSwitcher />
        </div>
        <div className="text-center mb-8">
          <div className="w-16 h-16 bg-[#5865F2] rounded-2xl mx-auto mb-4 flex items-center justify-center text-2xl font-bold text-white">M</div>
          <h1 className="text-2xl font-semibold text-white">{t.auth.createAccount}</h1>
          <p className="text-[#b5bac1] mt-1">{t.auth.joinToday}</p>
        </div>
        {error && (
          <div className="bg-red-500/20 border border-red-500/50 text-red-300 rounded-lg p-3 mb-4 text-sm flex justify-between">
            <span>{error}</span>
            <button onClick={clearError} className="ml-2 opacity-70 hover:opacity-100">✕</button>
          </div>
        )}
        <form onSubmit={handleSubmit(onSubmit)} className="space-y-4">
          <div>
            <label className="block text-xs font-semibold text-[#b5bac1] uppercase tracking-wide mb-1.5">{t.auth.email}</label>
            <input {...register('email')} type="email" placeholder="you@example.com"
              className="w-full bg-[#1e1f22] text-white rounded-lg px-3 py-2.5 outline-none focus:ring-2 focus:ring-[#5865F2] placeholder-[#4e5058] text-sm" />
            {errors.email && <p className="text-red-400 text-xs mt-1">{errors.email.message}</p>}
          </div>
          <div>
            <label className="block text-xs font-semibold text-[#b5bac1] uppercase tracking-wide mb-1.5">{t.auth.username}</label>
            <input {...register('username')} placeholder="awernet"
              className="w-full bg-[#1e1f22] text-white rounded-lg px-3 py-2.5 outline-none focus:ring-2 focus:ring-[#5865F2] placeholder-[#4e5058] text-sm" />
            <p className="text-[#87898c] text-xs mt-1">{t.auth.usernameHint}</p>
            {errors.username && <p className="text-red-400 text-xs mt-1">{errors.username.message}</p>}
          </div>
          <div>
            <label className="block text-xs font-semibold text-[#b5bac1] uppercase tracking-wide mb-1.5">{t.auth.displayName}</label>
            <input {...register('displayName')} placeholder="Alex Werner"
              className="w-full bg-[#1e1f22] text-white rounded-lg px-3 py-2.5 outline-none focus:ring-2 focus:ring-[#5865F2] placeholder-[#4e5058] text-sm" />
            {errors.displayName && <p className="text-red-400 text-xs mt-1">{errors.displayName.message}</p>}
          </div>
          <div>
            <label className="block text-xs font-semibold text-[#b5bac1] uppercase tracking-wide mb-1.5">{t.auth.password}</label>
            <input {...register('password')} type="password" placeholder="••••••••"
              className="w-full bg-[#1e1f22] text-white rounded-lg px-3 py-2.5 outline-none focus:ring-2 focus:ring-[#5865F2] placeholder-[#4e5058] text-sm" />
            {errors.password && <p className="text-red-400 text-xs mt-1">{errors.password.message}</p>}
          </div>
          <div>
            <label className="block text-xs font-semibold text-[#b5bac1] uppercase tracking-wide mb-1.5">{t.auth.confirmPassword}</label>
            <input {...register('confirm')} type="password" placeholder="••••••••"
              className="w-full bg-[#1e1f22] text-white rounded-lg px-3 py-2.5 outline-none focus:ring-2 focus:ring-[#5865F2] placeholder-[#4e5058] text-sm" />
            {errors.confirm && <p className="text-red-400 text-xs mt-1">{errors.confirm.message}</p>}
          </div>
          <button type="submit" disabled={isLoading}
            className="w-full bg-[#5865F2] hover:bg-[#4752C4] disabled:opacity-60 disabled:cursor-not-allowed text-white font-medium rounded-lg py-2.5 transition-colors mt-2">
            {isLoading ? t.auth.registering : t.auth.register}
          </button>
        </form>
        <p className="text-center text-[#b5bac1] text-sm mt-6">
          {t.auth.haveAccount}{' '}
          <Link to="/login" className="text-[#5865F2] hover:underline font-medium">{t.auth.signIn}</Link>
        </p>
      </div>
    </div>
  )
}
