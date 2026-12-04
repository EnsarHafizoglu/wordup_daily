-- Seri arkadaşı, Dürt, davet kodu ve seri koruyucu.
--
-- * Seri arkadaşları: iki kullanıcı eşleşir. İkisi de aynı gün o günün
--   durağını (bir diyaloğu) bitirirse ortak seri bir artar.
-- * Dürt: arkadaşın bugünkü durağını bitirmediyse günde bir kez dürtülebilir.
-- * Davet: her kullanıcının 6 haneli bir davet kodu vardır. Kodla gelen yeni
--   kullanıcı ilk durağını bitirince ikisi de 1 seri koruyucu kazanır.
-- * Seri koruyucu: kaçırılan bir günü seriyi bozmadan kurtarır; uygulama
--   açılınca gerekirse kendiliğinden kullanılır.
--
-- Yalnızca yeni tablo/sütun ve fonksiyon ekler; kullanıcı verisi silinmez.

-- ─── Profiller: davet kodu ve seri koruyucu sayısı ─────────────────────────
create or replace function public.generate_invite_code()
returns text
language plpgsql
volatile
set search_path to 'pg_catalog', 'public'
as $function$
declare
    alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    candidate text;
begin
    loop
        candidate := '';
        for i in 1..6 loop
            candidate := candidate
                || substr(alphabet, 1 + floor(random() * length(alphabet))::int, 1);
        end loop;
        exit when not exists (
            select 1 from public.profiles where invite_code = candidate
        );
    end loop;
    return candidate;
end;
$function$;

alter table public.profiles
    add column if not exists invite_code text,
    add column if not exists streak_freezes integer not null default 0;

update public.profiles
set invite_code = public.generate_invite_code()
where invite_code is null;

alter table public.profiles
    alter column invite_code set default public.generate_invite_code(),
    alter column invite_code set not null;

create unique index if not exists profiles_invite_code_key
    on public.profiles (invite_code);

do $$
begin
    if not exists (
        select 1 from pg_constraint
        where conname = 'profiles_streak_freezes_nonnegative'
    ) then
        alter table public.profiles
            add constraint profiles_streak_freezes_nonnegative
            check (streak_freezes >= 0);
    end if;
end $$;

-- Kullanıcılar profilini güncelleyebiliyor; ödül alanlarını yalnızca sunucu
-- fonksiyonları değiştirebilsin.
create or replace function public.protect_profile_reward_fields()
returns trigger
language plpgsql
set search_path to 'pg_catalog', 'public'
as $function$
begin
    if current_setting('wordup.reward_write', true) is distinct from 'on' then
        new.streak_freezes := old.streak_freezes;
        new.invite_code := old.invite_code;
    end if;
    return new;
end;
$function$;

drop trigger if exists protect_profile_reward_fields on public.profiles;
create trigger protect_profile_reward_fields
    before update on public.profiles
    for each row execute function public.protect_profile_reward_fields();

-- ─── Tablolar ─────────────────────────────────────────────────────────────
create table if not exists public.streak_buddies (
    id uuid primary key default gen_random_uuid(),
    user_low uuid not null references public.profiles (id) on delete cascade,
    user_high uuid not null references public.profiles (id) on delete cascade,
    requested_by uuid not null references public.profiles (id) on delete cascade,
    status text not null default 'pending'
        check (status in ('pending', 'active')),
    created_at timestamptz not null default now(),
    accepted_at timestamptz,
    constraint streak_buddies_ordered check (user_low < user_high),
    constraint streak_buddies_pair_key unique (user_low, user_high)
);
create index if not exists streak_buddies_high_idx
    on public.streak_buddies (user_high);

create table if not exists public.streak_nudges (
    id bigint generated always as identity primary key,
    pair_id uuid not null references public.streak_buddies (id) on delete cascade,
    from_user uuid not null references public.profiles (id) on delete cascade,
    to_user uuid not null references public.profiles (id) on delete cascade,
    created_at timestamptz not null default now(),
    seen_at timestamptz
);
create index if not exists streak_nudges_to_user_idx
    on public.streak_nudges (to_user, seen_at);

create table if not exists public.streak_freeze_uses (
    user_id uuid not null references public.profiles (id) on delete cascade,
    day date not null,
    used_at timestamptz not null default now(),
    primary key (user_id, day)
);

