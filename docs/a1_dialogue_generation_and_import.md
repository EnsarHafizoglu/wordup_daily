# A1 için 100 diyalog üretimi ve Supabase'e aktarma

## Önce mevcut sayıyı gör

Bu sorgu A1'de kaç aktif diyalog bulunduğunu ve bir sonraki kullanılabilir
`dialogues.sequence_no` değerini gösterir. Bu projede `dialogues.id` bigint'tir;
`content_key` ise sabit metin anahtarıdır.

```sql
select
    count(*) filter (where is_active) as active_a1_dialogue_count,
    coalesce(max(sequence_no), 0) + 1 as next_a1_sequence_no
from public.dialogues
where level = 'A1';

select content_key, title, category, scenario_id, sequence_no
from public.dialogues
where level = 'A1' and is_active
order by sequence_no;

select id, title_tr
from public.dialogue_locations
where is_active
order by id;
```

`active_a1_dialogue_count` 100'den azsa gereken yeni içerik sayısı `100 - sayı`
olur. Üretimi ve SQL'i her seferinde 10 diyalogluk partiler halinde hazırla.

## İçerik üretme ana promptu

Aşağıdaki promptu yeni içerik üretirken kullan. Köşeli parantezli değerleri o
partiye göre değiştir. Her partide önce mevcut anahtar listesini sohbete ekle ki
üretici aynı diyalogları tekrarlamasın.

```text
WordUp Daily uygulaması için A1 seviyesinde İngilizce diyalog içerik editörüsün.

İŞ
- Bu parti için tam [PARTI_ADEDI] yeni diyalog üret.
- Toplam hedef en az 100 aktif A1 diyalog. Şu an veritabanında [MEVCUT_A1_SAYISI]
  aktif A1 diyalog var. Bu partinin global A1 dialogues.sequence_no aralığı
  [BASLANGIC_SEQUENCE_NO]–[BITIS_SEQUENCE_NO].
- Sadece aşağıdaki mekânları kullan veya bu partide yeni mekân ekle:
  [MEVCUT_MEKANLAR]. Bu partide hedeflenen mekânlar: [PARTI_MEKANLARI].
- Kullanılmış content_key ve scenario_id anahtarları: [MEVCUT_ANAHTARLAR].
  Bunları veya aynı senaryoyu yeniden üretme.

SEVİYE VE HİKÂYE KALİTESİ
- Sadece CEFR A1: kısa ve sık kullanılan kelimeler, basit şimdiki zaman,
  “be”, “have”, “can”, temel soru ve rica yapıları.
- Her diyalog gerçek hayatta yapılabilir tek bir amaca hizmet etsin.
- Her diyalog 6–10 replikten oluşsun; konuşmacılar doğal biçimde sırayla
  konuşsun. En az iki konuşmacı olsun.
- Her İngilizce repliğin doğal, anlamına sadık Türkçe çevirisini ver.
- B2/C1 kelimeleri, deyimleri, yapay kalıp cümleleri, uzun açıklamaları ve
  birbirine benzeyen olay örgülerini kullanma.
- Bir diyaloğu farklı başlıklarla tekrar yazma. Farklı mekân, amaç ve iletişim
  sonucu üret.
- Her senaryoda oyuncunun amacını, kısa Türkçe/İngilizce brifingini ve
  tamamlanma ölçütünü yaz.
- Her diyalog için 2 kısa anlama sorusu üret. Her soruda 3 seçenek olsun;
  correct_index 0 tabanlı olsun; açıklama cevabı basitçe gerekçelendirsin.
- Bağlantı koşulu olarak aynı mekândaki önceki senaryoyu kullan. İlk senaryo
  unlock_after_scenario_id = null olsun. Bir sonraki mekân önceki mekânın son
  senaryosunu unlock_after_location_id olarak kullansın.

ÇIKTI
- Bu partide yalnızca 10 senaryonun/diyaloğun içeriğini üret; sonraki partiyi
  üretme.
- Önce kısa bir kalite özeti ver: anahtar, mekân, amaç, A1 konusu.
- Ardından TEK bir SQL script ver. BEGIN; ile başlasın, COMMIT; ile bitsin.
- Script, aşağıdaki şemaya uygun sıralamayla yazsın:
  1. dialogue_locations
  2. dialogue_level_locations
  3. dialogue_scenarios
  4. dialogues
  5. dialogue_lines
  6. dialogue_quiz_questions
- dialogue_locations(id,title_tr,title_en,description_tr,description_en,icon_key)
- dialogue_level_locations(level_code,location_id,sequence_no,
  unlock_after_location_id,is_active)
- dialogue_scenarios(id,level_code,location_id,sequence_no,title_tr,title_en,
  briefing_tr,briefing_en,objective_tr,objective_en,
  unlock_after_scenario_id,reward_xp,is_active)
- Mevcut dialogues tablosu bigint id kullanıyor. dialogues.id alanını INSERT
  etme. Sabit slug değerini content_key alanına yaz. Alanlar:
  content_key,title,level,category,description,sequence_no,is_active,scenario_id.
- dialogues.sequence_no A1 seviyesinde global ve tekil olmalı. Bu partide verilen
  sıra aralığını her diyalog için birer artırarak kullan.
- Her scenario_id için aynı anahtara ait bir dialogues.content_key üret:
  örnek scenario_id = a1_cafe_order_tea, content_key = a1_cafe_order_tea.
- dialogue_lines tablosu bigint dialogue_id ve line_no kullanıyor. id veya
  dialogue_id'ye slug yazma. Replikleri dialogues kaydı eklendikten sonra
  dialogues.id ile content_key üzerinden bulup ekle.
- dialogue_quiz_questions tablosu bigint dialogue_id ve order_index kullanıyor.
  Quiz'i de content_key üzerinden gerçek dialogue.id ile bağla.
- Başlık, İngilizce metin, Türkçe çeviri ve seçeneklerde tek tırnak varsa SQL
  içinde iki tek tırnakla kaçır.
- Her eklenen senaryo ve diyalog için ON CONFLICT davranışı idempotent olsun;
  aynı script tekrar çalıştırılınca duplicate replik/soru oluşmasın.
- SQL'in sonunda bu partinin eklediği dialogue sayısını ve eksik satır/quiz
  sayısını kontrol eden SELECT sorguları ver.

MEVCUT VERİYLE ÇAKIŞMA
[BU ALANA A1 DİYALOG, MEKÂN VE SENARYO SORGULARININ ÇIKTISINI YAPIŞTIR]
```

