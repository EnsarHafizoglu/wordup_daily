import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/router.dart';
import '../../core/services/memory_game_reminder_service.dart';
import '../../core/theme/app_theme.dart';

class LearningPlanScreen extends ConsumerStatefulWidget {
  const LearningPlanScreen({super.key});

  @override
  ConsumerState<LearningPlanScreen> createState() => _LearningPlanScreenState();
}

class _LearningPlanScreenState extends ConsumerState<LearningPlanScreen> {
  int _step = 0;
  String _purpose = 'Günlük konuşma';
  int _dailyGoal = 10;
  TimeOfDay _gameReminderTime = const TimeOfDay(hour: 20, minute: 0);
  bool _saving = false;

  static const _purposes = [
    (
      'Günlük konuşma',
      'Sohbetlerde kendimi daha rahat ifade etmek',
      Icons.forum_rounded
    ),
    (
      'İş ve kariyer',
      'İş hayatında İngilizcemi güçlendirmek',
      Icons.work_outline_rounded
    ),
    (
      'Sınav hazırlığı',
      'Sınavlarda daha iyi sonuç almak',
      Icons.workspace_premium_rounded
    ),
    (
      'Seyahat',
      'Yeni yerlerde özgüvenle iletişim kurmak',
      Icons.flight_takeoff_rounded
    ),
    (
      'Kendimi geliştirmek',
      'Her gün biraz daha iyi olmak',
      Icons.auto_awesome_rounded
    ),
  ];