create table if not exists public.invites (
    invitee uuid primary key references public.profiles (id) on delete cascade,
    inviter uuid not null references public.profiles (id) on delete cascade,
    created_at timestamptz not null default now(),
    rewarded_at timestamptz,
    constraint invites_not_self check (invitee <> inviter)
);
create index if not exists invites_inviter_idx on public.invites (inviter);

alter table public.streak_buddies enable row level security;
alter table public.streak_nudges enable row level security;
alter table public.streak_freeze_uses enable row level security;
alter table public.invites enable row level security;

-- Okuma: yalnızca kendi kayıtları. Yazma yalnızca aşağıdaki fonksiyonlarla.
drop policy if exists "Own buddy pairs" on public.streak_buddies;
create policy "Own buddy pairs" on public.streak_buddies
    for select to authenticated
    using ((select auth.uid()) in (user_low, user_high));

drop policy if exists "Own nudges" on public.streak_nudges;
create policy "Own nudges" on public.streak_nudges
    for select to authenticated
    using ((select auth.uid()) in (from_user, to_user));

drop policy if exists "Own freeze uses" on public.streak_freeze_uses;
create policy "Own freeze uses" on public.streak_freeze_uses
    for select to authenticated
    using ((select auth.uid()) = user_id);

drop policy if exists "Own invites" on public.invites;
create policy "Own invites" on public.invites
    for select to authenticated
    using ((select auth.uid()) in (invitee, inviter));

-- Dürtmeler uygulama açıkken anında gelsin.
do $$
begin
    if not exists (
        select 1 from pg_publication_tables
        where pubname = 'supabase_realtime'
          and schemaname = 'public'
          and tablename = 'streak_nudges'
    ) then
        alter publication supabase_realtime add table public.streak_nudges;
    end if;
end $$;

-- ─── Yardımcılar ──────────────────────────────────────────────────────────
create or replace function public.user_today(p_user uuid)
returns date
language sql
stable
security definer
set search_path to 'pg_catalog', 'public'
as $function$
    select (now() at time zone coalesce(
        (select time_zone from public.profiles where id = p_user),
        'Europe/Istanbul'))::date;
$function$;

-- Kullanıcının seri günleri: bir durağı bitirdiği günler + seri koruyucuyla
-- kurtarılan günler (kullanıcının kendi saat diliminde).
create or replace function public.streak_days(p_user uuid)
returns table (day date)
language sql
stable
security definer
set search_path to 'pg_catalog', 'public'
as $function$
    select distinct (progress.completed_at at time zone coalesce(
               profile.time_zone, 'Europe/Istanbul'))::date
    from public.user_dialogue_progress progress
    join public.profiles profile on profile.id = progress.user_id
    where progress.user_id = p_user
      and progress.is_completed
      and progress.completed_at is not null
    union
    select freeze.day
    from public.streak_freeze_uses freeze
    where freeze.user_id = p_user;
$function$;

create or replace function public.joint_streak(
    p_user_a uuid,
    p_user_b uuid,
    p_since date
)
returns integer
language plpgsql
stable
security definer
set search_path to 'pg_catalog', 'public'
as $function$
declare
    shared date[];
    cursor_day date := public.user_today(p_user_a);
    streak integer := 0;
begin
    select coalesce(array_agg(a.day), '{}')
    into shared
    from public.streak_days(p_user_a) a
    join public.streak_days(p_user_b) b on b.day = a.day
    where a.day >= p_since;

    if not cursor_day = any(shared) then
        cursor_day := cursor_day - 1;
    end if;
    while cursor_day = any(shared) loop
        streak := streak + 1;
        cursor_day := cursor_day - 1;
    end loop;
    return streak;
end;
$function$;

-- Kaçırılan günleri, yeterli seri koruyucu varsa kurtarır. Seri zaten
-- kopmuşsa (koruyucu sayısı boşluğu kapatmaya yetmiyorsa) hiçbirini harcamaz.
create or replace function public.apply_my_streak_freezes()
returns integer
language plpgsql
security definer
set search_path to 'pg_catalog', 'public'
as $function$
declare
    me uuid := auth.uid();
    today date;
    last_day date;
    gap integer;
    available integer;
