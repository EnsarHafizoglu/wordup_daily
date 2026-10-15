-- Store daily learning activity using the Turkish calendar day so the home
-- screen's daily goal and streak match the learner's local day.
CREATE OR REPLACE FUNCTION public.record_daily_activity(p_correct BOOLEAN DEFAULT false)
RETURNS VOID
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = public
AS $$
BEGIN
    IF auth.uid() IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    INSERT INTO public.daily_activity (user_id, activity_date, studied_count, correct_count)
    VALUES (
        auth.uid(),
        timezone('Europe/Istanbul', now())::date,
        1,
        CASE WHEN p_correct THEN 1 ELSE 0 END
    )
    ON CONFLICT (user_id, activity_date) DO UPDATE SET
        studied_count = daily_activity.studied_count + 1,
        correct_count = daily_activity.correct_count + CASE WHEN p_correct THEN 1 ELSE 0 END;
END;
$$;

GRANT EXECUTE ON FUNCTION public.record_daily_activity(BOOLEAN) TO authenticated;
