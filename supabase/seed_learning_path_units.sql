-- Populate the learning path tables used by the app.
-- Safe to rerun: existing units and word links are kept; missing rows are added.
-- Word links prefer dialogues.linked_word_keys. Adventure dialogues without
-- explicit links use exact active vocabulary phrases from their scenario title
-- and objective (up to three words per dialogue).

BEGIN;

CREATE TEMP TABLE learning_path_seed_map ON COMMIT DROP AS
WITH eligible_dialogues AS (
    SELECT
        scenario.id AS scenario_id,
        scenario.level_code,
        scenario.sequence_no AS scenario_sequence,
        scenario.title_en,
        scenario.objective_en,
        location.sequence_no AS location_sequence,
        dialogue.id AS dialogue_id,
        COALESCE(to_jsonb(dialogue)->'linked_word_keys', '[]'::jsonb)
            AS linked_word_keys,
        ROW_NUMBER() OVER (
            PARTITION BY scenario.level_code
            ORDER BY location.sequence_no, scenario.sequence_no, dialogue.id
        )::integer AS unit_sequence
    FROM public.dialogue_scenarios AS scenario
    JOIN public.dialogue_levels AS level
      ON level.code = scenario.level_code
     AND level.is_active = TRUE
    JOIN public.dialogue_level_locations AS location
      ON location.level_code = scenario.level_code
     AND location.location_id = scenario.location_id
     AND location.is_active = TRUE
    JOIN public.dialogues AS dialogue
      ON dialogue.scenario_id = scenario.id
     AND dialogue.level = scenario.level_code
     AND dialogue.is_active = TRUE
    WHERE scenario.is_active = TRUE
), explicit_links AS (
    SELECT DISTINCT
        eligible.dialogue_id,
        word.id AS word_id,
        0 AS source_order,
        0 AS match_length
    FROM eligible_dialogues AS eligible
    CROSS JOIN LATERAL jsonb_array_elements_text(
        CASE
            WHEN jsonb_typeof(eligible.linked_word_keys) = 'array'
                THEN eligible.linked_word_keys
            ELSE '[]'::jsonb
        END
    ) AS linked(word_key)
    JOIN public.words AS word
      ON COALESCE(to_jsonb(word)->>'catalog_key', '') = linked.word_key
      OR word.word = linked.word_key
    WHERE word.is_active = TRUE
      AND word.level = eligible.level_code
      AND COALESCE(to_jsonb(word)->>'category_id', '') NOT IN
          ('phrasal_verbs', 'idioms', 'collocations')
), scenario_text AS (
    SELECT eligible.dialogue_id,
           eligible.level_code,
           source.text_value,
           source.source_order
    FROM eligible_dialogues AS eligible
    CROSS JOIN LATERAL (VALUES
        (COALESCE(eligible.title_en, ''), 1),
        (COALESCE(eligible.objective_en, ''), 2)
    ) AS source(text_value, source_order)
    UNION ALL
    SELECT eligible.dialogue_id,
           eligible.level_code,
           line.text_en,
           3 AS source_order
    FROM eligible_dialogues AS eligible
    JOIN public.dialogue_lines AS line
      ON line.dialogue_id = eligible.dialogue_id
), title_matches AS (
    SELECT DISTINCT
        source.dialogue_id,
        word.id AS word_id,
        source.source_order,
        length(trim(word.word)) AS match_length
    FROM scenario_text AS source
    JOIN public.words AS word
      ON word.level = source.level_code
     AND word.is_active = TRUE
     AND COALESCE(to_jsonb(word)->>'category_id', '') NOT IN
         ('phrasal_verbs', 'idioms', 'collocations')
     AND position(
        ' ' || trim(regexp_replace(lower(word.word), '[^a-z]+', ' ', 'g')) || ' '
        IN
        ' ' || trim(regexp_replace(lower(source.text_value), '[^a-z]+', ' ', 'g')) || ' '
     ) > 0
    WHERE trim(regexp_replace(lower(word.word), '[^a-z]+', ' ', 'g')) <> ''
      AND trim(regexp_replace(lower(word.word), '[^a-z]+', ' ', 'g')) <> ALL (
          ARRAY[
              'a', 'an', 'the', 'to', 'for', 'of', 'in', 'on', 'at', 'by',
              'and', 'or', 'is', 'are', 'am', 'be', 'do', 'does', 'did',
              'what', 'when', 'where', 'who', 'how', 'i', 'you', 'we',
              'they', 'he', 'she', 'it', 'my', 'your', 'our', 'this',
              'that', 'these', 'those', 'can', 'could', 'would', 'will',
              'please', 'here', 'there', 'one', 'some', 'any', 'not', 'no',
              'yes', 'have', 'has', 'had', 'with', 'from', 'as', 'about',
              'after', 'before'
          ]::text[]
      )
), all_candidates AS (
    SELECT * FROM explicit_links
    UNION ALL
    -- Keep inferred matches too: an old explicit link may contain only one
    -- word, while the dialogue has several other vocabulary targets.
    SELECT * FROM title_matches
), deduplicated_candidates AS (
    SELECT dialogue_id, word_id,
           MIN(source_order) AS source_order,
           MAX(match_length) AS match_length
    FROM all_candidates
    GROUP BY dialogue_id, word_id
), ranked_words AS (
    SELECT
        eligible.level_code,
        eligible.unit_sequence,
        eligible.dialogue_id,
        candidate.word_id,
        ROW_NUMBER() OVER (
            PARTITION BY eligible.dialogue_id
            ORDER BY candidate.source_order, candidate.match_length DESC,
                     candidate.word_id
        )::integer AS word_sequence
    FROM eligible_dialogues AS eligible
    JOIN deduplicated_candidates AS candidate
      ON candidate.dialogue_id = eligible.dialogue_id
)
SELECT level_code, unit_sequence, dialogue_id, word_id, word_sequence
FROM ranked_words
WHERE word_sequence <= 3;