begin
    if me is null then
        return 0;
    end if;
    today := public.user_today(me);
    select max(day) into last_day
    from public.streak_days(me)
    where day < today;
    if last_day is null or last_day >= today - 1 then
        return 0;
    end if;
    gap := (today - 1) - last_day;
    select streak_freezes into available
    from public.profiles where id = me for update;
    if coalesce(available, 0) < gap then
        return 0;
    end if;
    insert into public.streak_freeze_uses (user_id, day)
    select me, generate_series(last_day + 1, today - 1, interval '1 day')::date
    on conflict do nothing;
    perform set_config('wordup.reward_write', 'on', true);
    update public.profiles
    set streak_freezes = streak_freezes - gap
    where id = me;
    perform set_config('wordup.reward_write', 'off', true);
    return gap;
end;
$function$;

-- ─── Ekran verisi ─────────────────────────────────────────────────────────
create or replace function public.get_my_social()
returns jsonb
language plpgsql
security definer
set search_path to 'pg_catalog', 'public'
as $function$
declare
    me uuid := auth.uid();
    my_today date;
    used integer;
    result jsonb;
begin
    if me is null then
        raise exception 'not_authenticated' using errcode = '28000';
    end if;
    used := public.apply_my_streak_freezes();
    my_today := public.user_today(me);

    select jsonb_build_object(
        'invite_code', profile.invite_code,
        'streak_freezes', profile.streak_freezes,
        'freezes_used_now', used,
        'freeze_days', coalesce((
            select jsonb_agg(freeze.day order by freeze.day)
            from public.streak_freeze_uses freeze
            where freeze.user_id = me
        ), '[]'::jsonb),
        'me_done_today', exists (
            select 1 from public.streak_days(me) d where d.day = my_today
        ),
        'invited_by', (
            select jsonb_build_object(
                'username', inviter.username,
                'display_name', inviter.display_name,
                'rewarded', invite.rewarded_at is not null)
            from public.invites invite
            join public.profiles inviter on inviter.id = invite.inviter
            where invite.invitee = me
        ),
        'can_redeem_invite', not exists (
                select 1 from public.invites where invitee = me)
            and profile.created_at > now() - interval '7 days',
        'invited_count', (
            select count(*) from public.invites where inviter = me),
        'invited_rewarded_count', (
            select count(*) from public.invites
            where inviter = me and rewarded_at is not null),
        'buddies', coalesce((
            select jsonb_agg(item order by item->>'sort_key')
            from (
                select jsonb_build_object(
                    'pair_id', pair.id,
                    'status', pair.status,
                    'incoming', pair.status = 'pending'
                        and pair.requested_by <> me,
                    'user_id', buddy.id,
                    'username', buddy.username,
                    'display_name', buddy.display_name,
                    'joint_streak', case when pair.status = 'active'
                        then public.joint_streak(
                            me, buddy.id,
                            (pair.accepted_at at time zone coalesce(
                                profile.time_zone, 'Europe/Istanbul'))::date)
                        else 0 end,
                    'buddy_done_today', pair.status = 'active' and exists (
                        select 1 from public.streak_days(buddy.id) d
                        where d.day = public.user_today(buddy.id)),
                    'nudged_today', exists (
                        select 1 from public.streak_nudges nudge
                        where nudge.pair_id = pair.id
                          and nudge.from_user = me
                          and (nudge.created_at at time zone coalesce(
                                buddy.time_zone, 'Europe/Istanbul'))::date
                              = public.user_today(buddy.id)),
                    'sort_key', case
                        when pair.status = 'pending'
                             and pair.requested_by <> me then '0'
                        when pair.status = 'active' then '1'
                        else '2' end || coalesce(buddy.username, '')
                ) as item
                from public.streak_buddies pair
                join public.profiles buddy
                  on buddy.id = case when pair.user_low = me
                                     then pair.user_high else pair.user_low end
                where me in (pair.user_low, pair.user_high)
            ) rows
        ), '[]'::jsonb),
        'nudges', coalesce((
            select jsonb_agg(jsonb_build_object(
                    'id', nudge.id,
                    'username', sender.username,
                    'display_name', sender.display_name,
                    'created_at', nudge.created_at)
                order by nudge.created_at desc)
            from public.streak_nudges nudge
            join public.profiles sender on sender.id = nudge.from_user
            where nudge.to_user = me and nudge.seen_at is null
        ), '[]'::jsonb)
    )
    into result
    from public.profiles profile
    where profile.id = me;

    return result;
end;
$function$;

