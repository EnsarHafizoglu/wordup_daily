# Yayına çıkış kontrol listesi

## Kodda yapılanlar
- Hesap silme: Profil → "Hesabımı sil" (Apple 5.1.1(v) ve Google Play hesap
  silme kuralı). Sunucuda `delete_my_account()` RPC'si, cihazda yerel kayıtlar.
- Gizlilik politikası ve KVKK aydınlatma metni uygulama içinde
  (`/gizlilik`, giriş ekranı ve Profil'den) ve `docs/gizlilik_politikasi.md`.
- Android: `allowBackup=false` (oturum belirteçleri yedeklere girmez),
  `targetSdk` en az 36 (Google Play'in 31 Ağustos 2026'dan beri istediği).
- iOS: `PrivacyInfo.xcprivacy` (izleme yok, toplanan veri türleri ve
  UserDefaults/dosya zamanı API nedenleri), `ITSAppUsesNonExemptEncryption=false`
  (ihracat şifreleme sorusu her yüklemede sorulmaz).
- KVKK aydınlatma metni: veri sorumlusu ve iletişim, toplama yöntemi, amaçlar
  ve hukuki sebepler (m.5/2-c, f, ç), yurt dışına aktarım (Supabase
  Frankfurt; Google/Apple girişi), m.11 hakları, başvuru yolu ve 30 gün süre.
- Herkese açık sayfalar (GitHub Pages, `docs/`):
  gizlilik politikası ve uygulama dışından hesap silme sayfası.
- Veritabanı: kullanılmayan tablolar arşiv şemasına taşındı, eski yedekler ve
  kullanılmayan fonksiyonlar silindi, SECURITY DEFINER fonksiyonları yalnızca
  gereken rollere açık (`supabase/migrations/20261205160000_*`).

## Senin yapman gerekenler
1. **Mağazalara girilecek adresler:**
   - Gizlilik politikası: https://ensarhafizoglu.github.io/wordup_daily/gizlilik_politikasi.html
   - Hesap silme (Play → Data safety → "Delete account URL"):
     https://ensarhafizoglu.github.io/wordup_daily/hesap_silme.html
1. **KVKK yurt dışına aktarım (m.9):** Veriler Supabase'in Almanya
   sunucusunda. Kurul'un ilan ettiği standart sözleşmeyi (kvkk.gov.tr →
   Standart Sözleşmeler, "veri sorumlusundan veri işleyene") doldurup
   Supabase ile imzala (Supabase DPA'sı istenebilir: supabase.com/legal/dpa)
   ve imzadan sonra 5 iş günü içinde Kuruma bildir. Bunu ben yapamam.
   VERBİS kaydı: yıllık 50'den az çalışan ve 100 milyon TL'nin altında
   bilanço varsa ve ana faaliyetin özel nitelikli veri işlemek değilse
   zorunlu değil.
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
7. **iOS:** App Store Connect'te gizlilik etiketlerini aynı şekilde doldur
   (Name, Email, User ID, Product Interaction; hepsi "App Functionality",
   izleme yok). `PrivacyInfo.xcprivacy` projede hazır.
   Not: Apple 5.1.1(v), "Apple ile giriş" kullanan hesap silindiğinde
   Apple belirtecinin REST API ile iptalini de bekliyor. Şu an hesap ve
   veriler siliniyor ama Apple belirteci iptal edilmiyor; iOS'a çıkmadan
   önce küçük bir Supabase Edge Function ile eklenmeli.
8. **İçerik derecelendirme ve hedef kitle:** Play'de hedef yaş 13+, App
   Store'da yaş derecesi anketini doldur. Reklam yok, uygulama içi satın
   alma yok.
9. **Supabase (isteğe bağlı):** Kötüye kullanıma karşı Authentication →
   Attack Protection'da CAPTCHA açılabilir.
