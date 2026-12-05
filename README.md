# Wordrive

Kişiselleştirilmiş, günlük İngilizce kelime öğrenme uygulaması (Flutter + Supabase).

## Çalıştırma

1. `.env.example` dosyasını `.env` olarak kopyalayıp Supabase adresini ve anahtarını yaz.
2. `flutter pub get`
3. `flutter run`

## Yapı

- `lib/features/` ekranlar (ana sayfa, öğren, kelimeler, diyaloglar, profil)
- `lib/features/learning/learning_screen.dart` öğrenme akışı; lobi, kart oturumu,
  kart yüzleri ve oturum sonu ekranı aynı klasörde ayrı `part` dosyalarındadır.
- `lib/data/` modeller ve depolar (yerel SQLite + Supabase eşitlemesi)
- `assets/fonts/` gömülü Plus Jakarta Sans yazı tipi (OFL lisansı)
- `supabase/migrations/` veritabanı şeması (göçler), `supabase/seed.sql` temel kelime kataloğu
- `docs/` giriş kurulumu, gizlilik politikası ve yayına çıkış listesi

## Test

`flutter test`
