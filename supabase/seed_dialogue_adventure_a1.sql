-- Starter A1 path. Run after 20261025000000_dialogue_adventure_schema.sql
-- and 20261023000000_learning_content_catalog.sql.

INSERT INTO public.dialogue_locations
    (id, title_tr, title_en, description_tr, description_en, icon_key)
VALUES
    ('cafe', 'Kafe', 'Cafe', 'Bir kafede yer bul ve sohbete başla.', 'Find a seat and start a conversation in a cafe.', 'local_cafe'),
    ('taxi', 'Taksi', 'Taxi', 'Şehir içinde yolculuk et.', 'Get around town by taxi.', 'local_taxi'),
    ('park', 'Park', 'Park', 'Yeni biriyle tanış ve sohbet et.', 'Meet someone new and have a conversation.', 'park')
ON CONFLICT (id) DO UPDATE SET
    title_tr = EXCLUDED.title_tr,
    title_en = EXCLUDED.title_en,
    description_tr = EXCLUDED.description_tr,
    description_en = EXCLUDED.description_en,
    icon_key = EXCLUDED.icon_key,
    is_active = TRUE;

INSERT INTO public.dialogue_level_locations
    (level_code, location_id, sequence_no, unlock_after_location_id)
VALUES
    ('A1', 'cafe', 1, NULL),
    ('A1', 'taxi', 2, 'cafe'),
    ('A1', 'park', 3, 'taxi')
ON CONFLICT (level_code, location_id) DO UPDATE SET
    sequence_no = EXCLUDED.sequence_no,
    unlock_after_location_id = EXCLUDED.unlock_after_location_id,
    is_active = TRUE;

INSERT INTO public.dialogue_scenarios
    (id, level_code, location_id, sequence_no, title_tr, title_en,
     briefing_tr, briefing_en, objective_tr, objective_en,
     unlock_after_scenario_id, reward_xp)
VALUES
    ('a1_cafe_find_seat', 'A1', 'cafe', 1,
     'İçeri gir, yer bul', 'Find a seat',
     'Kafede boş bir yer olup olmadığını kibarca sor.', 'Politely ask if a seat is free.',
     'Yer soran kısa bir diyalog kur.', 'Have a short conversation to ask for a seat.',
     NULL, 10),
    ('a1_taxi_destination', 'A1', 'taxi', 1,
     'Rotanı anlat', 'Tell the driver where to go',
     'Taksiye bin ve gideceğin yeri şoföre söyle.', 'Get in a taxi and tell the driver your destination.',
     'Gideceğin yeri basitçe ifade et.', 'Clearly state where you want to go.',
     NULL, 10),
    ('a1_park_meet_someone', 'A1', 'park', 1,
     'Yeni biriyle tanış', 'Meet someone new',
     'Parkta kısa bir sohbetle yeni biriyle tanış.', 'Meet someone new with a short conversation in the park.',
     'Kendini tanıt ve karşı tarafa adını sor.', 'Introduce yourself and ask the other person’s name.',
     NULL, 10)
ON CONFLICT (id) DO UPDATE SET
    level_code = EXCLUDED.level_code,
    location_id = EXCLUDED.location_id,
    sequence_no = EXCLUDED.sequence_no,
    title_tr = EXCLUDED.title_tr,
    title_en = EXCLUDED.title_en,
    briefing_tr = EXCLUDED.briefing_tr,
    briefing_en = EXCLUDED.briefing_en,
    objective_tr = EXCLUDED.objective_tr,
    objective_en = EXCLUDED.objective_en,
    unlock_after_scenario_id = EXCLUDED.unlock_after_scenario_id,
    reward_xp = EXCLUDED.reward_xp,
    is_active = TRUE;

-- Stable content keys keep this seed compatible with bigint or text dialogue IDs.
UPDATE public.dialogues AS d
SET content_key = CASE lower(COALESCE(to_jsonb(d)->>'title_en', to_jsonb(d)->>'title', ''))
        WHEN 'is this seat taken?' THEN 'dlg_seat_taken'
        WHEN 'meeting someone new' THEN 'dlg_meeting'
        ELSE d.content_key
    END,
    scenario_id = CASE lower(COALESCE(to_jsonb(d)->>'title_en', to_jsonb(d)->>'title', ''))
        WHEN 'is this seat taken?' THEN 'a1_cafe_find_seat'
        WHEN 'meeting someone new' THEN 'a1_park_meet_someone'
        ELSE d.scenario_id
    END
WHERE lower(COALESCE(to_jsonb(d)->>'title_en', to_jsonb(d)->>'title', ''))
    IN ('is this seat taken?', 'meeting someone new');

