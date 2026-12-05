// lib/features/vocabulary/vocabulary_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:go_router/go_router.dart';
import '../../core/utils/english_speech.dart';
import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/premium.dart';
import '../../data/models/dialogue.dart';
import '../../data/models/learning_content_type.dart';
import '../../data/models/vocabulary_word.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Four learning groups with level & favorites filtering.
// ─────────────────────────────────────────────────────────────────────────────

class _LibraryKey {
  const _LibraryKey(this.group, this.typeId);
  final String group;
  final String typeId;

  @override
  bool operator ==(Object other) =>
      other is _LibraryKey && other.group == group && other.typeId == typeId;

  @override
  int get hashCode => Object.hash(group, typeId);
}

final _vocabFilterProvider = StateProvider.autoDispose
    .family<_VocabFilter, _LibraryKey>((ref, key) => _VocabFilter(
          group: const {'daily', 'review', 'learned', 'new'}.contains(key.group)
              ? key.group
              : 'daily',
          contentType: LearningContentTypeX.fromFilterId(key.typeId),
        ));

class _VocabFilter {
  final String group;
  final String search;
  final String? level;
  final bool favoritesOnly;
  final LearningContentType? contentType;

  const _VocabFilter({
    this.group = 'daily',
    this.search = '',
    this.level,
    this.favoritesOnly = false,
    this.contentType,
  });

  _VocabFilter copyWith({
    String? group,
    String? search,
    String? Function()? level,
    bool? favoritesOnly,
    LearningContentType? Function()? contentType,
  }) {
    return _VocabFilter(
      group: group ?? this.group,
      search: search ?? this.search,
      level: level != null ? level() : this.level,
      favoritesOnly: favoritesOnly ?? this.favoritesOnly,
      contentType: contentType != null ? contentType() : this.contentType,
    );
  }
}

class _LibraryData {
  const _LibraryData({required this.words, required this.dialogues});
  final List<VocabularyWord> words;
  final List<Dialogue> dialogues;
}

final _libraryProvider = FutureProvider.autoDispose
    .family<_LibraryData, _LibraryKey>((ref, key) async {
  ref.cacheFor(const Duration(minutes: 5));
  ref.watch(todayStudyWordsRevisionProvider);
  final filter = ref.watch(_vocabFilterProvider(key));
  final profileLevel = ref.watch(userProfileProvider).valueOrNull?.level;
  final maxLevel = filter.level ?? profileLevel;
  final isArchive = filter.group == 'learned';
  // “Öğrendiklerin” is the vocabulary archive; other learning content types
  // (dialogues and idioms) have their own sections.
  final contentType = isArchive
      ? LearningContentType.vocabulary
      : filter.contentType ?? LearningContentType.vocabulary;
  final showDialogues = contentType == LearningContentType.dialogue;
  final dialogues = showDialogues
      ? await ref.watch(dialogueRepositoryProvider).getDialogues(
            search: filter.search,
            maxLevel: maxLevel,
            favoritesOnly: filter.favoritesOnly,
          )
      : const <Dialogue>[];
  if (contentType == LearningContentType.dialogue) {
    final visibleDialogues = isArchive
        ? dialogues.where((dialogue) => dialogue.isCompleted).toList()
        : dialogues;
    return _LibraryData(words: const [], dialogues: visibleDialogues);
  }
  final repo = ref.watch(vocabularyRepositoryProvider);
  // Today's words and reviews come from the learner's own path stops only.
  final pathScoped = filter.group == 'daily' || filter.group == 'review';
  final pathWordIds =
      pathScoped ? await ref.watch(reachedPathWordIdsProvider.future) : null;
  var words = await repo.getWordsForGroup(
    filter.group,
    search: filter.search,
    contentType: contentType,
    maxLevel: pathWordIds == null ? maxLevel : null,
    pathWordIds: pathWordIds,
  );
  if (filter.level != null) {
    words = words.where((w) => w.level == filter.level).toList();
  }
  if (filter.favoritesOnly) {
    words = words.where((w) => w.isFavorite).toList();
  }
  return _LibraryData(words: words, dialogues: const []);
});

