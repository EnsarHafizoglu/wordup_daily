// lib/features/learning/learning_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/sm2_algorithm.dart';
import '../../data/models/word.dart';

class LearningScreen extends ConsumerStatefulWidget {
  const LearningScreen({super.key});

  @override
  ConsumerState<LearningScreen> createState() => _LearningScreenState();
}

class _LearningScreenState extends ConsumerState<LearningScreen> {
  bool _showAnswer = false;
  int _currentIndex = 0;
  List<Word> _words = [];
  bool _isLoading = true;
  String _selectedLevel = 'A1';

  @override
  void initState() {
    super.initState();
    _loadWords();
  }

  Future<void> _loadWords() async {
    setState(() => _isLoading = true);
    try {
      final user = ref.read(currentUserProvider);
      if (user == null) return;

      final wordRepo = ref.read(wordRepositoryProvider);
      final words =
          await wordRepo.fetchNewWords(user.id, _selectedLevel, limit: 20);
      setState(() {
        _words = words;
        _currentIndex = 0;
        _showAnswer = false;
      });
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _answer(WordAnswer answer) async {
    if (_words.isEmpty) return;

    final word = _words[_currentIndex];
    final user = ref.read(currentUserProvider);
    if (user == null) return;

    final quality = SM2Algorithm.qualityFromAnswer(answer);
    final result = SM2Algorithm.calculate(
      quality: quality,
      currentInterval: 0,
      currentEaseFactor: 2.5,
      correctCount: quality >= 3 ? 1 : 0,
      incorrectCount: quality < 3 ? 1 : 0,
    );

    try {
      final wordRepo = ref.read(wordRepositoryProvider);
      await wordRepo.upsertProgress(
        userId: user.id,
        wordId: word.id,
        status: result.status,
        correctCount: quality >= 3 ? 1 : 0,
        incorrectCount: quality < 3 ? 1 : 0,
        nextReviewAt: result.nextReviewAt,
        intervalDays: result.intervalDays,
        easeFactor: result.easeFactor,
      );
    } catch (e) {
      // Sessizce geç — offline durumda yerel kayıt yapılabilir
    }

    if (_currentIndex < _words.length - 1) {
      setState(() {
        _currentIndex++;
        _showAnswer = false;
      });
    } else {
      _showCompletionDialog();
    }
  }

  void _showCompletionDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.bgCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          '🎉 Tebrikler!',
          style: TextStyle(
              color: AppTheme.textPrimary, fontWeight: FontWeight.w800),
          textAlign: TextAlign.center,
        ),
        content: Text(
          '${_words.length} kelimeyi tamamladın! Harika iş çıkardın.',
          style: const TextStyle(color: AppTheme.textSecondary),
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _loadWords();
            },
            child: const Text('Devam Et',
                style: TextStyle(color: AppTheme.primary)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Seviye Testi'),
        actions: [
          // Seviye Seçici
          PopupMenuButton<String>(
            onSelected: (level) {
              setState(() => _selectedLevel = level);
              _loadWords();
            },
            color: AppTheme.bgCard,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Container(
              margin: const EdgeInsets.only(right: 12),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: AppTheme.primary.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
                border:
                    Border.all(color: AppTheme.primary.withValues(alpha: 0.4)),
              ),
              child: Text(
                _selectedLevel,
                style: const TextStyle(
                  color: AppTheme.primary,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
            itemBuilder: (_) => ['A1', 'A2', 'B1', 'B2', 'C1', 'C2']
                .map((level) => PopupMenuItem(
                      value: level,
                      child: Text(
                        level,
                        style: const TextStyle(color: AppTheme.textPrimary),
                      ),
                    ))
                .toList(),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.primary),
            )
          : _words.isEmpty
              ? _buildEmptyState()
              : _buildLearningCard(),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.check_circle_rounded,
              color: AppTheme.success, size: 80),
          const SizedBox(height: 24),
          const Text(
            'Harika!',
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '$_selectedLevel seviyesinde\nyeni kelime kalmadı.',
            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 16),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),
          ElevatedButton(
            onPressed: () {
              final levels = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'];
              final nextIdx = levels.indexOf(_selectedLevel) + 1;
              if (nextIdx < levels.length) {
                setState(() => _selectedLevel = levels[nextIdx]);
                _loadWords();
              }
            },
            child: const Text('Sonraki Seviye →'),
          ),
        ],
      ),
    );
  }

  Widget _buildLearningCard() {
    final word = _words[_currentIndex];
    final progress = (_currentIndex + 1) / _words.length;

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          // Progress Bar
          Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${_currentIndex + 1} / ${_words.length}',
                    style: const TextStyle(
                        color: AppTheme.textSecondary, fontSize: 13),
                  ),
                  Text(
                    _selectedLevel,
                    style: const TextStyle(
                        color: AppTheme.primary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: progress,
                  backgroundColor: AppTheme.bgCard,
                  valueColor:
                      const AlwaysStoppedAnimation<Color>(AppTheme.primary),
                  minHeight: 6,
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),

          // Kelime Kartı
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _showAnswer = !_showAnswer),
              child: _WordCard(word: word, showAnswer: _showAnswer),
            ),
          ),

          const SizedBox(height: 24),

          // Cevap Butonları
          if (_showAnswer) _buildAnswerButtons(),

          if (!_showAnswer)
            TextButton.icon(
              onPressed: () => setState(() => _showAnswer = true),
              icon: const Icon(Icons.visibility_rounded),
              label: const Text('Cevabı Göster'),
              style: TextButton.styleFrom(foregroundColor: AppTheme.primary),
            ),

          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildAnswerButtons() {
    return Column(
      children: [
        const Text(
          'Ne kadar iyi bildin?',
          style: TextStyle(color: AppTheme.textSecondary, fontSize: 14),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            _AnswerButton(
              label: 'Unuttum',
              icon: Icons.sentiment_very_dissatisfied_rounded,
              color: AppTheme.error,
              onTap: () => _answer(WordAnswer.forgot),
            ),
            const SizedBox(width: 8),
            _AnswerButton(
              label: 'Güç',
              icon: Icons.sentiment_dissatisfied_rounded,
              color: AppTheme.warning,
              onTap: () => _answer(WordAnswer.hard),
            ),
            const SizedBox(width: 8),
            _AnswerButton(
              label: 'İyi',
              icon: Icons.sentiment_satisfied_rounded,
              color: AppTheme.success,
              onTap: () => _answer(WordAnswer.good),
            ),
            const SizedBox(width: 8),
            _AnswerButton(
              label: 'Kolay',
              icon: Icons.sentiment_very_satisfied_rounded,
              color: AppTheme.primary,
              onTap: () => _answer(WordAnswer.easy),
            ),
          ],
        ),
      ],
    ).animate().fadeIn(duration: 400.ms).slideY(begin: 0.2, end: 0);
  }
}

