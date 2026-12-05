-- RLS politikalarında auth.uid() satır başına değil sorgu başına bir kez
-- hesaplansın; yabancı anahtarlara indeks.
alter policy "Users can view their own roles" on public.user_roles using (((select auth.uid()) = user_id));
alter policy "Users can read their own profile" on public.profiles using ((((select auth.uid()) = id) OR is_admin()));
alter policy "Users can update their own profile" on public.profiles using (((select auth.uid()) = id)) with check (((select auth.uid()) = id));
alter policy "Users can view their own progress" on public.user_word_progress using (((select auth.uid()) = user_id));
alter policy "Users can insert their own progress" on public.user_word_progress with check (((select auth.uid()) = user_id));
alter policy "Users can update their own progress" on public.user_word_progress using (((select auth.uid()) = user_id)) with check (((select auth.uid()) = user_id));
alter policy "Users can delete their own progress" on public.user_word_progress using (((select auth.uid()) = user_id));
alter policy "Users can view their own favorites" on public.favorites using (((select auth.uid()) = user_id));
alter policy "Users can add words to favorites" on public.favorites with check (((select auth.uid()) = user_id));
alter policy "Users can remove words from favorites" on public.favorites using (((select auth.uid()) = user_id));
alter policy "Users can view their own daily word activity" on public.daily_word_activity using (((select auth.uid()) = user_id));
alter policy "Users can view their own daily activity" on public.daily_activity using (((select auth.uid()) = user_id));
alter policy "Users can create their own daily activity" on public.daily_activity with check (((select auth.uid()) = user_id));
alter policy "Users can update their own daily activity" on public.daily_activity using (((select auth.uid()) = user_id)) with check (((select auth.uid()) = user_id));
alter policy "Read own dialogue progress" on public.user_dialogue_progress using (((select auth.uid()) = user_id));
alter policy "Insert own dialogue progress" on public.user_dialogue_progress with check (((select auth.uid()) = user_id));
alter policy "Update own dialogue progress" on public.user_dialogue_progress using (((select auth.uid()) = user_id)) with check (((select auth.uid()) = user_id));
alter policy "Delete own dialogue progress" on public.user_dialogue_progress using (((select auth.uid()) = user_id));

create index if not exists idx_daily_word_activity_word on public.daily_word_activity(word_id);
create index if not exists idx_favorites_word on public.favorites(word_id);
create index if not exists idx_streak_buddies_requested_by on public.streak_buddies(requested_by);
create index if not exists idx_streak_nudges_from_user on public.streak_nudges(from_user);
create index if not exists idx_streak_nudges_pair on public.streak_nudges(pair_id);
create index if not exists idx_user_dialogue_progress_dialogue on public.user_dialogue_progress(dialogue_id);
create index if not exists idx_user_word_progress_word on public.user_word_progress(word_id);