// ─────────────────────────────────────────────────────────────────────────────
// TTS singleton
// ─────────────────────────────────────────────────────────────────────────────

final _ttsProvider = Provider<FlutterTts>((ref) {
  final tts = FlutterTts();
  tts.setLanguage('en-US');
  tts.setSpeechRate(0.5);
  tts.setVolume(1.0);
  ref.onDispose(tts.stop);
  return tts;
});

// ─────────────────────────────────────────────────────────────────────────────
// CEFR Meta
// ─────────────────────────────────────────────────────────────────────────────

const _cefrMeta = {
  'A1': (color: AppTheme.levelA1, label: 'Başlangıç', emoji: '🌱'),
  'A2': (color: AppTheme.levelA2, label: 'Temel', emoji: '🌿'),
  'B1': (color: AppTheme.levelB1, label: 'Orta', emoji: '🌳'),
  'B2': (color: AppTheme.levelB2, label: 'Orta-Üstü', emoji: '🦅'),
  'C1': (color: AppTheme.levelC1, label: 'İleri', emoji: '🚀'),
  'C2': (color: AppTheme.levelC2, label: 'Uzman', emoji: '👑'),
};

List<String> _levelsUpTo(String? level) {
  const levels = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'];
  final end = level == null ? -1 : levels.indexOf(level);
  return end < 0 ? levels : levels.sublist(0, end + 1);
}

Color _levelColor(String level) => _cefrMeta[level]?.color ?? AppTheme.primary;

// ─────────────────────────────────────────────────────────────────────────────
// Main Screen
// ─────────────────────────────────────────────────────────────────────────────

class VocabularyScreen extends ConsumerStatefulWidget {
  const VocabularyScreen({
    super.key,
    this.initialGroup = 'daily',
    this.initialContentType,
  });

  final String initialGroup;
  final LearningContentType? initialContentType;

  @override
  ConsumerState<VocabularyScreen> createState() => _VocabularyScreenState();
}

