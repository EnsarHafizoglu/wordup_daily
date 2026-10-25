-- WordUp Daily: return one random item for a selected CEFR level.
-- Run after the existing learning_content_catalog schema migration.
--
-- content_type must be 'dialogue' or 'collocation'. Collocations are the
-- existing words rows whose category_id is 'collocations'.

CREATE OR REPLACE FUNCTION public.get_random_learning_content(
    p_level TEXT,
    p_content_type TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
VOLATILE
SECURITY INVOKER
SET search_path = public, pg_temp
AS $$
DECLARE
    selected_content JSONB;
    normalized_level TEXT := upper(trim(p_level));
    normalized_type TEXT := lower(trim(p_content_type));
BEGIN
    IF normalized_level NOT IN ('A1', 'A2', 'B1', 'B2', 'C1', 'C2') THEN
        RAISE EXCEPTION 'Unsupported CEFR level: %', p_level
            USING ERRCODE = '22023';
    END IF;

    IF normalized_type = 'dialogue' THEN
        SELECT jsonb_build_object(
            'content_type', 'dialogue',
            'id', d.id,
            'title_en', d.title_en,
            'title_tr', d.title_tr,
            'scenario', d.scenario,
            'level', d.level,
            'linked_word_keys', d.linked_word_keys,
            'lines', COALESCE((
                SELECT jsonb_agg(
                    jsonb_build_object(
                        'id', line.id,
                        'order_index', line.order_index,
                        'speaker', line.speaker,
                        'text_en', line.text_en,
                        'text_tr', line.text_tr,
                        'usage_note', line.usage_note
                    ) ORDER BY line.order_index
                )
                FROM public.dialogue_lines AS line
                WHERE line.dialogue_id = d.id
            ), '[]'::JSONB),
            'quiz', COALESCE((
                SELECT jsonb_agg(
                    jsonb_build_object(
                        'id', question.id,
                        'order_index', question.order_index,
                        'prompt', question.prompt,
                        'options', question.options,
                        'correct_index', question.correct_index,
                        'explanation', question.explanation
                    ) ORDER BY question.order_index
                )
                FROM public.dialogue_quiz_questions AS question
                WHERE question.dialogue_id = d.id
            ), '[]'::JSONB)
        )
        INTO selected_content
        FROM public.dialogues AS d
        WHERE d.level = normalized_level
          AND d.is_active = TRUE
        ORDER BY random()
        LIMIT 1;
    ELSIF normalized_type IN ('collocation', 'phrase', 'fixed_phrase') THEN
        SELECT jsonb_build_object(
            'content_type', 'collocation',
            'id', w.id,
            'catalog_key', w.catalog_key,
            'text_en', w.word,
            'text_tr', w.meaning_tr,
            'level', w.level,
            'example_en', w.example_en,
            'example_tr', w.example_tr,
            'pronunciation', w.pronunciation,
            'usage_note', w.usage_note
        )
        INTO selected_content
        FROM public.words AS w
        WHERE w.level = normalized_level
          AND w.category_id = 'collocations'
          AND w.is_active = TRUE
        ORDER BY random()
        LIMIT 1;
    ELSE
        RAISE EXCEPTION 'Unsupported content type: %', p_content_type
            USING ERRCODE = '22023';
    END IF;

    -- No match for this level is returned as SQL NULL; the app can show an
    -- empty-state or use its bundled fallback catalog.
    RETURN selected_content;
END;
$$;

REVOKE ALL ON FUNCTION public.get_random_learning_content(TEXT, TEXT)
    FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_random_learning_content(TEXT, TEXT)
    TO anon, authenticated;

NOTIFY pgrst, 'reload schema';

-- Example calls:
-- SELECT public.get_random_learning_content('A1', 'dialogue');
-- SELECT public.get_random_learning_content('A2', 'collocation');
-- Supabase RPC: get_random_learning_content({ p_level: 'A1', p_content_type: 'dialogue' })
