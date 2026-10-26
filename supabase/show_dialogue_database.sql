-- Diyalog yolculugundaki verileri tablolar halinde inceleme sorgulari.
-- Supabase SQL Editor'da calistir. Her SELECT ayri bir sonuc kumesi dondurur.

-- 1) CEFR seviyeleri
SELECT *
FROM public.dialogue_levels
ORDER BY sort_order;

-- 2) Mekan sozlugu (aktif/pasif tum mekanlar)
SELECT *
FROM public.dialogue_locations
ORDER BY id;

-- 3) Seviyelerdeki mekan sirasi ve kilitler
SELECT *
FROM public.dialogue_level_locations
ORDER BY level_code, sequence_no;

-- 4) Mekanlarin senaryolari/gorevleri
SELECT *
FROM public.dialogue_scenarios
ORDER BY level_code, location_id, sequence_no;

-- 5) Diyalog katalogu; scenario_id ile senaryoya baglidir.
SELECT *
FROM public.dialogues
ORDER BY level, sequence_no, id;

-- 6) Diyalog replikleri. Mevcut Supabase semanda sira kolonu line_no.
SELECT *
FROM public.dialogue_lines
ORDER BY dialogue_id, line_no;

-- 7) Diyalog quiz sorulari
SELECT *
FROM public.dialogue_quiz_questions
ORDER BY dialogue_id, order_index;

-- 8) Senaryo bazli ilerleme (yalnizca RLS'in izin verdigi kullanicilar gorur)
SELECT *
FROM public.user_scenario_progress
ORDER BY user_id, scenario_id;

-- 9) Diyalog bazli ilerleme (bu tablo projede mevcutsa calistir)
SELECT *
FROM public.user_dialogue_progress
ORDER BY user_id, dialogue_id;

-- 10) Gunluk diyalog atamasi (daily_dialogues tablosu mevcutsa kaldirilan
-- yorum isaretlerini silip calistir).
-- SELECT *
-- FROM public.daily_dialogues
-- ORDER BY display_date, level;

-- Istege bagli: aktif A1 yolundaki her senaryonun diyalog/replik sayisi
SELECT
    s.level_code,
    ll.sequence_no AS location_sequence,
    l.title_tr AS location,
    s.sequence_no AS scenario_sequence,
    s.title_tr AS scenario,
    d.id AS dialogue_id,
    d.content_key,
    count(DISTINCT line.id) AS line_count,
    count(DISTINCT quiz.id) AS quiz_question_count
FROM public.dialogue_scenarios AS s
JOIN public.dialogue_level_locations AS ll
  ON ll.level_code = s.level_code
 AND ll.location_id = s.location_id
JOIN public.dialogue_locations AS l ON l.id = s.location_id
LEFT JOIN public.dialogues AS d
  ON d.scenario_id = s.id AND d.is_active = TRUE
LEFT JOIN public.dialogue_lines AS line ON line.dialogue_id = d.id
LEFT JOIN public.dialogue_quiz_questions AS quiz ON quiz.dialogue_id = d.id
WHERE s.level_code = 'A1'
  AND s.is_active = TRUE
  AND ll.is_active = TRUE
  AND l.is_active = TRUE
GROUP BY s.level_code, ll.sequence_no, l.title_tr, s.sequence_no,
         s.title_tr, d.id, d.content_key
ORDER BY ll.sequence_no, s.sequence_no;
