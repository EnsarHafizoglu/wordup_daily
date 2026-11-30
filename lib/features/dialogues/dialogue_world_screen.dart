import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/dialogue.dart';

final dialogueAdventurePathProvider =
    FutureProvider.autoDispose<List<DialogueAdventureLocation>>((ref) {
  final level = ref.watch(userProfileProvider).valueOrNull?.level ?? 'A1';
  return ref.watch(dialogueRepositoryProvider).getAdventurePath(level: level);
});

final dialogueNextAdventureLevelProvider =
    FutureProvider.autoDispose.family<DialogueLevel?, String>((ref, level) {
  return ref
      .watch(dialogueRepositoryProvider)
      .getNextAdventureLevel(level: level);
});

class _StoryScene {
  const _StoryScene({
    required this.id,
    required this.dialogueId,
    required this.title,
    required this.description,
    required this.icon,
    required this.sequenceNo,
    required this.dialogue,
  });

  final String id;
  final String dialogueId;
  final String title;
  final String description;
  final IconData icon;
  final int sequenceNo;
  final Dialogue? dialogue;
}

class _StoryPlace {
  const _StoryPlace({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.intro,
    required this.icon,
    required this.color,
    required this.sequenceNo,
    this.scenes = const [],
  });

  final String id;
  final String title;
  final String subtitle;
  final String intro;
  final IconData icon;
  final Color color;
  final int sequenceNo;
  final List<_StoryScene> scenes;
}

List<_StoryPlace> _storyPlacesFor(List<DialogueAdventureLocation> locations) =>
    locations
        .map((location) => _StoryPlace(
              id: location.id,
              title: location.titleTr,
              subtitle: location.titleEn,
              intro: location.descriptionTr,
              icon: _iconForLocation(location.iconKey),
              color: _colorForLocation(location.id),
              sequenceNo: location.sequenceNo,
              scenes: [
                for (final scenario in location.scenarios)
                  _StoryScene(
                    id: scenario.id,
                    dialogueId: scenario.dialogue?.id ?? '',
                    title: scenario.titleTr,
                    description: scenario.briefingTr,
                    icon: Icons.chat_bubble_outline_rounded,
                    sequenceNo: scenario.sequenceNo,
                    dialogue: scenario.dialogue,
                  ),
              ],
            ))
        .toList()
      ..sort((a, b) => a.sequenceNo.compareTo(b.sequenceNo));

Color _colorForLocation(String id) {
  final stableHash = id.codeUnits.fold<int>(0, (value, unit) => value + unit);
  final hue = (stableHash % 360).toDouble();
  return HSLColor.fromAHSL(1, hue, .42, .48).toColor();
}

IconData _iconForLocation(String key) {
  const icons = <String, IconData>{
    'local_cafe': Icons.local_cafe_rounded,
    'local_taxi': Icons.local_taxi_rounded,
    'local_hospital': Icons.local_hospital_rounded,
    'flight': Icons.flight_rounded,
    'flight_takeoff': Icons.flight_takeoff_rounded,
    'hotel': Icons.hotel_rounded,
    'shopping_cart': Icons.shopping_cart_rounded,
    'shopping_bag': Icons.shopping_bag_rounded,
    'restaurant': Icons.restaurant_rounded,
    'local_pharmacy': Icons.local_pharmacy_rounded,
    'checkroom': Icons.checkroom_rounded,
    'directions_bus': Icons.directions_bus_rounded,
    'train': Icons.train_rounded,
    'local_library': Icons.local_library_rounded,
    'location_city': Icons.location_city_rounded,
    'business_center': Icons.business_center_rounded,
    'park': Icons.park_rounded,
  };
  return icons[key] ?? Icons.place_rounded;
}

Map<String, Dialogue> _indexStoryDialogues(List<_StoryPlace> places) => {
      for (final place in places)
        for (final scene in place.scenes)
          if (scene.dialogue != null) scene.dialogueId: scene.dialogue!,
    };

enum DialogueBackdropScene { city, location, conversation }