-- Taxi dialogue is authored in the database. Generate an ID when the existing
-- project uses bigint; preserve slug IDs on projects whose id column is text.
DO $$
DECLARE
    v_dialogue_id public.dialogues.id%TYPE;
    v_id_type TEXT;
    v_title_column TEXT;
    v_title_tr_column TEXT;
    v_scenario_column TEXT;
    v_lines_order_column TEXT;
    v_quiz_order_column TEXT;
    v_dialogue_sequence_no INTEGER;
    v_columns TEXT[] := ARRAY['content_key'];
    v_values TEXT[] := ARRAY[quote_literal('dlg_taxi_pickup')];
    v_updates TEXT[] := ARRAY[]::TEXT[];
    v_insert_sql TEXT;
BEGIN
    SELECT data_type INTO v_id_type
    FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'dialogues' AND column_name = 'id';

    SELECT CASE
        WHEN EXISTS (SELECT 1 FROM information_schema.columns
                     WHERE table_schema='public' AND table_name='dialogues' AND column_name='title_en')
            THEN 'title_en'
        ELSE 'title'
    END INTO v_title_column;
    SELECT CASE
        WHEN EXISTS (SELECT 1 FROM information_schema.columns
                     WHERE table_schema='public' AND table_name='dialogues' AND column_name='title_tr')
            THEN 'title_tr'
        WHEN EXISTS (SELECT 1 FROM information_schema.columns
                     WHERE table_schema='public' AND table_name='dialogues' AND column_name='category')
            THEN 'category'
        ELSE NULL
    END INTO v_title_tr_column;
    SELECT CASE
        WHEN EXISTS (SELECT 1 FROM information_schema.columns
                     WHERE table_schema='public' AND table_name='dialogues' AND column_name='scenario')
            THEN 'scenario'
        ELSE 'description'
    END INTO v_scenario_column;

    v_columns := array_append(v_columns, format('%I', v_title_column));
    v_values := array_append(v_values, quote_literal('Getting a Taxi'));
    v_updates := array_append(v_updates,
        format('%I = EXCLUDED.%I', v_title_column, v_title_column));
    IF v_title_tr_column IS NOT NULL THEN
        v_columns := array_append(v_columns, format('%I', v_title_tr_column));
        v_values := array_append(v_values, quote_literal('Taksi çağırma'));
        v_updates := array_append(v_updates,
            format('%I = EXCLUDED.%I', v_title_tr_column, v_title_tr_column));
    END IF;
    v_columns := array_append(v_columns, format('%I', v_scenario_column));
    v_values := array_append(v_values,
        quote_literal('Bir taksiye binip gideceğin yeri şoföre söylüyorsun.'));
    v_updates := array_append(v_updates,
        format('%I = EXCLUDED.%I', v_scenario_column, v_scenario_column));

    v_columns := array_append(v_columns, 'level');
    v_values := array_append(v_values, quote_literal('A1'));
    v_updates := array_append(v_updates, 'level = EXCLUDED.level');
    IF EXISTS (SELECT 1 FROM information_schema.columns
               WHERE table_schema='public' AND table_name='dialogues'
                 AND column_name='linked_word_keys') THEN
        v_columns := array_append(v_columns, 'linked_word_keys');
        v_values := array_append(v_values, 'ARRAY[]::TEXT[]');
        v_updates := array_append(v_updates,
            'linked_word_keys = EXCLUDED.linked_word_keys');
    END IF;
    IF EXISTS (SELECT 1 FROM information_schema.columns
               WHERE table_schema='public' AND table_name='dialogues'
                 AND column_name='sequence_no') THEN
        SELECT COALESCE(
            (SELECT d.sequence_no
             FROM public.dialogues d
             WHERE d.content_key = 'dlg_taxi_pickup'),
            (SELECT COALESCE(MAX(d.sequence_no), 0) + 1
             FROM public.dialogues d
             WHERE d.level = 'A1')
        ) INTO v_dialogue_sequence_no;
        v_columns := array_append(v_columns, 'sequence_no');
        v_values := array_append(v_values, v_dialogue_sequence_no::TEXT);
        v_updates := array_append(v_updates, 'sequence_no = EXCLUDED.sequence_no');
    END IF;
    IF EXISTS (SELECT 1 FROM information_schema.columns
               WHERE table_schema='public' AND table_name='dialogues'
                 AND column_name='is_active') THEN
        v_columns := array_append(v_columns, 'is_active');
        v_values := array_append(v_values, 'TRUE');
        v_updates := array_append(v_updates, 'is_active = EXCLUDED.is_active');
    END IF;
    v_columns := array_append(v_columns, 'scenario_id');
    v_values := array_append(v_values, quote_literal('a1_taxi_destination'));
    v_updates := array_append(v_updates, 'scenario_id = EXCLUDED.scenario_id');

    IF v_id_type IN ('text', 'character varying', 'character') THEN
        v_columns := array_append(v_columns, 'id');
        v_values := array_append(v_values, quote_literal('dlg_taxi_pickup'));
    END IF;

    v_insert_sql := format(
        'INSERT INTO public.dialogues (%s) VALUES (%s) '
        'ON CONFLICT (content_key) WHERE content_key IS NOT NULL '
        'DO UPDATE SET %s RETURNING id',
        array_to_string(v_columns, ', '),
        array_to_string(v_values, ', '),
        array_to_string(v_updates, ', ')
    );
    EXECUTE v_insert_sql INTO v_dialogue_id;

    SELECT column_name INTO v_lines_order_column
    FROM information_schema.columns
    WHERE table_schema='public' AND table_name='dialogue_lines'
      AND column_name IN ('order_index', 'line_no')
    ORDER BY CASE column_name WHEN 'order_index' THEN 0 ELSE 1 END
    LIMIT 1;
    IF v_lines_order_column IS NULL THEN
        RAISE EXCEPTION 'dialogue_lines tablosunda order_index veya line_no bulunamadı';
    END IF;

    EXECUTE format($query$
        INSERT INTO public.dialogue_lines
            (dialogue_id, %1$I, speaker, text_en, text_tr)
        SELECT $1, new_line.line_no, new_line.speaker,
               new_line.text_en, new_line.text_tr
        FROM (VALUES
            (0, 'Driver', 'Hi. Where are you heading?', 'Merhaba. Nereye gidiyorsunuz?'),
            (1, 'You', 'Could you take me to the city center, please?', 'Beni şehir merkezine götürebilir misiniz, lütfen?'),
            (2, 'Driver', 'Of course. Do you have a preferred route?', 'Elbette. Tercih ettiğiniz bir rota var mı?'),
            (3, 'You', 'The quickest route is fine, thanks.', 'En hızlı rota uygun, teşekkürler.')
        ) AS new_line(line_no, speaker, text_en, text_tr)
        WHERE NOT EXISTS (
            SELECT 1 FROM public.dialogue_lines existing
            WHERE existing.dialogue_id = $1
              AND existing.%1$I = new_line.line_no
        )
    $query$, v_lines_order_column) USING v_dialogue_id;

    IF to_regclass('public.dialogue_quiz_questions') IS NOT NULL THEN
      SELECT column_name INTO v_quiz_order_column
      FROM information_schema.columns
      WHERE table_schema='public' AND table_name='dialogue_quiz_questions'
        AND column_name IN (
            'order_index', 'question_no', 'question_index', 'question_order',
            'sequence_no', 'position', 'sort_order'
        )
      ORDER BY CASE column_name
          WHEN 'order_index' THEN 0
          WHEN 'question_no' THEN 1
          WHEN 'question_index' THEN 2
          WHEN 'question_order' THEN 3
          WHEN 'sequence_no' THEN 4
          WHEN 'position' THEN 5
          ELSE 6
      END
      LIMIT 1;
    END IF;
    IF v_quiz_order_column IS NOT NULL
       AND EXISTS (SELECT 1 FROM information_schema.columns
                   WHERE table_schema='public' AND table_name='dialogue_quiz_questions'
                     AND column_name='prompt')
       AND EXISTS (SELECT 1 FROM information_schema.columns
                   WHERE table_schema='public' AND table_name='dialogue_quiz_questions'
                     AND column_name='options')
       AND EXISTS (SELECT 1 FROM information_schema.columns
                   WHERE table_schema='public' AND table_name='dialogue_quiz_questions'
                     AND column_name='correct_index')
       AND EXISTS (SELECT 1 FROM information_schema.columns
                   WHERE table_schema='public' AND table_name='dialogue_quiz_questions'
                     AND column_name='explanation') THEN
        EXECUTE format($query$
            INSERT INTO public.dialogue_quiz_questions
                (dialogue_id, %1$I, prompt, options, correct_index, explanation)
            SELECT $1, 0, '“Where are you heading?” ne demektir?',
                   ARRAY['Nereden geliyorsunuz?', 'Nereye gidiyorsunuz?', 'Ne zaman dönüyorsunuz?', 'Kimi bekliyorsunuz?']::TEXT[],
                   1, '“Where are you heading?” gidilecek yeri sorar.'
            WHERE NOT EXISTS (
                SELECT 1 FROM public.dialogue_quiz_questions existing
                WHERE existing.dialogue_id = $1
                  AND (existing.%1$I = 0 OR existing.prompt = '“Where are you heading?” ne demektir?')
            )
        $query$, v_quiz_order_column) USING v_dialogue_id;
    ELSE
        RAISE NOTICE 'Diyalog ve replikleri eklendi. Mevcut quiz tablosu tanınan sıra kolonlarından birini içermiyor; quiz daha sonra şemaya göre eklenecek.';
    END IF;
END $$;