class _VocabularyScreenState extends ConsumerState<VocabularyScreen> {
  final _searchController = TextEditingController();
  late final _LibraryKey _key = _LibraryKey(
    widget.initialGroup,
    widget.initialContentType?.id ?? 'all',
  );

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _toggleFavorite(VocabularyWord word) async {
    try {
      await ref
          .read(vocabularyRepositoryProvider)
          .setFavorite(word.id, !word.isFavorite);
      ref.invalidate(_libraryProvider(_key));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('Favori kaydedilemedi. İnternet bağlantını kontrol et.'),
        ),
      );
    }
  }

  void _showDetails(VocabularyWord word) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _WordDetailSheet(
        word: word,
        onToggleFavorite: () {
          Navigator.pop(ctx);
          _toggleFavorite(word);
        },
      ),
    );
  }

  Future<void> _showFilters(_VocabFilter current) async {
    var level = current.level;
    var favoritesOnly = current.favoritesOnly;
    final result =
        await showModalBottomSheet<({String? level, bool favoritesOnly})>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => Container(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 22),
          decoration: BoxDecoration(
            color: context.appSurface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                  child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                          color: context.appOutline,
                          borderRadius: BorderRadius.circular(4)))),
              const SizedBox(height: 18),
              Text('Kelimeleri filtrele',
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 16),
              Text('Seviye',
                  style: TextStyle(
                      color: context.appOnSurfaceVariant,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    null,
                    // Only the learner's level and below: a B2 learner is
                    // not offered C1 or C2 words.
                    ..._levelsUpTo(
                        ref.read(userProfileProvider).valueOrNull?.level)
                  ].map((item) {
                    final selected = level == item;
                    return ChoiceChip(
                      label: Text(item ?? 'Tümü'),
                      selected: selected,
                      onSelected: (_) =>
                          setSheetState(() => level = selected ? null : item),
                    );
                  }).toList()),
              const SizedBox(height: 8),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Yalnızca favoriler'),
                value: favoritesOnly,
                onChanged: (value) =>
                    setSheetState(() => favoritesOnly = value),
              ),
              const SizedBox(height: 8),
              SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(sheetContext,
                        (level: level, favoritesOnly: favoritesOnly)),
                    child: const Text('Sonuçları göster'),
                  )),
            ],
          ),
        ),
      ),
    );
    if (result == null || !mounted) return;
    ref.read(_vocabFilterProvider(_key).notifier).update(
          (state) => state.copyWith(
              level: () => result.level, favoritesOnly: result.favoritesOnly),
        );
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(_vocabFilterProvider(_key));
    final libraryAsync = ref.watch(_libraryProvider(_key));
    final counts = ref.watch(wordGroupCountsProvider).valueOrNull ?? const {};
    final data = libraryAsync.valueOrNull;
    final itemCount = (data?.words.length ?? 0) + (data?.dialogues.length ?? 0);
    return Scaffold(
      backgroundColor: context.appBackground,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 8, bottom: 14),
                    child: Text('Kelimeler',
                        style: Theme.of(context)
                            .textTheme
                            .headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w900)),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          onChanged: (value) => ref
                              .read(_vocabFilterProvider(_key).notifier)
                              .update((state) => state.copyWith(search: value)),
                          textInputAction: TextInputAction.search,
                          decoration: InputDecoration(
                            prefixIcon:
                                const Icon(Icons.search_rounded, size: 19),
                            hintText: 'İngilizce veya Türkçe ara',
                            suffixIcon: filter.search.isEmpty
                                ? null
                                : IconButton(
                                    icon: const Icon(Icons.close_rounded,
                                        size: 18),
                                    onPressed: () {
                                      _searchController.clear();
                                      ref
                                          .read(_vocabFilterProvider(_key)
                                              .notifier)
                                          .update((state) =>
                                              state.copyWith(search: ''));
                                    },
                                  ),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _FilterButton(
                        active: filter.level != null || filter.favoritesOnly,
                        onPressed: () => _showFilters(filter),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _GroupTabs(
                    group: filter.group,
                    dailyCount: counts['daily'] ?? 0,
                    reviewCount: counts['review'] ?? 0,
                    onSelected: _selectGroup,
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(0, 14, 0, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text('$itemCount ÖĞE',
                              style: TextStyle(
                                  color: context.appOnSurfaceMuted,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: .7)),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: libraryAsync.when(
                      loading: () => const SkeletonList(itemCount: 7),
                      error: (_, __) => _ErrorState(onRetry: () {
                        ref.invalidate(_libraryProvider(_key));
                      }),
                      data: (data) {
                        if (data.words.isEmpty && data.dialogues.isEmpty) {
                          return _EmptyState(filter: filter);
                        }
                        return _LibraryList(
                          words: data.words,
                          dialogues: data.dialogues,
                          onTapWord: _showDetails,
                          onSpeakWord: (word) =>
                              speakEnglish(ref.read(_ttsProvider), word.word),
                          onTapDialogue: (dialogue) =>
                              context.push('/dialogues/${dialogue.id}'),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  GoldButton(
                    brand: true,
                    height: 50,
                    label: 'Bu listeyi çalış',
                    icon: Icons.arrow_forward_rounded,
                    onPressed: itemCount == 0 || data == null
                          ? null
                          : () {
                              if (data.words.isNotEmpty) {
                                context.push(
                                    '/learn?wordId=${Uri.encodeComponent(data.words.first.id)}');
                              } else if (data.dialogues.isNotEmpty) {
                                context.push(
                                    '/dialogues/${Uri.encodeComponent(data.dialogues.first.id)}');
                              }
                            },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _selectGroup(String group) {
    ref
        .read(_vocabFilterProvider(_key).notifier)
        .update((state) => state.copyWith(group: group));
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Learning group filter
// ─────────────────────────────────────────────────────────────────────────────

/// Her listenin kendi rengi: bugün yeşil, tekrar mercan, öğrendiklerin lacivert.
Color _groupTone(BuildContext context, String group) => switch (group) {
      'daily' => AppTheme.brandAccent(context.isDarkMode),
      'review' => AppTheme.coralTone(context.isDarkMode),
      _ => AppTheme.dialogue(context.isDarkMode),
    };

class _GroupTabs extends StatelessWidget {
  final String group;
  final int dailyCount;
  final int reviewCount;
  final ValueChanged<String> onSelected;

  const _GroupTabs({
    required this.group,
    required this.dailyCount,
    required this.reviewCount,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final selectedGroup = group == 'daily'
        ? 'daily'
        : group == 'review'
            ? 'review'
            : 'all';
    return Container(
      height: 40,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        children: [
          _GroupTab(
              label: 'Bugün · $dailyCount',
              value: 'daily',
              selected: selectedGroup == 'daily',
              onSelected: onSelected),
          _GroupTab(
              label: 'Tekrar · $reviewCount',
              value: 'review',
              selected: selectedGroup == 'review',
              onSelected: onSelected),
          _GroupTab(
              label: 'Öğrendiklerin',
              value: 'learned',
              selected: group == 'learned',
              onSelected: onSelected),
        ],
      ),
    );
  }
}

class _GroupTab extends StatelessWidget {
  final String label;
  final String value;
  final bool selected;
  final ValueChanged<String> onSelected;

  const _GroupTab(
      {required this.label,
      required this.value,
      required this.selected,
      required this.onSelected});

  @override
  Widget build(BuildContext context) {
    final tone = _groupTone(context, value);
    final onTone = context.isDarkMode ? AppTheme.bgDark : Colors.white;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onSelected(value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? tone : AppTheme.toneTint(tone, context.isDarkMode),
            borderRadius: BorderRadius.circular(12),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: tone.withValues(alpha: .28),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          margin: const EdgeInsets.symmetric(horizontal: 2),
          child: Text(
            label,
            maxLines: 1,
            style: TextStyle(
              color: selected ? onTone : tone,
              fontSize: 11,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterButton extends StatelessWidget {
  final bool active;
  final VoidCallback onPressed;

  const _FilterButton({required this.active, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 48,
      height: 48,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Material(
            color: active
                ? scheme.primary.withValues(alpha: .12)
                : context.appSurface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
              side: BorderSide(
                  color: active ? scheme.primary : context.appOutline),
            ),
            child: InkWell(
              onTap: onPressed,
              borderRadius: BorderRadius.circular(15),
              child: Center(
                child: Icon(Icons.tune_rounded,
                    size: 20,
                    color:
                        active ? scheme.primary : context.appOnSurfaceVariant),
              ),
            ),
          ),
          if (active)
            Positioned(
              right: 1,
              top: 1,
              child: Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                    color: scheme.primary,
                    shape: BoxShape.circle,
                    border: Border.all(color: context.appSurface, width: 1.5)),
              ),
            ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Word List
// ─────────────────────────────────────────────────────────────────────────────

class _LibraryList extends StatelessWidget {
  final List<VocabularyWord> words;
  final List<Dialogue> dialogues;
  final ValueChanged<VocabularyWord> onTapWord;
  final ValueChanged<VocabularyWord> onSpeakWord;
  final ValueChanged<Dialogue> onTapDialogue;

  const _LibraryList({
    required this.words,
    required this.dialogues,
    required this.onTapWord,
    required this.onSpeakWord,
    required this.onTapDialogue,
  });

  @override
  Widget build(BuildContext context) {
    final itemCount = dialogues.length + words.length;
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(0, 2, 0, 10),
      itemCount: itemCount,
      separatorBuilder: (context, __) => const SizedBox(height: 6),
      itemBuilder: (context, i) {
        if (i < dialogues.length) {
          final dialogue = dialogues[i];
          return _DialogueCard(
            dialogue: dialogue,
            onTap: () => onTapDialogue(dialogue),
          );
        }
        final word = words[i - dialogues.length];
        return _WordCard(
          word: word,
          onTap: () => onTapWord(word),
          onSpeak: () => onSpeakWord(word),
        );
      },
    );
  }
}

class _DialogueCard extends StatelessWidget {
  const _DialogueCard({required this.dialogue, required this.onTap});

  final Dialogue dialogue;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.appSurface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(dialogue.titleEn,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            color: context.appOnSurface)),
                    const SizedBox(height: 2),
                    Text(dialogue.titleTr,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: context.appOnSurfaceVariant, fontSize: 12)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _LibraryTypeBadge(label: 'Diyalog · ${dialogue.level}'),
              const SizedBox(width: 2),
              Icon(Icons.chevron_right_rounded,
                  color: context.appOnSurfaceMuted, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class _LibraryTypeBadge extends StatelessWidget {
  const _LibraryTypeBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        decoration: BoxDecoration(
          color: context.appBackground,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(label,
            maxLines: 1,
            style: TextStyle(
                color: context.appOnSurfaceVariant,
                fontSize: 10,
                fontWeight: FontWeight.w700)),
      );
}

// ─────────────────────────────────────────────────────────────────────────────
// Word Card
// ─────────────────────────────────────────────────────────────────────────────

class _WordCard extends StatelessWidget {
  final VocabularyWord word;
  final VoidCallback onTap;
  final VoidCallback onSpeak;

  const _WordCard({
    required this.word,
    required this.onTap,
    required this.onSpeak,
  });

  @override
  Widget build(BuildContext context) {
    final typeLabel = switch (word.contentType) {
      LearningContentType.phrasalVerb => 'Phrasal verb',
      LearningContentType.collocation => '',
      LearningContentType.vocabulary => 'Kelime',
      LearningContentType.idiom => 'Deyim',
      LearningContentType.dialogue => 'Diyalog',
    };
    final color = _levelColor(word.level);
    final meta = _cefrMeta[word.level];
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          decoration: BoxDecoration(
            color: context.appSurface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: color.withValues(alpha: .18)),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: .06),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Stack(
              children: [
                Positioned(
                  right: -24,
                  top: -38,
                  child: Container(
                    width: 92,
                    height: 92,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: color.withValues(alpha: .055),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Container(width: 5, color: color),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(13, 9, 11, 9),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: .12),
                          borderRadius: BorderRadius.circular(13),
                          border:
                              Border.all(color: color.withValues(alpha: .2)),
                        ),
                        child: Icon(
                          word.contentType == LearningContentType.vocabulary
                              ? Icons.auto_awesome_rounded
                              : Icons.extension_rounded,
                          color: color,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              word.word,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.appOnSurface,
                                fontSize: 15,
                                height: 1.15,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -.3,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              word.meaningTr,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.appOnSurfaceVariant,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                _WordMetaPill(
                                  label: '${word.level} · ${meta?.label ?? ''}',
                                  color: color,
                                ),
                                if (typeLabel.isNotEmpty) ...[
                                  const SizedBox(width: 6),
                                  _WordMetaPill(
                                    label: typeLabel,
                                    color: AppTheme.accent,
                                    muted: true,
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Semantics(
                        button: true,
                        label: '${word.word} sesli dinle',
                        child: Material(
                          color: color.withValues(alpha: .12),
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: onSpeak,
                            child: SizedBox(
                              width: 36,
                              height: 36,
                              child: Icon(
                                Icons.volume_up_rounded,
                                color: color,
                                size: 19,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.chevron_right_rounded,
                          color: color.withValues(alpha: .65), size: 19),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WordMetaPill extends StatelessWidget {
  const _WordMetaPill({
    required this.label,
    required this.color,
    this.muted = false,
  });

  final String label;
  final Color color;
  final bool muted;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: muted ? .09 : .12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: color,
            fontSize: 8,
            fontWeight: FontWeight.w800,
            letterSpacing: .1,
          ),
        ),
      );
}

// ─────────────────────────────────────────────────────────────────────────────
// Word Detail Bottom Sheet
// ─────────────────────────────────────────────────────────────────────────────

class _WordDetailSheet extends ConsumerWidget {
  final VocabularyWord word;
  final VoidCallback onToggleFavorite;

  const _WordDetailSheet({
    required this.word,
    required this.onToggleFavorite,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tts = ref.watch(_ttsProvider);
    final color = _levelColor(word.level);
    final meta = _cefrMeta[word.level];

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Container(
            margin: const EdgeInsets.only(top: 10),
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: context.appOutline,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          // Seviye banner
          Container(
            margin: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: color.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                Text(meta?.emoji ?? '', style: TextStyle(fontSize: 18)),
                const SizedBox(width: 8),
                Text(
                  '${word.level} · ${meta?.label ?? ''}',
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const Spacer(),
                Text(
                  word.categoryName,
                  style: TextStyle(
                    color: context.appOnSurfaceMuted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Kelime + TTS + Favori
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              word.word,
                              style: TextStyle(
                                fontSize: 32,
                                fontWeight: FontWeight.w800,
                                color: context.appOnSurface,
                              ),
                            ),
                            if (word.pronunciation?.isNotEmpty ?? false)
                              Text(
                                word.pronunciation!,
                                style: TextStyle(
                                  color: context.appOnSurfaceMuted,
                                  fontSize: 14,
                                ),
                              ),
                          ],
                        ),
                      ),
                      // TTS butonu
                      IconButton.filled(
                        onPressed: () => speakEnglish(tts, word.word),
                        style: IconButton.styleFrom(
                          backgroundColor: color.withValues(alpha: 0.15),
                          foregroundColor: color,
                        ),
                        icon: Icon(Icons.volume_up_rounded),
                        tooltip: 'Sesi dinle',
                      ),
                      const SizedBox(width: 6),
                      // Favori butonu
                      IconButton.filled(
                        onPressed: onToggleFavorite,
                        style: IconButton.styleFrom(
                          backgroundColor: word.isFavorite
                              ? Theme.of(context).colorScheme.primaryContainer
                              : context.appSurfaceVariant,
                          foregroundColor: word.isFavorite
                              ? Theme.of(context).colorScheme.primary
                              : context.appOnSurfaceMuted,
                        ),
                        icon: Icon(
                          word.isFavorite
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                        ),
                        tooltip: word.isFavorite
                            ? 'Favorilerden çıkar'
                            : 'Favorilere ekle',
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Türkçe anlam
                  Text(
                    word.meaningTr,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: context.appOnSurface,
                    ),
                  ),
                  // Konuşma türü
                  const SizedBox(height: 4),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: context.appSurfaceVariant,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      word.partOfSpeech,
                      style: TextStyle(
                        fontSize: 12,
                        color: context.appOnSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  // Örnek cümle
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: context.appSurfaceVariant,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: context.appOutline),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.format_quote_rounded,
                                size: 16, color: color),
                            const SizedBox(width: 6),
                            Text(
                              'Örnek Cümle',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: color,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const Spacer(),
                            GestureDetector(
                              onTap: () => speakEnglish(tts, word.exampleEn),
                              child: Icon(Icons.volume_up_rounded,
                                  size: 16, color: context.appOnSurfaceMuted),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          word.exampleEn,
                          style: TextStyle(
                            fontSize: 14,
                            color: context.appOnSurface,
                            fontStyle: FontStyle.italic,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          word.exampleTr,
                          style: TextStyle(
                            fontSize: 13,
                            color: context.appOnSurfaceVariant,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (word.synonyms.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text('Eş anlamlılar',
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: context.appOnSurface)),
                    const SizedBox(height: 6),
                    Text(word.synonyms.join(', '),
                        style: TextStyle(color: context.appOnSurfaceVariant)),
                  ],
                  if (word.senses.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text('Anlamlar',
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: context.appOnSurface)),
                    ...word.senses.map(
                      (sense) => Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          [
                            sense.meaningTr,
                            if (sense.exampleEn != null) sense.exampleEn,
                            if (sense.note != null) sense.note,
                          ].join('\n'),
                          style: TextStyle(
                            color: context.appOnSurfaceVariant,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (word.usageNote != null) ...[
                    const SizedBox(height: 14),
                    Text(word.usageNote!,
                        style: TextStyle(
                            color: context.appOnSurfaceVariant, height: 1.4)),
                  ],
                  if (word.grammarNote != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      word.grammarNote!,
                      style: TextStyle(
                        color: context.appOnSurfaceMuted,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        context.push('/learn?wordId=${word.id}');
                      },
                      icon: Icon(Icons.school_rounded, size: 18),
                      label: Text('Bu içeriği çalış'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                            Theme.of(context).brightness == Brightness.dark
                                ? Theme.of(context).colorScheme.primary
                                : color,
                        foregroundColor:
                            Theme.of(context).colorScheme.onPrimary,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        elevation: 0,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Empty & Error States
// ─────────────────────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  final _VocabFilter filter;

  const _EmptyState({required this.filter});

  @override
  Widget build(BuildContext context) {
    String message;
    String emoji;
    String? hint;
    if (filter.search.isNotEmpty) {
      message = '"${filter.search}" için sonuç bulunamadı.';
      emoji = '🔍';
    } else {
      final label = switch (filter.group) {
        'daily' => 'Bugün çalıştığın kelime',
        'review' => 'Tekrar bekleyen kelime',
        'learned' || 'all' => 'Öğrendiğin kelime',
        'new' => 'Yeni kelime',
        _ => 'Kelime',
      };
      message = '$label bulunmuyor.';
      hint = switch (filter.group) {
        'daily' =>
          'Öğren sekmesinden çalışmaya başladığında kelimeler burada görünür.',
        'review' => 'Harika, şu an tekrar zamanı gelen kelime yok.',
        'learned' ||
        'all' =>
          'Kelimeleri "Bildim" diye işaretledikçe bu liste dolar.',
        _ => null,
      };
      emoji = '📭';
    }

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 92,
            height: 92,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppTheme.toneTint(
                  _groupTone(context, filter.group), context.isDarkMode),
              border: Border.all(
                  color: _groupTone(context, filter.group)
                      .withValues(alpha: .25)),
            ),
            child: Text(emoji, style: const TextStyle(fontSize: 42)),
          ),
          const SizedBox(height: 14),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
                color: context.appOnSurfaceVariant, fontSize: 15, height: 1.5),
          ),
          if (hint != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(32, 6, 32, 0),
              child: Text(
                hint,
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: context.appOnSurfaceMuted,
                    fontSize: 13,
                    height: 1.4),
              ),
            ),
        ],
      ).animate().fadeIn(duration: 400.ms).scale(begin: const Offset(0.9, 0.9)),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final VoidCallback onRetry;

  const _ErrorState({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('⚠️', style: TextStyle(fontSize: 40)),
          const SizedBox(height: 12),
          Text(
            'Kelimeler yüklenemedi.',
            style: TextStyle(color: context.appOnSurfaceVariant),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: Icon(Icons.refresh_rounded),
            label: Text('Yeniden Dene'),
          ),
        ],
      ),
    );
  }
}
