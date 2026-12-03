-- Günde bir yeni durak.
-- Bir durağın diyaloğu bugün bitirildiyse, sıradaki durağın diyaloğu
-- kullanıcının yerel gece yarısına kadar kapalı kalır.
-- Bu dosya bir önceki "yol kullanıcının seviyesinden başlar" düzeltmesini de
-- içerir; tek başına çalıştırılması yeterlidir. Kullanıcı verisi silinmez.

-- 1) Günün sınırı için kullanıcının saat dilimi (varsayılan Türkiye).
alter table public.profiles
    add column if not exists time_zone text not null default 'Europe/Istanbul';

-- 2) Tamamlanma zamanını sunucu belirler: cihaz saatini değiştirerek ya da
--    geçmiş bir tarih göndererek günlük sınır atlatılamaz. İlk tamamlanma
--    zamanı sonradan değişmez.
create or replace function public.stamp_dialogue_completion()
returns trigger
language plpgsql
set search_path to 'pg_catalog', 'public'
as $function$
begin
    if new.is_completed then
        if tg_op = 'UPDATE' and old.is_completed and old.completed_at is not null then
            new.completed_at := old.completed_at;
        else
            new.completed_at := now();
        end if;
    end if;
    return new;
end;
$function$;

drop trigger if exists stamp_dialogue_completion on public.user_dialogue_progress;
create trigger stamp_dialogue_completion
    before insert or update on public.user_dialogue_progress
    for each row execute function public.stamp_dialogue_completion();

-- 3) Diyalog kilidi: yol kullanıcının seviyesinden başlar, sırayla açılır ve
--    bir önceki durak BUGÜN bitirildiyse sıradaki yarına kadar kapalı kalır.
create or replace function public.is_learning_unit_dialogue_unlocked(p_dialogue_id text)
returns boolean
language sql
stable
security definer
set search_path to 'pg_catalog', 'public', 'auth'
as $function$
    with profile_context as (
        select profile_level.sort_order as start_order,
               (now() at time zone coalesce(profile.time_zone, 'Europe/Istanbul'))::date
                   as today,
               coalesce(profile.time_zone, 'Europe/Istanbul') as tz
        from public.profiles profile
        join public.dialogue_levels profile_level
          on profile_level.code = profile.level
        where profile.id = auth.uid()
    ),
    unit_row as (
        select unit.id,
               unit.dialogue_id,
               unit.sequence_no,
               unit_level.sort_order as unit_level_order
        from public.learning_units unit
        join public.dialogue_levels unit_level
          on unit_level.code = unit.level_code
        where unit.dialogue_id::text = p_dialogue_id
    ),
    current_unit as (
        select unit_row.*, profile_context.start_order,
               profile_context.today, profile_context.tz
        from unit_row
        cross join profile_context
        where unit_row.unit_level_order >= profile_context.start_order
    ),
    eligible_unit as (
        select current_unit.*
        from current_unit
        where exists (
            select 1
            from public.learning_unit_words required_word
            where required_word.unit_id = current_unit.id
        )
          and not exists (
              select 1
              from public.learning_unit_words required_word
              where required_word.unit_id = current_unit.id
                and not exists (
                    select 1
                    from public.user_word_progress progress
                    where progress.user_id = auth.uid()
                      and progress.word_id = required_word.word_id
                      and progress.status in ('learning', 'review', 'mastered')
                )
          )
    )
    select auth.uid() is not null
       and (
            -- Below the learner's level: not on their path, always open.
            (exists (select 1 from unit_row)
             and exists (select 1 from profile_context)
             and not exists (select 1 from current_unit))
            -- Already finished: open for replay.
            or exists (
                select 1
                from public.user_dialogue_progress done
                where done.user_id = auth.uid()
                  and done.dialogue_id::text = p_dialogue_id
                  and done.is_completed = true
            )
            or (
                exists (select 1 from eligible_unit)
                and not exists (
                    select 1
                    from current_unit current
                    cross join lateral (
                        select previous_unit.id,
                               previous_unit.dialogue_id
                        from public.learning_units previous_unit
                        join public.dialogue_levels previous_level
                          on previous_level.code = previous_unit.level_code
                        where previous_level.sort_order >= current.start_order
                          and (
                              previous_level.sort_order < current.unit_level_order
                              or (
                                  previous_level.sort_order = current.unit_level_order
                                  and previous_unit.sequence_no < current.sequence_no
                              )
                          )
                        order by previous_level.sort_order desc,
                                 previous_unit.sequence_no desc
                        limit 1
                    ) predecessor
                    where not exists (
                        select 1
                        from public.user_dialogue_progress dialogue_progress
                        where dialogue_progress.user_id = auth.uid()
                          and dialogue_progress.dialogue_id::text =
                              predecessor.dialogue_id::text
                          and dialogue_progress.is_completed = true
                          -- Günde bir yeni durak: önceki durak bugünden önce
                          -- bitirilmiş olmalı.
                          and (
                              dialogue_progress.completed_at is null
                              or (dialogue_progress.completed_at at time zone current.tz)::date
                                 < current.today
                          )
                    )
                )
            )
       );
$function$;