-- ─── Seri arkadaşı istekleri ──────────────────────────────────────────────
create or replace function public.request_streak_buddy(p_username text)
returns text
language plpgsql
security definer
set search_path to 'pg_catalog', 'public'
as $function$
declare
    me uuid := auth.uid();
    other uuid;
    pair public.streak_buddies;
    active_count integer;
begin
    if me is null then
        raise exception 'not_authenticated' using errcode = '28000';
    end if;
    select id into other from public.profiles
    where username = lower(trim(leading '@' from trim(p_username)));
    if other is null then
        raise exception 'user_not_found' using errcode = 'P0002';
    end if;
    if other = me then
        raise exception 'cannot_add_self' using errcode = '22023';
    end if;

    select count(*) into active_count from public.streak_buddies
    where me in (user_low, user_high);
    if active_count >= 10 then
        raise exception 'too_many_buddies' using errcode = '22023';
    end if;

    select * into pair from public.streak_buddies
    where user_low = least(me, other) and user_high = greatest(me, other);
    if found then
        if pair.status = 'active' then
            return 'already_buddies';
        end if;
        if pair.requested_by <> me then
            -- Karşı taraf zaten istemişti: eşleşme hemen başlar.
            update public.streak_buddies
            set status = 'active', accepted_at = now()
            where id = pair.id;
            return 'active';
        end if;
        return 'pending';
    end if;

    insert into public.streak_buddies (user_low, user_high, requested_by)
    values (least(me, other), greatest(me, other), me);
    return 'pending';
end;
$function$;

create or replace function public.respond_streak_buddy(
    p_pair_id uuid,
    p_accept boolean
)
returns text
language plpgsql
security definer
set search_path to 'pg_catalog', 'public'
as $function$
declare
    me uuid := auth.uid();
begin
    if p_accept then
        update public.streak_buddies
        set status = 'active', accepted_at = now()
        where id = p_pair_id
          and status = 'pending'
          and requested_by <> me
          and me in (user_low, user_high);
        return case when found then 'active' else 'not_found' end;
    end if;
    delete from public.streak_buddies
    where id = p_pair_id and me in (user_low, user_high);
    return case when found then 'removed' else 'not_found' end;
end;
$function$;

create or replace function public.remove_streak_buddy(p_pair_id uuid)
returns text
language sql
security definer
set search_path to 'pg_catalog', 'public'
as $function$
    select public.respond_streak_buddy(p_pair_id, false);
$function$;

-- ─── Dürt ─────────────────────────────────────────────────────────────────
create or replace function public.nudge_streak_buddy(p_pair_id uuid)
returns text
language plpgsql
security definer
set search_path to 'pg_catalog', 'public'
as $function$
declare
    me uuid := auth.uid();
    pair public.streak_buddies;
    other uuid;
    other_today date;
    other_tz text;
begin
    select * into pair from public.streak_buddies
    where id = p_pair_id and status = 'active'
      and me in (user_low, user_high);
    if not found then
        raise exception 'not_buddies' using errcode = 'P0002';
    end if;
    other := case when pair.user_low = me then pair.user_high else pair.user_low end;
    other_today := public.user_today(other);
    select coalesce(time_zone, 'Europe/Istanbul') into other_tz
    from public.profiles where id = other;

    if exists (select 1 from public.streak_days(other) d where d.day = other_today) then
        return 'already_done';
    end if;
    if exists (
        select 1 from public.streak_nudges
        where pair_id = pair.id and from_user = me
          and (created_at at time zone other_tz)::date = other_today
    ) then
        return 'already_nudged';
    end if;
    insert into public.streak_nudges (pair_id, from_user, to_user)
    values (pair.id, me, other);
    return 'nudged';
end;
$function$;

create or replace function public.mark_nudges_seen()
returns void
language sql
security definer
set search_path to 'pg_catalog', 'public'
as $function$
    update public.streak_nudges
    set seen_at = now()
    where to_user = auth.uid() and seen_at is null;
$function$;

-- ─── Davet ────────────────────────────────────────────────────────────────
create or replace function public.grant_invite_reward(p_invitee uuid)
returns boolean
language plpgsql
security definer
set search_path to 'pg_catalog', 'public'
as $function$
declare
    invite public.invites;
