// lib/features/legal/privacy_policy.dart
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Gizlilik politikası ve KVKK aydınlatma metni (docs/gizlilik_politikasi.md
/// ile aynı içerik).
const privacyPolicySections = <(String, String)>[
  (
    'Kısaca',
    'Wordrive, İngilizce kelime öğrenmeni takip etmek için gereken en az '
        'veriyi toplar. Reklam göstermez, verini satmaz ve seni başka '
        'uygulamalarda izlemez.',
  ),
  (
    'Topladığımız veriler',
    '• Kullanıcı adın ve görünen adın.\n'
        '• Google ya da Apple ile bağlarsan, bu sağlayıcının verdiği e-posta '
        'adresi ve ad (Apple "e-postamı gizle" seçeneğinde gizli adres).\n'
        '• Öğrenme verilerin: seviyen, günlük hedefin, çalıştığın kelimeler, '
        'tamamladığın duraklar, serin ve saat dilimin.\n'
        '• Arkadaş özelliği: davet kodun, eşleştiğin arkadaşların ve '
        'gönderilen hatırlatmalar.',
  ),
  (
    'Mikrofon ve ses',
    'Sesli tekrarda söylediğin cümle, telefonunun konuşma tanıma hizmetiyle '
        'metne çevrilir ve yalnızca telaffuzunu puanlamak için kullanılır. '
        'Ses kayıtları Wordrive sunucularına gönderilmez ve saklanmaz. '
        'Telefonun konuşma tanıma hizmeti (Google ya da Apple) kendi '
        'gizlilik kurallarına göre çalışır.',
  ),
  (
    'Verileri neden kullanıyoruz',
    'İlerlemeni kaydetmek, cihazlar arasında eşitlemek, öğrenme yolunu ve '
        'tekrarlarını sana göre ayarlamak, seri ve arkadaş özelliklerini '
        'çalıştırmak için. Hukuki dayanak: üyelik sözleşmesinin kurulması ve '
        'ifası (KVKK m.5/2-c).',
  ),
  (
    'Nerede saklanıyor',
    'Veriler, barındırma hizmeti sağlayıcımız Supabase üzerinde şifreli '
        'bağlantıyla saklanır; bu nedenle yurt dışına aktarılabilir. Bazı '
        'veriler çevrimdışı çalışmak için telefonunda da tutulur.',
  ),
  (
    'Paylaşım',
    'Verilerin üçüncü kişilere satılmaz ve reklam amacıyla paylaşılmaz. '
        'Yalnızca hizmeti çalıştırmak için kullandığımız sağlayıcılar '
        '(Supabase, giriş için Google ve Apple) işledikleri ölçüde erişir. '
        'Arkadaşların yalnızca kullanıcı adını, görünen adını ve ortak '
        'serinizi görür.',
  ),
  (
    'Saklama süresi ve silme',
    'Verilerin hesabın açık olduğu sürece saklanır. Profil → "Hesabımı sil" '
        'ile hesabını ve sunucudaki tüm verini istediğin an kalıcı olarak '
        'silebilirsin; telefondaki kayıtlar da temizlenir.',
  ),
  (
    'Hakların',
    'KVKK m.11 kapsamında verilerinin işlenip işlenmediğini öğrenme, '
        'düzeltilmesini veya silinmesini isteme ve itiraz etme hakların '
        'vardır. Taleplerin için uygulama mağazasındaki geliştirici iletişim '
        'adresine yazabilirsin.',
  ),
  (
    'Çocuklar',
    'Wordrive 13 yaşından küçük çocuklara yönelik değildir ve bilerek '
        'onlardan veri toplamaz.',
  ),
  (
    'Değişiklikler',
    'Bu metin güncellenirse uygulama içinde duyurulur. Son güncelleme: '
        '5 Aralık 2026.',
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
                  style: text.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800)),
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