DO $validate$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM learning_path_seed_map) THEN
        RAISE EXCEPTION
            'No learning path mappings were found. Check active scenarios, dialogues, and active vocabulary.';
    END IF;
END
$validate$;

INSERT INTO public.learning_units (level_code, sequence_no, dialogue_id)
SELECT DISTINCT seed.level_code, seed.unit_sequence, seed.dialogue_id
FROM learning_path_seed_map AS seed
WHERE NOT EXISTS (
    SELECT 1
    FROM public.learning_units AS existing
    WHERE existing.dialogue_id = seed.dialogue_id
);

INSERT INTO public.learning_unit_words (unit_id, word_id, sequence_no)
SELECT unit.id, seed.word_id, seed.word_sequence
FROM learning_path_seed_map AS seed
JOIN public.learning_units AS unit
  ON unit.dialogue_id = seed.dialogue_id
WHERE NOT EXISTS (
    SELECT 1
    FROM public.learning_unit_words AS existing
    WHERE existing.unit_id = unit.id
      AND existing.word_id = seed.word_id
);

COMMIT;

SELECT
    unit.level_code AS level,
    unit.sequence_no,
    unit.dialogue_id,
    COUNT(link.word_id) AS mapped_words,
    COUNT(word.id) FILTER (WHERE word.is_active) AS active_mapped_words,
    STRING_AGG(word.word, ', ' ORDER BY link.sequence_no) AS mapped_vocabulary
FROM public.learning_units AS unit
LEFT JOIN public.learning_unit_words AS link ON link.unit_id = unit.id
LEFT JOIN public.words AS word ON word.id = link.word_id
GROUP BY unit.level_code, unit.sequence_no, unit.dialogue_id
ORDER BY unit.level_code, unit.sequence_no;

SELECT scenario.level_code AS level,
       scenario.id AS scenario_id,
       scenario.title_en,
       dialogue.id AS dialogue_id
FROM public.dialogue_scenarios AS scenario
JOIN public.dialogue_levels AS level
  ON level.code = scenario.level_code
 AND level.is_active = TRUE
JOIN public.dialogue_level_locations AS location
  ON location.level_code = scenario.level_code
 AND location.location_id = scenario.location_id
 AND location.is_active = TRUE
JOIN public.dialogues AS dialogue
  ON dialogue.scenario_id = scenario.id
 AND dialogue.level = scenario.level_code
 AND dialogue.is_active = TRUE
LEFT JOIN public.learning_units AS unit ON unit.dialogue_id = dialogue.id
WHERE scenario.is_active = TRUE
  AND unit.id IS NULL
ORDER BY scenario.level_code, location.sequence_no, scenario.sequence_no;
