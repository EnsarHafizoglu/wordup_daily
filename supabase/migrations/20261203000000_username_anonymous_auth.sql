-- Kayıtsız (anonim) giriş + kullanıcı adı
--
-- Kullanıcı uygulamaya e-posta/şifre olmadan, Supabase anonymous sign-in ile
-- başlar ve yalnızca bir kullanıcı adı seçer. Tüm kullanıcı verileri yine
-- auth.uid() ile eşleşir; kullanıcı ileride e-posta bağlayınca aynı hesap
-- kalıcı hale gelir, veri taşımaya gerek kalmaz.
--
-- Bu migration yalnızca ekleme yapar: mevcut satırlar silinmez veya
-- değiştirilmez. Mevcut kullanıcıların username alanı NULL kalır ve
-- istediklerinde profil ekranından seçebilirler.

-- 1. profiles.username
ALTER TABLE public.profiles
    ADD COLUMN IF NOT EXISTS username TEXT;

COMMENT ON COLUMN public.profiles.username IS
    'Benzersiz kullanıcı adı. Küçük harf a-z, rakam, "_" ve "."; 3-20 karakter.';

ALTER TABLE public.profiles
    DROP CONSTRAINT IF EXISTS profiles_username_format;
ALTER TABLE public.profiles
    ADD CONSTRAINT profiles_username_format CHECK (
        username IS NULL
        OR username ~ '^[a-z0-9](?:[a-z0-9_.]{1,18}[a-z0-9])$'
    );

CREATE UNIQUE INDEX IF NOT EXISTS profiles_username_key
    ON public.profiles (username);

-- 2. Kullanıcı adını sahiplenme / değiştirme
-- SECURITY DEFINER: benzersizlik başka kullanıcıların satırlarına bakmayı
-- gerektirir; fonksiyon yalnızca çağıranın (auth.uid()) satırını yazar.
CREATE OR REPLACE FUNCTION public.claim_username(
    p_username TEXT,
    p_display_name TEXT DEFAULT NULL
)
RETURNS public.profiles
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_uid UUID := auth.uid();
    v_username TEXT := lower(btrim(coalesce(p_username, '')));
    v_display TEXT := nullif(
        regexp_replace(btrim(coalesce(p_display_name, '')), '\s+', ' ', 'g'),
        ''
    );
    v_profile public.profiles;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'not_authenticated' USING ERRCODE = '28000';
    END IF;

    IF v_username !~ '^[a-z0-9](?:[a-z0-9_.]{1,18}[a-z0-9])$' THEN
        RAISE EXCEPTION 'invalid_username' USING ERRCODE = '22023';
    END IF;

    IF v_display IS NOT NULL AND char_length(v_display) > 60 THEN
        v_display := left(v_display, 60);
    END IF;

    IF EXISTS (
        SELECT 1 FROM public.profiles
        WHERE username = v_username AND id <> v_uid
    ) THEN
        RAISE EXCEPTION 'username_taken' USING ERRCODE = '23505';
    END IF;

    INSERT INTO public.profiles AS p (id, username, display_name)
    VALUES (v_uid, v_username, coalesce(v_display, v_username))
    ON CONFLICT (id) DO UPDATE
        SET username = EXCLUDED.username,
            -- Kullanıcının kendi koyduğu adı ezme; boşsa veya eski
            -- kullanıcı adına eşitse yenisiyle güncelle.
            display_name = CASE
                WHEN v_display IS NOT NULL THEN v_display
                WHEN p.display_name IS NULL
                     OR btrim(p.display_name) = ''
                     OR p.display_name = p.username
                    THEN EXCLUDED.username
                ELSE p.display_name
            END
    RETURNING p.* INTO v_profile;

    RETURN v_profile;
EXCEPTION
    WHEN unique_violation THEN
        RAISE EXCEPTION 'username_taken' USING ERRCODE = '23505';
END;
$$;

REVOKE ALL ON FUNCTION public.claim_username(TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.claim_username(TEXT, TEXT) TO authenticated;

-- 3. Kullanıcı adı müsait mi? (giriş ekranındaki anlık kontrol için)
-- Yalnızca true/false döner; başka profil bilgisi açığa çıkmaz.
CREATE OR REPLACE FUNCTION public.is_username_available(p_username TEXT)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT lower(btrim(coalesce(p_username, '')))
               ~ '^[a-z0-9](?:[a-z0-9_.]{1,18}[a-z0-9])$'
       AND NOT EXISTS (
           SELECT 1 FROM public.profiles
           WHERE username = lower(btrim(p_username))
             AND id IS DISTINCT FROM auth.uid()
       );
$$;

REVOKE ALL ON FUNCTION public.is_username_available(TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.is_username_available(TEXT)
    TO anon, authenticated;

-- 4. Yeni kullanıcı tetikleyicisi: anonim kullanıcıların e-postası yoktur,
-- bu yüzden boş e-posta parçasından '' yerine NULL ad yazılır. Kullanıcı adı
-- istemci tarafından hemen ardından claim_username ile kaydedilir.
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $$
BEGIN
    INSERT INTO public.profiles (id, display_name, level, daily_goal)
    VALUES (
        NEW.id,
        COALESCE(
            NEW.raw_user_meta_data->>'full_name',
            NEW.raw_user_meta_data->>'name',
            NULLIF(split_part(COALESCE(NEW.email, ''), '@', 1), '')
        ),
        'A1',
        10
    )
    ON CONFLICT (id) DO NOTHING;

    RETURN NEW;
END;
$$;
