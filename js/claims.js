// Claim operations. All writes go through secure RPC functions; the browser
// never inserts into writing_claims directly and never sends a user id.

import { supabase } from './auth.js';

export class ClaimError extends Error {
  constructor(code, message) {
    super(message);
    this.name = 'ClaimError';
    this.code = code;
  }
}

const KNOWN_ERRORS = {
  AUTH_REQUIRED: 'Your writer session is not active. Please reload the page.',
  NO_AVAILABLE_ARTICLES: 'No available article writing assignments at the moment.',
  CLAIM_CONTENTION: 'Assignments are busy right now. Please try again in a moment.',
};

function mapDatabaseError(error) {
  const text = `${error?.message ?? ''} ${error?.details ?? ''}`;
  for (const [code, message] of Object.entries(KNOWN_ERRORS)) {
    if (text.includes(code)) return new ClaimError(code, message);
  }
  if (error?.code === 'PGRST301' || /JWT/i.test(text)) {
    return new ClaimError('AUTH_REQUIRED', 'Your writer session has expired. Please reload the page.');
  }
  if (/failed to fetch|network/i.test(text)) {
    return new ClaimError('DB_CONNECTION', 'Database connection failed. Check your connection and try again.');
  }
  return new ClaimError('CLAIM_TRANSACTION', 'The claim could not be completed. Please try again.');
}

/** Returns the caller's active assignment ({claim_id, title, outline_url, ...}) or null. */
export async function getActiveClaim() {
  const { data, error } = await supabase.rpc('get_my_active_writing_claim');
  if (error) throw mapDatabaseError(error);
  return data ?? null;
}

/**
 * Claims the next available article for the signed-in user.
 * Returns { isNew, title, outline_url, ... }. isNew is false when the user
 * already had an active assignment, so nothing new was created.
 */
export async function claimNextArticle() {
  const { data, error } = await supabase.rpc('claim_next_writing_article');
  if (error) throw mapDatabaseError(error);
  if (!data || !data.title) {
    // Never show a fake success: the server must confirm the claim.
    throw new ClaimError('CLAIM_TRANSACTION', 'The claim could not be confirmed. Please try again.');
  }
  return { ...data, isNew: data.status === 'claimed' };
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