  Future<void> _continue() async {
    // The pace step (daily word count) is gone: the day's task is one stop.
    if (_step < 2) {
      setState(() => _step = 2);
      return;
    }
    setState(() => _saving = true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('learning_purpose', _purpose);
    await prefs.setBool('learning_plan_done', true);
    await prefs.setInt(
        MemoryGameReminderService.hourKey, _gameReminderTime.hour);
    await prefs.setInt(
        MemoryGameReminderService.minuteKey, _gameReminderTime.minute);
    await prefs.setBool(MemoryGameReminderService.enabledKey, true);
    try {
      await MemoryGameReminderService.initialize(requestPermission: true);
      await MemoryGameReminderService.scheduleDaily(
        hour: _gameReminderTime.hour,
        minute: _gameReminderTime.minute,
      );
    } catch (_) {
      // Onboarding and the in-app reminder still work if notifications are off.
    }
    if (!mounted) return;
    ref.read(learningPlanCompletedProvider.notifier).state = true;
    context.go('/level-selection');
  }

  @override
  Widget build(BuildContext context) {
    final shownStep = _step == 0 ? 1 : 2;
    final progress = shownStep / 2;
    return Scaffold(
      backgroundColor: context.appBackground,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    IconButton(
                      onPressed:
                          _step == 0 ? null : () => setState(() => _step = 0),
                      icon: Icon(Icons.arrow_back_rounded),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                        child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 7,
                          backgroundColor: context.appOutline,
                          valueColor: AlwaysStoppedAnimation(
                              Theme.of(context).colorScheme.primary)),
                    )),
                    const SizedBox(width: 14),
                    Text('$shownStep/2',
                        style: TextStyle(
                            color: context.appOnSurfaceMuted,
                            fontWeight: FontWeight.w700)),
                  ]),
                  const SizedBox(height: 28),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .primary
                            .withValues(alpha: .1),
                        borderRadius: BorderRadius.circular(18)),
                    child: Icon(Icons.auto_awesome_rounded,
                        color: Theme.of(context).colorScheme.primary, size: 30),
                  ),
                  const SizedBox(height: 22),
                  Text(
                      _step == 0
                          ? 'İngilizceyi ne için öğreniyorsun?'
                          : _step == 1
                              ? 'Sana uygun bir tempo seç'
                              : 'Tekrar için bir saat seç',
                      style: TextStyle(
                          fontSize: 28,
                          height: 1.15,
                          fontWeight: FontWeight.w800,
                          color: context.appOnSurface)),
                  const SizedBox(height: 8),
                  Text(
                      _step == 0
                          ? 'Hedefini tanıyalım, öğrenme planını sana göre hazırlayalım.'
                          : _step == 1
                              ? 'Küçük ve düzenli adımlar, kalıcı öğrenmenin en iyi yolu.'
                              : 'Her gün öğrendiğin kelimelerle hafıza oyununu hatırlatalım.',
                      style: TextStyle(
                          color: context.appOnSurfaceVariant, height: 1.5)),
                  const SizedBox(height: 22),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: _step == 0
                          ? ListView.separated(
                              key: const ValueKey('purpose'),
                              itemCount: _purposes.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, index) {
                                final item = _purposes[index];
                                final selected = _purpose == item.$1;
                                return _ChoiceTile(
                                  icon: item.$3,
                                  title: item.$1,
                                  subtitle: item.$2,
                                  selected: selected,
                                  onTap: () =>
                                      setState(() => _purpose = item.$1),
                                );
                              },
                            )
                          : _step == 1
                              ? Column(
                                  key: const ValueKey('pace'),
                                  children: [
                                    _ChoiceTile(
                                        icon: Icons.bolt_rounded,
                                        title: 'Hafif',
                                        subtitle:
                                            'Günde 5 kelime · yaklaşık 5 dk',
                                        selected: _dailyGoal == 5,
                                        onTap: () =>
                                            setState(() => _dailyGoal = 5)),
                                    const SizedBox(height: 10),
                                    _ChoiceTile(
                                        icon:
                                            Icons.local_fire_department_rounded,
                                        title: 'Dengeli',
                                        subtitle:
                                            'Günde 10 kelime · yaklaşık 10 dk',
                                        selected: _dailyGoal == 10,
                                        onTap: () =>
                                            setState(() => _dailyGoal = 10)),
                                    const SizedBox(height: 10),
                                    _ChoiceTile(
                                        icon: Icons.rocket_launch_rounded,
                                        title: 'Hızlı',
                                        subtitle:
                                            'Günde 15 kelime · yaklaşık 15 dk',
                                        selected: _dailyGoal == 15,
                                        onTap: () =>
                                            setState(() => _dailyGoal = 15)),
                                    const Spacer(),
                                    Container(
                                      padding: const EdgeInsets.all(18),
                                      decoration: BoxDecoration(
                                          gradient: LinearGradient(colors: [
                                            Theme.of(context)
                                                .colorScheme
                                                .primary
                                                .withValues(alpha: .12),
                                            Theme.of(context)
                                                .colorScheme
                                                .primaryContainer
                                                .withValues(alpha: .7)
                                          ]),
                                          borderRadius:
                                              BorderRadius.circular(18)),
                                      child: Row(children: [
                                        Icon(Icons.auto_awesome_rounded,
                                            color: Theme.of(context)
                                                .colorScheme
                                                .primary),
                                        const SizedBox(width: 12),
                                        Expanded(
                                            child: Text(
                                                'Planın hazırlanıyor: ${_purpose.toLowerCase()} için günde $_dailyGoal kelime.',
                                                style: TextStyle(
                                                    color: context.appOnSurface,
                                                    height: 1.4,
                                                    fontWeight:
                                                        FontWeight.w600))),
                                      ]),
                                    ),
                                  ],
                                )
                              : Column(
                                  key: const ValueKey('reminder'),
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    const SizedBox(height: 12),
                                    Container(
                                      padding: const EdgeInsets.all(20),
                                      decoration: BoxDecoration(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary
                                            .withValues(alpha: .08),
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .primary
                                                .withValues(alpha: .22)),
                                      ),
                                      child: Column(
                                        children: [
                                          Icon(
                                              Icons
                                                  .notifications_active_rounded,
                                              size: 38,
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .primary),
                                          const SizedBox(height: 12),
                                          Text(
                                            'Günlük hafıza oyunu',
                                            style: TextStyle(
                                              fontSize: 17,
                                              fontWeight: FontWeight.w800,
                                              color: context.appOnSurface,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            'O gün öğrendiğin kelimeleri eşleştir. Seçtiğin saatte bildirim gönderelim; oyunu atlarsan ana sayfada hatırlatalım.',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              height: 1.45,
                                              color:
                                                  context.appOnSurfaceVariant,
                                            ),
                                          ),
                                          const SizedBox(height: 20),
                                          OutlinedButton.icon(
                                            onPressed: _pickGameReminderTime,
                                            icon: const Icon(
                                                Icons.schedule_rounded),
                                            label: Text(
                                                'Her gün ${_gameReminderTime.format(context)}'),
                                            style: OutlinedButton.styleFrom(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 20,
                                                      vertical: 14),
                                              shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          15)),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Spacer(),
                                  ],
                                ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                      height: 54,
                      child: ElevatedButton(
                        onPressed: _saving ? null : _continue,
                        style: ElevatedButton.styleFrom(
                            backgroundColor:
                                Theme.of(context).colorScheme.primary,
                            foregroundColor:
                                Theme.of(context).colorScheme.onPrimary,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15))),
                        child: _saving
                            ? CircularProgressIndicator(
                                color: Theme.of(context).colorScheme.onPrimary)
                            : Text(_step < 2 ? 'Devam et' : 'Planımı hazırla',
                                style: TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.w700)),
                      )),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _pickGameReminderTime() async {
    final selected = await showTimePicker(
      context: context,
      initialTime: _gameReminderTime,
      helpText: 'Hafıza oyunu hatırlatma saati',
    );
    if (selected != null) setState(() => _gameReminderTime = selected);
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile(
      {required this.icon,
      required this.title,
      required this.subtitle,
      required this.selected,
      required this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: selected
            ? Theme.of(context).colorScheme.primary.withValues(alpha: .08)
            : context.appSurface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color: selected
                        ? Theme.of(context).colorScheme.primary
                        : context.appOutline,
                    width: selected ? 1.5 : 1)),
            child: Row(children: [
              Icon(icon,
                  color: selected
                      ? Theme.of(context).colorScheme.primary
                      : context.appOnSurfaceMuted),
              const SizedBox(width: 13),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(title,
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: context.appOnSurface)),
                    const SizedBox(height: 3),
                    Text(subtitle,
                        style: TextStyle(
                            fontSize: 12, color: context.appOnSurfaceVariant)),
                  ])),
              Icon(
                  selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                  color: selected
                      ? Theme.of(context).colorScheme.primary
                      : context.appOutline),
            ]),
          ),
        ),
      );
}
