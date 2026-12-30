// Writer identity without a login screen.
// On first visit the app creates an anonymous Supabase session in the
// background. The session persists across refreshes, and its auth.uid()
// identifies the writer for claims and RLS. The writer never sees a form.

import { createClient } from 'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.120.0/+esm';
import { SUPABASE_URL, SUPABASE_ANON_KEY } from '../config/supabase-config.js';

export const supabase = createClient(SUPABASE_URL, SUPABASE_ANON_KEY, {
  auth: {
    persistSession: true,
    autoRefreshToken: true,
    detectSessionInUrl: false,
  },
});

/** Returns the writer's user, starting an anonymous session if none exists. */
export async function ensureWriterSession() {
  const { data: current, error: sessionError } = await supabase.auth.getSession();
  if (sessionError) throw sessionError;
  if (current.session) return current.session.user;

  const { data, error } = await supabase.auth.signInAnonymously();
  if (error) throw error;
  return data.user;
}

/** Converts Supabase errors into user-facing messages. */
export function friendlyAuthError(error) {
  const msg = (error?.message || '').toLowerCase();
  if (msg.includes('anonymous') && msg.includes('disabled')) {
    return 'Writer access is not enabled yet. Please contact the administrator.';
  }
  if (msg.includes('failed to fetch') || msg.includes('network')) {
    return 'Database connection failed. Check your internet connection and try again.';
  }
  return 'Could not start your writer session. Please reload the page.';
}
