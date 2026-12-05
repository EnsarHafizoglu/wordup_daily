-- Yayına hazırlık: kullanılmayan nesneleri temizle, fonksiyon yetkilerini daralt,
-- hesap silme (mağaza zorunluluğu) ekle.

-- 1) Uygulamanın kullanmadığı içerik tabloları: API'den kaldırılıp arşiv şemasına
--    taşınır (veri kaybolmaz, istemciden erişilemez).
create schema if not exists archive;
revoke all on schema archive from public, anon, authenticated;

alter table public.dialogues drop constraint if exists dialogues_scenario_id_fkey;
alter table public.dialogues drop column if exists scenario_id;

alter table public.daily_dialogues set schema archive;
alter table public.dialogue_quiz_questions set schema archive;
alter table public.dialogue_scenarios set schema archive;
alter table public.dialogue_level_locations set schema archive;
alter table public.dialogue_locations set schema archive;

-- Eski yedek tabloları (aynı veri canlı tablolarda var).
drop table if exists public.learning_units_backup_20261203;
drop table if exists public.learning_unit_words_backup_20261203;

-- Kullanılmayan fonksiyonlar.
drop policy if exists "Learning path gates dialogue quizzes" on archive.dialogue_quiz_questions;
drop function if exists public.get_learning_path(text);
drop function if exists public.import_learning_path(jsonb);
drop function if exists public.record_daily_activity(boolean);
drop function if exists public.is_learning_unit_dialogue_unlocked(text);
drop function if exists public.is_learning_unit_dialogue(text);

-- 2) search_path sabitle.
alter function public.set_updated_at() set search_path = public;

-- 3) SECURITY DEFINER fonksiyonları yalnızca gereken rollere aç.
do $$
declare f record;
begin
  for f in
    select p.oid::regprocedure as sig
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and p.prosecdef
  loop
    execute format('revoke all on function %s from public, anon, authenticated', f.sig);
  end loop;
end $$;

-- İstemcinin çağırdığı RPC'ler (oturum açmış / anonim oturumlu kullanıcı).
grant execute on function public.claim_username(text, text) to authenticated;
grant execute on function public.get_my_social() to authenticated;
grant execute on function public.mark_nudges_seen() to authenticated;
grant execute on function public.nudge_streak_buddy(uuid) to authenticated;
grant execute on function public.record_daily_activity(uuid, boolean, boolean, integer) to authenticated;
grant execute on function public.redeem_invite_code(text) to authenticated;
grant execute on function public.remove_streak_buddy(uuid) to authenticated;
grant execute on function public.request_streak_buddy(text) to authenticated;
grant execute on function public.respond_streak_buddy(uuid, boolean) to authenticated;
-- Kullanıcı adı müsaitliği giriş öncesinde de sorulabilir.
grant execute on function public.is_username_available(text) to anon, authenticated;
-- RLS politikaları is_admin() çağırır.
grant execute on function public.is_admin() to anon, authenticated;

-- 4) Hesap silme: kullanıcı kendi hesabını ve tüm verisini kalıcı olarak siler.
--    Kullanıcı verisi tabloları auth.users/profiles üzerinden ON DELETE CASCADE.
create or replace function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = public, auth
as $$
declare uid uuid := auth.uid();
begin
  if uid is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  delete from auth.users where id = uid;
end;
$$;
revoke all on function public.delete_my_account() from public, anon, authenticated;
grant execute on function public.delete_my_account() to authenticated;
