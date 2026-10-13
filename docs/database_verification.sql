-- ============================================================================
-- WORDUP DAILY — Veritabanı Doğrulama ve Güvenlik Test Senaryoları
-- Sürüm: docs/database_verification.sql
-- ============================================================================

-- SENARYO 1: Aktif kelimeler okunabiliyor mu?
-- Beklenen: 24 aktif kelime listelenir.
SELECT count(*) AS aktif_kelime_sayisi
FROM public.words
WHERE is_active = true;

-- SENARYO 2: Pasif kelimeler normal kelime sorgularında filtreleniyor mu?
-- Test için 1 kelimeyi pasife alalım:
-- UPDATE public.words SET is_active = false WHERE word = 'Apple';
-- Normal sorgu:
SELECT word, is_active FROM public.words WHERE is_active = true AND word = 'Apple';

-- SENARYO 3: Kullanıcı kendi öğrenme kayıtlarını okuyabiliyor mu?
-- auth.uid() geçerli kullanıcı iken:
SELECT * FROM public.user_word_progress WHERE user_id = auth.uid();

-- SENARYO 4: Kullanıcı başka birinin öğrenme kayıtlarını okuyamıyor mu?
-- auth.uid() != user_id iken RLS devreye girer ve 0 satır döner.
SELECT * FROM public.user_word_progress WHERE user_id != auth.uid();

-- SENARYO 5: Kullanıcı başka birinin favorilerini değiştiremiyor mu?
-- DELETE FROM public.favorites WHERE user_id = 'baska-kullanici-uuid';
-- RLS WITH CHECK/USING kuralı bu işlemi sessizce 0 satır etkiler veya engeller.

-- SENARYO 6: Aynı kullanıcı ve kelime için mükerrer ilerleme kaydı engelleniyor mu?
-- INSERT INTO public.user_word_progress (user_id, word_id) VALUES ('user1', 'word1');
-- İkinci kez aynı insert denendiğinde:
-- HATA: duplicate key value violates unique constraint "uq_user_word_progress"

-- SENARYO 7: Kelime anlamı güncellendiğinde kelime kimliği (UUID) korunuyor mu?
-- UPDATE public.words SET meaning_tr = 'Yeni Anlam' WHERE word = 'Book' RETURNING id, word, meaning_tr;
-- id değişmez, sadece updated_at ve meaning_tr güncellenir.

-- SENARYO 8: Kelime pasife alındığında öğrenme geçmişi korunuyor mu?
-- UPDATE public.words SET is_active = false WHERE word = 'Water';
-- user_word_progress tablosundaki Foreign Key ilişkisi korunur, kayıtlar silinmez.

-- SENARYO 9: Özel listeye başka bir kullanıcının yetkisiz erişimi engelleniyor mu?
-- custom_word_list_items RLS kuralı, liste sahibinin auth.uid() olup olmadığını alt sorguyla doğrular.

-- SENARYO 10: Yetkisiz kullanıcı kelime havuzunu değiştiremiyor mu?
-- Normal bir kullanıcı INSERT INTO public.words (...) denediğinde:
-- HATA: new row violates row-level security policy for table "words"