## Tablolara hangi sırayla yazılır?

Bir senaryo için kayıtlar parent'tan child'a eklenir:

1. `dialogue_locations`: mekânın kendisi; örneğin `bakery`.
2. `dialogue_level_locations`: bu mekânın A1 haritasındaki sırası ve önceki
   mekân kilidi.
3. `dialogue_scenarios`: mekân içindeki bölüm; örneğin `a1_bakery_buy_bread`.
4. `dialogues`: İngilizce/Türkçe başlık ve senaryo özeti. `content_key` sabit
   slug olur; `id` bigint'i veritabanı üretir.
5. `dialogue_lines`: gerçek bigint `dialogues.id` ve `line_no` ile replikler.
6. `dialogue_quiz_questions`: aynı bigint ID ve `order_index` ile sorular.

Parti SQL'ini tek transaction içinde çalıştır. `sequence_no` çakışırsa tüm parti
geri alınır; aynı `content_key` ile tekrar çalıştırılacak şekilde upsert ve child
kontrolleri kullan.

## Tek diyalog için bağlantı örneği

Bu örnek tüm üretim dosyası değil; diyalog ID'sini `content_key` ile bulup
replik/quiz satırlarına bağlama biçimini gösterir. Diyalog kaydına örneğin
`sequence_no = 101` ver; önceki sorgudaki `next_a1_sequence_no` değerini kullan.

