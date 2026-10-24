-- Central Supabase catalog for typed vocabulary and daily dialogues.
-- Content rows are public; only admins may create or edit catalog records.

ALTER TABLE public.words
    ADD COLUMN IF NOT EXISTS catalog_key TEXT,
    ADD COLUMN IF NOT EXISTS synonyms TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
    ADD COLUMN IF NOT EXISTS senses JSONB NOT NULL DEFAULT '[]'::JSONB,
    ADD COLUMN IF NOT EXISTS grammar_note TEXT,
    ADD COLUMN IF NOT EXISTS usage_note TEXT;

CREATE UNIQUE INDEX IF NOT EXISTS idx_words_catalog_key
    ON public.words(catalog_key)
    WHERE catalog_key IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_words_active_category_level
    ON public.words(category_id, level)
    WHERE is_active = TRUE;

CREATE TABLE IF NOT EXISTS public.dialogues (
    id TEXT PRIMARY KEY,
    title_en TEXT NOT NULL,
    title_tr TEXT NOT NULL,
    scenario TEXT NOT NULL,
    level TEXT NOT NULL CHECK (level IN ('A1', 'A2', 'B1', 'B2', 'C1', 'C2')),
    linked_word_keys TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_dialogues_active_level
    ON public.dialogues(level, id)
    WHERE is_active = TRUE;

CREATE TABLE IF NOT EXISTS public.dialogue_lines (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    dialogue_id TEXT NOT NULL REFERENCES public.dialogues(id) ON DELETE CASCADE,
    order_index INTEGER NOT NULL CHECK (order_index >= 0),
    speaker TEXT NOT NULL,
    text_en TEXT NOT NULL,
    text_tr TEXT NOT NULL,
    usage_note TEXT,
    CONSTRAINT uq_dialogue_lines_order UNIQUE (dialogue_id, order_index)
);

CREATE TABLE IF NOT EXISTS public.dialogue_quiz_questions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    dialogue_id TEXT NOT NULL REFERENCES public.dialogues(id) ON DELETE CASCADE,
    order_index INTEGER NOT NULL CHECK (order_index >= 0),
    prompt TEXT NOT NULL,
    options TEXT[] NOT NULL CHECK (cardinality(options) >= 2),
    correct_index INTEGER NOT NULL CHECK (
        correct_index >= 0 AND correct_index < cardinality(options)
    ),
    explanation TEXT NOT NULL,
    CONSTRAINT uq_dialogue_quiz_order UNIQUE (dialogue_id, order_index)
);

CREATE INDEX IF NOT EXISTS idx_dialogue_lines_parent
    ON public.dialogue_lines(dialogue_id, order_index);
CREATE INDEX IF NOT EXISTS idx_dialogue_quiz_parent
    ON public.dialogue_quiz_questions(dialogue_id, order_index);

ALTER TABLE public.dialogues ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.dialogue_lines ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.dialogue_quiz_questions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Anyone can read active dialogues" ON public.dialogues;
CREATE POLICY "Anyone can read active dialogues"
    ON public.dialogues FOR SELECT TO anon, authenticated
    USING (is_active = TRUE);

DROP POLICY IF EXISTS "Only admins can manage dialogues" ON public.dialogues;
CREATE POLICY "Only admins can manage dialogues"
    ON public.dialogues FOR ALL TO authenticated
    USING (public.is_admin()) WITH CHECK (public.is_admin());

DROP POLICY IF EXISTS "Anyone can read lines for active dialogues" ON public.dialogue_lines;
CREATE POLICY "Anyone can read lines for active dialogues"
    ON public.dialogue_lines FOR SELECT TO anon, authenticated
    USING (EXISTS (
        SELECT 1 FROM public.dialogues d
        WHERE d.id = dialogue_id AND d.is_active = TRUE
    ));

DROP POLICY IF EXISTS "Only admins can manage dialogue lines" ON public.dialogue_lines;
CREATE POLICY "Only admins can manage dialogue lines"
    ON public.dialogue_lines FOR ALL TO authenticated
    USING (public.is_admin()) WITH CHECK (public.is_admin());

DROP POLICY IF EXISTS "Anyone can read questions for active dialogues" ON public.dialogue_quiz_questions;
CREATE POLICY "Anyone can read questions for active dialogues"
    ON public.dialogue_quiz_questions FOR SELECT TO anon, authenticated
    USING (EXISTS (
        SELECT 1 FROM public.dialogues d
        WHERE d.id = dialogue_id AND d.is_active = TRUE
    ));

DROP POLICY IF EXISTS "Only admins can manage dialogue questions" ON public.dialogue_quiz_questions;
CREATE POLICY "Only admins can manage dialogue questions"
    ON public.dialogue_quiz_questions FOR ALL TO authenticated
    USING (public.is_admin()) WITH CHECK (public.is_admin());

GRANT SELECT ON public.dialogues TO anon, authenticated;
GRANT SELECT ON public.dialogue_lines TO anon, authenticated;
GRANT SELECT ON public.dialogue_quiz_questions TO anon, authenticated;



-- Initial catalog data: 13 categories, 141 words, and all bundled dialogues.
-- Idempotent initial catalog seed generated from the bundled learning content.
-- Run after 20261023000000_learning_content_catalog.sql.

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
    ('adjectives', 'Sıfatlar'),
    ('phrasal_verbs', 'Phrasal Verbs'),
    ('idioms', 'Deyimler'),
    ('collocations', 'Kelime Grupları')
ON CONFLICT (id) DO UPDATE SET name = EXCLUDED.name;

