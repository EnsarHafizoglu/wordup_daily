-- Repair the two A1 adventure scenarios that currently have no linked dialogue.
-- Safe to run again: content_key identifies each inserted dialogue.

WITH pending AS (
    SELECT
        s.id AS scenario_id,
        s.level_code AS level,
        l.title_tr AS category,
        s.title_en,
        s.title_tr,
        COALESCE(NULLIF(s.objective_tr, ''), s.briefing_tr, s.title_tr) AS description
    FROM public.dialogue_scenarios AS s
    JOIN public.dialogue_locations AS l ON l.id = s.location_id
    WHERE s.level_code = 'A1'
      AND s.id IN ('a1_cafe_find_seat', 'a1_park_meet_someone')
      AND s.is_active = TRUE
      AND NOT EXISTS (
          SELECT 1 FROM public.dialogues AS d WHERE d.scenario_id = s.id
      )
), sequenced AS (
    SELECT p.*,
           (SELECT COALESCE(MAX(d.sequence_no), 0)
            FROM public.dialogues AS d WHERE d.level = p.level)
             + row_number() OVER (ORDER BY p.scenario_id) AS sequence_no
    FROM pending AS p
)
INSERT INTO public.dialogues
    (content_key, title, title_tr, level, category, description,
     sequence_no, is_active, scenario_id)
SELECT 'dlg_' || scenario_id, title_en, title_tr, level, category, description,
       sequence_no, TRUE, scenario_id
FROM sequenced
ON CONFLICT (content_key) WHERE content_key IS NOT NULL
DO UPDATE SET title = EXCLUDED.title,
              title_tr = EXCLUDED.title_tr,
              level = EXCLUDED.level,
              category = EXCLUDED.category,
              description = EXCLUDED.description,
              is_active = TRUE,
              scenario_id = EXCLUDED.scenario_id;

-- Replace only these two dialogues' lines so rerunning does not duplicate them.
DELETE FROM public.dialogue_lines AS line
USING public.dialogues AS d
WHERE line.dialogue_id = d.id
  AND d.content_key IN ('dlg_a1_cafe_find_seat', 'dlg_a1_park_meet_someone');

INSERT INTO public.dialogue_lines (dialogue_id, line_no, speaker, text_en, text_tr)
SELECT d.id, line.line_no, line.speaker, line.text_en, line.text_tr
FROM public.dialogues AS d
JOIN (VALUES
    ('dlg_a1_cafe_find_seat', 1, 'You', 'Good morning. Is this seat free?', 'Günaydın. Bu yer boş mu?'),
    ('dlg_a1_cafe_find_seat', 2, 'Staff', 'Yes, it is. You can sit here.', 'Evet, boş. Buraya oturabilirsiniz.'),
    ('dlg_a1_cafe_find_seat', 3, 'You', 'Thank you. Can I see the menu?', 'Teşekkürler. Menüyü görebilir miyim?'),
    ('dlg_a1_cafe_find_seat', 4, 'Staff', 'Of course. Here you are.', 'Elbette. Buyurun.'),
    ('dlg_a1_park_meet_someone', 1, 'Alex', 'Hi. Is this seat free?', 'Merhaba. Bu yer boş mu?'),
    ('dlg_a1_park_meet_someone', 2, 'Sam', 'Yes, it is. I am waiting for my friend.', 'Evet, boş. Arkadaşımı bekliyorum.'),
    ('dlg_a1_park_meet_someone', 3, 'Alex', 'My name is Alex. What is your name?', 'Benim adım Alex. Senin adın ne?'),
    ('dlg_a1_park_meet_someone', 4, 'Sam', 'I am Sam. Nice to meet you.', 'Ben Sam. Tanıştığıma memnun oldum.')
) AS line(content_key, line_no, speaker, text_en, text_tr)
  ON d.content_key = line.content_key;

DELETE FROM public.dialogue_quiz_questions AS quiz
USING public.dialogues AS d
WHERE quiz.dialogue_id = d.id
  AND d.content_key IN ('dlg_a1_cafe_find_seat', 'dlg_a1_park_meet_someone');

INSERT INTO public.dialogue_quiz_questions
    (dialogue_id, order_index, prompt, options, correct_index, explanation)
SELECT d.id, 0, quiz.prompt, quiz.options, quiz.correct_index, quiz.explanation
FROM public.dialogues AS d
JOIN (VALUES
    ('dlg_a1_cafe_find_seat',
     'What does the visitor ask first?',
     ARRAY['If the seat is free', 'Where the airport is', 'How much the coffee costs']::text[],
     0,
     'The visitor asks, “Is this seat free?”'),
    ('dlg_a1_park_meet_someone',
     'What do Alex and Sam do?',
     ARRAY['They introduce themselves', 'They order dinner', 'They buy a ticket']::text[],
     0,
     'They say their names and meet each other.')
) AS quiz(content_key, prompt, options, correct_index, explanation)
  ON d.content_key = quiz.content_key;

-- Confirm both scenarios now have a linked dialogue, four lines, and one quiz.
SELECT s.id AS scenario_id,
       d.id AS dialogue_id,
       d.content_key,
       count(DISTINCT line.id) AS line_count,
       count(DISTINCT quiz.id) AS quiz_question_count
FROM public.dialogue_scenarios AS s
LEFT JOIN public.dialogues AS d ON d.scenario_id = s.id AND d.is_active = TRUE
LEFT JOIN public.dialogue_lines AS line ON line.dialogue_id = d.id
LEFT JOIN public.dialogue_quiz_questions AS quiz ON quiz.dialogue_id = d.id
WHERE s.id IN ('a1_cafe_find_seat', 'a1_park_meet_someone')
GROUP BY s.id, d.id, d.content_key
ORDER BY s.id;
