// lib/features/vocabulary/vocabulary_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:go_router/go_router.dart';
import '../../core/utils/english_speech.dart';
import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/vocabulary_word.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Four learning groups with level & favorites filtering.
// ─────────────────────────────────────────────────────────────────────────────

final _vocabFilterProvider = StateProvider.autoDispose
    .family<_VocabFilter, String>((ref, initialGroup) => _VocabFilter(
          group:
              const {'daily', 'review', 'learned', 'new'}.contains(initialGroup)
                  ? initialGroup
                  : 'daily',
        ));

class _VocabFilter {
  final String group;
  final String search;
  final String? level;
  final bool favoritesOnly;

  const _VocabFilter({
    this.group = 'daily',
    this.search = '',
    this.level,
    this.favoritesOnly = false,
  });

  _VocabFilter copyWith({
    String? group,
    String? search,
    String? Function()? level,
    bool? favoritesOnly,
  }) {
    return _VocabFilter(
      group: group ?? this.group,
      search: search ?? this.search,
      level: level != null ? level() : this.level,
      favoritesOnly: favoritesOnly ?? this.favoritesOnly,
    );
  }
}

final _wordListProvider = FutureProvider.autoDispose
    .family<List<VocabularyWord>, String>((ref, initialGroup) async {
  final filter = ref.watch(_vocabFilterProvider(initialGroup));
  final repo = ref.watch(vocabularyRepositoryProvider);
  var words = await repo.getWordsForGroup(filter.group, search: filter.search);
  if (filter.level != null) {
    words = words.where((w) => w.level == filter.level).toList();
  }
  if (filter.favoritesOnly) {
    words = words.where((w) => w.isFavorite).toList();
  }
  return words;
});

// ─────────────────────────────────────────────────────────────────────────────
// TTS singleton
// ─────────────────────────────────────────────────────────────────────────────

