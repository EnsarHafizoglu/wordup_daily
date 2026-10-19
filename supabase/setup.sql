-- WordUp Daily complete Supabase setup.
-- Run this entire file once in Supabase SQL Editor.
-- Includes the idempotent schema migrations followed by the vocabulary seed.

-- Migration 20261013000000_initial_schema.sql
-- ============================================================================
-- WORDUP DAILY — PostgreSQL / Supabase Veritabanı Şeması (Aşama 2)
-- Sürüm: 20261013000000_initial_schema.sql
-- ============================================================================

-- 1. Eklentiler
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- 2. Ortak Yardımcı Fonksiyon: Otomatik updated_at güncelleme
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.updated_at = timezone('utc'::text, now());
    RETURN NEW;
END;
$$;

-- ============================================================================
-- 3. user_roles: Güvenli Sunucu Taraflı Rol Tablosu
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.user_roles (
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    role TEXT NOT NULL CHECK (role IN ('admin', 'moderator')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    PRIMARY KEY (user_id, role)
);

COMMENT ON TABLE public.user_roles IS 'Sunucu taraflı yetkili kullanıcı rolleri tablosu. İstemciden manipüle edilemez.';

-- is_admin() Güvenlik Fonksiyonu (SECURITY DEFINER + Sabit search_path)
CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS boolean
LANGUAGE sql
SECURITY DEFINER
STABLE
SET search_path = public
AS $$
    SELECT EXISTS (
        SELECT 1 FROM public.user_roles
        WHERE user_id = auth.uid() AND role = 'admin'
    );
$$;

-- ============================================================================
-- 4. words: Merkezi İngilizce Kelime Havuzu
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.words (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    word TEXT NOT NULL UNIQUE,
    meaning_tr TEXT NOT NULL,
    level TEXT NOT NULL CHECK (level IN ('A1', 'A2', 'B1', 'B2', 'C1', 'C2')),
    example_en TEXT NOT NULL,
    example_tr TEXT NOT NULL,
    pronunciation TEXT,
    is_active BOOLEAN NOT NULL DEFAULT true,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

COMMENT ON TABLE public.words IS 'Merkezi İngilizce kelime havuzu. Kelime kimliği kalıcıdır, pasife alınabilir.';

CREATE INDEX IF NOT EXISTS idx_words_level ON public.words(level) WHERE is_active = true;
CREATE INDEX IF NOT EXISTS idx_words_word ON public.words(word);
CREATE INDEX IF NOT EXISTS idx_words_is_active ON public.words(is_active);
CREATE INDEX IF NOT EXISTS idx_words_updated_at ON public.words(updated_at);

DROP TRIGGER IF EXISTS trg_words_updated_at ON public.words;
CREATE TRIGGER trg_words_updated_at
    BEFORE UPDATE ON public.words
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- ============================================================================
-- 5. profiles: Kullanıcı Profilleri (auth.users ile 1-e-1 ilişkili)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    display_name TEXT,
    level TEXT NOT NULL DEFAULT 'A1' CHECK (level IN ('A1', 'A2', 'B1', 'B2', 'C1', 'C2')),
    daily_goal INTEGER NOT NULL DEFAULT 10 CHECK (daily_goal > 0 AND daily_goal <= 100),
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

COMMENT ON TABLE public.profiles IS 'Supabase Auth ile senkronize çalışan kullanıcı profil tablosu.';

DROP TRIGGER IF EXISTS trg_profiles_updated_at ON public.profiles;
CREATE TRIGGER trg_profiles_updated_at
    BEFORE UPDATE ON public.profiles
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- ============================================================================
-- 6. app_settings: Kullanıcı Ayarları ve Tercihleri
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.app_settings (
    user_id UUID PRIMARY KEY REFERENCES public.profiles(id) ON DELETE CASCADE,
    theme_mode TEXT NOT NULL DEFAULT 'system' CHECK (theme_mode IN ('system', 'light', 'dark')),
    notifications_enabled BOOLEAN NOT NULL DEFAULT true,
    widget_refresh_interval_hours INTEGER NOT NULL DEFAULT 2 CHECK (widget_refresh_interval_hours >= 1 AND widget_refresh_interval_hours <= 24),
    daily_reminder_time TIME DEFAULT '09:00:00',
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

COMMENT ON TABLE public.app_settings IS 'Kullanıcıya özel tema, bildirim ve widget yenileme tercihleri.';

DROP TRIGGER IF EXISTS trg_app_settings_updated_at ON public.app_settings;
CREATE TRIGGER trg_app_settings_updated_at
    BEFORE UPDATE ON public.app_settings
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- ============================================================================
-- 7. auth.users Otomatik Profil & Ayar Tetikleyicisi
-- ============================================================================
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    INSERT INTO public.profiles (id, display_name, level, daily_goal)
    VALUES (
        NEW.id,
        COALESCE(
            NEW.raw_user_meta_data->>'full_name',
            NEW.raw_user_meta_data->>'name',
            split_part(NEW.email, '@', 1)
        ),
        'A1',
        10
    )
    ON CONFLICT (id) DO NOTHING;

    INSERT INTO public.app_settings (user_id)
    VALUES (NEW.id)
    ON CONFLICT (user_id) DO NOTHING;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- ============================================================================
-- 8. user_word_progress: Kişiselleştirilmiş Öğrenme & Tekrar Kayıtları
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.user_word_progress (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    word_id UUID NOT NULL REFERENCES public.words(id) ON DELETE CASCADE,
    status TEXT NOT NULL DEFAULT 'new' CHECK (status IN ('new', 'learning', 'review', 'mastered')),
    correct_count INTEGER NOT NULL DEFAULT 0 CHECK (correct_count >= 0),
    incorrect_count INTEGER NOT NULL DEFAULT 0 CHECK (incorrect_count >= 0),
    last_reviewed_at TIMESTAMPTZ,
    next_review_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    interval_days INTEGER NOT NULL DEFAULT 0 CHECK (interval_days >= 0),
    review_streak INTEGER NOT NULL DEFAULT 0 CHECK (review_streak >= 0),
    ease_factor DOUBLE PRECISION NOT NULL DEFAULT 2.5 CHECK (ease_factor >= 1.3),
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    CONSTRAINT uq_user_word_progress UNIQUE (user_id, word_id)
);

COMMENT ON TABLE public.user_word_progress IS 'Aralıklı tekrar algoritmasının (SM-2 temelli) kullanıcı kelime ilerleme tablosu.';

CREATE INDEX IF NOT EXISTS idx_progress_user_next_review ON public.user_word_progress(user_id, next_review_at);
CREATE INDEX IF NOT EXISTS idx_progress_user_status ON public.user_word_progress(user_id, status);
CREATE INDEX IF NOT EXISTS idx_progress_updated_at ON public.user_word_progress(user_id, updated_at);

DROP TRIGGER IF EXISTS trg_user_word_progress_updated_at ON public.user_word_progress;
CREATE TRIGGER trg_user_word_progress_updated_at
    BEFORE UPDATE ON public.user_word_progress
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- ============================================================================
-- 9. favorites: Kullanıcı Favori Kelimeleri
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.favorites (
    user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    word_id UUID NOT NULL REFERENCES public.words(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    PRIMARY KEY (user_id, word_id)
);

COMMENT ON TABLE public.favorites IS 'Kullanıcıların yıldızladığı favori kelimeler tablosu.';

CREATE INDEX IF NOT EXISTS idx_favorites_user_id ON public.favorites(user_id);

-- ============================================================================
-- 10. custom_word_lists: Kullanıcının Özel Kelime Listeleri
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.custom_word_lists (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    name TEXT NOT NULL CHECK (char_length(name) >= 1 AND char_length(name) <= 100),
    description TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

COMMENT ON TABLE public.custom_word_lists IS 'Kullanıcının oluşturduğu özel kelime listeleri başlıkları.';

CREATE INDEX IF NOT EXISTS idx_custom_lists_user_id ON public.custom_word_lists(user_id);

DROP TRIGGER IF EXISTS trg_custom_word_lists_updated_at ON public.custom_word_lists;
CREATE TRIGGER trg_custom_word_lists_updated_at
    BEFORE UPDATE ON public.custom_word_lists
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- ============================================================================
-- 11. custom_word_list_items: Özel Listelere Eklenen Kelimeler
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.custom_word_list_items (
    list_id UUID NOT NULL REFERENCES public.custom_word_lists(id) ON DELETE CASCADE,
    word_id UUID NOT NULL REFERENCES public.words(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    PRIMARY KEY (list_id, word_id)
);

COMMENT ON TABLE public.custom_word_list_items IS 'Özel listeler ile kelimeler arasındaki ilişki tablosu.';

CREATE INDEX IF NOT EXISTS idx_custom_list_items_list_id ON public.custom_word_list_items(list_id);

-- ============================================================================
-- 12. ROW LEVEL SECURITY (RLS) GÜVENLİK POLİTİKALARI
-- ============================================================================

ALTER TABLE public.user_roles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.words ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.app_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_word_progress ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.favorites ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.custom_word_lists ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.custom_word_list_items ENABLE ROW LEVEL SECURITY;

-- 12.1 user_roles Güvenlik Politikaları
DROP POLICY IF EXISTS "Admins can view and manage user roles" ON public.user_roles;
CREATE POLICY "Admins can view and manage user roles"
    ON public.user_roles
    FOR ALL
    TO authenticated
    USING (public.is_admin())
    WITH CHECK (public.is_admin());

DROP POLICY IF EXISTS "Users can view their own roles" ON public.user_roles;
CREATE POLICY "Users can view their own roles"
    ON public.user_roles
    FOR SELECT
    TO authenticated
    USING (auth.uid() = user_id);

-- 12.2 words Güvenlik Politikaları
DROP POLICY IF EXISTS "Anyone can read active words" ON public.words;
CREATE POLICY "Anyone can read active words"
    ON public.words
    FOR SELECT
    TO anon, authenticated
    USING (is_active = true OR public.is_admin());

DROP POLICY IF EXISTS "Only admins can insert words" ON public.words;
CREATE POLICY "Only admins can insert words"
    ON public.words
    FOR INSERT
    TO authenticated
    WITH CHECK (public.is_admin());

DROP POLICY IF EXISTS "Only admins can update words" ON public.words;
CREATE POLICY "Only admins can update words"
    ON public.words
    FOR UPDATE
    TO authenticated
    USING (public.is_admin())
    WITH CHECK (public.is_admin());

DROP POLICY IF EXISTS "Only admins can delete words" ON public.words;
CREATE POLICY "Only admins can delete words"
    ON public.words
    FOR DELETE
    TO authenticated
    USING (public.is_admin());

-- 12.3 profiles Güvenlik Politikaları
DROP POLICY IF EXISTS "Users can read their own profile" ON public.profiles;
CREATE POLICY "Users can read their own profile"
    ON public.profiles
    FOR SELECT
    TO authenticated
    USING (auth.uid() = id OR public.is_admin());

DROP POLICY IF EXISTS "Users can update their own profile" ON public.profiles;
CREATE POLICY "Users can update their own profile"
    ON public.profiles
    FOR UPDATE
    TO authenticated
    USING (auth.uid() = id)
    WITH CHECK (auth.uid() = id);

DROP POLICY IF EXISTS "Users can create their own profile" ON public.profiles;
CREATE POLICY "Users can create their own profile"
    ON public.profiles
    FOR INSERT
    TO authenticated
    WITH CHECK (auth.uid() = id);

-- 12.4 app_settings Güvenlik Politikaları
DROP POLICY IF EXISTS "Users can view their own settings" ON public.app_settings;
CREATE POLICY "Users can view their own settings"
    ON public.app_settings
    FOR SELECT
    TO authenticated
    USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can insert their own settings" ON public.app_settings;
CREATE POLICY "Users can insert their own settings"
    ON public.app_settings
    FOR INSERT
    TO authenticated
    WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can update their own settings" ON public.app_settings;
CREATE POLICY "Users can update their own settings"
    ON public.app_settings
    FOR UPDATE
    TO authenticated
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);

-- 12.5 user_word_progress Güvenlik Politikaları
DROP POLICY IF EXISTS "Users can view their own progress" ON public.user_word_progress;
CREATE POLICY "Users can view their own progress"
    ON public.user_word_progress
    FOR SELECT
    TO authenticated
    USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can insert their own progress" ON public.user_word_progress;
CREATE POLICY "Users can insert their own progress"
    ON public.user_word_progress
    FOR INSERT
    TO authenticated
    WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can update their own progress" ON public.user_word_progress;
CREATE POLICY "Users can update their own progress"
    ON public.user_word_progress
    FOR UPDATE
    TO authenticated
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can delete their own progress" ON public.user_word_progress;
CREATE POLICY "Users can delete their own progress"
    ON public.user_word_progress
    FOR DELETE
    TO authenticated
    USING (auth.uid() = user_id);

-- 12.6 favorites Güvenlik Politikaları
DROP POLICY IF EXISTS "Users can view their own favorites" ON public.favorites;
CREATE POLICY "Users can view their own favorites"
    ON public.favorites
    FOR SELECT
    TO authenticated
    USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can add words to favorites" ON public.favorites;
CREATE POLICY "Users can add words to favorites"
    ON public.favorites
    FOR INSERT
    TO authenticated
    WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can remove words from favorites" ON public.favorites;
CREATE POLICY "Users can remove words from favorites"
    ON public.favorites
    FOR DELETE
    TO authenticated
    USING (auth.uid() = user_id);

-- 12.7 custom_word_lists Güvenlik Politikaları
DROP POLICY IF EXISTS "Users can view their own lists" ON public.custom_word_lists;
CREATE POLICY "Users can view their own lists"
    ON public.custom_word_lists
    FOR SELECT
    TO authenticated
    USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can create their own lists" ON public.custom_word_lists;
CREATE POLICY "Users can create their own lists"
    ON public.custom_word_lists
    FOR INSERT
    TO authenticated
    WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can update their own lists" ON public.custom_word_lists;
CREATE POLICY "Users can update their own lists"
    ON public.custom_word_lists
    FOR UPDATE
    TO authenticated
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can delete their own lists" ON public.custom_word_lists;
CREATE POLICY "Users can delete their own lists"
    ON public.custom_word_lists
    FOR DELETE
    TO authenticated
    USING (auth.uid() = user_id);

-- 12.8 custom_word_list_items Güvenlik Politikaları
DROP POLICY IF EXISTS "Users can view items in their own lists" ON public.custom_word_list_items;
CREATE POLICY "Users can view items in their own lists"
    ON public.custom_word_list_items
    FOR SELECT
    TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.custom_word_lists
            WHERE id = custom_word_list_items.list_id AND user_id = auth.uid()
        )
    );

DROP POLICY IF EXISTS "Users can insert items to their own lists" ON public.custom_word_list_items;
CREATE POLICY "Users can insert items to their own lists"
    ON public.custom_word_list_items
    FOR INSERT
    TO authenticated
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.custom_word_lists
            WHERE id = custom_word_list_items.list_id AND user_id = auth.uid()
        )
    );

DROP POLICY IF EXISTS "Users can delete items from their own lists" ON public.custom_word_list_items;
CREATE POLICY "Users can delete items from their own lists"
    ON public.custom_word_list_items
    FOR DELETE
    TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.custom_word_lists
            WHERE id = custom_word_list_items.list_id AND user_id = auth.uid()
        )
    );

