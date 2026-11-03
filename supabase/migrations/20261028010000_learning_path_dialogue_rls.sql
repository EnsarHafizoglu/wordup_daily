-- BACKUP FIRST: take a Supabase backup before applying this migration.
-- Enforce the learning-unit gate on dialogue rows and child content.
-- Existing unlinked legacy dialogues remain readable; no catalog data is changed.

BEGIN;

CREATE OR REPLACE FUNCTION public.is_learning_unit_dialogue(
    p_dialogue_id TEXT
)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.learning_units unit
        WHERE unit.dialogue_id::TEXT = p_dialogue_id
    );
$$;

CREATE OR REPLACE FUNCTION public.is_learning_unit_dialogue_unlocked(
    p_dialogue_id TEXT
)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, auth
AS $$
    WITH profile_context AS (
        SELECT profile_level.sort_order AS level_cap_order
        FROM public.profiles profile
        JOIN public.dialogue_levels profile_level
          ON profile_level.code = profile.level
        WHERE profile.id = auth.uid()
    ), current_unit AS (
        SELECT unit.id,
               unit.dialogue_id,
               unit.sequence_no,
               unit_level.sort_order AS unit_level_order,
               profile_context.level_cap_order
        FROM public.learning_units unit
        JOIN public.dialogue_levels unit_level
          ON unit_level.code = unit.level_code
        CROSS JOIN profile_context
        WHERE unit.dialogue_id::TEXT = p_dialogue_id
          AND unit_level.sort_order <= profile_context.level_cap_order
    ), eligible_unit AS (
        SELECT current_unit.*
        FROM current_unit
        WHERE EXISTS (
            SELECT 1
            FROM public.learning_unit_words required_word
            WHERE required_word.unit_id = current_unit.id
        )
          AND NOT EXISTS (
            SELECT 1
            FROM public.learning_unit_words required_word
            WHERE required_word.unit_id = current_unit.id
              AND NOT EXISTS (
                  SELECT 1
                  FROM public.user_word_progress progress
                  WHERE progress.user_id = auth.uid()
                    AND progress.word_id = required_word.word_id
                    AND progress.status IN ('learning', 'review', 'mastered')
              )
          )
    )
    SELECT auth.uid() IS NOT NULL
       AND EXISTS (SELECT 1 FROM eligible_unit)
       AND NOT EXISTS (
            SELECT 1
            FROM current_unit current
            CROSS JOIN LATERAL (
                SELECT previous_unit.id,
                       previous_unit.dialogue_id
                FROM public.learning_units previous_unit
                JOIN public.dialogue_levels previous_level
                  ON previous_level.code = previous_unit.level_code
                WHERE previous_level.sort_order <= current.level_cap_order
                  AND (
                      previous_level.sort_order < current.unit_level_order
                      OR (
                          previous_level.sort_order = current.unit_level_order
                          AND previous_unit.sequence_no < current.sequence_no
                      )
                  )
                ORDER BY previous_level.sort_order DESC,
                         previous_unit.sequence_no DESC
                LIMIT 1
            ) predecessor
            WHERE NOT EXISTS (
                SELECT 1
                FROM public.user_dialogue_progress dialogue_progress
                WHERE dialogue_progress.user_id = auth.uid()
                  AND dialogue_progress.dialogue_id::TEXT = predecessor.dialogue_id::TEXT
                  AND dialogue_progress.is_completed = TRUE
            )
            OR NOT EXISTS (
                SELECT 1
                FROM public.learning_unit_words previous_word
                WHERE previous_word.unit_id = predecessor.id
            )
            OR EXISTS (
                SELECT 1
                FROM public.learning_unit_words previous_word
                WHERE previous_word.unit_id = predecessor.id
                  AND NOT EXISTS (
                      SELECT 1
                      FROM public.user_word_progress progress
                      WHERE progress.user_id = auth.uid()
                        AND progress.word_id = previous_word.word_id
                        AND progress.status IN ('learning', 'review', 'mastered')
                  )
            )
            OR NOT EXISTS (
                SELECT 1
                FROM public.dialogues previous_dialogue
                WHERE previous_dialogue.id = predecessor.dialogue_id
                  AND previous_dialogue.is_active = TRUE
            )
       );
$$;

REVOKE ALL ON FUNCTION public.is_learning_unit_dialogue(TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.is_learning_unit_dialogue(TEXT)
    TO anon, authenticated;
REVOKE ALL ON FUNCTION public.is_learning_unit_dialogue_unlocked(TEXT)
    FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.is_learning_unit_dialogue_unlocked(TEXT)
    TO anon, authenticated;

ALTER TABLE public.dialogues ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.dialogue_lines ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.dialogue_quiz_questions ENABLE ROW LEVEL SECURITY;

-- Restrictive policies AND with existing public-read and admin policies.
-- Admins retain preview access; unlinked legacy dialogue content stays readable.
DROP POLICY IF EXISTS "Learning path gates dialogue catalog"
    ON public.dialogues;
CREATE POLICY "Learning path gates dialogue catalog"
    ON public.dialogues AS RESTRICTIVE FOR SELECT TO anon, authenticated
    USING (
        public.is_admin()
        OR (
            is_active = TRUE
            AND (
                NOT public.is_learning_unit_dialogue(dialogues.id::TEXT)
                OR public.is_learning_unit_dialogue_unlocked(dialogues.id::TEXT)
            )
        )
    );

DROP POLICY IF EXISTS "Learning path gates dialogue lines"
    ON public.dialogue_lines;
CREATE POLICY "Learning path gates dialogue lines"
    ON public.dialogue_lines AS RESTRICTIVE FOR SELECT TO anon, authenticated
    USING (
        public.is_admin()
        OR EXISTS (
            SELECT 1
            FROM public.dialogues dialogue
            WHERE dialogue.id = dialogue_id
              AND dialogue.is_active = TRUE
              AND (
                  NOT public.is_learning_unit_dialogue(dialogue.id::TEXT)
                  OR public.is_learning_unit_dialogue_unlocked(dialogue.id::TEXT)
              )
        )
    );

DROP POLICY IF EXISTS "Learning path gates dialogue quizzes"
    ON public.dialogue_quiz_questions;
CREATE POLICY "Learning path gates dialogue quizzes"
    ON public.dialogue_quiz_questions AS RESTRICTIVE FOR SELECT TO anon, authenticated
    USING (
        public.is_admin()
        OR EXISTS (
            SELECT 1
            FROM public.dialogues dialogue
            WHERE dialogue.id = dialogue_id
              AND dialogue.is_active = TRUE
              AND (
                  NOT public.is_learning_unit_dialogue(dialogue.id::TEXT)
                  OR public.is_learning_unit_dialogue_unlocked(dialogue.id::TEXT)
              )
        )
    );

COMMIT;
