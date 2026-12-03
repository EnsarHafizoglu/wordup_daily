-- Öğrenme yolu artık kullanıcının seviyesinden başlayıp yukarı doğru ilerliyor.
-- Sunucudaki diyalog kilidi de aynı kuralı izlemeli:
--   * Kullanıcının seviyesinin ALTINDAKİ duraklar yolda değil, kilitlemez.
--   * Kullanıcının seviyesi ve ÜSTÜNDEKİ duraklar sırayla açılır.
--   * Tamamlanmış bir diyalog her zaman tekrar açılabilir.
-- Yolda olmayan (alt seviye) diyaloglar herkese açık kalır.

create or replace function public.is_learning_unit_dialogue_unlocked(p_dialogue_id text)
returns boolean
language sql
stable
security definer
set search_path to 'pg_catalog', 'public', 'auth'
as $function$
    with profile_context as (
        select profile_level.sort_order as start_order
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
        select unit_row.*, profile_context.start_order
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
                    )
                )
            )
       );
$function$;
