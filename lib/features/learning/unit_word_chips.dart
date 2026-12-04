import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/premium.dart';
import '../../data/models/vocabulary_word.dart';

/// Words looked up by id, keyed by the ids joined with commas. Kept for a
/// while after the card closes so the Learn tab opens with its chips ready.
final wordsByIdsProvider = FutureProvider.autoDispose
    .family<List<VocabularyWord>, String>((ref, joinedIds) async {
  ref.cacheFor(const Duration(minutes: 10));
  if (joinedIds.isEmpty) return const [];
  return ref
      .read(vocabularyRepositoryProvider)
      .getWordsByIds(joinedIds.split(','));
});

/// Shows the exact words a dialogue is waiting for, so the learner sees
/// which words unlock it.
///
/// Words sit in equal-size tiles, three to a row. The words still to learn
/// come first; only the first two rows show, and an arrow below opens the
/// rest. While the words load, shimmering tiles hold their place so the card
/// does not jump.
class UnitWordChips extends ConsumerStatefulWidget {
  const UnitWordChips({
    super.key,
    required this.wordIds,
    this.learnedIds = const {},
    this.alignment = WrapAlignment.start,
  });

  final List<String> wordIds;
  final Set<String> learnedIds;
  // Kept for callers; tiles always fill the row.
  final WrapAlignment alignment;

  @override
  ConsumerState<UnitWordChips> createState() => _UnitWordChipsState();
}

class _UnitWordChipsState extends ConsumerState<UnitWordChips> {
  static const _columns = 3;
  static const _collapsedCount = 6;
  static const _tileHeight = 40.0;
  static const _gap = 8.0;

  bool _expanded = false;

  Widget _grid(List<Widget> tiles) => LayoutBuilder(
        builder: (context, constraints) {
          final width =
              (constraints.maxWidth - _gap * (_columns - 1)) / _columns;
          return Wrap(
            spacing: _gap,
            runSpacing: _gap,
            children: [
              for (final tile in tiles)
                SizedBox(width: width, height: _tileHeight, child: tile),
            ],
          );
        },
      );

  @override
  Widget build(BuildContext context) {
    final ids = widget.wordIds;
    if (ids.isEmpty) return const SizedBox.shrink();
    final words = ref.watch(wordsByIdsProvider(ids.join(','))).valueOrNull;

    final Widget child;
    if (words == null) {
      final count = ids.length.clamp(0, _collapsedCount);
      child = Shimmer(
        key: const ValueKey('loading'),
        child: _grid([
          for (var i = 0; i < count; i++)
            const SkeletonBox(height: _tileHeight, radius: 12),
        ]),
      );
    } else if (words.isEmpty) {
      child = const SizedBox.shrink(key: ValueKey('empty'));
    } else {
      final learned = widget.learnedIds;
      final ordered = [
        ...words.where((w) => !learned.contains(w.id)),
        ...words.where((w) => learned.contains(w.id)),
      ];
      final hidden = ordered.length - _collapsedCount;
      final visible = _expanded || hidden <= 0
          ? ordered
          : ordered.take(_collapsedCount).toList();
      child = Column(
        key: const ValueKey('words'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _grid([
            for (final word in visible)
              _WordTile(word: word.word, learned: learned.contains(word.id)),
          ]),
          if (hidden > 0)
            Center(
              child: TextButton(
                onPressed: () => setState(() => _expanded = !_expanded),
                style: TextButton.styleFrom(
                  foregroundColor: context.heroAccent,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  minimumSize: const Size(0, 36),
                  textStyle: AppTheme.font(
                      fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(_expanded ? 'Daha az göster' : '$hidden kelime daha'),
                  const SizedBox(width: 4),
                  AnimatedRotation(
                    turns: _expanded ? .5 : 0,
                    duration: const Duration(milliseconds: 220),
                    child: const Icon(Icons.keyboard_arrow_down_rounded,
                        size: 20),
                  ),
                ]),
              ),
            ),
        ],
      );
    }
    return AnimatedSize(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.topCenter,
          children: [...previous, if (current != null) current],
        ),
        child: child,
      ),
    );
  }
}

class _WordTile extends StatelessWidget {
  const _WordTile({required this.word, required this.learned});

  final String word;
  final bool learned;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: learned
            ? AppTheme.teal.withValues(alpha: .08)
            : context.appSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: learned
              ? AppTheme.teal.withValues(alpha: .35)
              : AppTheme.accent.withValues(alpha: .35),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (learned) ...[
            const Icon(Icons.check_rounded, size: 14, color: AppTheme.teal),
            const SizedBox(width: 3),
          ],
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                word,
                maxLines: 1,
                style: TextStyle(
                  color: learned
                      ? (context.isDarkMode ? AppTheme.teal : AppTheme.tealDark)
                      : context.appOnSurface,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