begin
    select * into invite from public.invites
    where invitee = p_invitee and rewarded_at is null
    for update;
    if not found then
        return false;
    end if;
    update public.invites set rewarded_at = now() where invitee = p_invitee;
    perform set_config('wordup.reward_write', 'on', true);
    update public.profiles
    set streak_freezes = streak_freezes + 1
    where id in (invite.invitee, invite.inviter);
    perform set_config('wordup.reward_write', 'off', true);
    return true;
end;
$function$;

create or replace function public.redeem_invite_code(p_code text)
returns jsonb
language plpgsql
security definer
set search_path to 'pg_catalog', 'public'
as $function$
declare
    me uuid := auth.uid();
    inviter public.profiles;
    my_created timestamptz;
    rewarded boolean := false;
begin
    if me is null then
        raise exception 'not_authenticated' using errcode = '28000';
    end if;
    select * into inviter from public.profiles
    where invite_code = upper(regexp_replace(coalesce(p_code, ''), '[^A-Za-z0-9]', '', 'g'));
    if not found then
        raise exception 'invalid_code' using errcode = 'P0002';
    end if;
    if inviter.id = me then
        raise exception 'own_code' using errcode = '22023';
    end if;
    if exists (select 1 from public.invites where invitee = me) then
        raise exception 'already_invited' using errcode = '23505';
    end if;
    select created_at into my_created from public.profiles where id = me;
    if my_created < now() - interval '7 days' then
        raise exception 'not_new_user' using errcode = '22023';
    end if;

    insert into public.invites (invitee, inviter) values (me, inviter.id);

    -- Davet eden kişi seri arkadaşı olarak önerilir (kabul edilmeyi bekler).
    insert into public.streak_buddies (user_low, user_high, requested_by)
    values (least(me, inviter.id), greatest(me, inviter.id), inviter.id)
    on conflict (user_low, user_high) do nothing;

    -- İlk durağını zaten bitirdiyse ödül hemen verilir.
    if exists (
        select 1 from public.user_dialogue_progress
        where user_id = me and is_completed
    ) then
        rewarded := public.grant_invite_reward(me);
    end if;

    return jsonb_build_object(
        'username', inviter.username,
        'display_name', inviter.display_name,
        'rewarded', rewarded);
end;
$function$;

-- Davet edilen kişi ilk durağını bitirince iki tarafa da 1 seri koruyucu.
create or replace function public.reward_invite_on_first_stop()
returns trigger
language plpgsql
security definer
set search_path to 'pg_catalog', 'public'
as $function$
begin
    if new.is_completed
       and (tg_op = 'INSERT' or not coalesce(old.is_completed, false)) then
        perform public.grant_invite_reward(new.user_id);
    end if;
    return null;
end;
$function$;

drop trigger if exists reward_invite_on_first_stop on public.user_dialogue_progress;
create trigger reward_invite_on_first_stop
    after insert or update of is_completed on public.user_dialogue_progress
    for each row execute function public.reward_invite_on_first_stop();

-- ─── Yetkiler ─────────────────────────────────────────────────────────────
revoke all on function public.user_today(uuid) from public, anon, authenticated;
revoke all on function public.streak_days(uuid) from public, anon, authenticated;
revoke all on function public.joint_streak(uuid, uuid, date) from public, anon, authenticated;
revoke all on function public.grant_invite_reward(uuid) from public, anon, authenticated;
revoke all on function public.apply_my_streak_freezes() from public, anon;
revoke all on function public.get_my_social() from public, anon;
revoke all on function public.request_streak_buddy(text) from public, anon;
revoke all on function public.respond_streak_buddy(uuid, boolean) from public, anon;
revoke all on function public.remove_streak_buddy(uuid) from public, anon;
revoke all on function public.nudge_streak_buddy(uuid) from public, anon;
revoke all on function public.mark_nudges_seen() from public, anon;
revoke all on function public.redeem_invite_code(text) from public, anon;

grant execute on function public.apply_my_streak_freezes() to authenticated;
grant execute on function public.get_my_social() to authenticated;
grant execute on function public.request_streak_buddy(text) to authenticated;
grant execute on function public.respond_streak_buddy(uuid, boolean) to authenticated;
grant execute on function public.remove_streak_buddy(uuid) to authenticated;
grant execute on function public.nudge_streak_buddy(uuid) to authenticated;
grant execute on function public.mark_nudges_seen() to authenticated;
grant execute on function public.redeem_invite_code(text) to authenticated;
