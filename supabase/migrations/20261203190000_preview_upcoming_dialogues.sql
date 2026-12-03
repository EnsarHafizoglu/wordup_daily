-- İleride kalan durakların diyalogları önizleme olarak okunabilir.
-- Sıranın kuralı (kelimeler, günde bir durak) uygulamada ve ilerleme
-- kayıtlarında uygulanır; diyalog metni artık gizlenmez.
drop policy if exists "Learning path gates dialogue catalog" on public.dialogues;
drop policy if exists "Learning path gates dialogue lines" on public.dialogue_lines;
