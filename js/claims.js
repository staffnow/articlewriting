// Claiming: one call reserves the next unclaimed article in the database.
// No login. The publishable key is the only credential in the browser.

import { createClient } from 'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.120.0/+esm';
import { SUPABASE_URL, SUPABASE_ANON_KEY } from '../config/supabase-config.js';

const supabase = createClient(SUPABASE_URL, SUPABASE_ANON_KEY, {
  auth: { persistSession: false, autoRefreshToken: false },
});

export class ClaimError extends Error {
  constructor(code, message) {
    super(message);
    this.name = 'ClaimError';
    this.code = code;
  }
}

const KNOWN_ERRORS = {
  NO_AVAILABLE_ARTICLES: 'No available article writing assignments at the moment.',
  CLAIM_CONTENTION: 'Assignments are busy right now. Please try again in a moment.',
};

function mapDatabaseError(error) {
  const text = `${error?.message ?? ''} ${error?.details ?? ''}`;
  for (const [code, message] of Object.entries(KNOWN_ERRORS)) {
    if (text.includes(code)) return new ClaimError(code, message);
  }
  if (/failed to fetch|network/i.test(text)) {
    return new ClaimError('DB_CONNECTION', 'Database connection failed. Check your connection and try again.');
  }
  return new ClaimError('CLAIM_TRANSACTION', 'The claim could not be completed. Please try again.');
}

/** Reserves the next unclaimed article. Returns { title, outline_url, ... }. */
export async function claimNextArticle() {
  const { data, error } = await supabase.rpc('claim_next_writing_article');
  if (error) throw mapDatabaseError(error);
  if (!data || !data.title) {
    // Never show a fake success: the database must confirm the claim.
    throw new ClaimError('CLAIM_TRANSACTION', 'The claim could not be confirmed. Please try again.');
  }
  return data;
}

/** Accepts only well-formed https URLs. Returns the normalised href or null. */
export function safeOutlineUrl(raw) {
  try {
    const url = new URL(raw);
    return url.protocol === 'https:' ? url.href : null;
  } catch {
    return null;
  }
}
