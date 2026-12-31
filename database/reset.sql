-- =====================================================================
-- Run this ONCE before the other SQL files if you already ran the old
-- version. It removes the old claims table and functions. Articles are kept.
-- =====================================================================
drop function if exists public.claim_next_writing_article();
drop function if exists public.get_my_active_writing_claim();
drop function if exists public.set_writing_claim_status(uuid, text);
drop table if exists public.writing_claims;
