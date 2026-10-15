-- Extend per-word review state without replacing existing vocabulary/progress.
ALTER TABLE public.user_word_progress
    ADD COLUMN IF NOT EXISTS review_streak INTEGER NOT NULL DEFAULT 0
    CHECK (review_streak >= 0);

ALTER TABLE public.user_word_progress
    DROP CONSTRAINT IF EXISTS user_word_progress_status_check;

ALTER TABLE public.user_word_progress
    ADD CONSTRAINT user_word_progress_status_check
    CHECK (status IN ('new', 'learning', 'review', 'mastered'));

CREATE INDEX IF NOT EXISTS idx_progress_user_next_review
    ON public.user_word_progress(user_id, next_review_at);
