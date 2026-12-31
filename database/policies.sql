-- =====================================================================
-- Tariq's MicroTask: access control
-- Order: last
-- =====================================================================

alter table public.writing_articles enable row level security;
alter table public.writing_claims   enable row level security;

-- The browser cannot read or write either table directly. It can only call
-- claim_next_writing_article(), which returns one article and nothing else.
-- With RLS on and no policies, direct access is denied.
revoke all on public.writing_articles from anon, authenticated;
revoke all on public.writing_claims   from anon, authenticated;
