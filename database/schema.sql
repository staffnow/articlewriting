-- =====================================================================
-- Tariq's MicroTask: core schema
-- Run first in the Supabase SQL Editor (order: schema -> functions -> policies)
-- =====================================================================

-- ---------------------------------------------------------------------
-- Table 1: writing_articles
-- Imported by the administrator through the Supabase Table Editor.
-- ---------------------------------------------------------------------
create table if not exists public.writing_articles (
  id          bigint generated always as identity primary key,
  title       text not null check (length(btrim(title)) > 0),
  outline_url text not null check (outline_url ~* '^https://[^\s]+$'),
  created_at  timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- Table 2: writing_claims
-- status: active | submitted | rejected
-- ---------------------------------------------------------------------
create table if not exists public.writing_claims (
  id           uuid primary key default gen_random_uuid(),
  article_id   bigint not null
                 references public.writing_articles(id) on delete restrict,
  user_id      uuid not null
                 references auth.users(id) on delete cascade,
  status       text not null default 'active'
                 check (status in ('active', 'submitted', 'rejected')),
  claimed_at   timestamptz not null default now(),
  submitted_at timestamptz,

  -- An article can be claimed only once, ever. A submitted or rejected
  -- claim keeps its article permanently unavailable to everyone else.
  constraint writing_claims_article_unique unique (article_id)
);

-- At most one ACTIVE claim per user. Submitted/rejected claims are unrestricted.
create unique index if not exists writing_claims_one_active_per_user
  on public.writing_claims (user_id)
  where status = 'active';

-- Lookup index for "my claims"
create index if not exists writing_claims_user_idx
  on public.writing_claims (user_id, status);
