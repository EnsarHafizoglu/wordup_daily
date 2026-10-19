-- Persist one activity row per user, Turkish calendar day, and word so
-- retried requests cannot inflate daily progress.
CREATE TABLE IF NOT EXISTS public.daily_word_activity (
    user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    activity_date DATE NOT NULL,
    word_id UUID NOT NULL REFERENCES public.words(id) ON DELETE CASCADE,
    is_new BOOLEAN NOT NULL DEFAULT false,
    correct BOOLEAN NOT NULL DEFAULT false,
    studied_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (user_id, activity_date, word_id)
);

ALTER TABLE public.daily_word_activity ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view their own daily word activity"
    ON public.daily_word_activity;
CREATE POLICY "Users can view their own daily word activity"
    ON public.daily_word_activity
    FOR SELECT TO authenticated
    USING (auth.uid() = user_id);

REVOKE ALL ON TABLE public.daily_word_activity FROM anon, authenticated;
GRANT SELECT ON TABLE public.daily_word_activity TO authenticated;

-- Preserve today's already-synced answers when enabling idempotent writes.
INSERT INTO public.daily_word_activity (
    user_id, activity_date, word_id, is_new, correct, studied_at
)
SELECT
    progress.user_id,
    timezone('Europe/Istanbul', progress.last_reviewed_at)::date,
    progress.word_id,
    timezone('Europe/Istanbul', progress.created_at)::date =
        timezone('Europe/Istanbul', now())::date,
    false,
    progress.last_reviewed_at
FROM public.user_word_progress AS progress
WHERE progress.last_reviewed_at IS NOT NULL
  AND timezone('Europe/Istanbul', progress.last_reviewed_at)::date =
      timezone('Europe/Istanbul', now())::date
ON CONFLICT (user_id, activity_date, word_id) DO NOTHING;

-- Some existing projects have daily_activity from the initial schema, before
-- goal tracking added these columns.
ALTER TABLE public.daily_activity
    ADD COLUMN IF NOT EXISTS new_words_count INTEGER NOT NULL DEFAULT 0
        CHECK (new_words_count >= 0),
    ADD COLUMN IF NOT EXISTS daily_goal INTEGER NOT NULL DEFAULT 10
        CHECK (daily_goal >= 1);

-- Repair today's legacy counters from the distinct answered-word rows. This
-- removes old duplicate increments without changing historical activity rows.
UPDATE public.daily_activity AS activity
SET
    studied_count = (
        SELECT COUNT(*)::INTEGER
        FROM public.daily_word_activity AS word_activity
        WHERE word_activity.user_id = activity.user_id
          AND word_activity.activity_date = activity.activity_date
    ),
    new_words_count = (
        SELECT COUNT(*)::INTEGER
        FROM public.daily_word_activity AS word_activity
        WHERE word_activity.user_id = activity.user_id
          AND word_activity.activity_date = activity.activity_date
          AND word_activity.is_new
    )
WHERE activity.activity_date = timezone('Europe/Istanbul', now())::date;

CREATE OR REPLACE FUNCTION public.record_daily_activity(
    p_word_id UUID,
    p_correct BOOLEAN DEFAULT false,
    p_is_new BOOLEAN DEFAULT false,
    p_daily_goal INTEGER DEFAULT 10
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    inserted_rows INTEGER;
    today_in_turkey DATE := timezone('Europe/Istanbul', now())::date;
BEGIN
    IF auth.uid() IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    INSERT INTO public.daily_word_activity (
        user_id, activity_date, word_id, is_new, correct, studied_at
    )
    VALUES (
        auth.uid(), today_in_turkey, p_word_id,
        COALESCE(p_is_new, false), COALESCE(p_correct, false), now()
    )
    ON CONFLICT (user_id, activity_date, word_id) DO NOTHING;

    GET DIAGNOSTICS inserted_rows = ROW_COUNT;
    IF inserted_rows = 0 THEN
        RETURN;
    END IF;

    INSERT INTO public.daily_activity (
        user_id, activity_date, studied_count, correct_count,
        new_words_count, daily_goal
    )
    VALUES (
        auth.uid(), today_in_turkey, 1,
        CASE WHEN COALESCE(p_correct, false) THEN 1 ELSE 0 END,
        CASE WHEN COALESCE(p_is_new, false) THEN 1 ELSE 0 END,
        GREATEST(COALESCE(p_daily_goal, 10), 1)
    )
    ON CONFLICT (user_id, activity_date) DO UPDATE SET
        studied_count = public.daily_activity.studied_count + 1,
        correct_count = public.daily_activity.correct_count +
            CASE WHEN COALESCE(p_correct, false) THEN 1 ELSE 0 END,
        new_words_count = public.daily_activity.new_words_count +
            CASE WHEN COALESCE(p_is_new, false) THEN 1 ELSE 0 END,
        daily_goal = GREATEST(COALESCE(p_daily_goal, 10), 1);
END;
$$;

REVOKE ALL ON FUNCTION public.record_daily_activity(UUID, BOOLEAN, BOOLEAN, INTEGER)
    FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.record_daily_activity(UUID, BOOLEAN, BOOLEAN, INTEGER)
    TO authenticated;

NOTIFY pgrst, 'reload schema';
