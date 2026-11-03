# Aşamalı öğrenme yolu

Uygulama `learning_units` ve `learning_unit_words` tablolarını doğrudan okur.
Mevcut `get_learning_path(p_level)` RPC'si tek CEFR seviyesini döndürdüğü için
istemci, profil seviyesini ve alt seviyeleri birleştirerek tüm aralıkta tek bir
sıra uygular. Böylece seviye geçişinde de önceki diyaloğun tamamlanması gerekir.

## Level assumption

`profiles.level`, öğrencinin CEFR içerik üst sınırı kabul edilir. Bu, mevcut
uygulama davranışına dayanır: `isLevelAtOrBelow` ve `maxLevel` seçili seviyeyi
ve alt seviyeleri gösterir. Profili B1 olan kullanıcı A1, A2 ve B1 adımlarını
CEFR sırasıyla görür. İlk mevcut adım açılır; sonraki her adım önceki adımın
diyaloğu tamamlanınca açılır.

## Unlock rules

- Kelimeler, önceki adıma bağlı diyalog tamamlandıktan sonra açılır.
- Eşlenmiş bütün kelimelerin `user_word_progress.status` değeri `learning`,
  `review` veya `mastered` olduğunda diyalog açılır.
- Kelime eşlemesinin olmaması, diyaloğun eksik/pasif olması, ilerleme kaydının
  olmaması veya `new` durumu diyaloğu açmaz.
- Diyalog detayı, satırları ve quiz soruları yalnızca kilit kontrolünden sonra
  istenir. Diyalog kataloğu da kilitli diyalogları alt satırlarını yüklemeden
  filtreler.
- Uygulama ayrıca bir kilit alanı saklamaz; her yüklemede mevcut kelime ve
  diyalog ilerlemesinden durumu hesaplar.

## Supabase setup

Uygulama `learning_units`, `learning_unit_words`, `dialogue_levels`,
`dialogues`, `user_word_progress` ve `user_dialogue_progress` tablolarının ve
okuma politikalarının mevcut olmasını bekler. Öğrenme yolu tablolarını ve
`get_learning_path` fonksiyonunu oluşturduğunuz SQL zaten çalıştırıldığı için
bu nesneler için yeni bir migration gerekmez. Kilitli diyalog, satır ve quiz
içeriğinin doğrudan REST istekleriyle okunmasını engellemek için ayrıca
`supabase/migrations/20261028010000_learning_path_dialogue_rls.sql` dosyasını
Supabase SQL Editor'da, yeni tablolara eşleme verisi eklemeden önce çalıştırın.
Bu migration kilidi saklamaz ve katalog verisini değiştirmez; mevcut SELECT
politikalarına restrictive policy ekler. `get_learning_path` fonksiyonu
istemci tarafından çağrılmıyor; tek seviye döndürdüğü için seviye geçişini
birleştirmek amacıyla aynı tablolardan istemci tarafında hesap yapılıyor. Mevcut
diyalog tablolarını koruyun.

Öğrenme adımı tabloları şu an boş olduğu için yol ekranı boş-durum mesajı
gösterir; kelime çalışma ekranı ilgisiz veya kilitli kelimelere geri dönmez.
Ders/diyalog/kelime seed verisi, kelime eşlemesi gözden geçirildikten sonra
ayrıca hazırlanmalıdır; bu değişiklik eşlemeleri uydurmaz.