-- Migration 20261014000000_vocabulary_sync.sql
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
    new_words_count INTEGER NOT NULL DEFAULT 0 CHECK (new_words_count >= 0),
    daily_goal INTEGER NOT NULL DEFAULT 10 CHECK (daily_goal >= 1),
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    PRIMARY KEY (user_id, activity_date)
);

ALTER TABLE public.daily_activity
    ADD COLUMN IF NOT EXISTS new_words_count INTEGER NOT NULL DEFAULT 0
        CHECK (new_words_count >= 0),
    ADD COLUMN IF NOT EXISTS daily_goal INTEGER NOT NULL DEFAULT 10
        CHECK (daily_goal >= 1);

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

GRANT EXECUTE ON FUNCTION public.record_daily_activity(BOOLEAN, BOOLEAN, INTEGER) TO authenticated;

-- Idempotent per-word daily activity. This is also installed by the
-- 20261019000000_idempotent_daily_word_activity migration.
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
    ON public.daily_word_activity FOR SELECT TO authenticated
    USING (auth.uid() = user_id);
REVOKE ALL ON TABLE public.daily_word_activity FROM anon, authenticated;
GRANT SELECT ON TABLE public.daily_word_activity TO authenticated;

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

-- Vocabulary seed
-- WordUp Daily catalog. Apply migrations first, then run this seed in Supabase SQL Editor.
-- Safe to re-run: categories and words are upserted by their stable keys.