INSERT INTO public.words (catalog_key, word, meaning_tr, level, example_en, example_tr, pronunciation, is_active, category_id, part_of_speech, synonyms, senses, grammar_note, usage_note) VALUES
    ('a1_hello', 'hello', 'merhaba', 'A1', 'Hello! How are you today?', 'Merhaba! Bugün nasılsın?', '/həˈloʊ/', TRUE, 'daily_life', 'ünlem', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a1_goodbye', 'goodbye', 'hoşça kal', 'A1', 'Goodbye! See you tomorrow.', 'Hoşça kal! Yarın görüşürüz.', '/ˌɡʊdˈbaɪ/', TRUE, 'daily_life', 'ünlem', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a1_please', 'please', 'lütfen', 'A1', 'Can you help me, please?', 'Bana yardım eder misin, lütfen?', '/pliːz/', TRUE, 'daily_life', 'zarf', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a1_thank', 'thank you', 'teşekkür ederim', 'A1', 'Thank you for your help.', 'Yardımın için teşekkür ederim.', '/ˈθæŋk juː/', TRUE, 'daily_life', 'ifade', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a1_name', 'name', 'isim; ad', 'A1', 'My name is Emma.', 'Benim adım Emma.', '/neɪm/', TRUE, 'daily_life', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a1_family', 'family', 'aile', 'A1', 'My family has four members.', 'Ailem dört kişiden oluşuyor.', '/ˈfæm.ɪ.li/', TRUE, 'daily_life', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a1_house', 'house', 'ev', 'A1', 'We live in a small house.', 'Küçük bir evde yaşıyoruz.', '/haʊs/', TRUE, 'daily_life', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a1_eat', 'eat', 'yemek', 'A1', 'I eat breakfast every morning.', 'Her sabah kahvaltı yaparım.', '/iːt/', TRUE, 'verbs', 'fiil', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a1_drink', 'drink', 'içmek', 'A1', 'I drink a glass of water.', 'Bir bardak su içiyorum.', '/drɪŋk/', TRUE, 'food_drink', 'fiil', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a1_water', 'water', 'su', 'A1', 'Drink plenty of water every day.', 'Her gün bol su için.', '/ˈwɔː.tər/', TRUE, 'food_drink', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a1_big', 'big', 'büyük', 'A1', 'The elephant is very big.', 'Fil çok büyük.', '/bɪɡ/', TRUE, 'adjectives', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a1_small', 'small', 'küçük', 'A1', 'She has a small cat.', 'Küçük bir kedisi var.', '/smɔːl/', TRUE, 'adjectives', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a1_good', 'good', 'iyi', 'A1', 'He is a good student.', 'İyi bir öğrenci.', '/ɡʊd/', TRUE, 'adjectives', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a1_bad', 'bad', 'kötü', 'A1', 'The weather is bad today.', 'Bugün hava kötü.', '/bæd/', TRUE, 'adjectives', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a1_happy', 'happy', 'mutlu', 'A1', 'The children look very happy.', 'Çocuklar çok mutlu görünüyor.', '/ˈhæp.i/', TRUE, 'emotions', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a1_sad', 'sad', 'üzgün', 'A1', 'She felt sad when her friend left.', 'Arkadaşı gidince üzüldü.', '/sæd/', TRUE, 'emotions', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a1_school', 'school', 'okul', 'A1', 'I go to school every day.', 'Her gün okula gidiyorum.', '/skuːl/', TRUE, 'education', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a1_teacher', 'teacher', 'öğretmen', 'A1', 'My teacher is very kind.', 'Öğretmenim çok nazik.', '/ˈtiː.tʃər/', TRUE, 'education', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a1_book', 'book', 'kitap', 'A1', 'I read a book every night.', 'Her gece bir kitap okuyorum.', '/bʊk/', TRUE, 'education', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a1_number', 'number', 'sayı; numara', 'A1', 'What is your phone number?', 'Telefon numaran ne?', '/ˈnʌm.bər/', TRUE, 'daily_life', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a2_routine', 'routine', 'günlük düzen', 'A2', 'My morning routine starts with a short walk.', 'Sabah rutinim kısa bir yürüyüşle başlar.', '/ruːˈtiːn/', TRUE, 'daily_life', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a2_neighbor', 'neighbor', 'komşu', 'A2', 'Our neighbor brought us a fresh cake.', 'Komşumuz bize taze bir kek getirdi.', '/ˈneɪ.bər/', TRUE, 'daily_life', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a2_borrow', 'borrow', 'ödünç almak', 'A2', 'Can I borrow your umbrella for a few minutes?', 'Şemsiyeni birkaç dakikalığına ödünç alabilir miyim?', '/ˈbɒr.oʊ/', TRUE, 'daily_life', 'fiil', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a2_appointment', 'appointment', 'randevu', 'A2', 'She has a dentist appointment on Friday.', 'Cuma günü dişçi randevusu var.', '/əˈpɔɪnt.mənt/', TRUE, 'daily_life', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a2_comfortable', 'comfortable', 'rahat', 'A2', 'These shoes are comfortable enough for a long walk.', 'Bu ayakkabılar uzun bir yürüyüş için yeterince rahat.', '/ˈkʌmf.tə.bəl/', TRUE, 'adjectives', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a2_interview', 'interview', 'iş görüşmesi', 'A2', 'He has an interview for a new job tomorrow.', 'Yarın yeni bir iş için mülakatı var.', '/ˈɪn.tə.vjuː/', TRUE, 'work_career', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a2_assignment', 'assignment', 'ödev; görev', 'A2', 'The students must submit the assignment by Monday.', 'Öğrenciler ödevi pazartesiye kadar teslim etmeli.', '/əˈsaɪn.mənt/', TRUE, 'education', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a2_subject', 'subject', 'ders; konu', 'A2', 'Science was my favorite subject at school.', 'Okulda en sevdiğim ders fen bilimleriydi.', '/ˈsʌb.dʒɪkt/', TRUE, 'education', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a2_explain', 'explain', 'açıklamak', 'A2', 'Could you explain how this grammar rule works?', 'Bu dil bilgisi kuralının nasıl işlediğini açıklayabilir misin?', '/ɪkˈspleɪn/', TRUE, 'education', 'fiil', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a2_journey', 'journey', 'yolculuk', 'A2', 'Their journey across the country took three days.', 'Ülke boyunca yaptıkları yolculuk üç gün sürdü.', '/ˈdʒɜː.ni/', TRUE, 'travel', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a2_luggage', 'luggage', 'bagaj', 'A2', 'You can leave your luggage at the hotel desk.', 'Bagajını otel resepsiyonuna bırakabilirsin.', '/ˈlʌɡ.ɪdʒ/', TRUE, 'travel', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a2_reserve', 'reserve', 'rezervasyon yapmak', 'A2', 'We reserved a table near the window.', 'Pencere kenarında bir masa ayırttık.', '/rɪˈzɜːv/', TRUE, 'travel', 'fiil', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a2_platform', 'platform', 'peron', 'A2', 'The train to Oxford leaves from platform four.', 'Oxford''a giden tren dördüncü perondan kalkıyor.', '/ˈplæt.fɔːm/', TRUE, 'travel', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a2_recipe', 'recipe', 'tarif', 'A2', 'This recipe makes enough soup for six people.', 'Bu tarif altı kişilik çorba yapmaya yeter.', '/ˈres.ɪ.pi/', TRUE, 'food_drink', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a2_spicy', 'spicy', 'baharatlı; acı', 'A2', 'The curry is too spicy for my younger brother.', 'Körili yemek küçük kardeşim için fazla acı.', '/ˈspaɪ.si/', TRUE, 'food_drink', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a2_delicious', 'delicious', 'lezzetli', 'A2', 'The bread smells delicious straight from the oven.', 'Ekmek fırından yeni çıkınca çok lezzetli kokuyor.', '/dɪˈlɪʃ.əs/', TRUE, 'food_drink', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a2_device', 'device', 'cihaz', 'A2', 'This device tracks your steps throughout the day.', 'Bu cihaz gün boyunca adımlarını takip eder.', '/dɪˈvaɪs/', TRUE, 'technology', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a2_password', 'password', 'şifre', 'A2', 'Choose a strong password and keep it private.', 'Güçlü bir şifre seç ve onu gizli tut.', '/ˈpæs.wɜːd/', TRUE, 'technology', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a2_connect', 'connect', 'bağlanmak', 'A2', 'Connect your phone to the wireless network.', 'Telefonunu kablosuz ağa bağla.', '/kəˈnekt/', TRUE, 'technology', 'fiil', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a2_healthy', 'healthy', 'sağlıklı', 'A2', 'A healthy diet includes plenty of vegetables.', 'Sağlıklı bir beslenme düzeninde bolca sebze bulunur.', '/ˈhel.θi/', TRUE, 'health', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a2_pain', 'pain', 'ağrı; acı', 'A2', 'He felt a sharp pain in his shoulder.', 'Omzunda keskin bir ağrı hissetti.', '/peɪn/', TRUE, 'health', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a2_excited', 'excited', 'heyecanlı', 'A2', 'The children were excited about the school trip.', 'Çocuklar okul gezisi için heyecanlıydı.', '/ɪkˈsaɪ.tɪd/', TRUE, 'emotions', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a2_worried', 'worried', 'endişeli; kaygılı', 'A2', 'She felt worried about the exam results.', 'Sınav sonuçları hakkında endişeliydi.', '/ˈwʌr.id/', TRUE, 'emotions', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a2_choose', 'choose', 'seçmek', 'A2', 'You can choose any book from the shelf.', 'Raftan istediğin kitabı seçebilirsin.', '/tʃuːz/', TRUE, 'verbs', 'fiil', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('a2_remember', 'remember', 'hatırlamak', 'A2', 'Do you remember her name?', 'Onun adını hatırlıyor musun?', '/rɪˈmem.bər/', TRUE, 'verbs', 'fiil', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('b1_salary', 'salary', 'maaş', 'B1', 'The company pays her salary at the end of each month.', 'Şirket ona maaşını her ayın sonunda öder.', '/ˈsæl.ər.i/', TRUE, 'work_career', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('b1_deadline', 'deadline', 'son teslim tarihi', 'B1', 'We need to finish the report before the deadline.', 'Raporu son teslim tarihinden önce bitirmemiz gerekiyor.', '/ˈded.laɪn/', TRUE, 'work_career', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('b1_colleague', 'colleague', 'iş arkadaşı', 'B1', 'I asked a colleague to review my presentation.', 'Sunumumu incelemesi için bir iş arkadaşımdan rica ettim.', '/ˈkɒl.iːɡ/', TRUE, 'work_career', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('b1_lecture', 'lecture', 'ders; konferans', 'B1', 'The lecture about climate change was fascinating.', 'İklim değişikliği hakkındaki ders çok ilgi çekiciydi.', '/ˈlek.tʃər/', TRUE, 'education', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('b1_knowledge', 'knowledge', 'bilgi', 'B1', 'Reading regularly helps you build knowledge over time.', 'Düzenli okumak zamanla bilgi birikimini artırır.', '/ˈnɒl.ɪdʒ/', TRUE, 'education', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('b1_destination', 'destination', 'varış noktası', 'B1', 'Our final destination is a small town by the sea.', 'Son varış noktamız deniz kenarında küçük bir kasaba.', '/ˌdes.tɪˈneɪ.ʃən/', TRUE, 'travel', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('b1_ingredient', 'ingredient', 'malzeme', 'B1', 'Fresh tomatoes are the main ingredient in this sauce.', 'Bu sosun ana malzemesi taze domateslerdir.', '/ɪnˈɡriː.di.ənt/', TRUE, 'food_drink', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('b1_update', 'update', 'güncellemek', 'B1', 'Please update the app to get the latest features.', 'En yeni özellikleri almak için lütfen uygulamayı güncelle.', '/ˈʌp.deɪt/', TRUE, 'technology', 'fiil', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('b1_symptom', 'symptom', 'belirti; semptom', 'B1', 'A high temperature can be a symptom of an infection.', 'Yüksek ateş bir enfeksiyon belirtisi olabilir.', '/ˈsɪmp.təm/', TRUE, 'health', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('b1_recover', 'recover', 'iyileşmek', 'B1', 'It took her a week to recover from the flu.', 'Gripten iyileşmesi bir hafta sürdü.', '/rɪˈkʌv.ər/', TRUE, 'health', 'fiil', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('b1_achieve', 'achieve', 'başarmak; elde etmek', 'B1', 'She worked hard to achieve her goals.', 'Hedeflerine ulaşmak için çok çalıştı.', '/əˈtʃiːv/', TRUE, 'verbs', 'fiil', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('b1_consider', 'consider', 'düşünmek; değerlendirmek', 'B1', 'We need to consider all the options before deciding.', 'Karar vermeden önce tüm seçenekleri değerlendirmemiz gerekiyor.', '/kənˈsɪd.ər/', TRUE, 'verbs', 'fiil', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('b1_environment', 'environment', 'çevre; ortam', 'B1', 'We should protect the environment for future generations.', 'Gelecek nesiller için çevreyi korumalıyız.', '/ɪnˈvaɪ.rən.mənt/', TRUE, 'daily_life', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('b1_opportunity', 'opportunity', 'fırsat', 'B1', 'This job is a great opportunity to grow.', 'Bu iş, gelişmek için harika bir fırsat.', '/ˌɒp.əˈtjuː.nɪ.ti/', TRUE, 'work_career', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('b1_suggest', 'suggest', 'önermek; tavsiye etmek', 'B1', 'I suggest we leave early to avoid traffic.', 'Trafiği önlemek için erken ayrılmamızı öneririm.', '/səˈdʒest/', TRUE, 'verbs', 'fiil', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('b1_disappointed', 'disappointed', 'hayal kırıklığına uğramış', 'B1', 'He was disappointed when the concert was cancelled.', 'Konser iptal edildiğinde hayal kırıklığına uğradı.', '/ˌdɪs.əˈpɔɪn.tɪd/', TRUE, 'emotions', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('b1_confident', 'confident', 'kendinden emin; güvenli', 'B1', 'She felt confident before the presentation.', 'Sunum öncesinde kendinden emindi.', '/ˈkɒn.fɪ.dənt/', TRUE, 'emotions', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('b1_research', 'research', 'araştırma; araştırmak', 'B1', 'She spent months doing research for her thesis.', 'Tezi için aylarca araştırma yaptı.', '/rɪˈsɜːtʃ/', TRUE, 'education', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('b1_currency', 'currency', 'para birimi', 'B1', 'You need to exchange currency before you travel.', 'Seyahate çıkmadan önce para birimini değiştirmen gerekiyor.', '/ˈkʌr.ən.si/', TRUE, 'travel', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('b2_negotiate', 'negotiate', 'müzakere etmek', 'B2', 'They negotiated a better price with the supplier.', 'Tedarikçiyle daha iyi bir fiyat için müzakere ettiler.', '/nɪˈɡoʊ.ʃi.eɪt/', TRUE, 'work_career', 'fiil', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('b2_collaborate', 'collaborate', 'iş birliği yapmak', 'B2', 'The two companies decided to collaborate on the project.', 'İki şirket proje üzerinde iş birliği yapmaya karar verdi.', '/kəˈlæb.ər.eɪt/', TRUE, 'work_career', 'fiil', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('b2_efficiency', 'efficiency', 'verimlilik', 'B2', 'Improving efficiency can reduce production costs.', 'Verimliliği artırmak üretim maliyetlerini düşürebilir.', '/ɪˈfɪʃ.ən.si/', TRUE, 'work_career', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('b2_perception', 'perception', 'algı; kavrayış', 'B2', 'Public perception of the brand changed after the campaign.', 'Kampanya sonrası markanın kamuoyundaki algısı değişti.', '/pəˈsep.ʃən/', TRUE, 'daily_life', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('b2_substantial', 'substantial', 'önemli miktarda; büyük', 'B2', 'There was a substantial increase in sales last quarter.', 'Geçen çeyrekte satışlarda önemli bir artış oldu.', '/səbˈstæn.ʃəl/', TRUE, 'adjectives', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('b2_contribute', 'contribute', 'katkıda bulunmak', 'B2', 'Everyone should contribute to reducing pollution.', 'Herkes kirliliği azaltmaya katkıda bulunmalı.', '/kənˈtrɪb.juːt/', TRUE, 'verbs', 'fiil', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('b2_inevitable', 'inevitable', 'kaçınılmaz', 'B2', 'Change is inevitable in any growing organization.', 'Büyüyen her organizasyonda değişim kaçınılmazdır.', '/ɪnˈev.ɪ.tə.bəl/', TRUE, 'adjectives', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('b2_perspective', 'perspective', 'bakış açısı', 'B2', 'Try to see the problem from a different perspective.', 'Sorunu farklı bir bakış açısından görmeye çalış.', '/pəˈspek.tɪv/', TRUE, 'daily_life', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('b2_algorithm', 'algorithm', 'algoritma', 'B2', 'The search algorithm ranks results by relevance.', 'Arama algoritması sonuçları ilgiye göre sıralar.', '/ˈæl.ɡər.ɪ.ðəm/', TRUE, 'technology', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('b2_ambiguous', 'ambiguous', 'belirsiz; muğlak', 'B2', 'The contract contained several ambiguous clauses.', 'Sözleşme birkaç muğlak madde içeriyordu.', '/æmˈbɪɡ.ju.əs/', TRUE, 'adjectives', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('b2_implement', 'implement', 'uygulamak; hayata geçirmek', 'B2', 'They plan to implement the new policy next month.', 'Yeni politikayı gelecek ay uygulamayı planlıyorlar.', '/ˈɪm.plɪ.ment/', TRUE, 'verbs', 'fiil', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('b2_skeptical', 'skeptical', 'şüpheci; kuşkucu', 'B2', 'She was skeptical about the new treatment.', 'Yeni tedavi hakkında şüpheciydi.', '/ˈskep.tɪ.kəl/', TRUE, 'emotions', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('b2_nutrition', 'nutrition', 'beslenme; besin değeri', 'B2', 'Good nutrition is essential for a healthy lifestyle.', 'İyi beslenme sağlıklı bir yaşam tarzı için temeldir.', '/njuːˈtrɪʃ.ən/', TRUE, 'health', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('b2_feasible', 'feasible', 'uygulanabilir; yapılabilir', 'B2', 'We need a feasible plan before the deadline.', 'Son tarihten önce uygulanabilir bir plana ihtiyacımız var.', '/ˈfiː.zə.bəl/', TRUE, 'work_career', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('b2_justify', 'justify', 'gerekçelendirmek; haklı çıkarmak', 'B2', 'The report helps justify the additional cost.', 'Rapor, ek maliyeti gerekçelendirmeye yardımcı oluyor.', '/ˈdʒʌs.tɪ.faɪ/', TRUE, 'work_career', 'fiil', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('c1_eloquent', 'eloquent', 'belagatli; güzel konuşan', 'C1', 'She gave an eloquent speech at the conference.', 'Konferansta belagatli bir konuşma yaptı.', '/ˈel.ə.kwənt/', TRUE, 'adjectives', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('c1_pragmatic', 'pragmatic', 'pragmatik; pratik yaklaşımlı', 'C1', 'A pragmatic solution is often better than an ideal one.', 'Pragmatik bir çözüm çoğu zaman ideal olandan daha iyidir.', '/præɡˈmæt.ɪk/', TRUE, 'adjectives', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('c1_scrutinize', 'scrutinize', 'titizlikle incelemek', 'C1', 'The committee scrutinized every detail of the proposal.', 'Komite teklifin her ayrıntısını titizlikle inceledi.', '/ˈskruː.tɪ.naɪz/', TRUE, 'verbs', 'fiil', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('c1_consensus', 'consensus', 'görüş birliği; uzlaşı', 'C1', 'The board reached a consensus after hours of debate.', 'Yönetim kurulu saatler süren tartışmanın ardından uzlaşıya vardı.', '/kənˈsen.səs/', TRUE, 'work_career', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('c1_intricate', 'intricate', 'karmaşık; girift', 'C1', 'The painting has an intricate pattern of lines and shapes.', 'Tablonun girift bir çizgi ve şekil deseni var.', '/ˈɪn.trɪ.kət/', TRUE, 'adjectives', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('c1_alleviate', 'alleviate', 'hafifletmek; azaltmak', 'C1', 'This medicine can help alleviate the symptoms.', 'Bu ilaç belirtileri hafifletmeye yardımcı olabilir.', '/əˈliː.vi.eɪt/', TRUE, 'health', 'fiil', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('c1_compelling', 'compelling', 'ikna edici; çarpıcı', 'C1', 'The documentary makes a compelling case for change.', 'Belgesel, değişim için çarpıcı bir argüman ortaya koyuyor.', '/kəmˈpel.ɪŋ/', TRUE, 'adjectives', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('c1_articulate', 'articulate', 'açık seçik ifade etmek; net konuşan', 'C1', 'He was able to articulate his ideas very clearly.', 'Fikirlerini çok net bir şekilde ifade edebildi.', '/ɑːˈtɪk.jʊ.lɪt/', TRUE, 'verbs', 'fiil', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('c1_stringent', 'stringent', 'sıkı; katı; kısıtlayıcı', 'C1', 'The new regulations are more stringent than before.', 'Yeni düzenlemeler eskisinden daha katı.', '/ˈstrɪn.dʒənt/', TRUE, 'adjectives', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('c1_integrity', 'integrity', 'dürüstlük; bütünlük', 'C1', 'Her integrity made her a trusted leader.', 'Dürüstlüğü onu güvenilir bir lider yaptı.', '/ɪnˈteɡ.rɪ.ti/', TRUE, 'work_career', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('c1_paradox', 'paradox', 'paradoks; çelişki', 'C1', 'It''s a paradox that the more choices we have, the less satisfied we feel.', 'Ne kadar çok seçeneğimiz olursa o kadar az tatmin hissetmemiz bir paradoks.', '/ˈpær.ə.dɒks/', TRUE, 'education', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('c1_meticulous', 'meticulous', 'titiz; ayrıntılara dikkat eden', 'C1', 'She is meticulous about keeping her records organized.', 'Kayıtlarını düzenli tutmak konusunda son derece titiz.', '/mɪˈtɪk.jʊ.ləs/', TRUE, 'adjectives', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('c1_comprehensive', 'comprehensive', 'kapsamlı', 'C1', 'The guide provides a comprehensive overview of the process.', 'Rehber, sürecin kapsamlı bir genel görünümünü sunuyor.', '/ˌkɒm.prɪˈhen.sɪv/', TRUE, 'education', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('c1_mitigate', 'mitigate', 'hafifletmek; azaltmak', 'C1', 'The new measures should mitigate the risk.', 'Yeni önlemler riski azaltmalı.', '/ˈmɪt.ɪ.ɡeɪt/', TRUE, 'health', 'fiil', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('c1_provisional', 'provisional', 'geçici; kesinleşmemiş', 'C1', 'We reached a provisional agreement yesterday.', 'Dün geçici bir anlaşmaya vardık.', '/prəˈvɪʒ.ən.əl/', TRUE, 'work_career', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('c2_ubiquitous', 'ubiquitous', 'her yerde bulunan; yaygın', 'C2', 'Smartphones have become ubiquitous in modern life.', 'Akıllı telefonlar modern hayatta her yerde bulunur hale geldi.', '/juːˈbɪk.wɪ.təs/', TRUE, 'technology', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('c2_ephemeral', 'ephemeral', 'geçici; kısa ömürlü', 'C2', 'Fame can be ephemeral in the age of social media.', 'Sosyal medya çağında şöhret geçici olabilir.', '/ɪˈfem.ər.əl/', TRUE, 'adjectives', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('c2_nuance', 'nuance', 'nüans; ince ayrım', 'C2', 'Understanding the nuance of language takes years of practice.', 'Dilin nüanslarını anlamak yıllar süren pratik gerektirir.', '/ˈnjuː.ɑːns/', TRUE, 'education', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('c2_equivocal', 'equivocal', 'muğlak; iki anlamlı', 'C2', 'His equivocal response raised more questions.', 'Muğlak yanıtı daha fazla soru doğurdu.', '/ɪˈkwɪv.ə.kəl/', TRUE, 'adjectives', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('c2_propensity', 'propensity', 'eğilim; yatkınlık', 'C2', 'He has a propensity for exaggerating stories.', 'Hikayeleri abartmaya eğilimi var.', '/prəˈpen.sɪ.ti/', TRUE, 'daily_life', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('c2_ameliorate', 'ameliorate', 'iyileştirmek; düzeltmek', 'C2', 'New policies aim to ameliorate living conditions.', 'Yeni politikalar yaşam koşullarını iyileştirmeyi amaçlıyor.', '/əˈmiː.li.ər.eɪt/', TRUE, 'verbs', 'fiil', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('c2_sycophant', 'sycophant', 'dalkavuk; yaltakçı', 'C2', 'He surrounded himself with sycophants who never challenged him.', 'Kendisine hiçbir zaman meydan okumayan dalkavuklarla çevrelendi.', '/ˈsɪk.ə.fənt/', TRUE, 'work_career', 'isim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('c2_inexorable', 'inexorable', 'kaçınılmaz; önüne geçilmez', 'C2', 'The inexorable march of time changes everything.', 'Zamanın önüne geçilmez akışı her şeyi değiştirir.', '/ɪˈnek.sər.ə.bəl/', TRUE, 'adjectives', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('c2_circumspect', 'circumspect', 'temkinli; ihtiyatlı', 'C2', 'Be circumspect when signing any financial agreement.', 'Herhangi bir mali anlaşmayı imzalarken temkinli ol.', '/ˈsɜː.kəm.spekt/', TRUE, 'adjectives', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('c2_reiterate', 'reiterate', 'yinelemek; tekrar vurgulamak', 'C2', 'I''d like to reiterate the importance of this deadline.', 'Bu son tarihin önemini yinelemek istiyorum.', '/riːˈɪt.ər.eɪt/', TRUE, 'verbs', 'fiil', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('c2_veracious', 'veracious', 'doğru sözlü; dürüst', 'C2', 'A veracious account of events is essential in court.', 'Mahkemede olayların doğru sözlü bir anlatımı esastır.', '/vəˈreɪ.ʃəs/', TRUE, 'adjectives', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('c2_obfuscate', 'obfuscate', 'anlaşılmaz hale getirmek; karmaşıklaştırmak', 'C2', 'The wording seems designed to obfuscate the issue.', 'İfade, konuyu anlaşılmaz hale getirmek için seçilmiş gibi görünüyor.', '/ˈɒb.fʌ.skeɪt/', TRUE, 'verbs', 'fiil', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('c2_incongruous', 'incongruous', 'uyumsuz; bağdaşmayan', 'C2', 'The modern extension looked incongruous beside the historic building.', 'Modern ek bölüm, tarihi binanın yanında uyumsuz görünüyordu.', '/ɪnˈkɒŋ.ɡru.əs/', TRUE, 'adjectives', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('c2_recalcitrant', 'recalcitrant', 'inatçı; direnç gösteren', 'C2', 'The recalcitrant witness refused to answer the question.', 'Direnç gösteren tanık soruyu yanıtlamayı reddetti.', '/rɪˈkæl.sɪ.trənt/', TRUE, 'work_career', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('c2_pervasive', 'pervasive', 'yaygın; her yere nüfuz eden', 'C2', 'A pervasive smell of smoke filled the hallway.', 'Koridoru her yere yayılan bir duman kokusu kapladı.', '/pərˈveɪ.sɪv/', TRUE, 'daily_life', 'sıfat', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('pv_get_up', 'get up', 'yataktan kalkmak; uyanmak', 'A1', 'I get up at seven every morning.', 'Her sabah yedide kalkarım.', '/ɡet ʌp/', TRUE, 'phrasal_verbs', 'phrasal verb', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('pv_sit_down', 'sit down', 'oturmak', 'A1', 'Please sit down and wait a moment.', 'Lütfen otur ve bir dakika bekle.', '/sɪt daʊn/', TRUE, 'phrasal_verbs', 'phrasal verb', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('pv_turn_on', 'turn on', 'açmak (cihaz)', 'A1', 'Can you turn on the lights?', 'Işıkları açabilir misin?', '/tɜːn ɒn/', TRUE, 'phrasal_verbs', 'phrasal verb', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('pv_go_ahead', 'go ahead', 'devam et; buyur', 'A1', 'No, go ahead. The seat is free.', 'Hayır, buyur. Yer boş.', '/ɡəʊ əˈhed/', TRUE, 'phrasal_verbs', 'phrasal verb', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('pv_give_up', 'give up', 'vazgeçmek; bırakmak', 'A2', 'Don’t give up if the first try fails.', 'İlk deneme başarısız olsa da vazgeçme.', '/ɡɪv ʌp/', TRUE, 'phrasal_verbs', 'phrasal verb', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('pv_find_out', 'find out', 'öğrenmek; ortaya çıkarmak', 'A2', 'I need to find out what time the train leaves.', 'Trenin kaçta kalktığını öğrenmem lazım.', '/faɪnd aʊt/', TRUE, 'phrasal_verbs', 'phrasal verb', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('pv_look_after', 'look after', 'ilgilenmek; bakmak', 'A2', 'Can you look after my bag for a minute?', 'Bir dakikalığına çantama bakabilir misin?', '/lʊk ˈɑːf.tər/', TRUE, 'phrasal_verbs', 'phrasal verb', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('pv_put_off', 'put off', 'ertelemek', 'B1', 'Let’s not put off the meeting again.', 'Toplantıyı yine ertelemeyelim.', '/pʊt ɒf/', TRUE, 'phrasal_verbs', 'phrasal verb', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('pv_look_forward_to', 'look forward to', 'dört gözle beklemek', 'B1', 'I look forward to seeing you on Friday.', 'Cuma günü görüşmeyi dört gözle bekliyorum.', '/lʊk ˈfɔː.wəd tuː/', TRUE, 'phrasal_verbs', 'phrasal verb', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('pv_come_up_with', 'come up with', 'bir fikir/çözüm bulmak', 'B1', 'She came up with a better plan.', 'Daha iyi bir plan buldu.', '/kʌm ʌp wɪð/', TRUE, 'phrasal_verbs', 'phrasal verb', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('pv_carry_out', 'carry out', 'yerine getirmek; uygulamak', 'B2', 'They carried out the research last year.', 'Araştırmayı geçen yıl yürüttüler.', '/ˈkær.i aʊt/', TRUE, 'phrasal_verbs', 'phrasal verb', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('pv_look_into', 'look into', 'araştırmak; incelemek', 'B2', 'The manager will look into your complaint.', 'Yönetici şikayetini inceleyecek.', '/lʊk ˈɪn.tuː/', TRUE, 'phrasal_verbs', 'phrasal verb', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('pv_come_across', 'come across', 'tesadüfen rastlamak', 'C1', 'I came across an old photo yesterday.', 'Dün eski bir fotoğrafa rastladım.', '/kʌm əˈkrɒs/', TRUE, 'phrasal_verbs', 'phrasal verb', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('pv_zero_in_on', 'zero in on', 'dikkatini bir noktaya yoğunlaştırmak', 'C2', 'The report zeros in on the main risk.', 'Rapor asıl riske odaklanıyor.', '/ˈzɪə.rəʊ ɪn ɒn/', TRUE, 'phrasal_verbs', 'phrasal verb', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('id_piece_of_cake', 'piece of cake', 'çok kolay; çocuk oyuncağı', 'A2', 'The first question was a piece of cake.', 'İlk soru çocuk oyuncağıydı.', '/piːs əv keɪk/', TRUE, 'idioms', 'deyim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('id_break_the_ice', 'break the ice', 'ortamı yumuşatmak; sohbeti başlatmak', 'A2', 'A short joke helped break the ice.', 'Kısa bir şaka ortamı yumuşattı.', '/breɪk ði aɪs/', TRUE, 'idioms', 'deyim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('id_under_the_weather', 'under the weather', 'kendini iyi hissetmemek', 'A2', 'I am a bit under the weather today.', 'Bugün kendimi pek iyi hissetmiyorum.', '/ˈʌn.də ðə ˈweð.ər/', TRUE, 'idioms', 'deyim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('id_once_in_a_blue_moon', 'once in a blue moon', 'çok nadiren', 'B1', 'We eat out once in a blue moon.', 'Dışarıda çok nadiren yemek yeriz.', '/wʌns ɪn ə bluː muːn/', TRUE, 'idioms', 'deyim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('id_hit_the_books', 'hit the books', 'ders çalışmaya koyulmak', 'B1', 'I need to hit the books before the exam.', 'Sınavdan önce ders çalışmam lazım.', '/hɪt ðə bʊks/', TRUE, 'idioms', 'deyim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('id_ball_in_your_court', 'the ball is in your court', 'sıradaki adım sende', 'B2', 'I sent the offer; the ball is in your court.', 'Teklifi gönderdim; sıradaki adım sende.', '/bɔːl ɪn jɔː kɔːt/', TRUE, 'idioms', 'deyim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('id_beat_around_the_bush', 'beat around the bush', 'lafları gevelemek; konuya girmemek', 'C1', 'Stop beating around the bush and tell me.', 'Lafları geveleme ve söyle.', '/biːt əˈraʊnd ðə bʊʃ/', TRUE, 'idioms', 'deyim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('id_grain_of_salt', 'take it with a grain of salt', 'temkinli karşılamak; bire bir inanmamak', 'C2', 'Take online rumors with a grain of salt.', 'Çevrimiçi söylentilere temkinli yaklaş.', '/ɡreɪn əv sɔːlt/', TRUE, 'idioms', 'deyim', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('col_have_breakfast', 'have breakfast', 'kahvaltı yapmak', 'A1', 'We have breakfast at eight.', 'Saat sekizde kahvaltı yaparız.', '/hæv ˈbrek.fəst/', TRUE, 'collocations', 'kelime grubu', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('col_take_a_break', 'take a break', 'mola vermek', 'A1', 'Let’s take a break after this task.', 'Bu işten sonra mola verelim.', '/teɪk ə breɪk/', TRUE, 'collocations', 'kelime grubu', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('col_heavy_rain', 'heavy rain', 'şiddetli yağmur', 'A2', 'The match was cancelled because of heavy rain.', 'Maç şiddetli yağmur yüzünden iptal edildi.', '/ˈhev.i reɪn/', TRUE, 'collocations', 'kelime grubu', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('col_take_a_photo', 'take a photo', 'fotoğraf çekmek', 'A2', 'Can you take a photo of us?', 'Bizi fotoğraflar mısın?', '/teɪk ə ˈfəʊ.təʊ/', TRUE, 'collocations', 'kelime grubu', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('col_still_or_sparkling', 'still or sparkling', 'düz mü gazlı mı (su)', 'A2', 'Would you like still or sparkling water?', 'Düz mü gazlı su mu istersiniz?', '/stɪl ɔː ˈspɑː.klɪŋ/', TRUE, 'collocations', 'kelime grubu', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('col_make_a_decision', 'make a decision', 'karar vermek', 'B1', 'We need to make a decision today.', 'Bugün karar vermemiz gerekiyor.', '/meɪk ə dɪˈsɪʒ.ən/', TRUE, 'collocations', 'kelime grubu', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('col_pay_attention', 'pay attention', 'dikkat etmek', 'B1', 'Please pay attention to the instructions.', 'Lütfen talimatlara dikkat et.', '/peɪ əˈten.ʃən/', TRUE, 'collocations', 'kelime grubu', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('col_strongly_recommend', 'strongly recommend', 'kesinlikle tavsiye etmek', 'B2', 'I strongly recommend this course.', 'Bu kursu kesinlikle tavsiye ederim.', '/ˈstrɒŋ.li ˌrek.əˈmend/', TRUE, 'collocations', 'kelime grubu', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('col_raise_awareness', 'raise awareness', 'farkındalık yaratmak', 'C1', 'The campaign aims to raise awareness.', 'Kampanya farkındalık yaratmayı amaçlıyor.', '/reɪz əˈweə.nəs/', TRUE, 'collocations', 'kelime grubu', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL),
    ('col_draw_a_distinction', 'draw a distinction', 'ayrım yapmak', 'C2', 'We must draw a distinction between the two cases.', 'İki durum arasında ayrım yapmalıyız.', '/drɔː ə dɪˈstɪŋk.ʃən/', TRUE, 'collocations', 'kelime grubu', ARRAY[]::TEXT[], '[]'::JSONB, NULL, NULL)
ON CONFLICT (word) DO UPDATE SET
    catalog_key = EXCLUDED.catalog_key, meaning_tr = EXCLUDED.meaning_tr,
    level = EXCLUDED.level, example_en = EXCLUDED.example_en, example_tr = EXCLUDED.example_tr,
    pronunciation = EXCLUDED.pronunciation, is_active = EXCLUDED.is_active,
    category_id = EXCLUDED.category_id, part_of_speech = EXCLUDED.part_of_speech
WHERE public.words.catalog_key IS NULL OR public.words.catalog_key = EXCLUDED.catalog_key;

INSERT INTO public.dialogues (id, title_en, title_tr, scenario, level, linked_word_keys, is_active) VALUES
    ('dlg_seat_taken', 'Is this seat taken?', 'Burası dolu mu?', 'Bir kafede veya trende yanındaki boş sandalyeye oturmak için izin istersin.', 'A1', ARRAY['pv_go_ahead', 'a1_please']::TEXT[], TRUE),
    ('dlg_restaurant', 'Ordering at a Restaurant', 'Restoranda sipariş verme', 'Bir restoranda garsonla sipariş verirsin.', 'A2', ARRAY['a2_delicious', 'col_still_or_sparkling']::TEXT[], TRUE),
    ('dlg_meeting', 'Meeting Someone New', 'Yeni biriyle tanışma', 'Bir etkinlikte ilk kez tanışıyorsunuz.', 'A1', ARRAY['a1_name', 'id_break_the_ice']::TEXT[], TRUE),
    ('dlg_shopping', 'Shopping for Clothes', 'Alışveriş', 'Bir mağazada beden ve fiyat soruyorsun.', 'A2', ARRAY['a2_choose']::TEXT[], TRUE),
    ('dlg_travel', 'At the Airport Desk', 'Havalimanı check-in', 'Uçuş için check-in yapıyorsun.', 'A2', ARRAY['a2_luggage', 'a2_journey']::TEXT[], TRUE),
    ('dlg_interview', 'A Job Interview', 'İş görüşmesi', 'Kısa bir iş görüşmesinin başlangıcı.', 'B1', ARRAY['a2_interview', 'b1_opportunity', 'col_make_a_decision']::TEXT[], TRUE),
    ('dlg_phone', 'A Phone Call', 'Telefon konuşması', 'Bir ofisi arayıp randevu değiştiriyorsun.', 'B1', ARRAY['a2_appointment']::TEXT[], TRUE),
    ('dlg_small_talk', 'Small Talk at Work', 'Günlük sohbet', 'İş yerinde kahve arasında kısa sohbet.', 'A2', ARRAY['id_break_the_ice', 'a2_excited']::TEXT[], TRUE),
    ('dlg_negotiate', 'Negotiating a Deadline', 'Teslim tarihi müzakeresi', 'Bir projede teslim tarihini nazikçe yeniden konuşuyorsun.', 'B2', ARRAY['b1_deadline', 'b2_negotiate', 'pv_put_off']::TEXT[], TRUE),
    ('dlg_feedback', 'Giving Careful Feedback', 'Dikkatli geri bildirim', 'Bir meslektaşına raporu hakkında nazik ama net yorum yapıyorsun.', 'C1', ARRAY['c1_articulate', 'col_raise_awareness']::TEXT[], TRUE)
ON CONFLICT (id) DO UPDATE SET title_en = EXCLUDED.title_en, title_tr = EXCLUDED.title_tr,
    scenario = EXCLUDED.scenario, level = EXCLUDED.level,
    linked_word_keys = EXCLUDED.linked_word_keys, is_active = EXCLUDED.is_active;

INSERT INTO public.dialogue_lines (dialogue_id, order_index, speaker, text_en, text_tr, usage_note) VALUES
    ('dlg_seat_taken', 0, 'A', 'Hi, is this seat taken?', 'Merhaba, burası dolu mu?', 'Nazikçe yer sorulurken doğal bir açılış cümlesi.'),
    ('dlg_seat_taken', 1, 'B', 'No, go ahead.', 'Hayır, buyur.', 'Bu bağlamda “go ahead” = “devam et / oturabilirsin”; izin vermek.'),
    ('dlg_seat_taken', 2, 'A', 'Thanks! Are you waiting for someone?', 'Teşekkürler! Birini mi bekliyorsun?', NULL),
    ('dlg_seat_taken', 3, 'B', 'No, I am just reading. Please sit down.', 'Hayır, sadece okuyorum. Lütfen otur.', NULL),
    ('dlg_restaurant', 0, 'Waiter', 'Hi, are you ready to order?', 'Merhaba, sipariş vermeye hazır mısınız?', NULL),
    ('dlg_restaurant', 1, 'You', 'Yes. I’d like the chicken, please.', 'Evet. Tavuk istiyorum, lütfen.', NULL),
    ('dlg_restaurant', 2, 'Waiter', 'Would you like still or sparkling water?', 'Düz mü gazlı su mu istersiniz?', NULL),
    ('dlg_restaurant', 3, 'You', 'Still water, please. And the soup of the day.', 'Düz su, lütfen. Bir de günün çorbası.', NULL),
    ('dlg_restaurant', 4, 'Waiter', 'Great choice. It will be ready soon.', 'Güzel seçim. Kısa sürede hazır olacak.', NULL),
    ('dlg_meeting', 0, 'A', 'Hi, I’m Emma. What’s your name?', 'Merhaba, ben Emma. Adın ne?', NULL),
    ('dlg_meeting', 1, 'B', 'I’m Omar. Nice to meet you.', 'Ben Omar. Tanıştığımıza memnun oldum.', NULL),
    ('dlg_meeting', 2, 'A', 'Nice to meet you too. Are you new here?', 'Ben de memnun oldum. Burası yeni misin?', NULL),
    ('dlg_meeting', 3, 'B', 'Yes, I started this week.', 'Evet, bu hafta başladım.', NULL),
    ('dlg_shopping', 0, 'You', 'Excuse me, do you have this shirt in a medium?', 'Affedersiniz, bu gömlek medium bedende var mı?', NULL),
    ('dlg_shopping', 1, 'Clerk', 'Let me check. Yes, here you are.', 'Bakayım. Evet, buyurun.', NULL),
    ('dlg_shopping', 2, 'You', 'Thanks. Can I try it on?', 'Teşekkürler. Deneyebilir miyim?', NULL),
    ('dlg_shopping', 3, 'Clerk', 'Of course. The fitting room is over there.', 'Tabii. Deneme kabini şurada.', NULL),
    ('dlg_travel', 0, 'Agent', 'Good morning. Passport, please.', 'Günaydın. Pasaportunuzu alabilir miyim?', NULL),
    ('dlg_travel', 1, 'You', 'Here you are. I have one suitcase.', 'Buyurun. Bir bavulum var.', NULL),
    ('dlg_travel', 2, 'Agent', 'Window or aisle seat?', 'Cam kenarı mı koridor mu?', NULL),
    ('dlg_travel', 3, 'You', 'A window seat, please.', 'Cam kenarı, lütfen.', NULL),
    ('dlg_interview', 0, 'Interviewer', 'Thanks for coming in today. Tell me about yourself.', 'Bugün geldiğiniz için teşekkürler. Kendinizden bahseder misiniz?', NULL),
    ('dlg_interview', 1, 'You', 'I have three years of experience in customer service.', 'Müşteri hizmetlerinde üç yıllık deneyimim var.', NULL),
    ('dlg_interview', 2, 'Interviewer', 'Why do you want this opportunity?', 'Bu fırsatı neden istiyorsunuz?', NULL),
    ('dlg_interview', 3, 'You', 'I want to grow and take on more responsibility.', 'Gelişmek ve daha fazla sorumluluk almak istiyorum.', NULL),
    ('dlg_phone', 0, 'You', 'Hello, this is Maya. Could I speak to Mr. Lewis?', 'Merhaba, ben Maya. Bay Lewis ile görüşebilir miyim?', NULL),
    ('dlg_phone', 1, 'Clerk', 'He’s in a meeting. Can I take a message?', 'Toplantıda. Mesaj bırakabilir miyim?', NULL),
    ('dlg_phone', 2, 'You', 'Yes. I need to change my appointment to Friday.', 'Evet. Randevumu cumaya almam gerekiyor.', NULL),
    ('dlg_phone', 3, 'Clerk', 'I’ll let him know. Thanks for calling.', 'Ona ileteceğim. Aradığınız için teşekkürler.', NULL),
    ('dlg_small_talk', 0, 'A', 'The weather is lovely today, isn’t it?', 'Bugün hava çok güzel, değil mi?', NULL),
    ('dlg_small_talk', 1, 'B', 'It is! I might walk home after work.', 'Öyle! İşten sonra yürüyerek gidebilirim.', NULL),
    ('dlg_small_talk', 2, 'A', 'Good idea. Do you have a busy afternoon?', 'İyi fikir. Öğleden sonra yoğun musun?', NULL),
    ('dlg_small_talk', 3, 'B', 'A few meetings, then I’m free.', 'Birkaç toplantı, sonra boşum.', NULL),
    ('dlg_negotiate', 0, 'You', 'Could we look at the deadline again?', 'Teslim tarihine bir daha bakabilir miyiz?', NULL),
    ('dlg_negotiate', 1, 'Manager', 'What’s the issue?', 'Sorun nedir?', NULL),
    ('dlg_negotiate', 2, 'You', 'If we don’t put off the launch, the quality may drop.', 'Lansmanı ertelemezsek kalite düşebilir.', NULL),
    ('dlg_negotiate', 3, 'Manager', 'Let’s not delay it. Can you come up with a shorter plan?', 'Ertelemeyelim. Daha kısa bir plan bulabilir misin?', NULL),
    ('dlg_feedback', 0, 'You', 'The report is compelling, but a few claims feel a bit ambiguous.', 'Rapor ikna edici, ama birkaç iddia biraz muğlak duruyor.', NULL),
    ('dlg_feedback', 1, 'Colleague', 'Which parts should I scrutinize?', 'Hangi kısımları titizlikle incelemeliyim?', NULL),
    ('dlg_feedback', 2, 'You', 'The conclusion. If you articulate the evidence more clearly, it will land better.', 'Sonuç bölümü. Kanıtı daha net ifade edersen daha iyi oturur.', NULL),
    ('dlg_feedback', 3, 'Colleague', 'That’s fair. I’ll revise it this afternoon.', 'Haklısın. Öğleden sonra düzelteceğim.', NULL)
ON CONFLICT (dialogue_id, order_index) DO UPDATE SET speaker = EXCLUDED.speaker, text_en = EXCLUDED.text_en, text_tr = EXCLUDED.text_tr, usage_note = EXCLUDED.usage_note;

INSERT INTO public.dialogue_quiz_questions (dialogue_id, order_index, prompt, options, correct_index, explanation) VALUES
    ('dlg_seat_taken', 0, '“Go ahead” bu diyalogda ne anlama gelir?', ARRAY['Vazgeç', 'Buyur, oturabilirsin', 'İlerle ve koş', 'Yolu kapat']::TEXT[], 1, 'Burada “go ahead” izin verir: sandalyeye oturabilirsin.'),
    ('dlg_seat_taken', 1, 'A neden soru soruyor?', ARRAY['Hesabı istemek için', 'Boş yer olup olmadığını öğrenmek için', 'Yemek sipariş etmek için', 'Saati sormak için']::TEXT[], 1, '“Is this seat taken?” boş koltuk kontrolüdür.'),
    ('dlg_restaurant', 0, '“I’d like the chicken” ne ifade eder?', ARRAY['Tavuğu beğenmedim', 'Tavuk sipariş etmek istiyorum', 'Tavuğu iade ediyorum', 'Hesabı istiyorum']::TEXT[], 1, '“I’d like…” nazik sipariş kalıbıdır.'),
    ('dlg_restaurant', 1, 'Still water nedir?', ARRAY['Gazlı su', 'Sıcak su', 'Düz / gazsız su', 'Meyve suyu']::TEXT[], 2, 'Still = gazsız, sparkling = gazlı.'),
    ('dlg_meeting', 0, '“Nice to meet you” ne zaman kullanılır?', ARRAY['Vedalaşırken', 'İlk tanışmada', 'Sipariş verirken', 'Özür dilerken']::TEXT[], 1, 'İlk tanışmada nazik bir kalıptır.'),
    ('dlg_shopping', 0, '“Can I try it on?” ne anlama gelir?', ARRAY['Fiyatını sorabilir miyim?', 'Bunu deneyebilir miyim?', 'Bunu hediye edebilir miyim?', 'İndirim var mı?']::TEXT[], 1, 'try on = giysiyi denemek.'),
    ('dlg_travel', 0, 'Aisle seat nedir?', ARRAY['Cam kenarı koltuk', 'Koridor tarafı koltuk', 'Acil çıkış', 'Bagaj kaydı']::TEXT[], 1, 'aisle = koridor.'),
    ('dlg_interview', 0, '“Tell me about yourself” görüşmede ne ister?', ARRAY['Ailenin adresini', 'Kısa ve ilgili bir tanıtım', 'Hobilerin tam listesini', 'Maaş talebini hemen']::TEXT[], 1, 'Kısa, işle ilgili bir özet beklenir.'),
    ('dlg_phone', 0, '“Can I take a message?” ne anlama gelir?', ARRAY['Telefonu kapatabilir miyim?', 'Mesajınızı iletebilir miyim?', 'Sizi arayabilir miyim?', 'Toplantıya katılabilir miyim?']::TEXT[], 1, 'Karşı taraf yokken mesaj almak için kullanılır.'),
    ('dlg_small_talk', 0, 'Bu konuşmanın amacı nedir?', ARRAY['Resmi şikayet', 'Günlük sohbet / small talk', 'İşten kovulmak', 'Sipariş vermek']::TEXT[], 1, 'Hava ve gün planı, ortamı yumuşatan small talk’tır.'),
    ('dlg_negotiate', 0, 'Bu diyalogda “put off” ne anlama gelir?', ARRAY['Kapatmak', 'Ertelemek', 'Vazgeçmek', 'Teslim etmek']::TEXT[], 1, 'put off = ertelemek.'),
    ('dlg_feedback', 0, '“Articulate the evidence” burada ne ister?', ARRAY['Kanıtı gizlemek', 'Kanıtı açık ve net ifade etmek', 'Kanıtı silmek', 'Toplantıyı iptal etmek']::TEXT[], 1, 'articulate = açık seçik ifade etmek.')
ON CONFLICT (dialogue_id, order_index) DO UPDATE SET prompt = EXCLUDED.prompt, options = EXCLUDED.options, correct_index = EXCLUDED.correct_index, explanation = EXCLUDED.explanation;

-- Structured learning notes that were previously bundled in the app.
UPDATE public.words SET synonyms = ARRAY['accomplish', 'attain'],
    grammar_note = 'Transitive verb: achieve + noun. “Achieve a goal / result / success.”'
WHERE catalog_key = 'b1_achieve';
UPDATE public.words SET grammar_note = 'Intransitive. “I get up at 7.” Not used with an object.',
    usage_note = 'Günlük rutinde uyanıp yataktan kalkmak için kullanılır.'
WHERE catalog_key = 'pv_get_up';
UPDATE public.words SET senses = '[{"meaning_tr":"vazgeçmek; bırakmak","example_en":"She gave up smoking last year.","example_tr":"Geçen yıl sigarayı bıraktı.","note":"Alışkanlık veya girişimden vazgeçmek."},{"meaning_tr":"teslim etmek; elinden bırakmak","example_en":"He gave up his seat to an older passenger.","example_tr":"Yerini yaşlı bir yolcuya verdi."}]'::JSONB,
    grammar_note = 'give up + noun / give up + -ing: give up chocolate, give up trying.'
WHERE catalog_key = 'pv_give_up';
UPDATE public.words SET grammar_note = 'find out + clause / about + noun: find out what happened.',
    usage_note = 'Bilgiyi keşfetmek veya öğrenmek; “find” tek başına “bulmak”tır.'
WHERE catalog_key = 'pv_find_out';
UPDATE public.words SET grammar_note = 'look forward to + noun / -ing. “to” bir preposition’dır: looking forward to seeing you.'
WHERE catalog_key = 'pv_look_forward_to';
UPDATE public.words SET usage_note = 'İlk tanışmada sohbeti başlatmak, ortamı yumuşatmak. Kelime kelime “buz kırmak” değil.',
    grammar_note = 'Often: break the ice with a joke / question.'
WHERE catalog_key = 'id_break_the_ice';
UPDATE public.words SET senses = '[{"meaning_tr":"devam et; buyur; oturabilirsin","example_en":"No, go ahead. The seat is free.","example_tr":"Hayır, buyur. Yer boş.","note":"Bu bağlamda izin vermek: sandalyeye oturabilirsin. “Vazgeçmek” anlamına gelmez."}]'::JSONB,
    usage_note = '“Go ahead” günlük konuşmada “devam et / buyur” demektir; örneğin boş koltuğa oturma izni.',
    grammar_note = 'Often used alone as a short reply: “Go ahead.”'
WHERE catalog_key = 'pv_go_ahead';
UPDATE public.words SET grammar_note = 'Collocation: make (not do) a decision. Also: take a decision (UK).'
WHERE catalog_key = 'col_make_a_decision';
UPDATE public.words SET usage_note = '“Strong rain” denmez; doğal eşleşme “heavy rain”dir.'
WHERE catalog_key = 'col_heavy_rain';

