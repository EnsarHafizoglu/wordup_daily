// lib/features/onboarding/level_selection_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/theme/app_theme.dart';
import '../../app/providers.dart';
import '../../app/router.dart';

/// Uygulama ilk açıldığında kullanıcıya gösterilen seviye seçim ekranı.
/// SharedPreferences'da 'onboarding_done' anahtarı true olarak kaydedildiğinde
/// bir daha gösterilmez.
class LevelSelectionScreen extends ConsumerStatefulWidget {
  /// [isEditing] = true ise profil ayarlarından açılmıştır; geri butonu gösterilir.
  final bool isEditing;

  const LevelSelectionScreen({super.key, this.isEditing = false});

  @override
  ConsumerState<LevelSelectionScreen> createState() =>
      _LevelSelectionScreenState();
}

class _LevelSelectionScreenState extends ConsumerState<LevelSelectionScreen> {
  String _selectedLevel = 'B1';
  bool _saving = false;

  static const _levels = [
    _CefrLevel(
      code: 'A1',
      name: 'Başlangıç',
      badge: '🌱',
      color: AppTheme.levelA1,
      description:
          'İngilizce ile yeni tanışıyorsun. Temel selamlaşma, sayılar ve günlük ifadeler sana tanıdık geliyor.',
      canDo: [
        'Kendini tanıtabilirsin',
        'Temel soruları anlayabilirsin',
        'Sayıları ve renkleri biliyorsun',
      ],
    ),
    _CefrLevel(
      code: 'A2',
      name: 'Temel',
      badge: '🌿',
      color: AppTheme.levelA2,
      description:
          'Günlük konularda basit cümleler kurabiliyorsun. Alışılmış durumlarda temel iletişim kurabilirsin.',
      canDo: [
        'Kısa konuşmaları anlayabilirsin',
        'Alışveriş, yol tarifi gibi konularda iletişim kurabilirsin',
        'Basit metinleri okuyabilirsin',
      ],
    ),
    _CefrLevel(
      code: 'B1',
      name: 'Orta',
      badge: '🌳',
      color: AppTheme.levelB1,
      description:
          'Seyahat, iş ve günlük konularda kendini ifade edebiliyorsun. Bağımsız bir dil kullanıcısısın.',
      canDo: [
        'Tanıdık konularda akıcı konuşabilirsin',
        'Seyahatte işini halledebilirsin',
        'Ana fikirleri anlayabilirsin',
      ],
    ),
    _CefrLevel(
      code: 'B2',
      name: 'Orta-Üstü',
      badge: '🦅',
      color: AppTheme.levelB2,
      description:
          'Karmaşık metinleri anlayabilir, ana dilli konuşucularla akıcı sohbet edebilirsin.',
      canDo: [
        'Teknik ve soyut konuları anlayabilirsin',
        'Görüşlerini detaylı aktarabilirsin',
        'Haber ve film içeriklerini takip edebilirsin',
      ],
    ),
    _CefrLevel(
      code: 'C1',
      name: 'İleri',
      badge: '🚀',
      color: AppTheme.levelC1,
      description:
          'Dili sosyal, akademik ve profesyonel ortamlarda esnek ve etkili kullanabiliyorsun.',
      canDo: [
        'Uzun ve zorlu metinleri anlayabilirsin',
        'Dili spontane ve akıcı kullanabilirsin',
        'Karmaşık konuları net ifade edebilirsin',
      ],
    ),
    _CefrLevel(
      code: 'C2',
      name: 'Uzman',
      badge: '👑',
      color: AppTheme.levelC2,
      description:
          'Neredeyse ana dili seviyesinde anlama ve anlatım yeteneğine sahipsin.',
      canDo: [
        'Her türlü metni anlayabilirsin',
        'Anlamın ince ayrıntılarını ayırt edebilirsin',
        'Çok akıcı ve doğal konuşabilirsin',
      ],
    ),
  ];

  @override
  void initState() {
    super.initState();
    // Düzenleme modundaysa mevcut seviyeyi yükle
    if (widget.isEditing) {
      Future.microtask(() {
        final profile = ref.read(userProfileProvider).valueOrNull;
        if (profile != null && mounted) {
          setState(() => _selectedLevel = profile.level);
        }
      });
    }
  }