class DialogueGameBackdrop extends StatelessWidget {
  const DialogueGameBackdrop({
    super.key,
    required this.child,
    this.scene = DialogueBackdropScene.city,
    this.accent = const Color(0xFF64A982),
  });

  final Widget child;
  final DialogueBackdropScene scene;
  final Color accent;

  @override
  Widget build(BuildContext context) => Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _AdventureBackdropPainter(
                dark: Theme.of(context).brightness == Brightness.dark,
                scene: scene,
                accent: accent,
              ),
            ),
          ),
          child,
        ],
      );
}

class DialogueWorldScreen extends ConsumerWidget {
  const DialogueWorldScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final level = ref.watch(userProfileProvider).valueOrNull?.level ?? 'A1';
    final path = ref.watch(dialogueAdventurePathProvider);
    final nextLevel = ref.watch(dialogueNextAdventureLevelProvider(level));
    return Scaffold(
      backgroundColor: context.appBackground,
      appBar: AppBar(title: const Text('Diyalog yolculuğu')),
      body: path.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => Center(
          child: FilledButton.tonal(
            onPressed: () => ref.invalidate(dialogueAdventurePathProvider),
            child: const Text('Yeniden dene'),
          ),
        ),
        data: (locations) {
          final places = _storyPlacesFor(locations);
          if (places.isEmpty) return _NoPlayableJourney(level: level);
          return _WorldMap(
            places: places,
            level: level,
            nextLevel: nextLevel,
          );
        },
      ),
    );
  }
}

class _NoPlayableJourney extends StatelessWidget {
  const _NoPlayableJourney({required this.level});

  final String level;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.map_outlined,
                size: 48, color: context.appOnSurfaceMuted),
            const SizedBox(height: 14),
            Text('$level rotası henüz hazır değil',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: context.appOnSurface,
                    fontSize: 19,
                    fontWeight: FontWeight.w900)),
            const SizedBox(height: 7),
            Text(
              'Bu seviyede oynanabilir diyalog bulunmadığı için boş görev göstermiyoruz.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: context.appOnSurfaceVariant,
                  fontSize: 13,
                  height: 1.45),
            ),
          ],
        ),
      ),
    );
  }
}

class _WorldMap extends StatelessWidget {
  const _WorldMap({
    required this.places,
    required this.level,
    required this.nextLevel,
  });

  final List<_StoryPlace> places;
  final String level;
  final AsyncValue<DialogueLevel?> nextLevel;

  @override
  Widget build(BuildContext context) {
    final byId = _indexStoryDialogues(places);
    final totalScenes = places.fold<int>(
      0,
      (count, place) => count + place.scenes.length,
    );
    final completeScenes = places.fold<int>(0, (count, place) {
      return count +
          place.scenes
              .where((scene) => byId[scene.dialogueId]?.isCompleted ?? false)
              .length;
    });
    final completePlaces = <bool>[];
    for (final place in places) {
      final placeComplete = place.scenes.isNotEmpty &&
          place.scenes
              .every((scene) => byId[scene.dialogueId]?.isCompleted ?? false);
      completePlaces.add(placeComplete);
    }
    return DialogueGameBackdrop(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              _WorldHero(
                completed: completeScenes,
                total: totalScenes,
                locationCount: places.length,
                level: level,
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Text('ŞEHİR HARİTASI',
                      style: TextStyle(
                          color: context.appOnSurfaceMuted,
                          fontSize: 10,
                          letterSpacing: 1.1,
                          fontWeight: FontWeight.w900)),
                  const Spacer(),
                  Text('${places.length} hikâye durağı',
                      style: TextStyle(
                          color: context.appOnSurfaceVariant,
                          fontSize: 11,
                          fontWeight: FontWeight.w700)),
                ],
              ),
              const SizedBox(height: 12),
              _ZigZagRoute(
                nodeCount: places.length,
                nodeHeight: 108,
                completedEdges: completePlaces.takeWhile((done) => done).length,
                children: [
                  for (var index = 0; index < places.length; index++)
                    _PlaceMapNode(
                      place: places[index],
                      index: index,
                      completed: completePlaces[index],
                      completedScenes: places[index]
                          .scenes
                          .where((scene) =>
                              byId[scene.dialogueId]?.isCompleted ?? false)
                          .length,
                      totalScenes: places[index].scenes.length,
                      onTap: () =>
                          context.push('/dialogues/place/${places[index].id}'),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text('Haritada istediğin durağı seç. Şehir seni bekliyor!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: context.appOnSurfaceMuted,
                      fontSize: 11,
                      height: 1.4)),
              const SizedBox(height: 18),
              _FoggyLevelFrontier(nextLevel: nextLevel),
            ],
          ),
        ),
      ),
    );
  }
}

