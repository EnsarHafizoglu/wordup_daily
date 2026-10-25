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

class _StoryScene {
  const _StoryScene({
    required this.id,
    required this.dialogueId,
    required this.title,
    required this.description,
    required this.icon,
    required this.sequenceNo,
    required this.unlockAfterScenarioId,
    required this.dialogue,
  });

  final String id;
  final String dialogueId;
  final String title;
  final String description;
  final IconData icon;
  final int sequenceNo;
  final String? unlockAfterScenarioId;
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
    required this.unlockAfterLocationId,
    this.scenes = const [],
  });

  final String id;
  final String title;
  final String subtitle;
  final String intro;
  final IconData icon;
  final Color color;
  final int sequenceNo;
  final String? unlockAfterLocationId;
  final List<_StoryScene> scenes;

  bool get comingSoon => scenes.isEmpty;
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
              unlockAfterLocationId: location.unlockAfterLocationId,
              scenes: [
                for (final scenario in location.scenarios)
                  _StoryScene(
                    id: scenario.id,
                    dialogueId: scenario.dialogue?.id ?? '',
                    title: scenario.titleTr,
                    description: scenario.briefingTr,
                    icon: Icons.chat_bubble_outline_rounded,
                    sequenceNo: scenario.sequenceNo,
                    unlockAfterScenarioId: scenario.unlockAfterScenarioId,
                    dialogue: scenario.dialogue,
                  ),
              ],
            ))
        .toList();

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

class DialogueWorldScreen extends ConsumerWidget {
  const DialogueWorldScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final level = ref.watch(userProfileProvider).valueOrNull?.level ?? 'A1';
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
        data: (locations) => _WorldMap(
          places: _storyPlacesFor(locations),
          level: level,
        ),
      ),
    );
  }
}

class _WorldMap extends StatelessWidget {
  const _WorldMap({required this.places, required this.level});

  final List<_StoryPlace> places;
  final String level;

