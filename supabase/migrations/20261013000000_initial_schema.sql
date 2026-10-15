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
