-- =====================================================================
-- Tariq's MicroTask: Row Level Security
-- Run third, after schema.sql and functions.sql
-- =====================================================================

alter table public.writing_articles enable row level security;
alter table public.writing_claims   enable row level security;

-- Remove direct table access from browser roles entirely.
-- Writers reach data only through the RPC functions above.
revoke all on public.writing_articles from anon, authenticated;
revoke all on public.writing_claims   from anon, authenticated;

-- Writers may READ only their own claim rows (for transparency).
-- There are deliberately no INSERT, UPDATE or DELETE policies, so ordinary
-- users cannot create, modify or delete claims directly.
grant select on public.writing_claims to authenticated;

drop policy if exists "Writers read own claims" on public.writing_claims;
create policy "Writers read own claims"
  on public.writing_claims
  for select
  to authenticated
  using (user_id = auth.uid());

-- No policy on writing_articles for browser roles: unclaimed outlines
-- are never exposed. The claim RPC returns only the caller's own article.
-- The administrator (postgres role / Table Editor) and service_role bypass RLS.
