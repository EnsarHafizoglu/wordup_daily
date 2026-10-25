# Diyalog yolculuğu: Supabase veri modeli

## İlişki düzeni

```text
dialogue_levels (A1, A2, B1...)
  └─ dialogue_level_locations (bu seviyedeki mekân sırası ve mekân kilidi)
       └─ dialogue_locations (Kafe, Taksi, Hastane...)
            └─ dialogue_scenarios (mekân içindeki senaryo düğümleri)
                 └─ dialogues (konuşma ve açıklama)
                      ├─ dialogue_lines (konuşmacı satırları)
                      └─ dialogue_quiz_questions (senaryo sonu soruları)

user_scenario_progress (kullanıcının tamamlanma, puan ve yıldız bilgisi)
```

`dialogues`, `dialogue_lines` ve `dialogue_quiz_questions` mevcut katalog yapısını
kullanır. Yeni şema mekânları, CEFR yolunu, senaryo sırasını ve oyun ilerlemesini
ekler. Bir mekân birden fazla seviyede kullanılabilir; örneğin A1'de kafede yer
sorma, A2'de sipariş verme ayrı senaryolar olur. Diyaloglarda kalıcı kimlik olarak
`content_key` kullanılır; mevcut `id` alanının türü değiştirilmez. Bu önemli,
çünkü bazı Supabase kurulumlarında `dialogues.id` sayısal `bigint` olarak mevcut.

## Kurulum

1. Supabase Dashboard'da projenin **SQL Editor** bölümünü aç.
2. Canlı veritabanında `dialogues` ve `dialogue_lines` zaten varsa, eski
   `20261023000000_learning_content_catalog.sql` migration'ını tekrar çalıştırma.
   Bu uygulamanın eski veritabanında `dialogues.id` bigint ve
   `dialogue_lines.dialogue_id` bigint; eski migration yeni kurulum için text ID
   varsayar. Yeni şema migration'ı quiz tablosunu mevcut `dialogues.id` türüne
   göre oluşturur. Tamamen boş/yeni bir veritabanında ise önce katalog migration'ı
   çalıştırılabilir.
3. `supabase/migrations/20261025000000_dialogue_adventure_schema.sql` içeriğini
   yeni bir sorguda çalıştır. Seviyeler A1–C2 ve ID türüne uygun quiz tablosu
   oluşturulur.
4. `supabase/seed_dialogue_adventure_a1.sql` içeriğini sonraki sorguda çalıştır.
   Örnek A1 Kafe, Taksi ve Park yolunu ekler; Taksi konuşmasını da veritabanına
   yazar.
5. En az 100 yeni A1 konuşması eklemek için
   `supabase/seed_dialogue_adventure_a1_110.sql` dosyasını SQL Editor'da çalıştır.
   Dosya 110 senaryo, replik ve anlama sorusu ekler; `content_key` üzerinden
   güvenli biçimde tekrar çalıştırılabilir. Mekân ve senaryo kilitlerini
   `sequence_no` sırasına göre veritabanına yazar.
6. Aşağıdaki sorgularla tabloları ve ilk yolu doğrula.

```sql
select code, title_tr, sort_order
from public.dialogue_levels
order by sort_order;

select ll.level_code, ll.sequence_no, l.id, l.title_tr
from public.dialogue_level_locations ll
join public.dialogue_locations l on l.id = ll.location_id
where ll.level_code = 'A1' and ll.is_active and l.is_active
order by ll.sequence_no;

select s.id, s.title_tr, s.sequence_no, d.id as dialogue_id,
       count(distinct line.id) as line_count
from public.dialogue_scenarios s
left join public.dialogues d on d.scenario_id = s.id and d.is_active
left join public.dialogue_lines line on line.dialogue_id = d.id
where s.level_code = 'A1' and s.is_active
group by s.id, s.title_tr, s.sequence_no, d.id
order by s.location_id, s.sequence_no;
```

## Yeni bir A1 mekânı ekleme sırası

1. Mekânı `dialogue_locations` tablosuna ekle.
2. A1 haritasındaki sırasını ve hangi mekândan sonra açılacağını
   `dialogue_level_locations` tablosuna ekle.
3. Mekânın senaryolarını `dialogue_scenarios` tablosuna ekle. `sequence_no`
   mekân içindeki zikzak sırasıdır; `unlock_after_scenario_id` önceki senaryo
   tamamlanmadan açılmaması gereken düğümü belirtir.
4. Konuşmayı `dialogues` tablosuna ekleyip `scenario_id` alanıyla senaryoya
   bağla.
5. İngilizce/Türkçe replikleri `dialogue_lines` tablosuna, varsa quiz'i
   `dialogue_quiz_questions` tablosuna sıralı ekle.
6. Yeni bir mekân ya da senaryoyu kaldırmak yerine `is_active = false` yap.
   Böylece eski kullanıcı ilerlemesi ve geçmişi korunur.

Senaryo ve mekân kimliklerini sabit, küçük harfli anahtarlar olarak tut:
`cafe`, `a1_cafe_find_seat`, `dlg_cafe_find_seat`. Diyaloğun `content_key` alanı
bu sabit anahtarı tutar. Başlıkları sonradan değiştirebilirsin; anahtarları
değiştirmek ilerleme kayıtlarını koparır.

## Uygulamada haritanın veri kaynağı

Diyalog yolculuğu ekranı aktif kullanıcının seviyesine ait
`dialogue_level_locations` satırlarını sıralı okur; mekân adını ve ikon anahtarını
`dialogue_locations` tablosundan, düğümleri `dialogue_scenarios` tablosundan,
konuşma içeriğini `dialogues` tablosundan alır. Yeni bir mekân veya senaryo
eklemek için uygulama kodunu değiştirmek gerekmez. Sıra ve kilit ilişkilerini
seed/SQL tarafında tanımla. Harita bunları uygular.

## Güvenlik ve uygulama notu

Katalog tabloları aktif içerik için okuma politikalarıyla korunur; ilerleme
tablosu yalnızca oturum açmış kullanıcının kendi satırlarını gösterir. SQL Editor
proje yöneticisi olarak içerik girmek içindir. Uygulama anahtarına `service_role`
eklenmez.

SQL'i çalıştırmadan önce mevcut `user_dialogue_progress` tablosunun
`dialogue_id` veri türünü kontrol et; eski
kurulumlarda bu tablo migration dosyalarında tanımlı değil ve türü projeye göre
değişebilir. Yeni oyun haritası için ayrı `user_scenario_progress` tablosu bu
eski kayıtları değiştirmez.
