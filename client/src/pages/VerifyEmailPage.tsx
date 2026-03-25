import { useEffect, useState } from 'react'
import { useSearchParams, Link } from 'react-router-dom'
import { authApi } from '@/services/api'

export default function VerifyEmailPage() {
  const [params]  = useSearchParams()
  const [status,  setStatus]  = useState<'loading' | 'success' | 'error'>('loading')
  const [message, setMessage] = useState('')

  useEffect(() => {
    const token = params.get('token')
    if (!token) { setStatus('error'); setMessage('No token provided'); return }

    authApi.verifyEmail(token)
      .then(({ data }) => {
        if (data.success) { setStatus('success'); setMessage('Email verified!') }
        else { setStatus('error'); setMessage(data.error ?? 'Verification failed') }
      })
      .catch(() => { setStatus('error'); setMessage('Network error') })
  }, [])

  return (
    <div className="min-h-screen bg-[#313338] flex items-center justify-center p-4">
      <div className="bg-[#2b2d31] rounded-xl p-10 text-center max-w-sm w-full shadow-2xl">
        {status === 'loading' && (
          <><div className="w-10 h-10 border-4 border-[#5865F2] border-t-transparent rounded-full animate-spin mx-auto mb-4" />
          <p className="text-[#b5bac1]">Verifying your email…</p></>
        )}
        {status === 'success' && (
          <><div className="text-5xl mb-4">✅</div>
          <h2 className="text-white text-xl font-semibold mb-2">{message}</h2>
          <p className="text-[#b5bac1] mb-6">Your account is ready.</p>
          <Link to="/" className="bg-[#5865F2] hover:bg-[#4752C4] text-white px-6 py-2 rounded-lg transition-colors">
            Go to Messenger
          </Link></>
        )}
        {status === 'error' && (
          <><div className="text-5xl mb-4">❌</div>
          <h2 className="text-white text-xl font-semibold mb-2">Verification failed</h2>
          <p className="text-[#b5bac1] mb-6">{message}</p>
          <Link to="/login" className="text-[#5865F2] hover:underline">Back to Login</Link></>
        )}
      </div>
    </div>
  )
}
