-- Centralize the vocabulary catalog in Supabase and persist daily activity.
CREATE TABLE IF NOT EXISTS public.categories (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL UNIQUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

ALTER TABLE public.words
    ADD COLUMN IF NOT EXISTS category_id TEXT REFERENCES public.categories(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS part_of_speech TEXT NOT NULL DEFAULT 'kelime';

CREATE INDEX IF NOT EXISTS idx_words_category_id ON public.words(category_id);

ALTER TABLE public.categories ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Anyone can read categories" ON public.categories;
CREATE POLICY "Anyone can read categories"
    ON public.categories FOR SELECT TO anon, authenticated USING (true);

DROP POLICY IF EXISTS "Only admins can manage categories" ON public.categories;
CREATE POLICY "Only admins can manage categories"
    ON public.categories FOR ALL TO authenticated
    USING (public.is_admin()) WITH CHECK (public.is_admin());

CREATE TABLE IF NOT EXISTS public.daily_activity (
    user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    activity_date DATE NOT NULL DEFAULT CURRENT_DATE,
    studied_count INTEGER NOT NULL DEFAULT 0 CHECK (studied_count >= 0),
    correct_count INTEGER NOT NULL DEFAULT 0 CHECK (correct_count >= 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    PRIMARY KEY (user_id, activity_date)
);

ALTER TABLE public.daily_activity ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view their own daily activity" ON public.daily_activity;
CREATE POLICY "Users can view their own daily activity"
    ON public.daily_activity FOR SELECT TO authenticated
    USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can create their own daily activity" ON public.daily_activity;
CREATE POLICY "Users can create their own daily activity"
    ON public.daily_activity FOR INSERT TO authenticated
    WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can update their own daily activity" ON public.daily_activity;
CREATE POLICY "Users can update their own daily activity"
    ON public.daily_activity FOR UPDATE TO authenticated
    USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

DROP TRIGGER IF EXISTS trg_daily_activity_updated_at ON public.daily_activity;
CREATE TRIGGER trg_daily_activity_updated_at
    BEFORE UPDATE ON public.daily_activity
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE INDEX IF NOT EXISTS idx_daily_activity_user_date
    ON public.daily_activity(user_id, activity_date DESC);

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
