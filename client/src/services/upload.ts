import api from './api'

export interface UploadResult {
  url:      string
  fileName: string
}

export async function uploadImage(file: File): Promise<UploadResult> {
  const form = new FormData()
  form.append('file', file)

  const { data } = await api.post<{ success: boolean; url: string; fileName: string }>(
    '/files/upload', form,
    { headers: { 'Content-Type': 'multipart/form-data' } }
  )

  if (!data.success) throw new Error('Upload failed')
  return { url: data.url, fileName: data.fileName }
}
