import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/router.dart';
import '../../core/theme/app_theme.dart';

class WidgetSetupScreen extends ConsumerStatefulWidget {
  const WidgetSetupScreen({super.key, this.fromSettings = false});

  final bool fromSettings;

  @override
  ConsumerState<WidgetSetupScreen> createState() => _WidgetSetupScreenState();
}

class _WidgetSetupScreenState extends ConsumerState<WidgetSetupScreen> {
  final _controller = PageController();
  int _page = 0;
  bool _saving = false;

  bool get _isIOS => Platform.isIOS;

  Future<void> _finish() async {
    if (_saving) return;
    setState(() => _saving = true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('widget_setup_done', true);
    if (!mounted) return;
    ref.read(widgetSetupCompletedProvider.notifier).state = true;
    if (widget.fromSettings && context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  void _next() {
    if (_page < 2) {
      _controller.nextPage(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    } else {
      _finish();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final platformName = _isIOS ? 'iPhone' : 'Android';

    return Scaffold(
      backgroundColor: context.appBackground,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Row(
                children: [
                  Icon(Icons.widgets_rounded,
                      color: Theme.of(context).colorScheme.primary, size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('WORDUP WIDGET',
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.1)),
                  ),
                  TextButton(
                    onPressed: _finish,
                    child: Text('Şimdi değil'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _controller,
                onPageChanged: (page) => setState(() => _page = page),
                children: [
                  _introPage(platformName),
                  _stepsPage(
                    number: '01',
                    title: 'Widget listesini aç',
                    body: _isIOS
                        ? 'Ana ekranda boş bir alana basılı tut. Simgeler hareket edince Düzenle’ye, ardından Widget Ekle’ye dokun.'
                        : 'Ana ekranda boş bir alana basılı tut ve Widget’lar seçeneğine dokun. Minimal Kelime, Örnek Cümle, Günlük Günlük veya Aktif Hatırlama tasarımlarından birini seçebilirsin.',
                    icon: _isIOS
                        ? Icons.edit_note_rounded
                        : Icons.widgets_rounded,
                  ),
                  _stepsPage(
                    number: '02',
                    title: 'WordUp’ı ekle ve öğren',
                    body: _isIOS
                        ? 'WordUp’ı bul ve dört tasarımdan birini seç: minimal kelime, örnek cümle, günlük ilerleme veya aktif hatırlama. Ekle’ye dokun. iOS 17 ve üzeri sürümlerde karttan dinleyebilir ve kelimeyi değiştirebilirsin.'
                        : 'Seçtiğin WordUp tasarımını ana ekranda istediğin yere sürükle. Karttan İngilizce telaffuzu dinleyebilir ve kelimeyi değiştirebilirsin. Örnek cümle, günlük ilerleme veya cevabı açılan hatırlama kartını seç.',
                    icon: Icons.touch_app_rounded,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 22),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      3,
                      (index) => AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: _page == index ? 22 : 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: _page == index
                              ? Theme.of(context).colorScheme.primary
                              : Theme.of(context)
                                  .colorScheme
                                  .primary
                                  .withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: FilledButton(
                      onPressed: _saving ? null : _next,
                      style: FilledButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                      ),
                      child: Text(
                        _page == 2 ? 'Tamam, başlayalım' : 'Devam et',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _introPage(String platformName) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const _WidgetPreview(),
            const SizedBox(height: 30),
            Text(
              'Her gün bir kelime, ana ekranında',
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .headlineMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            Text(
              '$platformName widget’ı günün kelimesini ve günlük hedefini gösterir. Kartı kişiselleştir, kelimeyi değiştir ve İngilizce telaffuzu dinle. Kurulumu birkaç adımda tamamlayabilirsin.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: context.appOnSurfaceVariant,
                    height: 1.5,
                  ),
            ),
          ],
        ),
      );

  Widget _stepsPage({
    required String number,
    required String title,
    required String body,
    required IconData icon,
  }) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(28, 18, 28, 18),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 116,
              height: 116,
              decoration: BoxDecoration(
                color: Theme.of(context)
                    .colorScheme
                    .primary
                    .withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(32),
              ),
              child: Icon(icon,
                  color: Theme.of(context).colorScheme.primary, size: 54),
            ),
            const SizedBox(height: 30),
            Text('ADIM $number',
                style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2)),
            const SizedBox(height: 10),
            Text(title,
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .textTheme
                    .headlineMedium
                    ?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            Text(body,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: context.appOnSurfaceVariant,
                      height: 1.55,
                    )),
          ],
        ),
      );
}

class _WidgetPreview extends StatelessWidget {
  const _WidgetPreview();

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 300,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: context.appSurface,
              borderRadius: BorderRadius.circular(23),
              border: Border.all(color: context.appOutline),
              boxShadow: [
                BoxShadow(
                  color: context.appOnSurface.withValues(alpha: 0.07),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.circle, size: 6, color: AppTheme.accent),
                    SizedBox(width: 5),
                    Text('WORDUP  ·  BUGÜNÜN KELİMESİ',
                        style: TextStyle(
                            color: context.appOnSurfaceVariant,
                            fontSize: 8,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.55)),
                    Spacer(),
                    Text('B1',
                        style: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onSecondaryContainer,
                            fontSize: 8,
                            fontWeight: FontWeight.w800)),
                  ],
                ),
                const SizedBox(height: 9),
                Text('Resilient',
                    style: TextStyle(
                        color: context.appOnSurface,
                        fontSize: 27,
                        fontWeight: FontWeight.w700,
                        height: 1.05)),
                const SizedBox(height: 2),
                Text('Dayanıklı, kolay pes etmeyen',
                    style: TextStyle(color: AppTheme.accent, fontSize: 12)),
                const SizedBox(height: 9),
                Container(height: 1, color: context.appOutline),
                const SizedBox(height: 8),
                Text('ÖRNEK',
                    style: TextStyle(
                        color: context.appOnSurfaceMuted,
                        fontSize: 8,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7)),
                const SizedBox(height: 3),
                Text(
                    'Successful people are often resilient in the face of failure.',
                    maxLines: 2,
                    style: TextStyle(
                        color: context.appOnSurfaceVariant,
                        fontSize: 10,
                        height: 1.25)),
                const SizedBox(height: 11),
                Row(
                  children: [
                    Text('GÜNLÜK İLERLEME',
                        style: TextStyle(
                            color: context.appOnSurfaceMuted,
                            fontSize: 8,
                            fontWeight: FontWeight.w800)),
                    Spacer(),
                    Text('4 / 10 kelime',
                        style: TextStyle(
                            color: AppTheme.accentDark,
                            fontSize: 9,
                            fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: 0.4,
                    minHeight: 4,
                    backgroundColor:
                        Theme.of(context).colorScheme.secondaryContainer,
                    valueColor: AlwaysStoppedAnimation(
                        Theme.of(context).colorScheme.secondary),
                  ),
                ),
                const SizedBox(height: 11),
                const Row(
                  children: [
                    _PreviewAction(
                        icon: Icons.volume_up_rounded,
                        label: 'Kelime',
                        color: AppTheme.teal),
                    SizedBox(width: 7),
                    _PreviewAction(
                        icon: Icons.record_voice_over_rounded,
                        label: 'Cümle',
                        color: AppTheme.coral),
                    SizedBox(width: 7),
                    _PreviewAction(
                        icon: Icons.refresh_rounded,
                        label: 'Sonraki',
                        color: AppTheme.teal),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 9),
          const Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              _DesignChip(label: 'Minimal'),
              _DesignChip(label: 'Örnek Cümle'),
              _DesignChip(label: 'Günlük İlerleme'),
              _DesignChip(label: 'Hatırlama'),
            ],
          ),
        ],
      );
}

class _DesignChip extends StatelessWidget {
  const _DesignChip({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.secondaryContainer,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(label,
            style: TextStyle(
                color: Theme.of(context).colorScheme.onSecondaryContainer,
                fontSize: 8,
                fontWeight: FontWeight.w700)),
      );
}

class _PreviewAction extends StatelessWidget {
  const _PreviewAction(
      {required this.icon, required this.label, required this.color});

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 5),
            Text(label,
                style: TextStyle(
                    color: color, fontSize: 11, fontWeight: FontWeight.w700)),
          ],
        ),
      );
}
