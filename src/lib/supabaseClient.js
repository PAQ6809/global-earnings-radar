// Supabase client with graceful degradation when env vars are not set.
// supabase-js 約 210 KB，改成真的需要時才動態載入，未設定時完全不下載。
const supabaseUrl = import.meta.env.VITE_SUPABASE_URL
const supabaseAnonKey = import.meta.env.VITE_SUPABASE_ANON_KEY

export const isSupabaseConfigured =
  Boolean(supabaseUrl) &&
  Boolean(supabaseAnonKey) &&
  supabaseUrl.startsWith('https://')

let clientPromise = null

/**
 * Resolves to a Supabase client if configured, or null otherwise.
 * The client is created once and reused.
 */
export function getSupabaseClient() {
  if (!isSupabaseConfigured) {
    return Promise.resolve(null)
  }
  if (!clientPromise) {
    clientPromise = import('@supabase/supabase-js').then(({ createClient }) =>
      createClient(supabaseUrl, supabaseAnonKey, {
        auth: {
          persistSession: true,
          autoRefreshToken: true
        }
      })
    )
  }
  return clientPromise
}

export default getSupabaseClient