class _FoggyLevelFrontier extends StatelessWidget {
  const _FoggyLevelFrontier({required this.nextLevel});

  final AsyncValue<DialogueLevel?> nextLevel;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final foreground = dark ? const Color(0xFFE5EDF2) : const Color(0xFF41596B);
    return IgnorePointer(
      child: SizedBox(
        height: 196,
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _FogBankPainter(dark: dark)),
            ),
            Align(
              alignment: const Alignment(0, -.12),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('ŞEHRİN DEVAMI BULUTLARIN ARDINDA',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: foreground.withValues(alpha: .82),
                            fontSize: 9,
                            letterSpacing: 1.05,
                            fontWeight: FontWeight.w900,
                            shadows: [
                              Shadow(
                                  color: Colors.white.withValues(alpha: .6),
                                  blurRadius: 12),
                            ])),
                    const SizedBox(height: 6),
                    nextLevel.when(
                      loading: () => Text('Devamı sıradaki seviyede',
                          style: TextStyle(
                              color: foreground,
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              shadows: [
                                Shadow(
                                    color: Colors.white.withValues(alpha: .75),
                                    blurRadius: 14),
                              ])),
                      error: (_, __) => Text('Devamı sıradaki seviyede',
                          style: TextStyle(
                              color: foreground,
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              shadows: [
                                Shadow(
                                    color: Colors.white.withValues(alpha: .75),
                                    blurRadius: 14),
                              ])),
                      data: (level) => Text(
                        level == null
                            ? 'Yeni seviyeler ufukta'
                            : 'Devamı ${level.code} · ${level.titleTr} seviyesinde',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: foreground,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            shadows: [
                              Shadow(
                                  color: Colors.white.withValues(alpha: .75),
                                  blurRadius: 14),
                            ]),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text('Bu rotanın sonu; yolculuğun değil.',
                        style: TextStyle(
                            color: foreground.withValues(alpha: .78),
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            shadows: [
                              Shadow(
                                  color: Colors.white.withValues(alpha: .65),
                                  blurRadius: 12),
                            ])),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FogBankPainter extends CustomPainter {
  const _FogBankPainter({required this.dark});

  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final fog = dark ? const Color(0xFFB9CAD5) : const Color(0xFFF5FBF7);
    final veil = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          fog.withValues(alpha: .02),
          fog.withValues(alpha: .46),
          fog.withValues(alpha: .9),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, veil);

    final mist = Paint()
      ..color = fog.withValues(alpha: dark ? .5 : .78)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 19);
    final puffs = <(double, double, double, double)>[
      (-.13, .63, .55, .48),
      (.15, .48, .46, .36),
      (.43, .59, .57, .46),
      (.76, .47, .5, .4),
      (1.0, .64, .54, .5),
      (.22, .87, .68, .52),
      (.68, .84, .74, .56),
    ];
    for (final puff in puffs) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(size.width * puff.$1, size.height * puff.$2),
          width: size.width * puff.$3,
          height: size.height * puff.$4,
        ),
        mist,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FogBankPainter oldDelegate) =>
      oldDelegate.dark != dark;
}

class _AdventureBackdropPainter extends CustomPainter {
  const _AdventureBackdropPainter({
    required this.dark,
    required this.scene,
    required this.accent,
  });