INSERT INTO public.categories (id, name) VALUES
    ('daily_life', 'Günlük Hayat'),
    ('work_career', 'İş ve Kariyer'),
    ('education', 'Eğitim'),
    ('travel', 'Seyahat'),
    ('food_drink', 'Yiyecek ve İçecek'),
    ('technology', 'Teknoloji'),
    ('health', 'Sağlık'),
    ('emotions', 'Duygular'),
    ('verbs', 'Fiiller'),
    ('adjectives', 'Sıfatlar')
ON CONFLICT (id) DO UPDATE SET name = EXCLUDED.name;

INSERT INTO public.words (word, meaning_tr, level, example_en, example_tr, pronunciation, is_active, category_id, part_of_speech) VALUES
    ('hello', 'merhaba', 'A1', 'Hello! How are you today?', 'Merhaba! Bugün nasılsın?', '/həˈloʊ/', true, 'daily_life', 'ünlem'),
    ('goodbye', 'hoşça kal', 'A1', 'Goodbye! See you tomorrow.', 'Hoşça kal! Yarın görüşürüz.', '/ˌɡʊdˈbaɪ/', true, 'daily_life', 'ünlem'),
    ('please', 'lütfen', 'A1', 'Can you help me, please?', 'Bana yardım eder misin, lütfen?', '/pliːz/', true, 'daily_life', 'zarf'),
    ('thank you', 'teşekkür ederim', 'A1', 'Thank you for your help.', 'Yardımın için teşekkür ederim.', '/ˈθæŋk juː/', true, 'daily_life', 'ifade'),
    ('name', 'isim; ad', 'A1', 'My name is Emma.', 'Benim adım Emma.', '/neɪm/', true, 'daily_life', 'isim'),
    ('family', 'aile', 'A1', 'My family has four members.', 'Ailem dört kişiden oluşuyor.', '/ˈfæm.ɪ.li/', true, 'daily_life', 'isim'),
    ('house', 'ev', 'A1', 'We live in a small house.', 'Küçük bir evde yaşıyoruz.', '/haʊs/', true, 'daily_life', 'isim'),
    ('eat', 'yemek', 'A1', 'I eat breakfast every morning.', 'Her sabah kahvaltı yaparım.', '/iːt/', true, 'verbs', 'fiil'),
    ('drink', 'içmek', 'A1', 'I drink a glass of water.', 'Bir bardak su içiyorum.', '/drɪŋk/', true, 'food_drink', 'fiil'),
    ('water', 'su', 'A1', 'Drink plenty of water every day.', 'Her gün bol su için.', '/ˈwɔː.tər/', true, 'food_drink', 'isim'),
    ('big', 'büyük', 'A1', 'The elephant is very big.', 'Fil çok büyük.', '/bɪɡ/', true, 'adjectives', 'sıfat'),
    ('small', 'küçük', 'A1', 'She has a small cat.', 'Küçük bir kedisi var.', '/smɔːl/', true, 'adjectives', 'sıfat'),
    ('good', 'iyi', 'A1', 'He is a good student.', 'İyi bir öğrenci.', '/ɡʊd/', true, 'adjectives', 'sıfat'),
    ('bad', 'kötü', 'A1', 'The weather is bad today.', 'Bugün hava kötü.', '/bæd/', true, 'adjectives', 'sıfat'),
    ('happy', 'mutlu', 'A1', 'The children look very happy.', 'Çocuklar çok mutlu görünüyor.', '/ˈhæp.i/', true, 'emotions', 'sıfat'),
    ('sad', 'üzgün', 'A1', 'She felt sad when her friend left.', 'Arkadaşı gidince üzüldü.', '/sæd/', true, 'emotions', 'sıfat'),
    ('school', 'okul', 'A1', 'I go to school every day.', 'Her gün okula gidiyorum.', '/skuːl/', true, 'education', 'isim'),
    ('teacher', 'öğretmen', 'A1', 'My teacher is very kind.', 'Öğretmenim çok nazik.', '/ˈtiː.tʃər/', true, 'education', 'isim'),
    ('book', 'kitap', 'A1', 'I read a book every night.', 'Her gece bir kitap okuyorum.', '/bʊk/', true, 'education', 'isim'),
    ('number', 'sayı; numara', 'A1', 'What is your phone number?', 'Telefon numaran ne?', '/ˈnʌm.bər/', true, 'daily_life', 'isim'),
    ('routine', 'günlük düzen', 'A2', 'My morning routine starts with a short walk.', 'Sabah rutinim kısa bir yürüyüşle başlar.', '/ruːˈtiːn/', true, 'daily_life', 'isim'),
    ('neighbor', 'komşu', 'A2', 'Our neighbor brought us a fresh cake.', 'Komşumuz bize taze bir kek getirdi.', '/ˈneɪ.bər/', true, 'daily_life', 'isim'),
    ('borrow', 'ödünç almak', 'A2', 'Can I borrow your umbrella for a few minutes?', 'Şemsiyeni birkaç dakikalığına ödünç alabilir miyim?', '/ˈbɒr.oʊ/', true, 'daily_life', 'fiil'),
    ('appointment', 'randevu', 'A2', 'She has a dentist appointment on Friday.', 'Cuma günü dişçi randevusu var.', '/əˈpɔɪnt.mənt/', true, 'daily_life', 'isim'),
    ('comfortable', 'rahat', 'A2', 'These shoes are comfortable enough for a long walk.', 'Bu ayakkabılar uzun bir yürüyüş için yeterince rahat.', '/ˈkʌmf.tə.bəl/', true, 'adjectives', 'sıfat'),
    ('interview', 'iş görüşmesi', 'A2', 'He has an interview for a new job tomorrow.', 'Yarın yeni bir iş için mülakatı var.', '/ˈɪn.tə.vjuː/', true, 'work_career', 'isim'),
    ('assignment', 'ödev; görev', 'A2', 'The students must submit the assignment by Monday.', 'Öğrenciler ödevi pazartesiye kadar teslim etmeli.', '/əˈsaɪn.mənt/', true, 'education', 'isim'),
    ('subject', 'ders; konu', 'A2', 'Science was my favorite subject at school.', 'Okulda en sevdiğim ders fen bilimleriydi.', '/ˈsʌb.dʒɪkt/', true, 'education', 'isim'),
    ('explain', 'açıklamak', 'A2', 'Could you explain how this grammar rule works?', 'Bu dil bilgisi kuralının nasıl işlediğini açıklayabilir misin?', '/ɪkˈspleɪn/', true, 'education', 'fiil'),
    ('journey', 'yolculuk', 'A2', 'Their journey across the country took three days.', 'Ülke boyunca yaptıkları yolculuk üç gün sürdü.', '/ˈdʒɜː.ni/', true, 'travel', 'isim'),
    ('luggage', 'bagaj', 'A2', 'You can leave your luggage at the hotel desk.', 'Bagajını otel resepsiyonuna bırakabilirsin.', '/ˈlʌɡ.ɪdʒ/', true, 'travel', 'isim'),
    ('reserve', 'rezervasyon yapmak', 'A2', 'We reserved a table near the window.', 'Pencere kenarında bir masa ayırttık.', '/rɪˈzɜːv/', true, 'travel', 'fiil'),
    ('platform', 'peron', 'A2', 'The train to Oxford leaves from platform four.', 'Oxford''a giden tren dördüncü perondan kalkıyor.', '/ˈplæt.fɔːm/', true, 'travel', 'isim'),
    ('recipe', 'tarif', 'A2', 'This recipe makes enough soup for six people.', 'Bu tarif altı kişilik çorba yapmaya yeter.', '/ˈres.ɪ.pi/', true, 'food_drink', 'isim'),
    ('spicy', 'baharatlı; acı', 'A2', 'The curry is too spicy for my younger brother.', 'Körili yemek küçük kardeşim için fazla acı.', '/ˈspaɪ.si/', true, 'food_drink', 'sıfat'),
    ('delicious', 'lezzetli', 'A2', 'The bread smells delicious straight from the oven.', 'Ekmek fırından yeni çıkınca çok lezzetli kokuyor.', '/dɪˈlɪʃ.əs/', true, 'food_drink', 'sıfat'),
    ('device', 'cihaz', 'A2', 'This device tracks your steps throughout the day.', 'Bu cihaz gün boyunca adımlarını takip eder.', '/dɪˈvaɪs/', true, 'technology', 'isim'),
    ('password', 'şifre', 'A2', 'Choose a strong password and keep it private.', 'Güçlü bir şifre seç ve onu gizli tut.', '/ˈpæs.wɜːd/', true, 'technology', 'isim'),
    ('connect', 'bağlanmak', 'A2', 'Connect your phone to the wireless network.', 'Telefonunu kablosuz ağa bağla.', '/kəˈnekt/', true, 'technology', 'fiil'),
    ('healthy', 'sağlıklı', 'A2', 'A healthy diet includes plenty of vegetables.', 'Sağlıklı bir beslenme düzeninde bolca sebze bulunur.', '/ˈhel.θi/', true, 'health', 'sıfat'),
    ('pain', 'ağrı; acı', 'A2', 'He felt a sharp pain in his shoulder.', 'Omzunda keskin bir ağrı hissetti.', '/peɪn/', true, 'health', 'isim'),
    ('excited', 'heyecanlı', 'A2', 'The children were excited about the school trip.', 'Çocuklar okul gezisi için heyecanlıydı.', '/ɪkˈsaɪ.tɪd/', true, 'emotions', 'sıfat'),
    ('worried', 'endişeli; kaygılı', 'A2', 'She felt worried about the exam results.', 'Sınav sonuçları hakkında endişeliydi.', '/ˈwʌr.id/', true, 'emotions', 'sıfat'),
    ('choose', 'seçmek', 'A2', 'You can choose any book from the shelf.', 'Raftan istediğin kitabı seçebilirsin.', '/tʃuːz/', true, 'verbs', 'fiil'),
    ('remember', 'hatırlamak', 'A2', 'Do you remember her name?', 'Onun adını hatırlıyor musun?', '/rɪˈmem.bər/', true, 'verbs', 'fiil'),
    ('salary', 'maaş', 'B1', 'The company pays her salary at the end of each month.', 'Şirket ona maaşını her ayın sonunda öder.', '/ˈsæl.ər.i/', true, 'work_career', 'isim'),
    ('deadline', 'son teslim tarihi', 'B1', 'We need to finish the report before the deadline.', 'Raporu son teslim tarihinden önce bitirmemiz gerekiyor.', '/ˈded.laɪn/', true, 'work_career', 'isim'),
    ('colleague', 'iş arkadaşı', 'B1', 'I asked a colleague to review my presentation.', 'Sunumumu incelemesi için bir iş arkadaşımdan rica ettim.', '/ˈkɒl.iːɡ/', true, 'work_career', 'isim'),
    ('lecture', 'ders; konferans', 'B1', 'The lecture about climate change was fascinating.', 'İklim değişikliği hakkındaki ders çok ilgi çekiciydi.', '/ˈlek.tʃər/', true, 'education', 'isim'),
    ('knowledge', 'bilgi', 'B1', 'Reading regularly helps you build knowledge over time.', 'Düzenli okumak zamanla bilgi birikimini artırır.', '/ˈnɒl.ɪdʒ/', true, 'education', 'isim'),
    ('destination', 'varış noktası', 'B1', 'Our final destination is a small town by the sea.', 'Son varış noktamız deniz kenarında küçük bir kasaba.', '/ˌdes.tɪˈneɪ.ʃən/', true, 'travel', 'isim'),
    ('ingredient', 'malzeme', 'B1', 'Fresh tomatoes are the main ingredient in this sauce.', 'Bu sosun ana malzemesi taze domateslerdir.', '/ɪnˈɡriː.di.ənt/', true, 'food_drink', 'isim'),
    ('update', 'güncellemek', 'B1', 'Please update the app to get the latest features.', 'En yeni özellikleri almak için lütfen uygulamayı güncelle.', '/ˈʌp.deɪt/', true, 'technology', 'fiil'),
    ('symptom', 'belirti; semptom', 'B1', 'A high temperature can be a symptom of an infection.', 'Yüksek ateş bir enfeksiyon belirtisi olabilir.', '/ˈsɪmp.təm/', true, 'health', 'isim'),
    ('recover', 'iyileşmek', 'B1', 'It took her a week to recover from the flu.', 'Gripten iyileşmesi bir hafta sürdü.', '/rɪˈkʌv.ər/', true, 'health', 'fiil'),
    ('achieve', 'başarmak; elde etmek', 'B1', 'She worked hard to achieve her goals.', 'Hedeflerine ulaşmak için çok çalıştı.', '/əˈtʃiːv/', true, 'verbs', 'fiil'),
    ('consider', 'düşünmek; değerlendirmek', 'B1', 'We need to consider all the options before deciding.', 'Karar vermeden önce tüm seçenekleri değerlendirmemiz gerekiyor.', '/kənˈsɪd.ər/', true, 'verbs', 'fiil'),
    ('environment', 'çevre; ortam', 'B1', 'We should protect the environment for future generations.', 'Gelecek nesiller için çevreyi korumalıyız.', '/ɪnˈvaɪ.rən.mənt/', true, 'daily_life', 'isim'),
    ('opportunity', 'fırsat', 'B1', 'This job is a great opportunity to grow.', 'Bu iş, gelişmek için harika bir fırsat.', '/ˌɒp.əˈtjuː.nɪ.ti/', true, 'work_career', 'isim'),
    ('suggest', 'önermek; tavsiye etmek', 'B1', 'I suggest we leave early to avoid traffic.', 'Trafiği önlemek için erken ayrılmamızı öneririm.', '/səˈdʒest/', true, 'verbs', 'fiil'),
    ('disappointed', 'hayal kırıklığına uğramış', 'B1', 'He was disappointed when the concert was cancelled.', 'Konser iptal edildiğinde hayal kırıklığına uğradı.', '/ˌdɪs.əˈpɔɪn.tɪd/', true, 'emotions', 'sıfat'),
    ('confident', 'kendinden emin; güvenli', 'B1', 'She felt confident before the presentation.', 'Sunum öncesinde kendinden emindi.', '/ˈkɒn.fɪ.dənt/', true, 'emotions', 'sıfat'),
    ('research', 'araştırma; araştırmak', 'B1', 'She spent months doing research for her thesis.', 'Tezi için aylarca araştırma yaptı.', '/rɪˈsɜːtʃ/', true, 'education', 'isim'),
    ('currency', 'para birimi', 'B1', 'You need to exchange currency before you travel.', 'Seyahate çıkmadan önce para birimini değiştirmen gerekiyor.', '/ˈkʌr.ən.si/', true, 'travel', 'isim'),
    ('negotiate', 'müzakere etmek', 'B2', 'They negotiated a better price with the supplier.', 'Tedarikçiyle daha iyi bir fiyat için müzakere ettiler.', '/nɪˈɡoʊ.ʃi.eɪt/', true, 'work_career', 'fiil'),
    ('collaborate', 'iş birliği yapmak', 'B2', 'The two companies decided to collaborate on the project.', 'İki şirket proje üzerinde iş birliği yapmaya karar verdi.', '/kəˈlæb.ər.eɪt/', true, 'work_career', 'fiil'),
    ('efficiency', 'verimlilik', 'B2', 'Improving efficiency can reduce production costs.', 'Verimliliği artırmak üretim maliyetlerini düşürebilir.', '/ɪˈfɪʃ.ən.si/', true, 'work_career', 'isim'),
    ('perception', 'algı; kavrayış', 'B2', 'Public perception of the brand changed after the campaign.', 'Kampanya sonrası markanın kamuoyundaki algısı değişti.', '/pəˈsep.ʃən/', true, 'daily_life', 'isim'),
    ('substantial', 'önemli miktarda; büyük', 'B2', 'There was a substantial increase in sales last quarter.', 'Geçen çeyrekte satışlarda önemli bir artış oldu.', '/səbˈstæn.ʃəl/', true, 'adjectives', 'sıfat'),
    ('contribute', 'katkıda bulunmak', 'B2', 'Everyone should contribute to reducing pollution.', 'Herkes kirliliği azaltmaya katkıda bulunmalı.', '/kənˈtrɪb.juːt/', true, 'verbs', 'fiil'),
    ('inevitable', 'kaçınılmaz', 'B2', 'Change is inevitable in any growing organization.', 'Büyüyen her organizasyonda değişim kaçınılmazdır.', '/ɪnˈev.ɪ.tə.bəl/', true, 'adjectives', 'sıfat'),
    ('perspective', 'bakış açısı', 'B2', 'Try to see the problem from a different perspective.', 'Sorunu farklı bir bakış açısından görmeye çalış.', '/pəˈspek.tɪv/', true, 'daily_life', 'isim'),
    ('algorithm', 'algoritma', 'B2', 'The search algorithm ranks results by relevance.', 'Arama algoritması sonuçları ilgiye göre sıralar.', '/ˈæl.ɡər.ɪ.ðəm/', true, 'technology', 'isim'),
    ('ambiguous', 'belirsiz; muğlak', 'B2', 'The contract contained several ambiguous clauses.', 'Sözleşme birkaç muğlak madde içeriyordu.', '/æmˈbɪɡ.ju.əs/', true, 'adjectives', 'sıfat'),
    ('implement', 'uygulamak; hayata geçirmek', 'B2', 'They plan to implement the new policy next month.', 'Yeni politikayı gelecek ay uygulamayı planlıyorlar.', '/ˈɪm.plɪ.ment/', true, 'verbs', 'fiil'),
    ('skeptical', 'şüpheci; kuşkucu', 'B2', 'She was skeptical about the new treatment.', 'Yeni tedavi hakkında şüpheciydi.', '/ˈskep.tɪ.kəl/', true, 'emotions', 'sıfat'),
    ('nutrition', 'beslenme; besin değeri', 'B2', 'Good nutrition is essential for a healthy lifestyle.', 'İyi beslenme sağlıklı bir yaşam tarzı için temeldir.', '/njuːˈtrɪʃ.ən/', true, 'health', 'isim'),
    ('eloquent', 'belagatli; güzel konuşan', 'C1', 'She gave an eloquent speech at the conference.', 'Konferansta belagatli bir konuşma yaptı.', '/ˈel.ə.kwənt/', true, 'adjectives', 'sıfat'),
    ('pragmatic', 'pragmatik; pratik yaklaşımlı', 'C1', 'A pragmatic solution is often better than an ideal one.', 'Pragmatik bir çözüm çoğu zaman ideal olandan daha iyidir.', '/præɡˈmæt.ɪk/', true, 'adjectives', 'sıfat'),
    ('scrutinize', 'titizlikle incelemek', 'C1', 'The committee scrutinized every detail of the proposal.', 'Komite teklifin her ayrıntısını titizlikle inceledi.', '/ˈskruː.tɪ.naɪz/', true, 'verbs', 'fiil'),
    ('consensus', 'görüş birliği; uzlaşı', 'C1', 'The board reached a consensus after hours of debate.', 'Yönetim kurulu saatler süren tartışmanın ardından uzlaşıya vardı.', '/kənˈsen.səs/', true, 'work_career', 'isim'),
    ('intricate', 'karmaşık; girift', 'C1', 'The painting has an intricate pattern of lines and shapes.', 'Tablonun girift bir çizgi ve şekil deseni var.', '/ˈɪn.trɪ.kət/', true, 'adjectives', 'sıfat'),
    ('alleviate', 'hafifletmek; azaltmak', 'C1', 'This medicine can help alleviate the symptoms.', 'Bu ilaç belirtileri hafifletmeye yardımcı olabilir.', '/əˈliː.vi.eɪt/', true, 'health', 'fiil'),
    ('compelling', 'ikna edici; çarpıcı', 'C1', 'The documentary makes a compelling case for change.', 'Belgesel, değişim için çarpıcı bir argüman ortaya koyuyor.', '/kəmˈpel.ɪŋ/', true, 'adjectives', 'sıfat'),
    ('articulate', 'açık seçik ifade etmek; net konuşan', 'C1', 'He was able to articulate his ideas very clearly.', 'Fikirlerini çok net bir şekilde ifade edebildi.', '/ɑːˈtɪk.jʊ.lɪt/', true, 'verbs', 'fiil'),
    ('stringent', 'sıkı; katı; kısıtlayıcı', 'C1', 'The new regulations are more stringent than before.', 'Yeni düzenlemeler eskisinden daha katı.', '/ˈstrɪn.dʒənt/', true, 'adjectives', 'sıfat'),
    ('integrity', 'dürüstlük; bütünlük', 'C1', 'Her integrity made her a trusted leader.', 'Dürüstlüğü onu güvenilir bir lider yaptı.', '/ɪnˈteɡ.rɪ.ti/', true, 'work_career', 'isim'),
    ('paradox', 'paradoks; çelişki', 'C1', 'It''s a paradox that the more choices we have, the less satisfied we feel.', 'Ne kadar çok seçeneğimiz olursa o kadar az tatmin hissetmemiz bir paradoks.', '/ˈpær.ə.dɒks/', true, 'education', 'isim'),
    ('meticulous', 'titiz; ayrıntılara dikkat eden', 'C1', 'She is meticulous about keeping her records organized.', 'Kayıtlarını düzenli tutmak konusunda son derece titiz.', '/mɪˈtɪk.jʊ.ləs/', true, 'adjectives', 'sıfat'),
    ('ubiquitous', 'her yerde bulunan; yaygın', 'C2', 'Smartphones have become ubiquitous in modern life.', 'Akıllı telefonlar modern hayatta her yerde bulunur hale geldi.', '/juːˈbɪk.wɪ.təs/', true, 'technology', 'sıfat'),
    ('ephemeral', 'geçici; kısa ömürlü', 'C2', 'Fame can be ephemeral in the age of social media.', 'Sosyal medya çağında şöhret geçici olabilir.', '/ɪˈfem.ər.əl/', true, 'adjectives', 'sıfat'),
    ('nuance', 'nüans; ince ayrım', 'C2', 'Understanding the nuance of language takes years of practice.', 'Dilin nüanslarını anlamak yıllar süren pratik gerektirir.', '/ˈnjuː.ɑːns/', true, 'education', 'isim'),
    ('equivocal', 'muğlak; iki anlamlı', 'C2', 'His equivocal response raised more questions.', 'Muğlak yanıtı daha fazla soru doğurdu.', '/ɪˈkwɪv.ə.kəl/', true, 'adjectives', 'sıfat'),
    ('propensity', 'eğilim; yatkınlık', 'C2', 'He has a propensity for exaggerating stories.', 'Hikayeleri abartmaya eğilimi var.', '/prəˈpen.sɪ.ti/', true, 'daily_life', 'isim'),
    ('ameliorate', 'iyileştirmek; düzeltmek', 'C2', 'New policies aim to ameliorate living conditions.', 'Yeni politikalar yaşam koşullarını iyileştirmeyi amaçlıyor.', '/əˈmiː.li.ər.eɪt/', true, 'verbs', 'fiil'),
    ('sycophant', 'dalkavuk; yaltakçı', 'C2', 'He surrounded himself with sycophants who never challenged him.', 'Kendisine hiçbir zaman meydan okumayan dalkavuklarla çevrelendi.', '/ˈsɪk.ə.fənt/', true, 'work_career', 'isim'),
    ('inexorable', 'kaçınılmaz; önüne geçilmez', 'C2', 'The inexorable march of time changes everything.', 'Zamanın önüne geçilmez akışı her şeyi değiştirir.', '/ɪˈnek.sər.ə.bəl/', true, 'adjectives', 'sıfat'),
    ('circumspect', 'temkinli; ihtiyatlı', 'C2', 'Be circumspect when signing any financial agreement.', 'Herhangi bir mali anlaşmayı imzalarken temkinli ol.', '/ˈsɜː.kəm.spekt/', true, 'adjectives', 'sıfat'),
    ('reiterate', 'yinelemek; tekrar vurgulamak', 'C2', 'I''d like to reiterate the importance of this deadline.', 'Bu son tarihin önemini yinelemek istiyorum.', '/riːˈɪt.ər.eɪt/', true, 'verbs', 'fiil'),
    ('veracious', 'doğru sözlü; dürüst', 'C2', 'A veracious account of events is essential in court.', 'Mahkemede olayların doğru sözlü bir anlatımı esastır.', '/vəˈreɪ.ʃəs/', true, 'adjectives', 'sıfat'),
    ('feasible', 'uygulanabilir; yapılabilir', 'B2', 'We need a feasible plan before the deadline.', 'Son tarihten önce uygulanabilir bir plana ihtiyacımız var.', '/ˈfiː.zə.bəl/', true, 'work_career', 'sıfat'),
    ('justify', 'gerekçelendirmek; haklı çıkarmak', 'B2', 'The report helps justify the additional cost.', 'Rapor, ek maliyeti gerekçelendirmeye yardımcı oluyor.', '/ˈdʒʌs.tɪ.faɪ/', true, 'work_career', 'fiil'),
    ('comprehensive', 'kapsamlı', 'C1', 'The guide provides a comprehensive overview of the process.', 'Rehber, sürecin kapsamlı bir genel görünümünü sunuyor.', '/ˌkɒm.prɪˈhen.sɪv/', true, 'education', 'sıfat'),
    ('mitigate', 'hafifletmek; azaltmak', 'C1', 'The new measures should mitigate the risk.', 'Yeni önlemler riski azaltmalı.', '/ˈmɪt.ɪ.ɡeɪt/', true, 'health', 'fiil'),
    ('provisional', 'geçici; kesinleşmemiş', 'C1', 'We reached a provisional agreement yesterday.', 'Dün geçici bir anlaşmaya vardık.', '/prəˈvɪʒ.ən.əl/', true, 'work_career', 'sıfat'),
    ('obfuscate', 'anlaşılmaz hale getirmek; karmaşıklaştırmak', 'C2', 'The wording seems designed to obfuscate the issue.', 'İfade, konuyu anlaşılmaz hale getirmek için seçilmiş gibi görünüyor.', '/ˈɒb.fʌ.skeɪt/', true, 'verbs', 'fiil'),
    ('incongruous', 'uyumsuz; bağdaşmayan', 'C2', 'The modern extension looked incongruous beside the historic building.', 'Modern ek bölüm, tarihi binanın yanında uyumsuz görünüyordu.', '/ɪnˈkɒŋ.ɡru.əs/', true, 'adjectives', 'sıfat'),
    ('recalcitrant', 'inatçı; direnç gösteren', 'C2', 'The recalcitrant witness refused to answer the question.', 'Direnç gösteren tanık soruyu yanıtlamayı reddetti.', '/rɪˈkæl.sɪ.trənt/', true, 'work_career', 'sıfat'),
    ('pervasive', 'yaygın; her yere nüfuz eden', 'C2', 'A pervasive smell of smoke filled the hallway.', 'Koridoru her yere yayılan bir duman kokusu kapladı.', '/pərˈveɪ.sɪv/', true, 'daily_life', 'sıfat')
