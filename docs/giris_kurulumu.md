# Google ve Apple ile giriş kurulumu

Uygulama tarafı hazır. Aşağıdaki ayarlar yapılmadan düğmeler "şu an
kullanılamıyor" mesajı gösterir; hesapsız devam etme her zaman çalışır.

## 1. Supabase (Authentication)

1. **Sign In / Providers → Allow manual linking**: açık olmalı. Hesapsız
   (anonim) kullanıcının hesabı Google/Apple'a bu sayede bağlanır; kullanıcı
   kimliği değişmez, tüm ilerleme yerinde kalır.
2. **Allow anonymous sign-ins**: açık kalmalı.
3. **URL Configuration → Redirect URLs**: `wordupdaily:///login-callback` ekle.
4. **Providers → Google**: aç, Google Cloud'daki *Web* istemcisinin Client ID
   ve Client Secret değerlerini gir. Telefonda yerel Google girişi
   kullanılacaksa *Authorized Client IDs* alanına Web, Android ve iOS istemci
   kimliklerini virgülle ekle. Gerekirse *Skip nonce checks* açılır.
5. **Providers → Apple**: aç; Services ID, Team ID, Key ID ve .p8 anahtarını
   gir. *Authorized Client IDs* alanına iOS paket kimliğini
   (`com.wordupdaily.wordupDaily`) ekle.

## 2. Google Cloud Console

APIs & Services → Credentials → Create credentials → OAuth client ID:

- **Web application**: Authorized redirect URI olarak
  `https://twsqvmffurcxqxmivdmj.supabase.co/auth/v1/callback`.
  Client ID'yi `.env` içinde `GOOGLE_WEB_CLIENT_ID` olarak da yaz.
- **Android** (isteğe bağlı, tarayıcısız giriş için): paket adı
  `com.wordupdaily.wordup_daily`, imza anahtarının SHA-1 değeri
  (`cd android && ./gradlew signingReport`).
- **iOS**: paket kimliği `com.wordupdaily.wordupDaily`. Client ID'yi `.env`
  içinde `GOOGLE_IOS_CLIENT_ID` olarak yaz ve *iOS URL scheme* değerini
  (ters çevrilmiş istemci kimliği) `ios/Runner/Info.plist` içindeki
  `CFBundleURLSchemes` listesine ekle.

`GOOGLE_WEB_CLIENT_ID` yoksa Android'de Google girişi tarayıcıda açılır ve
`wordupdaily:///login-callback` ile uygulamaya döner; bu da çalışır.

## 3. Apple Developer

1. **Team ID**: developer.apple.com/account → Membership details.
2. **App ID** `com.wordupdaily.wordupDaily`, *Sign in with Apple* yeteneği açık.
3. **Services ID** `com.wordupdaily.wordupDaily.web`, *Sign in with Apple* →
   Configure: Primary App ID yukarıdaki, domain
   `twsqvmffurcxqxmivdmj.supabase.co`, Return URL
   `https://twsqvmffurcxqxmivdmj.supabase.co/auth/v1/callback`.
4. **Key** (*Sign in with Apple*): `.p8` dosyasını indir (bir kez
   indirilebilir), Key ID'yi not al.
5. Supabase dokümanındaki *Apple secret generator* ile Team ID, Key ID,
   Services ID ve `.p8` kullanarak gizli anahtarı üret.
6. Supabase → Providers → Apple: Client IDs
   `com.wordupdaily.wordupDaily.web,com.wordupdaily.wordupDaily`
   (Services ID başta), Secret Key alanına üretilen metin.

**6 ayda bir** gizli anahtarı aynı `.p8` ile yeniden üretip Supabase'e gir;
yoksa Android/tarayıcı Apple girişi durur.

## Not: Google Web istemci kimliği

`.env` içindeki `GOOGLE_WEB_CLIENT_ID` mutlaka **Web application** türündeki
istemcinin kimliği olmalı. Android istemcisinin kimliği yazılırsa telefonda
"[28444] Developer console is not set up correctly" hatası alınır.

## Akış özeti

- İlk açılış: Google / Apple ile devam et ya da **Hesapsız devam et**.
- Google/Apple ile daha önce kayıtlı kullanıcı kurulumu atlar, ilerlemesi
  indirilir ve ana sayfaya geçer.
- Hesapsız kullanıcı her yeni durağı bitirdiğinde **İlerlemeni koru** kartı
  çıkar; profilde de aynı düğmeler bulunur.
- Bağlamak istenen Google/Apple hesabı başka bir Wordrive hesabına aitse
  kullanıcıya o hesaba geçmek isteyip istemediği sorulur.