class _WordCard extends StatelessWidget {
  final Word word;
  final bool showAnswer;

  const _WordCard({required this.word, required this.showAnswer});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: AppTheme.bgCard,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: showAnswer
              ? AppTheme.primary.withValues(alpha: 0.4)
              : AppTheme.border,
          width: showAnswer ? 2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: showAnswer
                ? AppTheme.primary.withValues(alpha: 0.15)
                : Colors.black.withValues(alpha: 0.2),
            blurRadius: 32,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // CEFR Badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              word.level,
              style: const TextStyle(
                color: AppTheme.primary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 1,
              ),
            ),
          ),
          const SizedBox(height: 28),

          // Kelime
          Text(
            word.word,
            style: const TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 42,
              fontWeight: FontWeight.w800,
              letterSpacing: -1,
            ),
            textAlign: TextAlign.center,
          ),

          if (word.pronunciation != null) ...[
            const SizedBox(height: 8),
            Text(
              '[${word.pronunciation}]',
              style: const TextStyle(
                color: AppTheme.textMuted,
                fontSize: 16,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],

          const SizedBox(height: 24),
          const Divider(color: AppTheme.border),
          const SizedBox(height: 24),

          // Cevap (Türkçe anlam + örnek)
          if (showAnswer) ...[
            Text(
              word.meaningTr,
              style: const TextStyle(
                color: AppTheme.success,
                fontSize: 28,
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            )
                .animate()
                .fadeIn(duration: 400.ms)
                .scale(begin: const Offset(0.9, 0.9)),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.bgCardLight,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  Text(
                    word.exampleEn,
                    style: const TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 15,
                      fontStyle: FontStyle.italic,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    word.exampleTr,
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 14,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ).animate().fadeIn(delay: 200.ms, duration: 400.ms),
          ] else ...[
            const Text(
              'Kartı çevirmek için dokun',
              style: TextStyle(color: AppTheme.textMuted, fontSize: 14),
            ),
          ],
        ],
      ),
    );
  }
}

class _AnswerButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _AnswerButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Column(
            children: [
              Icon(icon, color: color, size: 24),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
