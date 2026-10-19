# WordUp Daily — Veritabanı Mimarisi ve Dokümantasyonu (Aşama 2)

Bu doküman, WordUp Daily projesinin PostgreSQL / Supabase veritabanı şemasını, güvenlik kurallarını (RLS), yönetici modelini ve doğrulama senaryolarını detaylandırır.

---

## 1. Varlık İlişki Diyagramı (Entity Relationship - ER)

```mermaid
erDiagram
    auth_users ||--|| profiles : "1-e-1 profil"
    profiles ||--|| app_settings : "1-e-1 ayarlar"
    auth_users ||--o{ user_roles : "roller"
    profiles ||--o{ user_word_progress : "öğrenme kayıtları"
    profiles ||--o{ daily_word_activity : "günlük benzersiz çalışılan kelimeler"
    words ||--o{ user_word_progress : "kelime ilerleme"
    profiles ||--o{ favorites : "favoriler"
    words ||--o{ favorites : "favorilenen kelime"
    profiles ||--o{ custom_word_lists : "özel listeler"
    custom_word_lists ||--o{ custom_word_list_items : "liste öğeleri"
    words ||--o{ custom_word_list_items : "listedeki kelime"

    words {
        uuid id PK
        text word UK
        text meaning_tr
        text level "A1-C2"
        text example_en
        text example_tr
        text pronunciation
        boolean is_active
        timestamptz created_at
        timestamptz updated_at
    }

    profiles {
        uuid id PK, FK
        text display_name
        text level "A1-C2"
        integer daily_goal "1-100"
        timestamptz created_at
        timestamptz updated_at
    }

    user_word_progress {
        uuid id PK
        uuid user_id FK
        uuid word_id FK
        text status "new, learning, mastered"
        integer correct_count
        integer incorrect_count
        timestamptz last_reviewed_at
        timestamptz next_review_at
        integer interval_days
        float ease_factor
        timestamptz created_at
        timestamptz updated_at
    }

    daily_word_activity {
        uuid user_id PK, FK
        date activity_date PK
        uuid word_id PK, FK
        boolean is_new
        boolean correct
        timestamptz studied_at
    }

    favorites {
        uuid user_id PK, FK
        uuid word_id PK, FK
        timestamptz created_at
    }

    custom_word_lists {
        uuid id PK
        uuid user_id FK
        text name
        text description
        timestamptz created_at
        timestamptz updated_at
    }

    custom_word_list_items {
        uuid list_id PK, FK
        uuid word_id PK, FK
        timestamptz created_at
    }

    app_settings {
        uuid user_id PK, FK
        text theme_mode "system, light, dark"
        boolean notifications_enabled
        integer widget_refresh_interval_hours "1-24"
        time daily_reminder_time
        timestamptz created_at
        timestamptz updated_at
    }

    user_roles {
        uuid user_id PK, FK
        text role PK "admin, moderator"
        timestamptz created_at
    }
```

---

## 2. Tablo Sözlüğü

### 2.1. words (Merkezi Kelime Havuzu)
- **id (UUID, PK):** Kelimenin kalıcı ve değişmez kimliği.
- **word (TEXT, UNIQUE):** İngilizce kelime (Örn: "Achieve").
- **meaning_tr (TEXT):** Türkçe karşılığı ("Başarmak, Ulaşmak").
- **level (TEXT):** CEFR Seviyesi (A1, A2, B1, B2, C1, C2).
- **example_en (TEXT):** Örnek İngilizce cümle.
- **example_tr (TEXT):** Cümlenin Türkçe çevirisi.
- **pronunciation (TEXT):** Fonetik telaffuz (Örn: "/əˈtʃiːv/").
- **is_active (BOOLEAN):** Kelimenin yayında olup olmadığı (varsayılan: true). Kelime silinmek yerine bu alan false yapılır; böylece kullanıcıların öğrenme geçmişi korunur.
- **created_at & updated_at:** Zaman damgaları (otomatik tetikleyici ile güncellenir).

### 2.2. profiles (Kullanıcı Profilleri)
- Supabase Auth (`auth.users`) tablosu ile birebir ilişkilidir.
- Kullanıcı kaydolduğu anda `handle_new_user()` fonksiyonu tetiklenerek profil kaydı otomatik oluşturulur.
- Parola veya hassas giriş bilgileri burada ASLA saklanmaz.

### 2.3. user_word_progress (Kişiselleştirilmiş Öğrenme & Tekrar)
- Aralıklı tekrar algoritmasının (Spaced Repetition / SM-2) temel veri yapısıdır.
- `UNIQUE(user_id, word_id)`: Bir kullanıcı için aynı kelimeden yalnızca 1 ilerleme kaydı olabilir.
- `status`: `new`, `learning`, `mastered` durumları.
- `ease_factor`: Zorluk katsayısı (varsayılan: 2.5).
- `next_review_at`: Bir sonraki gösterim zamanı.

### 2.4. favorites (Favoriler)
- `PRIMARY KEY(user_id, word_id)` ile mükerrer favori ekleme fiziksel olarak engellenmiştir.

### 2.5. custom_word_lists & custom_word_list_items (Özel Listeler)
- Kullanıcıların kendi kelime listelerini oluşturması ve kelime eklemesi için ilişkisel yapı.

### 2.6. app_settings (Uygulama Ayarları)
- Tema modu (`system`, `light`, `dark`), widget güncelleme sıklığı (1-24 saat) ve bildirim tercihleri.

