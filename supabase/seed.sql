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
    ('Travel', 'Seyahat etmek', 'A2', 'We plan to travel to Italy this summer.', 'Bu yaz İtalya\'ya seyahat etmeyi planlıyoruz.', '/ˈtræv.əl/', true),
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
