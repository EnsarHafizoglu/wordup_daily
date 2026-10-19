-- Ensure every CEFR level has at least 15 active words for the largest
-- onboarding daily goal. This only adds catalog rows and is safe to rerun.
INSERT INTO public.words (
    word, meaning_tr, level, example_en, example_tr,
    pronunciation, is_active, category_id, part_of_speech
)
VALUES
    ('feasible', 'uygulanabilir; yapılabilir', 'B2',
        'We need a feasible plan before the deadline.',
        'Son tarihten önce uygulanabilir bir plana ihtiyacımız var.',
        '/ˈfiː.zə.bəl/', true, 'work_career', 'sıfat'),
    ('justify', 'gerekçelendirmek; haklı çıkarmak', 'B2',
        'The report helps justify the additional cost.',
        'Rapor, ek maliyeti gerekçelendirmeye yardımcı oluyor.',
        '/ˈdʒʌs.tɪ.faɪ/', true, 'work_career', 'fiil'),
    ('comprehensive', 'kapsamlı', 'C1',
        'The guide provides a comprehensive overview of the process.',
        'Rehber, sürecin kapsamlı bir genel görünümünü sunuyor.',
        '/ˌkɒm.prɪˈhen.sɪv/', true, 'education', 'sıfat'),
    ('mitigate', 'hafifletmek; azaltmak', 'C1',
        'The new measures should mitigate the risk.',
        'Yeni önlemler riski azaltmalı.',
        '/ˈmɪt.ɪ.ɡeɪt/', true, 'health', 'fiil'),
    ('provisional', 'geçici; kesinleşmemiş', 'C1',
        'We reached a provisional agreement yesterday.',
        'Dün geçici bir anlaşmaya vardık.',
        '/prəˈvɪʒ.ən.əl/', true, 'work_career', 'sıfat'),
    ('obfuscate', 'anlaşılmaz hale getirmek; karmaşıklaştırmak', 'C2',
        'The wording seems designed to obfuscate the issue.',
        'İfade, konuyu anlaşılmaz hale getirmek için seçilmiş gibi görünüyor.',
        '/ˈɒb.fʌ.skeɪt/', true, 'verbs', 'fiil'),
    ('incongruous', 'uyumsuz; bağdaşmayan', 'C2',
        'The modern extension looked incongruous beside the historic building.',
        'Modern ek bölüm, tarihi binanın yanında uyumsuz görünüyordu.',
        '/ɪnˈkɒŋ.ɡru.əs/', true, 'adjectives', 'sıfat'),
    ('recalcitrant', 'inatçı; direnç gösteren', 'C2',
        'The recalcitrant witness refused to answer the question.',
        'Direnç gösteren tanık soruyu yanıtlamayı reddetti.',
        '/rɪˈkæl.sɪ.trənt/', true, 'work_career', 'sıfat'),
    ('pervasive', 'yaygın; her yere nüfuz eden', 'C2',
        'A pervasive smell of smoke filled the hallway.',
        'Koridoru her yere yayılan bir duman kokusu kapladı.',
        '/pərˈveɪ.sɪv/', true, 'daily_life', 'sıfat')
ON CONFLICT (word) DO NOTHING;
