-- WordUp Daily: standalone catalog for fixed English phrases.
-- Run in Supabase SQL Editor. This does not modify public.words or dialogues.

CREATE TABLE IF NOT EXISTS public.fixed_phrases (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    phrase_en TEXT NOT NULL,
    meaning_tr TEXT NOT NULL,
    level TEXT NOT NULL
        CHECK (level IN ('A1', 'A2', 'B1', 'B2', 'C1', 'C2')),
    example_en TEXT,
    example_tr TEXT,
    pronunciation TEXT,
    usage_note TEXT,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    CONSTRAINT uq_fixed_phrases_phrase_level UNIQUE (phrase_en, level)
);

CREATE INDEX IF NOT EXISTS idx_fixed_phrases_active_level
    ON public.fixed_phrases(level)
    WHERE is_active = TRUE;

DROP TRIGGER IF EXISTS trg_fixed_phrases_updated_at
    ON public.fixed_phrases;
CREATE TRIGGER trg_fixed_phrases_updated_at
    BEFORE UPDATE ON public.fixed_phrases
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.fixed_phrases ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Anyone can read active fixed phrases"
    ON public.fixed_phrases;
CREATE POLICY "Anyone can read active fixed phrases"
    ON public.fixed_phrases
    FOR SELECT TO anon, authenticated
    USING (is_active = TRUE);

DROP POLICY IF EXISTS "Only admins can manage fixed phrases"
    ON public.fixed_phrases;
CREATE POLICY "Only admins can manage fixed phrases"
    ON public.fixed_phrases
    FOR ALL TO authenticated
    USING (public.is_admin())
    WITH CHECK (public.is_admin());

GRANT SELECT ON public.fixed_phrases TO anon, authenticated;

NOTIFY pgrst, 'reload schema';

-- Example: get a random active phrase for the learner's current CEFR level.
-- SELECT *
-- FROM public.fixed_phrases
-- WHERE level = 'A1' AND is_active = TRUE
-- ORDER BY random()
-- LIMIT 1;
