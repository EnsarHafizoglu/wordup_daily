-- Wordup Daily: öğrenme yolunu kurar. Supabase > SQL Editor'a yapıştırıp Run'a bas.
-- Kullanıcı verisine dokunmaz; eski eşleme yedeklenir. Tekrar çalıştırmak güvenlidir.

create extension if not exists http with schema extensions;


create table if not exists public.learning_units_backup_20261203
  as table public.learning_units with no data;
create table if not exists public.learning_unit_words_backup_20261203
  as table public.learning_unit_words with no data;
alter table public.learning_units_backup_20261203 enable row level security;
alter table public.learning_unit_words_backup_20261203 enable row level security;

create or replace function public.import_learning_path(payload jsonb)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  lvl text := payload->>'level';
  d jsonb;
  pos integer := 0;
  dlg_id bigint;
  unit uuid;
begin
  if lvl is null then
    raise exception 'payload.level eksik';
  end if;

  if not exists (select 1 from learning_units_backup_20261203) then
    insert into learning_units_backup_20261203 select * from learning_units;
    insert into learning_unit_words_backup_20261203 select * from learning_unit_words;
  end if;

  delete from learning_units where level_code = lvl;

  for d in select value from jsonb_array_elements(payload->'dialogues') loop
    pos := pos + 1;
    select id into dlg_id from dialogues where content_key = d->>'key';
    if dlg_id is null then
      insert into dialogues (title, title_tr, level, category, description,
                             sequence_no, is_active, content_key)
      values (d->>'title', d->>'title_tr', lvl, d->>'category', d->>'description',
              (select coalesce(max(sequence_no), 0) + 1 from dialogues where level = lvl),
              true, d->>'key')
      returning id into dlg_id;
    else
      update dialogues
         set title = d->>'title', title_tr = d->>'title_tr', level = lvl,
             category = d->>'category', description = d->>'description',
             is_active = true
       where id = dlg_id;
      delete from dialogue_lines where dialogue_id = dlg_id;
    end if;

    insert into dialogue_lines (dialogue_id, line_no, speaker, text_en, text_tr)
    select dlg_id, l.ord, l.value->>0, l.value->>1, l.value->>2
      from jsonb_array_elements(d->'lines') with ordinality as l(value, ord);

    insert into learning_units (level_code, sequence_no, dialogue_id)
    values (lvl, pos, dlg_id)
    returning id into unit;

    insert into learning_unit_words (unit_id, word_id, sequence_no)
    select unit, w.value::uuid, w.ord
      from jsonb_array_elements_text(d->'word_ids') with ordinality as w(value, ord)
     where exists (select 1 from words where id = w.value::uuid);
  end loop;

  return pos;
end;
$$;

revoke all on function public.import_learning_path(jsonb) from public, anon, authenticated;

-- A2 için eklenen kelimeler (zaten varsa atlanır).
insert into public.words (id, word, meaning_tr, level, example_en, example_tr, category_id, part_of_speech, is_active)
select (w->>'id')::uuid, w->>'word', w->>'meaning_tr', w->>'level', w->>'example_en', w->>'example_tr', w->>'category_id', w->>'part_of_speech', true
  from jsonb_array_elements((select content::jsonb from extensions.http_get('https://raw.githubusercontent.com/ensarhafizoglu/wordup_daily/claude/project-thread-ehp97d/supabase/content/learning_path/A2_words.json'))) w
on conflict do nothing;

-- C2 için eklenen kelimeler (zaten varsa atlanır).
insert into public.words (id, word, meaning_tr, level, example_en, example_tr, category_id, part_of_speech, is_active)
select (w->>'id')::uuid, w->>'word', w->>'meaning_tr', w->>'level', w->>'example_en', w->>'example_tr', w->>'category_id', w->>'part_of_speech', true
  from jsonb_array_elements((select content::jsonb from extensions.http_get('https://raw.githubusercontent.com/ensarhafizoglu/wordup_daily/claude/project-thread-ehp97d/supabase/content/learning_path/C2_words.json'))) w
on conflict do nothing;

select 'A1' as seviye, public.import_learning_path((select content::jsonb from extensions.http_get('https://raw.githubusercontent.com/ensarhafizoglu/wordup_daily/claude/project-thread-ehp97d/supabase/content/learning_path/A1.json')));
select 'A2' as seviye, public.import_learning_path((select content::jsonb from extensions.http_get('https://raw.githubusercontent.com/ensarhafizoglu/wordup_daily/claude/project-thread-ehp97d/supabase/content/learning_path/A2.json')));
select 'B1' as seviye, public.import_learning_path((select content::jsonb from extensions.http_get('https://raw.githubusercontent.com/ensarhafizoglu/wordup_daily/claude/project-thread-ehp97d/supabase/content/learning_path/B1.json')));
select 'B2' as seviye, public.import_learning_path((select content::jsonb from extensions.http_get('https://raw.githubusercontent.com/ensarhafizoglu/wordup_daily/claude/project-thread-ehp97d/supabase/content/learning_path/B2.json')));
select 'C1' as seviye, public.import_learning_path((select content::jsonb from extensions.http_get('https://raw.githubusercontent.com/ensarhafizoglu/wordup_daily/claude/project-thread-ehp97d/supabase/content/learning_path/C1.json')));
select 'C2' as seviye, public.import_learning_path((select content::jsonb from extensions.http_get('https://raw.githubusercontent.com/ensarhafizoglu/wordup_daily/claude/project-thread-ehp97d/supabase/content/learning_path/C2.json')));

select u.level_code, count(distinct u.id) as durak, count(w.word_id) as kelime from public.learning_units u left join public.learning_unit_words w on w.unit_id = u.id group by 1 order by 1;
