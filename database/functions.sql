-- =====================================================================
-- Tariq's MicroTask: secure RPC functions
-- Run second, after schema.sql
-- =====================================================================

-- ---------------------------------------------------------------------
-- get_my_active_writing_claim()
-- Returns the caller's active assignment, or NULL. Identity comes from
-- auth.uid() only; the client cannot pass a user id.
-- ---------------------------------------------------------------------
create or replace function public.get_my_active_writing_claim()
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  select jsonb_build_object(
    'claim_id',    c.id,
    'article_id',  a.id,
    'title',       a.title,
    'outline_url', a.outline_url,
    'claimed_at',  c.claimed_at
  )
  from public.writing_claims c
  join public.writing_articles a on a.id = c.article_id
  where c.user_id = auth.uid()
    and c.status = 'active'
  limit 1
$$;

-- ---------------------------------------------------------------------
-- claim_next_writing_article()
-- Atomically:
--   1. Requires an authenticated user.
--   2. Serialises concurrent requests from the same user (advisory lock),
--      so double-clicks or two tabs cannot create two claims.
--   3. Returns the existing active claim if one exists (no new claim).
--   4. Locks one unclaimed article with FOR UPDATE SKIP LOCKED, so
--      concurrent users pick different rows instead of waiting.
--   5. Inserts the claim. The UNIQUE(article_id) and partial unique
--      index on active user_id are the final guarantees; if a race slips
--      past the locks, the unique_violation is caught and retried.
-- ---------------------------------------------------------------------
create or replace function public.claim_next_writing_article()
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  uid          uuid := auth.uid();
  existing     jsonb;
  picked       public.writing_articles%rowtype;
  new_claim_id uuid;
  new_claimed  timestamptz;
  attempt      int;
begin
  if uid is null then
    raise exception 'AUTH_REQUIRED' using errcode = 'P0001';
  end if;

  -- Serialise claim attempts per user
  perform pg_advisory_xact_lock(hashtextextended(uid::text, 0));

  -- Rule: one active assignment per user. Return it instead of creating another.
  existing := public.get_my_active_writing_claim();
  if existing is not null then
    return jsonb_build_object('status', 'existing') || existing;
  end if;

  for attempt in 1..5 loop
    begin
      select a.* into picked
      from public.writing_articles a
      where not exists (
        select 1 from public.writing_claims c where c.article_id = a.id
      )
      order by a.id
      limit 1
      for update skip locked;

      if not found then
        raise exception 'NO_AVAILABLE_ARTICLES' using errcode = 'P0002';
      end if;

      insert into public.writing_claims (article_id, user_id, status)
      values (picked.id, uid, 'active')
      returning id, claimed_at into new_claim_id, new_claimed;

      return jsonb_build_object(
        'status',      'claimed',
        'claim_id',    new_claim_id,
        'article_id',  picked.id,
        'title',       picked.title,
        'outline_url', picked.outline_url,
        'claimed_at',  new_claimed
      );

    exception
      when unique_violation then
        -- Either the article was just taken by someone else, or this user
        -- just obtained an active claim from a parallel request. Check the
        -- user's state first; otherwise loop and try the next article.
        existing := public.get_my_active_writing_claim();
        if existing is not null then
          return jsonb_build_object('status', 'existing') || existing;
        end if;
    end;
  end loop;

  raise exception 'CLAIM_CONTENTION' using errcode = 'P0003';
end;
$$;

-- ---------------------------------------------------------------------
-- set_writing_claim_status(claim_id, status)
-- Used by the external review workflow ONLY (service_role / admin SQL).
-- Ordinary users cannot call it. The article stays permanently claimed
-- (UNIQUE on article_id), while the writer becomes eligible for another
-- assignment because the claim is no longer 'active'.
-- ---------------------------------------------------------------------
create or replace function public.set_writing_claim_status(
  p_claim_id uuid,
  p_status   text
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if p_status not in ('submitted', 'rejected') then
    raise exception 'INVALID_STATUS' using errcode = 'P0004';
  end if;

  update public.writing_claims
  set status       = p_status,
      submitted_at = case when p_status = 'submitted' then now() else submitted_at end
  where id = p_claim_id
    and status = 'active';

  if not found then
    raise exception 'CLAIM_NOT_ACTIVE' using errcode = 'P0005';
  end if;
end;
$$;

-- ---------------------------------------------------------------------
-- Function permissions
-- ---------------------------------------------------------------------
revoke all on function public.get_my_active_writing_claim() from public, anon;
grant execute on function public.get_my_active_writing_claim() to authenticated;

revoke all on function public.claim_next_writing_article() from public, anon;
grant execute on function public.claim_next_writing_article() to authenticated;

revoke all on function public.set_writing_claim_status(uuid, text) from public, anon, authenticated;
grant execute on function public.set_writing_claim_status(uuid, text) to service_role;