  @override
  Widget build(BuildContext context) {
    final byId = _indexStoryDialogues(places);
    final playablePlaces = places.where((place) => !place.comingSoon);
    final totalScenes = playablePlaces.fold<int>(
      0,
      (count, place) => count + place.scenes.length,
    );
    final completeScenes = playablePlaces.fold<int>(0, (count, place) {
      return count +
          place.scenes
              .where((scene) => byId[scene.dialogueId]?.isCompleted ?? false)
              .length;
    });
    final completePlaces = <bool>[];
    for (final place in places) {
      final placeComplete = !place.comingSoon &&
          place.scenes.isNotEmpty &&
          place.scenes
              .every((scene) => byId[scene.dialogueId]?.isCompleted ?? false);
      completePlaces.add(placeComplete);
    }
    final completedByLocation = <String, bool>{
      for (var i = 0; i < places.length; i++) places[i].id: completePlaces[i],
    };
    final placeUnlocked = <bool>[];
    for (final place in places) {
      final requiredLocation = place.unlockAfterLocationId ??
          (place.sequenceNo > 1
              ? places
                  .where((item) => item.sequenceNo < place.sequenceNo)
                  .fold<_StoryPlace?>(null,
                      (previous, item) => previous == null || item.sequenceNo > previous.sequenceNo ? item : previous)
                  ?.id
              : null);
      placeUnlocked.add(!place.comingSoon &&
          (requiredLocation == null || completedByLocation[requiredLocation] == true));
    }

    return Center(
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
                Text('DURAKLAR',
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
                    unlocked: placeUnlocked[index],
                    onTap: () {
                      final place = places[index];
                      if (!placeUnlocked[index]) {
                        _showLockedMessage(context, place.comingSoon
                            ? 'Bu durak yakında açılacak.'
                            : 'Önce önceki mekândaki senaryoları tamamla.');
                        return;
                      }
                      context.push('/dialogues/place/${place.id}');
                    },
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text('İlk durağı tamamla; sonraki mekânlar sırayla açılır.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: context.appOnSurfaceMuted,
                    fontSize: 11,
                    height: 1.4)),
          ],
        ),
      ),
    );
  }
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
                  Text('$level  ·  İNGİLİZCE HİKÂYE ROTASI',
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: .78),
                          fontSize: 9,
                          letterSpacing: 1.1,
                          fontWeight: FontWeight.w900)),
                ],
              ),
              const SizedBox(height: 9),
              const Text('Şehirde bir gün',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      height: 1.08,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -.5)),
              const SizedBox(height: 6),
              Text('Günlük hayatta kullanacağın İngilizceyi hikâyelerle keşfet.',
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: .76),
                      fontSize: 12,
                      height: 1.4)),
              const SizedBox(height: 16),
              Row(
                children: [
                  _HeroStat(icon: Icons.place_outlined, label: '$locationCount mekân'),
                  const SizedBox(width: 8),
                  _HeroStat(icon: Icons.forum_outlined, label: '$total senaryo'),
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
                color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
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
    required this.unlocked,
    required this.onTap,
  });

  final _StoryPlace place;
  final int index;
  final bool completed;
  final int completedScenes;
  final int totalScenes;
  final bool unlocked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final onLeft = index.isEven;
    final status = place.comingSoon
        ? 'YAKINDA'
        : completed
            ? 'TAMAMLANDI'
            : unlocked
                ? 'BÖLÜM ${place.sequenceNo}'
                : 'KİLİTLİ';
    final muted = !unlocked && !completed;
    return SizedBox(
      height: 108,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final sideSpace = (constraints.maxWidth * .22 - 27).clamp(0.0, 80.0);
          return Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: onLeft
                      ? [
                          SizedBox(width: sideSpace),
                          _PlaceBadge(
                              place: place,
                              completed: completed,
                              locked: muted),
                          const SizedBox(width: 8),
                          Expanded(child: _placeLabel(context, status, muted)),
                        ]
                      : [
                          Expanded(child: _placeLabel(context, status, muted)),
                          const SizedBox(width: 8),
                          _PlaceBadge(
                              place: place,
                              completed: completed,
                              locked: muted),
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

  Widget _placeLabel(BuildContext context, String status, bool muted) {
    final align = index.isEven ? CrossAxisAlignment.start : CrossAxisAlignment.end;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: muted ? context.appSurface.withValues(alpha: .72) : context.appSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: completed
              ? const Color(0xFF4C9C70).withValues(alpha: .4)
              : context.appOutline,
        ),
        boxShadow: muted
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: .035),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: align,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                completed
                    ? Icons.check_circle_rounded
                    : muted
                        ? Icons.lock_outline_rounded
                        : Icons.radio_button_checked_rounded,
                size: 12,
                color: completed
                    ? const Color(0xFF4C9C70)
                    : muted
                        ? context.appOnSurfaceMuted
                        : place.color,
              ),
              const SizedBox(width: 5),
              Text(status,
                  maxLines: 1,
                  style: TextStyle(
                      color: completed
                          ? const Color(0xFF4C9C70)
                          : muted
                              ? context.appOnSurfaceMuted
                              : place.color,
                      fontSize: 8,
                      letterSpacing: .65,
                      fontWeight: FontWeight.w900)),
            ],
          ),
          const SizedBox(height: 4),
          Text(place.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: muted ? context.appOnSurfaceMuted : context.appOnSurface,
                  fontSize: 15,
                  fontWeight: FontWeight.w900)),
          const SizedBox(height: 2),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(place.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: context.appOnSurfaceVariant,
                        fontSize: 9,
                        fontWeight: FontWeight.w600)),
              ),
              const SizedBox(width: 5),
              Text('$completedScenes/$totalScenes',
                  style: TextStyle(
                      color: context.appOnSurfaceMuted,
                      fontSize: 9,
                      fontWeight: FontWeight.w800)),
            ],
          ),
        ],
      ),
    );
  }
}

class _PlaceBadge extends StatelessWidget {
  const _PlaceBadge({
    required this.place,
    required this.completed,
    required this.locked,
  });