  final bool dark;
  final DialogueBackdropScene scene;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final background = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: dark
            ? [
                const Color(0xFF18364A),
                Color.lerp(const Color(0xFF34535A), accent, .16)!,
                const Color(0xFF284238),
              ]
            : [
                const Color(0xFF83D2D5),
                Color.lerp(const Color(0xFFF5D9A6), accent, .12)!,
                const Color(0xFFB8D9AB),
              ],
      ).createShader(rect);
    canvas.drawRect(rect, background);

    final sun = Paint()
      ..color = const Color(0xFFFFE9A8).withValues(alpha: dark ? .32 : .82)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    final sunCenter = scene == DialogueBackdropScene.conversation
        ? Offset(size.width * .12, size.height * .18)
        : Offset(size.width * .82, size.height * .1);
    canvas.drawCircle(
        sunCenter, scene == DialogueBackdropScene.conversation ? 28 : 35, sun);

    void hill(double startY, Color color, double amplitude, double phase) {
      final path = Path()..moveTo(0, size.height * startY);
      path.cubicTo(
        size.width * .2,
        size.height * (startY - amplitude),
        size.width * .31,
        size.height * (startY + amplitude),
        size.width * .52,
        size.height * (startY - amplitude * .25),
      );
      path.cubicTo(
        size.width * .73,
        size.height * (startY - amplitude * .8 + phase),
        size.width * .84,
        size.height * (startY + amplitude),
        size.width,
        size.height * (startY - amplitude * .1),
      );
      path
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      canvas.drawPath(path, Paint()..color = color);
    }

    hill(
        .35, dark ? const Color(0xFF385A54) : const Color(0xFF9EC698), .055, 0);
    hill(.43, dark ? const Color(0xFF2D5148) : const Color(0xFF83B986), .075,
        .025);

    // Tiny skyline silhouettes make the route feel like a place to explore.
    final skyline = Paint()
      ..color = (dark ? const Color(0xFF1D3C3C) : const Color(0xFF61967A))
          .withValues(alpha: dark ? .58 : .46);
    final windowPaint = Paint()
      ..color = const Color(0xFFFFE4A0).withValues(alpha: dark ? .25 : .58);
    final buildings = <(double, double, double)>[
      (.03, .48, .12),
      (.13, .43, .16),
      (.25, .46, .11),
      (.67, .45, .14),
      (.78, .4, .2),
      (.9, .47, .13),
    ];
    for (final building in buildings) {
      final x = size.width * building.$1;
      final top = size.height * building.$2;
      final width = size.width * .085;
      final height = size.height * building.$3;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, top, width, height),
          const Radius.circular(5),
        ),
        skyline,
      );
      for (var row = 0; row < 3; row++) {
        canvas.drawRect(
          Rect.fromLTWH(x + width * .22, top + 10 + row * 13, 4, 5),
          windowPaint,
        );
        canvas.drawRect(
          Rect.fromLTWH(x + width * .65, top + 10 + row * 13, 4, 5),
          windowPaint,
        );
      }
    }

    // A winding road continues behind the stops like a board-game path.
    final road = Path()
      ..moveTo(size.width * .74, size.height * .53)
      ..cubicTo(size.width * .52, size.height * .58, size.width * .35,
          size.height * .65, size.width * .42, size.height * .71)
      ..cubicTo(size.width * .52, size.height * .78, size.width * .75,
          size.height * .78, size.width * .63, size.height * .85)
      ..cubicTo(size.width * .52, size.height * .91, size.width * .28,
          size.height * .92, size.width * .35, size.height * 1.04);
    if (scene != DialogueBackdropScene.conversation) {
      canvas.drawPath(
        road,
        Paint()
          ..color = (scene == DialogueBackdropScene.location
                  ? accent
                  : dark
                      ? const Color(0xFFE3BC74)
                      : const Color(0xFFFFF0C5))
              .withValues(alpha: dark ? .17 : .52)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 34
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawPath(
        road,
        Paint()
          ..color = (dark ? Colors.white : const Color(0xFFC99B5C))
              .withValues(alpha: dark ? .16 : .42)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
    }

    final glow = Paint()
      ..color = accent.withValues(alpha: dark ? .1 : .19)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 24);
    canvas.drawCircle(
      Offset(
          scene == DialogueBackdropScene.conversation
              ? size.width * .88
              : size.width * .08,
          size.height * .72),
      scene == DialogueBackdropScene.conversation ? 105 : 72,
      glow,
    );
  }

  @override
  bool shouldRepaint(covariant _AdventureBackdropPainter oldDelegate) =>
      oldDelegate.dark != dark ||
      oldDelegate.scene != scene ||
      oldDelegate.accent != accent;
}

