import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/vocabulary_word.dart';

class LevelTestScreen extends ConsumerStatefulWidget {
  const LevelTestScreen({super.key});

  @override
  ConsumerState<LevelTestScreen> createState() => _LevelTestScreenState();
}

class _LevelTestScreenState extends ConsumerState<LevelTestScreen> {
  List<VocabularyWord> _availableWords = [];
  List<VocabularyWord> _questions = [];
  List<String> _options = [];
  int _currentIndex = 0;
  int _score = 0;
  int? _selectedIndex;
  bool _isLoading = true;
  bool _hasStarted = false;
  bool _isComplete = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadWords();
  }

  Future<void> _loadWords() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final words = await ref.read(vocabularyRepositoryProvider).getWords();
      if (!mounted) return;
      setState(() {
        _availableWords = words;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'Test soruları yüklenemedi. Yeniden deneyebilirsin.';
      });
    }
  }

  void _startTest() {
    final shuffled = [..._availableWords]..shuffle();
    _questions = shuffled.take(math.min(10, shuffled.length)).toList();
    _currentIndex = 0;
    _score = 0;
    _selectedIndex = null;
    _isComplete = false;
    _hasStarted = true;
    _options = _createOptions(_questions.first);
    setState(() {});
  }

  List<String> _createOptions(VocabularyWord question) {
    final distractors = _availableWords
        .where((word) => word.id != question.id)
        .map((word) => word.meaningTr)
        .where((meaning) => meaning != question.meaningTr)
        .toSet()
        .toList()
      ..shuffle();
    final options = [question.meaningTr, ...distractors.take(3)]..shuffle();
    return options;
  }

  void _selectOption(int index) {
    if (_selectedIndex != null) return;
    setState(() {
      _selectedIndex = index;
      if (_options[index] == _questions[_currentIndex].meaningTr) {
        _score++;
      }
    });
  }

  void _nextQuestion() {
    if (_currentIndex == _questions.length - 1) {
      setState(() => _isComplete = true);
      return;
    }
    setState(() {
      _currentIndex++;
      _selectedIndex = null;
      _options = _createOptions(_questions[_currentIndex]);
    });
  }

  String get _suggestedLevel {
    if (_score >= 9) return 'B2';
    if (_score >= 7) return 'B1';
    if (_score >= 4) return 'A2';
    return 'A1';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Seviye Testi')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _buildError()
              : !_hasStarted
                  ? _buildIntroduction()
                  : _isComplete
                      ? _buildResult()
                      : _buildQuestion(),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _loadWords,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Yeniden dene'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIntroduction() {
    final questionCount = math.min(10, _availableWords.length);
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 30),
      children: [
        Text(
          'WORDUP DAILY',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: AppTheme.primary,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
              ),
        ),
        const SizedBox(height: 8),
        Text(
          'Seviyeni keşfet',
          style: Theme.of(context).textTheme.displayMedium,
        ),
        const SizedBox(height: 8),
        Text(
          'İngilizce kelime bilgini kısa bir testle gözden geçir. Her soruda doğru Türkçe anlamı seç.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.accentLight,
            border: Border.all(color: AppTheme.border),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Expanded(
                  child: _TestFact(value: '$questionCount', label: 'Soru')),
              Container(height: 36, width: 1, color: AppTheme.border),
              const Expanded(child: _TestFact(value: '3–5 dk', label: 'Süre')),
              Container(height: 36, width: 1, color: AppTheme.border),
              const Expanded(
                  child: _TestFact(value: '4 seçenek', label: 'Her soru')),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text('Testte neler var?',
            style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 12),
        const _TestFeature(
          icon: Icons.translate_rounded,
          title: 'Kelime anlamları',
          detail: 'İngilizce kelimenin Türkçe karşılığını seç.',
        ),
        const SizedBox(height: 10),
        const _TestFeature(
          icon: Icons.speed_rounded,
          title: 'Kendi temponda',
          detail: 'Cevabını seçtikten sonra sonraki soruya geç.',
        ),
        const SizedBox(height: 10),
        const _TestFeature(
          icon: Icons.insights_rounded,
          title: 'Anında sonuç',
          detail: 'Puanını ve yaklaşık kelime seviyeni gör.',
        ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: questionCount >= 4 ? _startTest : null,
            icon: const Icon(Icons.arrow_forward_rounded),
            iconAlignment: IconAlignment.end,
            label:
                Text(questionCount >= 4 ? 'Teste başla' : 'Yeterli kelime yok'),
          ),
        ),
      ],
    );
  }

  Widget _buildQuestion() {
    final question = _questions[_currentIndex];
    final progress = (_currentIndex + 1) / _questions.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Soru ${_currentIndex + 1} / ${_questions.length}'),
              Text('$_score doğru',
                  style: const TextStyle(color: AppTheme.success)),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: AppTheme.bgSurface,
              color: AppTheme.primary,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'KELİME ANLAMI',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: AppTheme.primary,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            '“${question.word}” ne demek?',
            style: Theme.of(context).textTheme.headlineLarge,
          ),
          const SizedBox(height: 8),
          Text('Doğru Türkçe anlamı seç.',
              style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 22),
          Expanded(
            child: ListView.separated(
              itemCount: _options.length,
              separatorBuilder: (context, index) => const SizedBox(height: 10),
              itemBuilder: (context, index) => _buildOption(index),
            ),
          ),
          if (_selectedIndex != null) ...[
            const SizedBox(height: 10),
            Text(
              _options[_selectedIndex!] == question.meaningTr
                  ? 'Doğru cevap.'
                  : 'Doğru cevap: ${question.meaningTr}',
              style: TextStyle(
                color: _options[_selectedIndex!] == question.meaningTr
                    ? AppTheme.success
                    : AppTheme.error,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _nextQuestion,
                child: Text(_currentIndex == _questions.length - 1
                    ? 'Sonucu gör'
                    : 'Sonraki soru'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildOption(int index) {
    final option = _options[index];
    final selected = _selectedIndex == index;
    final correct = option == _questions[_currentIndex].meaningTr;
    var backgroundColor = AppTheme.bgCard;
    var borderColor = AppTheme.border;
    if (_selectedIndex != null && correct) {
      backgroundColor = AppTheme.success.withValues(alpha: 0.1);
      borderColor = AppTheme.success;
    } else if (selected) {
      backgroundColor = AppTheme.error.withValues(alpha: 0.08);
      borderColor = AppTheme.error;
    }

    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: _selectedIndex == null ? () => _selectOption(index) : null,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: [
              Expanded(
                  child: Text(option,
                      style: Theme.of(context).textTheme.bodyLarge)),
              if (_selectedIndex != null && correct)
                const Icon(Icons.check_circle_outline, color: AppTheme.success)
              else if (selected)
                const Icon(Icons.cancel_outlined, color: AppTheme.error),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResult() {
    final percent = (_score / _questions.length * 100).round();
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Icon(Icons.emoji_events_outlined,
                color: AppTheme.warning, size: 58),
            const SizedBox(height: 14),
            Text('Test tamamlandı',
                style: Theme.of(context).textTheme.headlineLarge),
            const SizedBox(height: 8),
            Text('$_score / ${_questions.length} doğru  ·  %$percent',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 20),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppTheme.accentLight,
                border: Border.all(color: AppTheme.border),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                children: [
                  Text('ÖNERİLEN KELİME SEVİYESİ',
                      style: Theme.of(context).textTheme.labelSmall),
                  Text(
                    _suggestedLevel,
                    style: Theme.of(context).textTheme.displayLarge?.copyWith(
                          color: AppTheme.accentDark,
                          fontSize: 48,
                        ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Bu sonuç kelime bilgine dayalı yaklaşık bir öneridir; kapsamlı CEFR değerlendirmesi değildir.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _startTest,
                child: const Text('Testi tekrar et'),
              ),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () => context.go('/words'),
              icon: const Icon(Icons.menu_book_outlined),
              label: const Text('Kelime arşivine git'),
            ),
          ],
        ),
      ),
    );
  }
}

class _TestFact extends StatelessWidget {
  final String value;
  final String label;

  const _TestFact({required this.value, required this.label});

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Text(value, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 2),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      );
}

class _TestFeature extends StatelessWidget {
  final IconData icon;
  final String title;
  final String detail;

  const _TestFeature({
    required this.icon,
    required this.title,
    required this.detail,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.bgCard,
          border: Border.all(color: AppTheme.border),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Icon(icon, color: AppTheme.accentDark),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleSmall),
                  Text(detail, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      );
}