final _ttsProvider = Provider<FlutterTts>((ref) {
  final tts = FlutterTts();
  tts.setLanguage('en-US');
  tts.setSpeechRate(0.45);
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

Color _levelColor(String level) => _cefrMeta[level]?.color ?? AppTheme.primary;

// ─────────────────────────────────────────────────────────────────────────────
// Main Screen
// ─────────────────────────────────────────────────────────────────────────────

class VocabularyScreen extends ConsumerStatefulWidget {
  const VocabularyScreen({super.key, this.initialGroup = 'daily'});

  final String initialGroup;

  @override
  ConsumerState<VocabularyScreen> createState() => _VocabularyScreenState();
}

class _VocabularyScreenState extends ConsumerState<VocabularyScreen> {
  final _searchController = TextEditingController();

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
      ref.invalidate(_wordListProvider(widget.initialGroup));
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
                    ...['A1', 'A2', 'B1', 'B2', 'C1', 'C2']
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
    ref.read(_vocabFilterProvider(widget.initialGroup).notifier).update(
          (state) => state.copyWith(
              level: () => result.level, favoritesOnly: result.favoritesOnly),
        );
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(_vocabFilterProvider(widget.initialGroup));
    final wordsAsync = ref.watch(_wordListProvider(widget.initialGroup));
    return Scaffold(
      backgroundColor: context.appBackground,
      appBar: AppBar(title: const Text('Kelime hazinem')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
                child: TextField(
                  controller: _searchController,
                  onChanged: (value) => ref
                      .read(_vocabFilterProvider(widget.initialGroup).notifier)
                      .update((state) => state.copyWith(search: value)),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    prefixIcon: Icon(Icons.search_rounded, size: 20),
                    hintText: 'Kelime veya anlam ara',
                    suffixIcon: filter.search.isEmpty
                        ? null
                        : IconButton(
                            icon: Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              ref
                                  .read(
                                      _vocabFilterProvider(widget.initialGroup)
                                          .notifier)
                                  .update(
                                    (state) => state.copyWith(search: ''),
                                  );
                            },
                          ),
                    isDense: true,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(children: [
                  Expanded(
                    child: _GroupTabs(
                      group: filter.group,
                      onSelected: _selectGroup,
                    ),
                  ),
                  const SizedBox(width: 10),
                  _FilterButton(
                    active: filter.level != null || filter.favoritesOnly,
                    onPressed: () => _showFilters(filter),
                  ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Row(children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .primary
                          .withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      filter.group == 'daily'
                          ? Icons.today_rounded
                          : filter.group == 'review'
                              ? Icons.replay_rounded
                              : Icons.check_circle_outline_rounded,
                      size: 19,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                      child: Text(
                    filter.group == 'daily'
                        ? 'Bugün gördüklerin'
                        : filter.group == 'review'
                            ? 'Tekrar zamanı gelen kelimeler'
                            : 'Öğrendiğin kelimeler',
                    style: TextStyle(
                      color: context.appOnSurface,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  )),
                  if (wordsAsync.valueOrNull case final words?)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: context.appSurface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: context.appOutline),
                      ),
                      child: Text(
                        '${words.length}',
                        style: TextStyle(
                          color: context.appOnSurfaceVariant,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ]),
              ),
              Expanded(
                child: wordsAsync.when(
                  loading: () => Center(
                      child: CircularProgressIndicator(
                          color: Theme.of(context).colorScheme.primary)),
                  error: (_, __) => _ErrorState(onRetry: () {
                    ref.invalidate(_wordListProvider(widget.initialGroup));
                  }),
                  data: (words) {
                    if (words.isEmpty) return _EmptyState(filter: filter);
                    return _WordList(
                      words: words,
                      onTap: _showDetails,
                      onToggleFavorite: _toggleFavorite,
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _selectGroup(String group) {
    ref
        .read(_vocabFilterProvider(widget.initialGroup).notifier)
        .update((state) => state.copyWith(group: group));
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Learning group filter
// ─────────────────────────────────────────────────────────────────────────────

class _GroupTabs extends StatelessWidget {
  final String group;
  final ValueChanged<String> onSelected;

  const _GroupTabs({
    required this.group,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final selectedGroup = group == 'daily'
        ? 'daily'
        : group == 'review'
            ? 'review'
            : 'all';
    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.appOutline),
      ),
      child: Row(
        children: [
          _GroupTab(
              label: 'Bugün',
              value: 'daily',
              selected: selectedGroup == 'daily',
              onSelected: onSelected),
          _GroupTab(
              label: 'Tekrar',
              value: 'review',
              selected: selectedGroup == 'review',
              onSelected: onSelected),
          _GroupTab(
              label: 'Öğrendiklerin',
              value: 'all',
              selected: selectedGroup == 'all',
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
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onSelected(value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? scheme.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label,
            maxLines: 1,
            style: TextStyle(
              color: selected ? scheme.onPrimary : context.appOnSurfaceVariant,
              fontSize: 13,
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

class _WordList extends ConsumerWidget {
  final List<VocabularyWord> words;
  final ValueChanged<VocabularyWord> onTap;
  final ValueChanged<VocabularyWord> onToggleFavorite;

  const _WordList({
    super.key,
    required this.words,
    required this.onTap,
    required this.onToggleFavorite,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tts = ref.watch(_ttsProvider);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 18),
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.appOutline),
      ),
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        itemCount: words.length,
        separatorBuilder: (context, __) => Divider(
          height: 1,
          indent: 48,
          color: context.appOutline,
        ),
        itemBuilder: (context, i) {
          final word = words[i];
          return _WordCard(
            word: word,
            onTap: () => onTap(word),
            onToggleFavorite: () => onToggleFavorite(word),
            onSpeak: () => speakEnglish(tts, word.word),
          );
        },
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Word Card
// ─────────────────────────────────────────────────────────────────────────────

class _WordCard extends StatelessWidget {
  final VocabularyWord word;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;
  final VoidCallback onSpeak;

  const _WordCard({
    required this.word,
    required this.onTap,
    required this.onToggleFavorite,
    required this.onSpeak,
  });

  @override
  Widget build(BuildContext context) {
    final color = _levelColor(word.level);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(word.level,
                    style: TextStyle(
                        color: color,
                        fontSize: 11,
                        fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(word.word,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            color: context.appOnSurface)),
                    if (word.pronunciation?.isNotEmpty ?? false)
                      Text(word.pronunciation!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: context.appOnSurfaceMuted,
                              fontSize: 10.5,
                              fontStyle: FontStyle.italic)),
                    const SizedBox(height: 3),
                    Text(word.meaningTr,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: context.appOnSurfaceVariant, fontSize: 13)),
                  ],
                ),
              ),
              IconButton(
                constraints:
                    const BoxConstraints.tightFor(width: 38, height: 38),
                padding: EdgeInsets.zero,
                icon: const Icon(Icons.volume_up_rounded, size: 19),
                color: context.appOnSurfaceVariant,
                tooltip: 'Telaffuzu dinle',
                onPressed: onSpeak,
              ),
              IconButton(
                constraints:
                    const BoxConstraints.tightFor(width: 38, height: 38),
                padding: EdgeInsets.zero,
                icon: Icon(
                  word.isFavorite
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  size: 20,
                  color: word.isFavorite
                      ? Theme.of(context).colorScheme.primary
                      : context.appOnSurfaceMuted,
                ),
                onPressed: onToggleFavorite,
              ),
              const SizedBox(width: 2),
            ],
          ),
        ),
      ),
    );
  }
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
          Padding(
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
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      context.push('/learn?wordId=${word.id}');
                    },
                    icon: Icon(Icons.school_rounded, size: 18),
                    label: Text('Bu Kelimeyi Flaş Kartla Çalış'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          Theme.of(context).brightness == Brightness.dark
                              ? Theme.of(context).colorScheme.primary
                              : color,
                      foregroundColor: Theme.of(context).colorScheme.onPrimary,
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
    if (filter.search.isNotEmpty) {
      message = '"${filter.search}" için sonuç bulunamadı.';
      emoji = '🔍';
    } else {
      final label = switch (filter.group) {
        'daily' => 'Bugün gösterilen kelime',
        'review' => 'Tekrar bekleyen kelime',
        'learned' || 'all' => 'Öğrendiğin kelime',
        'new' => 'Yeni kelime',
        _ => 'Kelime',
      };
      message = '$label bulunmuyor.';
      emoji = '📭';
    }

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(emoji, style: TextStyle(fontSize: 48)),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
                color: context.appOnSurfaceVariant, fontSize: 15, height: 1.5),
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