class _WorldHero extends StatelessWidget {
  const _WorldHero({
    required this.completed,
    required this.total,
    required this.locationCount,
    required this.level,
  });

  final int completed;
  final int total;
  final int locationCount;
  final String level;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final progress = total == 0 ? 0.0 : completed / total;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [Color(0xFF284D43), Color(0xFF20372F)]
              : const [Color(0xFF327960), Color(0xFF214E43)],
        ),
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF22624D).withValues(alpha: .2),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -12,
            top: -16,
            child: Icon(Icons.explore_rounded,
                size: 92, color: Colors.white.withValues(alpha: .055)),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.explore_rounded,
                      size: 15, color: Color(0xFFE8C891)),
                  const SizedBox(width: 7),
                  Text('SEVİYE $level  ·  HİKÂYE ROTASI',
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: .78),
                          fontSize: 9,
                          letterSpacing: 1.1,
                          fontWeight: FontWeight.w900)),
                ],
              ),
              const SizedBox(height: 9),
              Text('$level şehir macerası',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      height: 1.08,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -.5)),
              const SizedBox(height: 6),
              Text(
                  'Sabah şehre indi. $locationCount durak ve $total görev seni bekliyor. Haritadan istediğin hikâyeyi seç, maceraya hemen başla.',
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: .76),
                      fontSize: 12,
                      height: 1.4)),
              const SizedBox(height: 16),
              Row(
                children: [
                  _HeroStat(
                      icon: Icons.place_outlined,
                      label: '$locationCount mekân'),
                  const SizedBox(width: 8),
                  _HeroStat(
                      icon: Icons.forum_outlined, label: '$total senaryo'),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 7,
                        backgroundColor: Colors.white.withValues(alpha: .18),
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          Color(0xFFFFBE68),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text('$completed / $total',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w900)),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: .12)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: const Color(0xFFE8C891), size: 13),
        const SizedBox(width: 5),
        Text(label,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

class _PlaceMapNode extends StatelessWidget {
  const _PlaceMapNode({
    required this.place,
    required this.index,
    required this.completed,
    required this.completedScenes,
    required this.totalScenes,
    required this.onTap,
  });

  final _StoryPlace place;
  final int index;
  final bool completed;
  final int completedScenes;
  final int totalScenes;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final onLeft = index.isEven;
    final status = completed
        ? 'TAMAMLANDI'
        : index == 0
            ? 'BAŞLANGIÇ DURAĞI'
            : 'DURAK ${place.sequenceNo}';
    return SizedBox(
      height: 108,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final sideSpace = (constraints.maxWidth * .22 - 27).clamp(0.0, 80.0);
          return Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: onLeft
                      ? [
                          SizedBox(width: sideSpace),
                          _PlaceBadge(
                            place: place,
                            completed: completed,
                          ),
                          const SizedBox(width: 8),
                          Expanded(child: _placeLabel(context, status)),
                        ]
                      : [
                          Expanded(child: _placeLabel(context, status)),
                          const SizedBox(width: 8),
                          _PlaceBadge(
                            place: place,
                            completed: completed,
                          ),
                          SizedBox(width: sideSpace),
                        ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _placeLabel(BuildContext context, String status) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final baseTint = HSLColor.fromColor(place.color)
        .withSaturation(dark ? .38 : .48)
        .withLightness(dark ? .22 : .9)
        .toColor();
    final lowerTint = HSLColor.fromColor(place.color)
        .withSaturation(dark ? .48 : .55)
        .withLightness(dark ? .29 : .79)
        .toColor();
    final progress = totalScenes == 0
        ? 0.0
        : (completedScenes / totalScenes).clamp(0.0, 1.0).toDouble();
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [baseTint, lowerTint],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: completed
              ? const Color(0xFF72B890).withValues(alpha: .65)
              : place.color.withValues(alpha: dark ? .62 : .42),
        ),
        boxShadow: [
          BoxShadow(
            color: place.color.withValues(alpha: dark ? .18 : .2),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(17),
        child: Stack(
          children: [
            Positioned(
              right: -8,
              top: -14,
              child: Icon(place.icon,
                  size: 76,
                  color: Colors.white.withValues(alpha: dark ? .09 : .3)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Icon(
                        completed
                            ? Icons.check_circle_rounded
                            : Icons.explore_rounded,
                        size: 11,
                        color:
                            completed ? const Color(0xFF4C9C70) : place.color,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(status,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: completed
                                    ? const Color(0xFF4C9C70)
                                    : place.color,
                                fontSize: 8,
                                letterSpacing: .75,
                                fontWeight: FontWeight.w900)),
                      ),
                      Text(place.sequenceNo.toString().padLeft(2, '0'),
                          style: TextStyle(
                              color: context.appOnSurfaceMuted
                                  .withValues(alpha: .8),
                              fontSize: 9,
                              fontWeight: FontWeight.w900)),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(place.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: context.appOnSurface,
                          fontSize: 15,
                          height: 1.05,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -.2)),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Expanded(
                        child: Text(place.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: context.appOnSurfaceVariant,
                                fontSize: 8,
                                fontWeight: FontWeight.w700)),
                      ),
                      const SizedBox(width: 6),
                      Text('$completedScenes / $totalScenes görev',
                          style: TextStyle(
                              color: context.appOnSurfaceVariant,
                              fontSize: 8,
                              fontWeight: FontWeight.w800)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 3,
                      backgroundColor:
                          Colors.white.withValues(alpha: dark ? .1 : .48),
                      valueColor: AlwaysStoppedAnimation<Color>(
                          completed ? const Color(0xFF4C9C70) : place.color),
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
}

class _PlaceBadge extends StatelessWidget {
  const _PlaceBadge({
    required this.place,
    required this.completed,
  });

  final _StoryPlace place;
  final bool completed;

  @override
  Widget build(BuildContext context) {
    final foreground = completed ? const Color(0xFF3C9A69) : place.color;
    return Container(
      width: 50,
      height: 50,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: foreground,
        border: Border.all(
          color: context.appBackground,
          width: 2,
        ),
        boxShadow: [
          BoxShadow(
            color: foreground.withValues(alpha: .28),
            blurRadius: 13,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Icon(
        completed ? Icons.check_rounded : place.icon,
        color: Colors.white,
        size: 21,
      ),
    );
  }
}

class DialoguePlaceScreen extends ConsumerWidget {
  const DialoguePlaceScreen({super.key, required this.placeId});

  final String placeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = ref.watch(dialogueAdventurePathProvider);
    return Scaffold(
      backgroundColor: context.appBackground,
      appBar: AppBar(title: const Text('Diyalog yolculuğu')),
      body: path.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => Center(
          child: FilledButton.tonal(
            onPressed: () => ref.invalidate(dialogueAdventurePathProvider),
            child: const Text('Yeniden dene'),
          ),
        ),
        data: (locations) {
          final places = _storyPlacesFor(locations);
          final matches = places.where((item) => item.id == placeId);
          if (matches.isEmpty) {
            return const Center(child: Text('Mekân bulunamadı.'));
          }
          final place = matches.first;
          return DialogueGameBackdrop(
            scene: DialogueBackdropScene.location,
            accent: place.color,
            child: _PlaceStory(
              place: place,
              places: places,
            ),
          );
        },
      ),
    );
  }
}

class _PlaceStory extends StatelessWidget {
  const _PlaceStory({required this.place, required this.places});

  final _StoryPlace place;
  final List<_StoryPlace> places;

  @override
  Widget build(BuildContext context) {
    final byId = _indexStoryDialogues(places);
    final scenes = place.scenes;
    final completed = scenes
        .where((scene) => byId[scene.dialogueId]?.isCompleted ?? false)
        .length;
    final sceneDone = [
      for (final scene in scenes) byId[scene.dialogueId]?.isCompleted ?? false,
    ];

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
          children: [
            _PlaceHero(
              place: place,
              completed: completed,
              total: scenes.length,
            ),
            const SizedBox(height: 23),
            Text('GÖREV ROTASI',
                style: TextStyle(
                    color: context.appOnSurfaceMuted,
                    fontSize: 10,
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            _ZigZagRoute(
              nodeCount: scenes.length,
              completedEdges: sceneDone.takeWhile((done) => done).length,
              nodeHeight: 126,
              children: List.generate(scenes.length, (index) {
                final scene = scenes[index];
                final dialogue = byId[scene.dialogueId]!;
                return _SceneMapNode(
                  scene: scene,
                  index: index,
                  completed: sceneDone[index],
                  onTap: () => context.push('/dialogues/${dialogue.id}'),
                );
              }),
            ),
            if (scenes.isNotEmpty && completed == scenes.length) ...[
              const SizedBox(height: 12),
              _PlaceCompleteCard(place: place),
            ],
          ],
        ),
      ),
    );
  }
}

class _PlaceHero extends StatelessWidget {
  const _PlaceHero({
    required this.place,
    required this.completed,
    required this.total,
  });

  final _StoryPlace place;
  final int completed;
  final int total;

  @override
  Widget build(BuildContext context) {
    final progress = total == 0 ? 0.0 : completed / total;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            place.color.withValues(alpha: .96),
            Color.lerp(place.color, const Color(0xFF203D35), .55)!,
          ],
        ),
        borderRadius: BorderRadius.circular(23),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(place.icon, color: Colors.white, size: 23),
              const SizedBox(width: 8),
              Text('DURAK ${place.sequenceNo} · $total SENARYO',
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: .82),
                      fontSize: 9,
                      letterSpacing: 1,
                      fontWeight: FontWeight.w900)),
              const Spacer(),
              Text('$completed / $total',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w900)),
            ],
          ),
          const SizedBox(height: 12),
          Text(place.intro,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  height: 1.25,
                  fontWeight: FontWeight.w900)),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: Colors.white.withValues(alpha: .22),
              valueColor: const AlwaysStoppedAnimation<Color>(
                Color(0xFFFFC66D),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SceneMapNode extends StatelessWidget {
  const _SceneMapNode({
    required this.scene,
    required this.index,
    required this.completed,
    required this.onTap,
  });

  final _StoryScene scene;
  final int index;
  final bool completed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final left = index.isEven;
    const nodeColor = Color(0xFFB9824B);
    final label = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: completed
              ? const Color(0xFF4C9C70).withValues(alpha: .38)
              : context.appOutline,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .055),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  color: completed ? const Color(0xFF4C9C70) : nodeColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  completed
                      ? 'TAMAMLANDI'
                      : index == 0
                          ? 'BAŞLANGIÇ GÖREVİ'
                          : 'GÖREV ${scene.sequenceNo}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: completed ? const Color(0xFF4C9C70) : nodeColor,
                    fontSize: 8,
                    letterSpacing: .65,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(scene.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: context.appOnSurface,
                  fontSize: 13,
                  fontWeight: FontWeight.w800)),
          Text(scene.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: context.appOnSurfaceVariant,
                  fontSize: 10,
                  height: 1.35)),
        ],
      ),
    );
    final badge = Container(
      width: 54,
      height: 54,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: nodeColor,
        border: Border.all(color: nodeColor.withValues(alpha: .65), width: 2),
        boxShadow: [
          BoxShadow(
            color: nodeColor.withValues(alpha: .28),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Icon(
        completed ? Icons.check_rounded : scene.icon,
        size: 21,
        color: Colors.white,
      ),
    );
    return SizedBox(
      height: 126,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final sideSpace = (constraints.maxWidth * .22 - 24).clamp(0.0, 80.0);
          return Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(18),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 11),
                child: Row(
                  children: left
                      ? [
                          SizedBox(width: sideSpace),
                          badge,
                          const SizedBox(width: 8),
                          Expanded(child: label),
                        ]
                      : [
                          Expanded(child: label),
                          const SizedBox(width: 8),
                          badge,
                          SizedBox(width: sideSpace),
                        ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ZigZagRoute extends StatelessWidget {
  const _ZigZagRoute({
    required this.nodeCount,
    required this.completedEdges,
    required this.children,
    this.nodeHeight = 108,
  });

  final int nodeCount;
  final int completedEdges;
  final double nodeHeight;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _ZigZagPainter(
        nodeCount: nodeCount,
        nodeHeight: nodeHeight,
        completedEdges: completedEdges,
        completedColor: const Color(0xFF66A982),
        pendingColor: context.appOutline.withValues(alpha: .75),
      ),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: children,
        ),
      ),
    );
  }
}

