# Yayına çıkış kontrol listesi

## Kodda yapılanlar
- Hesap silme: Profil → "Hesabımı sil" (Apple 5.1.1(v) ve Google Play hesap
  silme kuralı). Sunucuda `delete_my_account()` RPC'si, cihazda yerel kayıtlar.
- Gizlilik politikası ve KVKK aydınlatma metni uygulama içinde
  (`/gizlilik`, giriş ekranı ve Profil'den) ve `docs/gizlilik_politikasi.md`.
- Android: `allowBackup=false` (oturum belirteçleri yedeklere girmez).
- Veritabanı: kullanılmayan tablolar arşiv şemasına taşındı, eski yedekler ve
  kullanılmayan fonksiyonlar silindi, SECURITY DEFINER fonksiyonları yalnızca
  gereken rollere açık (`supabase/migrations/20261205160000_*`).

## Senin yapman gerekenler
1. **Gizlilik politikası adresi:** `docs/gizlilik_politikasi.md` metnini
   herkese açık bir sayfada yayınla (ör. Google Sites, Notion), iletişim
   e-postanı ekle ve bu adresi Play Console ile App Store Connect'e gir.
2. **Android yükleme anahtarı:** Play'e debug anahtarıyla imzalı paket
   yüklenemez.
   ```
   keytool -genkey -v -keystore %USERPROFILE%\wordrive-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
   `android/key.properties` (git'e girmez):
   ```
   storePassword=...
   keyPassword=...
   keyAlias=upload
   storeFile=C:\\Users\\<sen>\\wordrive-upload.jks
   ```
   Sonra `flutter build appbundle --release`.
3. **Google girişi (yayın sürümü):** Google Cloud'daki Android OAuth
   istemcisine (veya yeni bir Android istemcisine) yükleme anahtarının SHA-1'i
   ve Play Console → App integrity → *App signing key* SHA-1'i eklenmeli.
   Yoksa mağazadan inen sürümde Google girişi 28444 hatası verir.
4. **Google onay ekranı:** Google Auth Platform → Audience → *Publish app*
   (Testing'de yalnızca test kullanıcıları girebilir).
5. **Apple gizli anahtarı:** 6 ayda bir yenile (`docs/giris_kurulumu.md`).
6. **Play Console Data safety:** Toplanan: ad/kullanıcı adı, e-posta (isteğe
   bağlı, giriş için), uygulama etkileşimleri (öğrenme ilerlemesi). Paylaşım
   yok, şifreli aktarım var, silme talebi destekleniyor. Ses: cihazda işlenir,
   toplanmaz.
7. **iOS:** App Store Connect'te gizlilik etiketlerini aynı şekilde doldur.
   Xcode'da Runner hedefine `PrivacyInfo.xcprivacy` ekle (UserDefaults,
   neden CA92.1; izleme yok).
8. **Supabase (isteğe bağlı):** Kötüye kullanıma karşı Authentication →
   Attack Protection'da CAPTCHA açılabilir.
