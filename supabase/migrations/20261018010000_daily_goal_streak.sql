ALTER TABLE public.daily_activity
    ADD COLUMN IF NOT EXISTS new_words_count INTEGER NOT NULL DEFAULT 0
        CHECK (new_words_count >= 0),
    ADD COLUMN IF NOT EXISTS daily_goal INTEGER NOT NULL DEFAULT 10
        CHECK (daily_goal >= 1);

DROP FUNCTION IF EXISTS public.record_daily_activity(BOOLEAN);

CREATE OR REPLACE FUNCTION public.record_daily_activity(
    p_correct BOOLEAN DEFAULT false,
    p_is_new BOOLEAN DEFAULT false,
    p_daily_goal INTEGER DEFAULT 10
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = public
AS $$
BEGIN
    IF auth.uid() IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    INSERT INTO public.daily_activity (
        user_id, activity_date, studied_count, correct_count,
        new_words_count, daily_goal
    )
    VALUES (
        auth.uid(),
        timezone('Europe/Istanbul', now())::date,
        1,
        CASE WHEN p_correct THEN 1 ELSE 0 END,
        CASE WHEN p_is_new THEN 1 ELSE 0 END,
        GREATEST(p_daily_goal, 1)
    )
    ON CONFLICT (user_id, activity_date) DO UPDATE SET
        studied_count = daily_activity.studied_count + 1,
        correct_count = daily_activity.correct_count + CASE WHEN p_correct THEN 1 ELSE 0 END,
        new_words_count = daily_activity.new_words_count + CASE WHEN p_is_new THEN 1 ELSE 0 END,
        daily_goal = GREATEST(p_daily_goal, 1);
END;
$$;

GRANT EXECUTE ON FUNCTION public.record_daily_activity(BOOLEAN, BOOLEAN, INTEGER)
    TO authenticated;