class _ZigZagPainter extends CustomPainter {
  const _ZigZagPainter({
    required this.nodeCount,
    required this.nodeHeight,
    required this.completedEdges,
    required this.completedColor,
    required this.pendingColor,
  });

  final int nodeCount;
  final double nodeHeight;
  final int completedEdges;
  final Color completedColor;
  final Color pendingColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (nodeCount < 2) return;
    for (var index = 0; index < nodeCount - 1; index++) {
      final start = Offset(size.width * (index.isEven ? .22 : .78),
          nodeHeight * index + nodeHeight / 2);
      final end = Offset(size.width * (index.isEven ? .78 : .22),
          nodeHeight * (index + 1) + nodeHeight / 2);
      final middleY = (start.dy + end.dy) / 2;
      final path = Path()
        ..moveTo(start.dx, start.dy)
        ..cubicTo(start.dx, middleY, end.dx, middleY, end.dx, end.dy);
      final color = index < completedEdges ? completedColor : pendingColor;
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = index < completedEdges ? 4 : 3
          ..strokeCap = StrokeCap.round,
      );
      if (index >= completedEdges) {
        final dots = Paint()..color = pendingColor.withValues(alpha: .7);
        for (var step = 1; step <= 4; step++) {
          final t = step / 5;
          final point = _cubicPoint(start, end, middleY, t);
          canvas.drawCircle(point, 1.5, dots);
        }
      }
    }
  }

  Offset _cubicPoint(Offset start, Offset end, double middleY, double t) {
    final inverse = 1 - t;
    final p1 = Offset(start.dx, middleY);
    final p2 = Offset(end.dx, middleY);
    return Offset(
      inverse * inverse * inverse * start.dx +
          3 * inverse * inverse * t * p1.dx +
          3 * inverse * t * t * p2.dx +
          t * t * t * end.dx,
      inverse * inverse * inverse * start.dy +
          3 * inverse * inverse * t * p1.dy +
          3 * inverse * t * t * p2.dy +
          t * t * t * end.dy,
    );
  }

  @override
  bool shouldRepaint(covariant _ZigZagPainter oldDelegate) =>
      oldDelegate.nodeCount != nodeCount ||
      oldDelegate.nodeHeight != nodeHeight ||
      oldDelegate.completedEdges != completedEdges ||
      oldDelegate.completedColor != completedColor ||
      oldDelegate.pendingColor != pendingColor;
}

class _PlaceCompleteCard extends StatelessWidget {
  const _PlaceCompleteCard({required this.place});

  final _StoryPlace place;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFF4C9C70).withValues(alpha: .12),
        borderRadius: BorderRadius.circular(17),
        border:
            Border.all(color: const Color(0xFF4C9C70).withValues(alpha: .25)),
      ),
      child: Row(
        children: [
          const Icon(Icons.emoji_events_rounded,
              color: Color(0xFFE5A844), size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '${place.title} hikâyesini tamamladın! İstediğin başka bir durağa geçebilirsin.',
              style: TextStyle(
                  color: context.appOnSurface,
                  fontSize: 12,
                  height: 1.35,
                  fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}