### 2.7. user_roles (Yönetici Rolü)
- Güvenli sunucu taraflı rol tablosudur. İstemciden manipüle edilemez.
- Yalnızca veritabanı yöneticisi veya güvenli arka uç tarafından yönetilebilir.

---

## 3. Row Level Security (RLS) Güvenlik Matrisi

| Tablo | Anonim (Giriş Yapmamış) | Giriş Yapmış Kullanıcı | Yönetici (Admin) |
| :--- | :---: | :---: | :---: |
| **words** | Yalnızca Aktif Kelimeleri Oku (SELECT) | Yalnızca Aktif Kelimeleri Oku (SELECT) | Tam Yetki (CRUD) |
| **profiles** | Erişim Yok | Kendi Profilini Oku / Güncelle | Tüm Profilleri Oku |
| **app_settings** | Erişim Yok | Kendi Ayarlarını Oku / Güncelle | - |
| **user_word_progress** | Erişim Yok | Sadece Kendi Kayıtları (CRUD) | - |
| **daily_word_activity** | Erişim Yok | Yalnızca kendi günlük kayıtlarını oku; yazma doğrulanmış RPC üzerinden | - |
| **favorites** | Erişim Yok | Sadece Kendi Favorileri (CRUD) | - |
| **custom_word_lists** | Erişim Yok | Sadece Kendi Listeleri (CRUD) | - |
| **custom_word_list_items** | Erişim Yok | Sadece Kendi Listesindeki Kelimeler | - |
| **user_roles** | Erişim Yok | Kendi Rolünü Oku (SELECT) | Rolleri Yönet (CRUD) |

---

## 4. SQLite ve Çevrimdışı Senkronizasyon Uyumluluğu

- Tüm tablolarda **UUID** kullanılmıştır. Bu sayede cihaz çevrimdışıyken SQLite üzerinde oluşturulan kayıtlar çakışma olmadan buluta aktarılabilir.
- Tüm tablolarda **updated_at** alanı ve indeksi bulunur. Mobil uygulama senkronizasyon yaparken yalnızca `updated_at > son_senkronizasyon_tarihi` olan kayıtları (Delta Sync) çekecektir.
- Merkezi kelimeler silinmek yerine `is_active = false` yapıldığı için, cihaz çevrimdışıyken bile veri bütünlüğü bozulmaz.

## 5. Uygulamayı Supabase'e bağlama

Uygulama kelime kataloğunu, kategorileri ve favorileri Supabase'ten okur; bağlantı kurulamadığında kelime listesi yerel SQLite kataloğuna döner. Öğrenme ilerlemesi, profil ve günlük çalışma serisi hesap bazında Supabase'te tutulur.

İlk kurulumda Supabase SQL Editor'de [setup.sql](../supabase/setup.sql) dosyasının tamamını tek seferde çalıştırın. Dosya migration'ları ve seed verisini doğru sırada içerir; migration'lar tekrar çalıştırılabilir şekilde yazılmıştır. Yalnızca `seed.sql` çalıştırılırsa `public.categories does not exist` hatası alınır. Mevcut kurulumu güncelleyenler yalnızca uygulanmamış migration dosyalarını zaman sırasıyla çalıştırmalıdır.

İsterseniz aynı kurulumu üç ayrı dosyayla da yapabilirsiniz; bu durumda sıralamayı koruyun:

1. `supabase/migrations/20261013000000_initial_schema.sql`
2. `supabase/migrations/20261014000000_vocabulary_sync.sql`
3. `supabase/migrations/20261014010000_turkey_daily_goal_dates.sql`
4. `supabase/migrations/20261015000000_profile_insert_policy.sql`
5. `supabase/migrations/20261015010000_widget_learning_preferences.sql`
6. `supabase/migrations/20261018010000_daily_goal_streak.sql`
7. `supabase/migrations/20261019000000_idempotent_daily_word_activity.sql`
8. `supabase/seed.sql`

Seed dosyası uygulamanın 100 başlangıç kelimesini ve 10 kategorisini ekler. Tekrar çalıştırılması güvenlidir; kelimeler `word`, kategoriler `id` alanına göre güncellenir. Daha önce eklenmiş seed kelimeleri veritabanında kalır.

Uygulama `.env` dosyasında yalnızca `SUPABASE_URL` ve istemci tarafı için güvenli `SUPABASE_ANON_KEY` değerlerini kullanır. `service_role` anahtarı mobil uygulamaya konmamalıdır. Bu depo için migration ve seed dosyaları hazırdır; uzak Supabase projesine otomatik uygulama yapılmadı.

`daily_activity` ve `daily_word_activity` kayıtları RLS ile kullanıcıya özel tutulur. `daily_word_activity` her kullanıcı, Türkiye takvim günü ve kelime için tek kayıt tutar; günlük hedef sayısı bu tablodan okunur. Migration, bugünkü eski toplamları benzersiz cevap kayıtlarından yeniden hesaplar; geçmiş günleri değiştirmez. Yanıt kaydı `record_daily_activity` RPC'si içinden idempotent biçimde yapılır. Kelimenin yalnızca ekranda/widget'ta görülmesi günlük çalışılmış ya da öğrenilmiş sayısına eklenmez. İlerleme, kullanıcı gerçekten cevap verdiğinde yerel bir işlem içinde kaydedilir; oturum yeniden açıldığında yerel oturum kuyruğundan devam edilir.
