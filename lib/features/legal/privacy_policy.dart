// lib/features/legal/privacy_policy.dart
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Gizlilik politikası ve KVKK aydınlatma metni (docs/gizlilik_politikasi.md
/// ile aynı içerik).
const privacyPolicySections = <(String, String)>[
  (
    'Kısaca',
    'Wordrive, İngilizce kelime öğrenmeni takip etmek için gereken en az veriyi toplar. Reklam göstermez, verini satmaz ve seni başka uygulamalarda izlemez. Bu metin, 6698 sayılı Kişisel Verilerin Korunması Kanunu (KVKK) m.10 kapsamındaki aydınlatma metnidir.',
  ),
  (
    'Veri sorumlusu',
    'Wordrive\'ın geliştiricisi Ensar Hafızoğlu, KVKK kapsamında veri sorumlusudur. İletişim: ensarhfzogl25@gmail.com',
  ),
  (
    'Topladığımız veriler',
    '• Kimlik ve hesap: kullanıcı adın ve görünen adın.\n'
        '• İletişim: Google ya da Apple ile girersen bu sağlayıcının verdiği e-posta adresi ve ad (Apple "e-postamı gizle" seçeneğinde gizli adres).\n'
        '• Öğrenme verileri: seviyen, günlük hedefin, çalıştığın kelimeler ve cevapların, tamamladığın duraklar ve diyaloglar, serin ve saat dilimin.\n'
        '• Arkadaş özelliği: davet kodun, eşleştiğin arkadaşların ve gönderilen hatırlatmalar.\n'
        '• Teknik: oturum açık kalsın diye giriş belirteçleri telefonunda tutulur.\n'
        'Konum, rehber, fotoğraf, reklam kimliği ya da ödeme bilgisi toplanmaz.',
  ),
  (
    'Nasıl topluyoruz',
    'Veriler uygulamayı kullanırken senin girdiğin bilgilerden ve öğrenme hareketlerinden otomatik yollarla, Google ya da Apple ile girişte bu sağlayıcılardan elektronik ortamda toplanır.',
  ),
  (
    'Mikrofon ve ses',
    'Sesli tekrarda söylediğin cümle, telefonunun konuşma tanıma hizmetiyle metne çevrilir ve yalnızca telaffuzunu puanlamak için kullanılır. Ses kayıtları Wordrive sunucularına gönderilmez ve saklanmaz. Telefonun konuşma tanıma hizmeti (Google ya da Apple) kendi gizlilik kurallarına göre çalışır. Mikrofon izni isteğe bağlıdır; vermezsen diğer özellikler çalışmaya devam eder.',
  ),
  (
    'Amaçlar ve hukuki sebepler',
    '• Hesabını açmak, ilerlemeni kaydetmek ve cihazlar arasında eşitlemek, öğrenme yolunu ve tekrarlarını sana göre ayarlamak, seri ve arkadaş özelliklerini çalıştırmak: sözleşmenin kurulması ve ifası (KVKK m.5/2-c).\n'
        '• Hizmetin güvenliğini sağlamak ve kötüye kullanımı önlemek: meşru menfaat (KVKK m.5/2-f).\n'
        '• Yasal yükümlülükleri yerine getirmek ve resmi taleplere cevap vermek: kanuni yükümlülük (KVKK m.5/2-ç).\n'
        'Verilerin pazarlama, reklam ya da profil çıkararak sana yönelik karar verme amacıyla kullanılmaz.',
  ),
  (
    'Nerede saklanıyor ve yurt dışına aktarım',
    'Sunucu tarafındaki veriler, barındırma hizmeti sağlayıcımız Supabase\'in Almanya\'daki (Frankfurt) veri merkezinde, şifreli bağlantıyla saklanır. Google ya da Apple ile girişte kimlik doğrulaması bu şirketlerin sunucularında (ABD dahil) yapılır. Bu aktarımlar KVKK m.9 kapsamında, Kurul\'un ilan ettiği standart sözleşmeler ve gerekli güvenceler sağlanarak yapılır. Bazı veriler çevrimdışı çalışmak için telefonunda da tutulur.',
  ),
  (
    'Paylaşım',
    'Verilerin üçüncü kişilere satılmaz ve reklam amacıyla paylaşılmaz. Yalnızca hizmeti çalıştırmak için kullandığımız sağlayıcılar (barındırma için Supabase, giriş için Google ve Apple) işledikleri ölçüde erişir. Kanunen yetkili kurumlar talep ederse, yasal zorunluluk ölçüsünde paylaşılabilir. Arkadaşların yalnızca kullanıcı adını, görünen adını ve ortak serinizi görür.',
  ),
  (
    'Saklama süresi ve silme',
    'Verilerin hesabın açık olduğu sürece saklanır. Profil → "Hesabımı sil" ile hesabını ve sunucudaki tüm verini istediğin an kalıcı olarak silebilirsin; telefondaki kayıtlar da temizlenir. Uygulamaya erişemiyorsan ensarhfzogl25@gmail.com adresine kullanıcı adını yazarak silme talebi gönderebilirsin; talebin en geç 30 gün içinde yerine getirilir. Hesap silindikten sonra geri getirilemez.',
  ),
  (
    'Hakların (KVKK m.11)',
    'Kişisel verilerinin işlenip işlenmediğini öğrenme, işlenmişse bilgi isteme, işlenme amacını ve amacına uygun kullanılıp kullanılmadığını öğrenme, yurt içinde ya da yurt dışında aktarıldığı üçüncü kişileri bilme, eksik ya da yanlış işlenmişse düzeltilmesini isteme, KVKK m.7 kapsamında silinmesini ya da yok edilmesini isteme, bu işlemlerin aktarıldığı üçüncü kişilere bildirilmesini isteme, münhasıran otomatik sistemlerle analiz sonucu aleyhine bir sonuç çıkmasına itiraz etme ve kanuna aykırı işleme nedeniyle zarara uğrarsan zararın giderilmesini talep etme hakların vardır.',
  ),
  (
    'Başvuru',
    'Taleplerini ensarhfzogl25@gmail.com adresine, kullandığın hesabın kullanıcı adını belirterek yazabilirsin. Başvurun en geç 30 gün içinde ücretsiz olarak sonuçlandırılır. Cevabı yeterli bulmazsan Kişisel Verileri Koruma Kurulu\'na şikâyette bulunabilirsin.',
  ),
  (
    'Çocuklar',
    'Wordrive 13 yaşından küçük çocuklara yönelik değildir ve bilerek onlardan veri toplamaz. Böyle bir hesap fark edilirse silinir.',
  ),
  (
    'Değişiklikler',
    'Bu metin güncellenirse uygulama içinde duyurulur. Son güncelleme: 5 Aralık 2026.',
  ),
];

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Gizlilik politikası')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            for (final (title, body) in privacyPolicySections) ...[
              const SizedBox(height: 14),
              Text(title,
                  style:
                      text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(body,
                  style: text.bodyMedium?.copyWith(
                      height: 1.5, color: context.appOnSurfaceVariant)),
            ],
          ],
        ),
      ),
    );
  }
}