  final _StoryPlace place;
  final bool completed;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final foreground = completed ? const Color(0xFF3C9A69) : place.color;
    return Container(
      width: 58,
      height: 58,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: locked ? context.appSurface : foreground,
        border: Border.all(
          color: locked ? context.appOutline : context.appBackground,
          width: 3,
        ),
        boxShadow: locked
            ? null
            : [
                BoxShadow(
                  color: foreground.withValues(alpha: .22),
                  blurRadius: 16,
                  offset: const Offset(0, 5),
                ),
              ],
      ),
      child: Icon(
        locked
            ? Icons.lock_rounded
            : completed
                ? Icons.check_rounded
                : place.icon,
        color: locked ? context.appOnSurfaceMuted : Colors.white,
        size: 23,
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
          return _PlaceStory(
            place: matches.first,
            places: places,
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
    final requiredLocation = place.unlockAfterLocationId ??
        (place.sequenceNo > 1
            ? places
                .where((item) => item.sequenceNo < place.sequenceNo)
                .fold<_StoryPlace?>(null, (previous, item) =>
                    previous == null || item.sequenceNo > previous.sequenceNo
                        ? item
                        : previous)
                ?.id
            : null);
    final completedByLocation = {
      for (final item in places)
        item.id: item.scenes.isNotEmpty && item.scenes.every((scene) =>
            byId[scene.dialogueId]?.isCompleted ?? false),
    };
    final placeUnlocked = requiredLocation == null ||
        completedByLocation[requiredLocation] == true;
    final sceneDone = [
      for (final scene in scenes)
        byId[scene.dialogueId]?.isCompleted ?? false,
    ];
    final anySceneAvailable = scenes.any((scene) => byId[scene.dialogueId] != null);
    final sceneUnlocked = <bool>[];
    for (var index = 0; index < scenes.length; index++) {
      final scene = scenes[index];
      final dialogue = byId[scene.dialogueId];
      final previousSceneId = scene.sequenceNo > 1
          ? scenes
              .where((item) => item.sequenceNo < scene.sequenceNo)
              .fold<_StoryScene?>(null, (previous, item) =>
                  previous == null || item.sequenceNo > previous.sequenceNo
                      ? item
                      : previous)
              ?.id
          : null;
      final requiredScenarioId =
          scene.unlockAfterScenarioId ?? previousSceneId;
      sceneUnlocked.add(
        placeUnlocked &&
            (requiredScenarioId == null ||
                scenes.any((item) =>
                    item.id == requiredScenarioId &&
                    item.dialogue?.isCompleted == true)) &&
            dialogue != null,
      );
    }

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
              unlocked: placeUnlocked,
            ),
            if (place.comingSoon) ...[
              const SizedBox(height: 18),
              _ComingSoonCard(place: place),
            ] else if (!placeUnlocked) ...[
              const SizedBox(height: 18),
              const _LockedStoryCard(),
            ] else ...[
              const SizedBox(height: 23),
              Text('SENARYOLAR',
                  style: TextStyle(
                      color: context.appOnSurfaceMuted,
                      fontSize: 10,
                      letterSpacing: 1.1,
                      fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              if (!anySceneAvailable)
                const _LockedStoryCard(message: 'Bu mekânın senaryoları yüklenemedi.'),
              if (anySceneAvailable)
                _ZigZagRoute(
                  nodeCount: scenes.length,
                  completedEdges: sceneDone.takeWhile((done) => done).length,
                  nodeHeight: 104,
                  children: List.generate(scenes.length, (index) {
                    final scene = scenes[index];
                    final dialogue = byId[scene.dialogueId];
                    final unlocked = sceneUnlocked[index];
                    return _SceneMapNode(
                      scene: scene,
                      index: index,
                      completed: sceneDone[index],
                      unlocked: unlocked,
                      available: dialogue != null,
                      onTap: () {
                        if (dialogue == null) {
                          _showLockedMessage(
                              context, 'Bu senaryo şu an kullanılamıyor.');
                        } else if (!unlocked) {
                          _showLockedMessage(
                              context, 'Önce bir önceki senaryoyu tamamla.');
                        } else {
                          context.push('/dialogues/${dialogue.id}');
                        }
                      },
                    );
                  }),
                ),
              if (scenes.isNotEmpty && completed == scenes.length) ...[
                const SizedBox(height: 12),
                _PlaceCompleteCard(place: place),
              ],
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
    required this.unlocked,
  });

  final _StoryPlace place;
  final int completed;
  final int total;
  final bool unlocked;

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
              if (!place.comingSoon)
                Text('$completed / $total',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w900)),
              if (!unlocked || place.comingSoon)
                const Icon(Icons.lock_outline_rounded,
                    color: Colors.white70, size: 17),
            ],
          ),
          const SizedBox(height: 12),
          Text(place.intro,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  height: 1.25,
                  fontWeight: FontWeight.w900)),
          if (!place.comingSoon) ...[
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
    required this.unlocked,
    required this.available,
    required this.onTap,
  });

  final _StoryScene scene;
  final int index;
  final bool completed;
  final bool unlocked;
  final bool available;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final left = index.isEven;
    final muted = !unlocked;
    const nodeColor = Color(0xFFB9824B);
    final label = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: muted ? context.appSurface.withValues(alpha: .72) : context.appSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: completed
              ? const Color(0xFF4C9C70).withValues(alpha: .38)
              : context.appOutline,
        ),
        boxShadow: muted
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: .035),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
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
                  completed ? 'TAMAMLANDI' : 'SENARYO ${scene.sequenceNo}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: completed
                        ? const Color(0xFF4C9C70)
                        : nodeColor,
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
                  color: muted ? context.appOnSurfaceMuted : context.appOnSurface,
                  fontSize: 12,
                  fontWeight: FontWeight.w800)),
          Text(scene.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: context.appOnSurfaceVariant,
                  fontSize: 9,
                  height: 1.25)),
        ],
      ),
    );
    final badge = Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: muted ? context.appSurface : nodeColor,
        border: Border.all(
            color: muted ? context.appOutline : nodeColor.withValues(alpha: .65),
            width: 2),
        boxShadow: muted
            ? null
            : [
                BoxShadow(
                  color: nodeColor.withValues(alpha: .2),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Icon(
        !available
            ? Icons.error_outline_rounded
            : muted
                ? Icons.lock_rounded
                : completed
                    ? Icons.check_rounded
                    : scene.icon,
        size: 21,
        color: muted ? context.appOnSurfaceMuted : Colors.white,
      ),
    );
    return SizedBox(
      height: 104,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final sideSpace = (constraints.maxWidth * .22 - 24).clamp(0.0, 80.0);
          return Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(18),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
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

class _ComingSoonCard extends StatelessWidget {
  const _ComingSoonCard({required this.place});

  final _StoryPlace place;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: place.color.withValues(alpha: .25)),
      ),
      child: Row(
        children: [
          Icon(place.icon, color: place.color, size: 28),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Bu hikâye hazırlanıyor',
                    style: TextStyle(
                        color: context.appOnSurface,
                        fontSize: 14,
                        fontWeight: FontWeight.w900)),
                const SizedBox(height: 4),
                Text(place.intro,
                    style: TextStyle(
                        color: context.appOnSurfaceVariant,
                        fontSize: 11,
                        height: 1.4)),
              ],
            ),
          ),
          Icon(Icons.lock_outline_rounded,
              color: context.appOnSurfaceMuted, size: 18),
        ],
      ),
    );
  }
}

class _LockedStoryCard extends StatelessWidget {
  const _LockedStoryCard({this.message = 'Önceki mekânın tüm senaryolarını tamamla.'});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Icon(Icons.lock_outline_rounded,
              color: context.appOnSurfaceMuted, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message,
                style: TextStyle(
                    color: context.appOnSurfaceVariant,
                    fontSize: 12,
                    fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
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
        border: Border.all(color: const Color(0xFF4C9C70).withValues(alpha: .25)),
      ),
      child: Row(
        children: [
          const Icon(Icons.emoji_events_rounded,
              color: Color(0xFFE5A844), size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '${place.title} bölümü tamamlandı! Yeni durak şehir haritasında açıldı.',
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

void _showLockedMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