```sql
BEGIN;

-- Üst kayıtlar: mekân, A1 sırası ve senaryo.
INSERT INTO public.dialogue_locations
    (id, title_tr, title_en, description_tr, description_en, icon_key)
VALUES
    ('bakery', 'Fırın', 'Bakery', 'Fırından ekmek al.', 'Buy bread at a bakery.', 'bakery_dining')
ON CONFLICT (id) DO UPDATE SET
    title_tr = EXCLUDED.title_tr,
    title_en = EXCLUDED.title_en,
    description_tr = EXCLUDED.description_tr,
    description_en = EXCLUDED.description_en,
    icon_key = EXCLUDED.icon_key,
    is_active = TRUE;

INSERT INTO public.dialogue_level_locations
    (level_code, location_id, sequence_no, unlock_after_location_id, is_active)
VALUES ('A1', 'bakery', 4, 'taxi', TRUE)
ON CONFLICT (level_code, location_id) DO UPDATE SET
    sequence_no = EXCLUDED.sequence_no,
    unlock_after_location_id = EXCLUDED.unlock_after_location_id,
    is_active = TRUE;

INSERT INTO public.dialogue_scenarios
    (id, level_code, location_id, sequence_no, title_tr, title_en,
     briefing_tr, briefing_en, objective_tr, objective_en,
     unlock_after_scenario_id, reward_xp, is_active)
VALUES
    ('a1_bakery_buy_bread', 'A1', 'bakery', 1,
     'Ekmek al', 'Buy bread', 'Fırında ekmek iste.', 'Ask for bread at the bakery.',
     'Ekmek türünü ve adedini söyle.', 'Say which bread and how many you want.',
     NULL, 10, TRUE)
ON CONFLICT (id) DO UPDATE SET
    title_tr = EXCLUDED.title_tr,
    title_en = EXCLUDED.title_en,
    briefing_tr = EXCLUDED.briefing_tr,
    briefing_en = EXCLUDED.briefing_en,
    objective_tr = EXCLUDED.objective_tr,
    objective_en = EXCLUDED.objective_en,
    is_active = TRUE;

-- Dialogue row: do not insert an id; bigint is generated by PostgreSQL.
INSERT INTO public.dialogues
    (content_key, title, level, category, description, sequence_no,
     is_active, scenario_id)
VALUES
    ('a1_bakery_buy_bread', 'Buying Bread', 'A1', 'Fırında ekmek alma',
     'Bir fırında ekmek alıyorsun.', 101, TRUE, 'a1_bakery_buy_bread')
ON CONFLICT (content_key) WHERE content_key IS NOT NULL
DO UPDATE SET
    title = EXCLUDED.title,
    category = EXCLUDED.category,
    description = EXCLUDED.description,
    is_active = TRUE,
    scenario_id = EXCLUDED.scenario_id;

-- Child rows use the actual numeric dialogue.id found via content_key.
INSERT INTO public.dialogue_lines (dialogue_id, line_no, speaker, text_en, text_tr)
SELECT d.id, v.line_no, v.speaker, v.text_en, v.text_tr
FROM public.dialogues d
CROSS JOIN (VALUES
    (0, 'You', 'Hello. Can I have a loaf of white bread, please?', 'Merhaba. Bir somun beyaz ekmek alabilir miyim, lütfen?'),
    (1, 'Baker', 'Of course. Would you like anything else?', 'Elbette. Başka bir şey ister misiniz?'),
    (2, 'You', 'No, thank you. How much is it?', 'Hayır, teşekkürler. Ne kadar?'),
    (3, 'Baker', 'It is two pounds.', 'İki pound.')
) AS v(line_no, speaker, text_en, text_tr)
WHERE d.content_key = 'a1_bakery_buy_bread'
  AND NOT EXISTS (
      SELECT 1 FROM public.dialogue_lines old
      WHERE old.dialogue_id = d.id AND old.line_no = v.line_no
  );

INSERT INTO public.dialogue_quiz_questions
    (dialogue_id, order_index, prompt, options, correct_index, explanation)
SELECT d.id, v.order_index, v.prompt, v.options, v.correct_index, v.explanation
FROM public.dialogues d
CROSS JOIN (VALUES
    (0, 'What does the customer ask for?',
     ARRAY['A loaf of white bread', 'A cup of tea', 'A cake']::TEXT[],
     0, 'The customer asks for a loaf of white bread.')
) AS v(order_index, prompt, options, correct_index, explanation)
WHERE d.content_key = 'a1_bakery_buy_bread'
  AND NOT EXISTS (
      SELECT 1 FROM public.dialogue_quiz_questions old
      WHERE old.dialogue_id = d.id AND old.order_index = v.order_index
  );

COMMIT;
```

Bu tek kayıtlı örnekte `bakery` ve sequence değerlerini kendi harita sırana göre
değiştir. 10'arlı batch üretirken her mekân ve senaryoyu başta topluca ekle,
sonra 10 diyalog kaydını yaz ve her diyalog için replik/quiz eklemelerini aynı
`content_key` üzerinden bağla. Üreticiye her batch öncesi mevcut A1 kayıtlarını,
sonraki sequence aralığını ve bu promptu ver.
