-- =====================================================================
-- Tariq's MicroTask: claim function
-- Order: after schema.sql
-- =====================================================================

-- claim_next_writing_article()
-- Reserves the lowest-numbered unclaimed article and returns it.
-- FOR UPDATE SKIP LOCKED lets simultaneous calls pick different rows
-- instead of waiting. UNIQUE(article_id) is the final guarantee: if two
-- calls still collide, the loser retries and gets the next article.
create or replace function public.claim_next_writing_article()
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  picked       public.writing_articles%rowtype;
  new_claim_id uuid;
  new_claimed  timestamptz;
  attempt      int;
begin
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

      insert into public.writing_claims (article_id)
      values (picked.id)
      returning id, claimed_at into new_claim_id, new_claimed;

      return jsonb_build_object(
        'claim_id',    new_claim_id,
        'article_id',  picked.id,
        'title',       picked.title,
        'outline_url', picked.outline_url,
        'claimed_at',  new_claimed
      );

    exception
      when unique_violation then
        null; -- another request took this article; loop and try the next one
    end;
  end loop;

  raise exception 'CLAIM_CONTENTION' using errcode = 'P0003';
end;
$$;

-- set_writing_claim_status(claim_id, status)
-- For the review process only (service_role / SQL Editor as admin).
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

-- Permissions: anyone using the site (anon key) may claim.
-- Only the service role may change status.
revoke all on function public.claim_next_writing_article() from public;
grant execute on function public.claim_next_writing_article() to anon, authenticated;

revoke all on function public.set_writing_claim_status(uuid, text) from public, anon, authenticated;
grant execute on function public.set_writing_claim_status(uuid, text) to service_role;