ON CONFLICT (word) DO UPDATE SET
    meaning_tr = EXCLUDED.meaning_tr,
    level = EXCLUDED.level,
    example_en = EXCLUDED.example_en,
    example_tr = EXCLUDED.example_tr,
    pronunciation = EXCLUDED.pronunciation,
    is_active = EXCLUDED.is_active,
    category_id = EXCLUDED.category_id,
    part_of_speech = EXCLUDED.part_of_speech,
    updated_at = timezone('utc'::text, now());

-- Legacy curated seed words retained for clean installs.
-- ============================================================================
-- WORDUP DAILY — Örnek Kelime Havuzu (Aşama 2 Seed Verisi)
-- Sürüm: supabase/seed.sql
-- Özellik: Idempotent (Tekrar çalıştırıldığında mükerrer oluşturmaz, UUID korur)
-- ============================================================================

INSERT INTO public.words (word, meaning_tr, level, example_en, example_tr, pronunciation, is_active)
VALUES
    -- A1 Seviyesi (Başlangıç)
    ('Apple', 'Elma', 'A1', 'I eat an apple every morning.', 'Her sabah bir elma yerim.', '/ˈæp.əl/', true),
    ('Book', 'Kitap', 'A1', 'She is reading an interesting book.', 'O ilginç bir kitap okuyor.', '/bʊk/', true),
    ('Water', 'Su', 'A1', 'Drink plenty of water every day.', 'Her gün bol bol su için.', '/ˈwɔː.tər/', true),
    ('Friend', 'Arkadaş', 'A1', 'He is my best friend from school.', 'O okuldan en iyi arkadaşımdır.', '/frend/', true),
    ('House', 'Ev', 'A1', 'They live in a beautiful house.', 'Onlar güzel bir evde yaşıyorlar.', '/haʊs/', true),
    ('Time', 'Zaman, Vakit', 'A1', 'What time does the lesson start?', 'Ders saat kaçta başlıyor?', '/taɪm/', true),
    ('Family', 'Aile', 'A1', 'I love spending time with my family.', 'Ailemle vakit geçirmeyi seviyorum.', '/ˈfæm.əl.i/', true),
    ('Happy', 'Mutlu', 'A1', 'She looked very happy today.', 'Bugün çok mutlu görünüyordu.', '/ˈhæp.i/', true),

    -- A2 Seviyesi (Temel)
    ('Travel', 'Seyahat etmek', 'A2', 'We plan to travel to Italy this summer.', 'Bu yaz İtalya ülkesine seyahat etmeyi planlıyoruz.', '/ˈtræv.əl/', true),
    ('Decide', 'Karar vermek', 'A2', 'It was difficult to decide which path to take.', 'Hangi yolu seçeceğime karar vermek zordu.', '/dɪˈsaɪd/', true),
    ('Improve', 'Geliştirmek, İlerletmek', 'A2', 'I practice speaking every day to improve my English.', 'İngilizcemi geliştirmek için her gün konuşma pratiği yapıyorum.', '/ɪmˈpruːv/', true),
    ('Explain', 'Açıklamak, İzah etmek', 'A2', 'Can you explain this rule again?', 'Bu kuralı tekrar açıklayabilir misiniz?', '/ɪkˈspleɪn/', true),
    ('Advice', 'Tavsiye, Öğüt', 'A2', 'She gave me some useful advice about the exam.', 'Sınav hakkında bana çok faydalı tavsiyeler verdi.', '/ədˈvaɪs/', true),
    ('Believe', 'İnanmak', 'A2', 'You should believe in yourself.', 'Kendine inanmalısın.', '/bɪˈliːv/', true),
    ('Comfortable', 'Rahat, Konforlu', 'A2', 'These new shoes are very comfortable.', 'Bu yeni ayakkabılar çok rahat.', '/ˈkʌm.fə.tə.bəl/', true),
    ('Notice', 'Fark etmek', 'A2', 'Did you notice the change in his voice?', 'Sesindeki değişimi fark ettin mi?', '/ˈnəʊ.tɪs/', true),

    -- B1 Seviyesi (Orta)
    ('Achieve', 'Başarmak, Ulaşmak', 'B1', 'With hard work, you can achieve your goals.', 'Çok çalışarak hedeflerine ulaşabilirsin.', '/əˈtʃiːv/', true),
    ('Opportunity', 'Fırsat, Olanak', 'B1', 'Studying abroad is a great opportunity.', 'Yurtdışında okumak harika bir fırsattır.', '/ˌɒp.əˈtjuː.nə.ti/', true),
    ('Confused', 'Kafası karışık, Şaşkın', 'B1', 'I was confused by the complicated instructions.', 'Karmaşık talimatlar yüzünden kafam karıştı.', '/kənˈfjuːzd/', true),
    ('Challenge', 'Zorluk, Meydan okuma', 'B1', 'Learning a new language is a rewarding challenge.', 'Yeni bir dil öğrenmek ödüllendirici bir zorluktur.', '/ˈtʃæl.ɪndʒ/', true),
    ('Persuade', 'İkna etmek', 'B1', 'He managed to persuade them to join the project.', 'Onları projeye katılmaya ikna etmeyi başardı.', '/pəˈsweɪd/', true),
    ('Reliable', 'Güvenilir', 'B1', 'She is a reliable person who always keeps her promises.', 'O her zaman sözünü tutan güvenilir bir insandır.', '/rɪˈlaɪ.ə.bəl/', true),
    ('Curious', 'Meraklı', 'B1', 'Children are naturally curious about the world.', 'Çocuklar doğaları gereği dünya hakkında meraklıdır.', '/ˈkjʊə.ri.əs/', true),
    ('Hesitate', 'Tereddüt etmek', 'B1', 'Do not hesitate to ask questions if you need help.', 'Yardıma ihtiyacınız olursa soru sormaktan çekinmeyin.', '/ˈhez.ɪ.teɪt/', true)
ON CONFLICT (word) DO UPDATE SET
    meaning_tr = EXCLUDED.meaning_tr,
    level = EXCLUDED.level,
    example_en = EXCLUDED.example_en,
    example_tr = EXCLUDED.example_tr,
    pronunciation = EXCLUDED.pronunciation,
    is_active = EXCLUDED.is_active,
    updated_at = timezone('utc'::text, now());

-- Legacy seed entries predate categories; keep them visible under a general category.
UPDATE public.words
SET category_id = 'daily_life'
WHERE category_id IS NULL;