  Future<void> _saveAndContinue() async {
    if (_saving) return;
    setState(() => _saving = true);

    final user = ref.read(currentUserProvider);
    if (user != null) {
      try {
        await ref.read(authRepositoryProvider).updateProfile(
              userId: user.id,
              level: _selectedLevel,
            );
        ref.invalidate(userProfileProvider);
      } catch (_) {
        // Hata olsa bile devam et — profil yenileme daha sonra olur
      }
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_level', _selectedLevel);
    final dailyGoal = prefs.getInt('daily_goal') ?? 10;
    await prefs.setInt('daily_goal', dailyGoal);

    if (user != null) {
      try {
        await ref.read(authRepositoryProvider).updateProfile(
              userId: user.id,
              dailyGoal: dailyGoal,
            );
        ref.invalidate(userProfileProvider);
      } catch (_) {
        // The local goal remains available if profile sync is temporarily unavailable.
      }
    }

    if (!widget.isEditing) {
      await prefs.setBool('onboarding_done', true);
      // Router redirect döngüsünü önlemek için önce state'i güncelle,
      // SONRA navigate et
      if (!mounted) return;
      ref.read(onboardingCompletedProvider.notifier).state = true;
    }

    if (!mounted) return;
    setState(() => _saving = false);

    if (widget.isEditing) {
      context.pop();
    } else {
      context.go('/widget-onboarding');
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = _levels.firstWhere((l) => l.code == _selectedLevel);

    return Scaffold(
      backgroundColor: context.appBackground,
      body: SafeArea(
        child: Column(
          children: [
            // ── Header ──────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
              child: Row(
                children: [
                  if (widget.isEditing)
                    IconButton(
                      onPressed: () => context.pop(),
                      icon: Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                      style: IconButton.styleFrom(
                        backgroundColor: context.appSurfaceVariant,
                        foregroundColor: context.appOnSurface,
                      ),
                    ),
                  if (widget.isEditing) const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.isEditing
                              ? 'SEVİYENİ DEĞİŞTİR'
                              : 'WORDUP DAILY',
                          style: Theme.of(context)
                              .textTheme
                              .labelSmall
                              ?.copyWith(
                                color: Theme.of(context).colorScheme.primary,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.2,
                              ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.isEditing
                              ? 'İngilizce seviyeni güncelle'
                              : 'İngilizce seviyeni seç',
                          style: Theme.of(context).textTheme.headlineLarge,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ).animate().fadeIn(duration: 500.ms).slideY(begin: -0.2, end: 0),

            const SizedBox(height: 4),

            // ── Seviye Listesi ───────────────────────────────────────
            Expanded(
              child: ListView.builder(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                itemCount: _levels.length,
                itemBuilder: (context, i) {
                  final level = _levels[i];
                  final isSelected = level.code == _selectedLevel;
                  return _LevelCard(
                    level: level,
                    isSelected: isSelected,
                    index: i,
                    onTap: () => setState(() => _selectedLevel = level.code),
                  );
                },
              ),
            ),

            // ── Seçili Seviye Özeti + Devam Butonu ──────────────────
            _BottomConfirmPanel(
              level: selected,
              saving: _saving,
              isEditing: widget.isEditing,
              onConfirm: _saveAndContinue,
            )
                .animate()
                .fadeIn(delay: 300.ms, duration: 500.ms)
                .slideY(begin: 0.3, end: 0),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Level Card
// ─────────────────────────────────────────────────────────────────────────────

class _LevelCard extends StatelessWidget {
  final _CefrLevel level;
  final bool isSelected;
  final int index;
  final VoidCallback onTap;

  const _LevelCard({
    required this.level,
    required this.isSelected,
    required this.index,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected
              ? level.color.withValues(alpha: 0.08)
              : context.appSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? level.color.withValues(alpha: 0.7)
                : context.appOutline,
            width: isSelected ? 2 : 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: level.color.withValues(alpha: 0.15),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  )
                ]
              : null,
        ),
        child: Row(
          children: [
            // Badge
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: level.color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: Text(level.badge, style: TextStyle(fontSize: 22)),
              ),
            ),
            const SizedBox(width: 14),
            // Texts
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: level.color.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          level.code,
                          style: TextStyle(
                            color: level.color,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        level.name,
                        style: TextStyle(
                          color: context.appOnSurface,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    level.description,
                    style: TextStyle(
                      color: context.appOnSurfaceVariant,
                      fontSize: 12,
                      height: 1.4,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            // Radio indicator
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected ? level.color : Colors.transparent,
                border: Border.all(
                  color: isSelected ? level.color : context.appOutline,
                  width: 2,
                ),
              ),
              child: isSelected
                  ? Icon(Icons.check_rounded,
                      color: context.appSurface, size: 14)
                  : null,
            ),
          ],
        ),
      )
          .animate(delay: Duration(milliseconds: 60 * index))
          .fadeIn(duration: 350.ms)
          .slideX(begin: 0.1, end: 0),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Bottom Confirm Panel
// ─────────────────────────────────────────────────────────────────────────────

class _BottomConfirmPanel extends StatelessWidget {
  final _CefrLevel level;
  final bool saving;
  final bool isEditing;
  final VoidCallback onConfirm;

  const _BottomConfirmPanel({
    required this.level,
    required this.saving,
    required this.isEditing,
    required this.onConfirm,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      decoration: BoxDecoration(
        color: context.appSurface,
        border: Border(top: BorderSide(color: context.appOutline)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, -4),
          )
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Seçili seviye özeti
          Row(
            children: [
              Text(level.badge, style: TextStyle(fontSize: 24)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: level.color.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            level.code,
                            style: TextStyle(
                              color: level.color,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          level.name,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: context.appOnSurface,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    // "Yapabileceklerin" listesinden ilk madde
                    Text(
                      level.canDo.first,
                      style: TextStyle(
                        color: context.appOnSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Devam butonu
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: saving ? null : onConfirm,
              style: ElevatedButton.styleFrom(
                backgroundColor: level.color,
                foregroundColor: context.appSurface,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: saving
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          color: context.appSurface, strokeWidth: 2),
                    )
                  : Text(
                      isEditing ? 'Seviyemi Güncelle' : 'Bu Seviyeyle Başla',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Data Model
// ─────────────────────────────────────────────────────────────────────────────

class _CefrLevel {
  final String code;
  final String name;
  final String badge;
  final Color color;
  final String description;
  final List<String> canDo;

  const _CefrLevel({
    required this.code,
    required this.name,
    required this.badge,
    required this.color,
    required this.description,
    required this.canDo,
  });
}
