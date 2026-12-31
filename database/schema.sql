-- =====================================================================
-- Tariq's MicroTask: schema (no user accounts)
-- Order: reset.sql (only if upgrading) -> schema.sql -> functions.sql -> policies.sql
-- =====================================================================

-- Table 1: writing_articles (imported through the Table Editor)
create table if not exists public.writing_articles (
  id          bigint generated always as identity primary key,
  title       text not null check (length(btrim(title)) > 0),
  outline_url text not null check (outline_url ~* '^https://[^\s]+$'),
  created_at  timestamptz not null default now()
);

-- Table 2: writing_claims
-- Each article can be claimed once. UNIQUE(article_id) enforces this even
-- when two clicks happen at the same moment.
create table if not exists public.writing_claims (
  id           uuid primary key default gen_random_uuid(),
  article_id   bigint not null unique
                 references public.writing_articles(id) on delete restrict,
  status       text not null default 'active'
                 check (status in ('active', 'submitted', 'rejected')),
  claimed_at   timestamptz not null default now(),
  submitted_at timestamptz
);
