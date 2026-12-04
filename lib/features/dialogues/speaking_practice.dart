part of 'dialogue_detail_screen.dart';

/// Why the microphone part cannot run on this phone.
enum _MicProblem { none, unavailable }

/// "Sesli tekrar": the learner listens to each key sentence, says it out loud
/// and sees which words were understood. Every sentence can be skipped and
/// the whole step works without a microphone, so it never blocks progress.
class _SpeakingPractice extends ConsumerStatefulWidget {
  const _SpeakingPractice({
    required this.lines,
    required this.busy,
    required this.onSpeak,
    required this.onStopSpeaking,
    required this.onLookupWord,
    required this.onFinished,
  });

  final List<DialogueLine> lines;
  final bool busy;
  final Future<void> Function(String text) onSpeak;
  final Future<dynamic> Function() onStopSpeaking;
  final Future<DialogueWordMeaning?> Function(String word, String sentence)
      onLookupWord;
  final ValueChanged<List<double?>> onFinished;

  @override
  ConsumerState<_SpeakingPractice> createState() => _SpeakingPracticeState();
}

class _SpeakingPracticeState extends ConsumerState<_SpeakingPractice>
    with SingleTickerProviderStateMixin {
  late final SpeechRecognizer _recognizer = ref.read(speechRecognizerProvider);
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  int _index = 0;
  late final List<double?> _scores =
      List<double?>.filled(widget.lines.length, null);
  bool? _ready; // null until the microphone is first used
  _MicProblem _problem = _MicProblem.none;
  bool _listening = false;
  String _partial = '';
  String? _heard;
  PronunciationResult? _result;
  bool _noSpeech = false;
  String? _tappedWord;
  DialogueWordMeaning? _tappedMeaning;
  bool _lookingUpWord = false;
  int _lookupNonce = 0;

  DialogueLine get _line => widget.lines[_index];
  bool get _isLast => _index >= widget.lines.length - 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onSpeak(_line.textEn);
    });
  }

  @override
  void dispose() {
    if (_listening) _recognizer.cancel();
    _pulse.dispose();
    super.dispose();
  }

  Future<void> _toggleMic() async {
    if (_listening) {
      await _recognizer.stop();
      return;
    }
    await widget.onStopSpeaking();
    if (_ready != true) {
      final ok = await _recognizer.initialize();
      if (!mounted) return;
      setState(() {
        _ready = ok;
        _problem = ok ? _MicProblem.none : _MicProblem.unavailable;
      });
      if (!ok) return;
    }
    setState(() {
      _listening = true;
      _partial = '';
      _heard = null;
      _result = null;
      _noSpeech = false;
    });
    _pulse.repeat(reverse: true);
    await _recognizer.listen(
      onPartial: (text) {
        if (mounted) setState(() => _partial = text);
      },
      onDone: (text) {
        if (!mounted) return;
        _pulse.stop();
        setState(() {
          _listening = false;
          if (text == null) {
            _noSpeech = true;
            return;
          }
          _heard = text;
          _result = comparePronunciation(_line.textEn, text);
          final previous = _scores[_index] ?? 0;
          if (_result!.score >= previous) _scores[_index] = _result!.score;
        });
      },
    );
  }

  Future<void> _handleWordTap(String cleanWord) async {
    if (cleanWord.isEmpty) return;
    if (!_listening) {
      widget.onSpeak(cleanWord);
    }
    final nonce = ++_lookupNonce;
    setState(() {
      _tappedWord = cleanWord;
      _tappedMeaning = null;
      _lookingUpWord = true;
    });
    final meaning = await widget.onLookupWord(cleanWord, _line.textEn);
    if (!mounted || nonce != _lookupNonce) return;
    setState(() {
      _tappedMeaning = meaning;
      _lookingUpWord = false;
    });
  }

  void _next() {
    if (_listening) _recognizer.cancel();
    _pulse.stop();
    if (_isLast) {
      widget.onFinished(List.unmodifiable(_scores));
      return;
    }
    setState(() {
      _index++;
      _listening = false;
      _partial = '';
      _heard = null;
      _result = null;
      _noSpeech = false;
      _lookupNonce++;
      _tappedWord = null;
      _tappedMeaning = null;
      _lookingUpWord = false;
    });
    widget.onSpeak(_line.textEn);
  }

  void _skipAll() {
    if (_listening) _recognizer.cancel();
    widget.onFinished(List.unmodifiable(_scores));
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final result = _result;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
            children: [
              Row(children: [
                Text('CÜMLE ${_index + 1} / ${widget.lines.length}',
                    style: TextStyle(
                        color: primary,
                        fontSize: 12,
                        letterSpacing: 1,
                        fontWeight: FontWeight.w800)),
                const Spacer(),
                TextButton(
                  onPressed: widget.busy ? null : _skipAll,
                  child: const Text('Adımı atla'),
                ),
              ]),
              const SizedBox(height: 4),
              Text(
                'Önce cümleyi dinle, sonra mikrofona dokunup sesli söyle.',
                style: TextStyle(
                    color: context.appOnSurfaceVariant,
                    fontSize: 14,
                    height: 1.4),
              ),
              const SizedBox(height: 16),
              _SentenceCard(
                line: _line,
                result: result,
                tappedWord: _tappedWord,
                tappedMeaning: _tappedMeaning,
                lookingUpWord: _lookingUpWord,
                onSpeakWord: _handleWordTap,
              ),
              const SizedBox(height: 10),
              Center(
                child: TextButton.icon(
                  onPressed: () => widget.onSpeak(_line.textEn),
                  icon: const Icon(Icons.volume_up_rounded),
                  label: const Text('Cümleyi dinle'),
                ),
              ),
              const SizedBox(height: 18),
              if (_problem == _MicProblem.unavailable)
                _MicUnavailableCard(onRetry: () {
                  setState(() {
                    _ready = null;
                    _problem = _MicProblem.none;
                  });
                  _toggleMic();
                })
              else ...[
                Center(
                  child: _MicButton(
                    listening: _listening,
                    pulse: _pulse,
                    onTap: widget.busy ? null : _toggleMic,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  _listening
                      ? (_partial.isEmpty
                          ? 'Dinliyorum… Cümleyi söyle.'
                          : '“$_partial”')
                      : result != null || _noSpeech
                          ? 'Tekrar denemek için mikrofona dokun.'
                          : 'Söylemek için mikrofona dokun.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: _listening
                          ? context.appOnSurface
                          : context.appOnSurfaceVariant,
                      fontSize: 14,
                      fontWeight:
                          _listening ? FontWeight.w600 : FontWeight.w500),
                ),
              ],
              if (_noSpeech) ...[
                const SizedBox(height: 16),
                const _FeedbackCard(
                  good: false,
                  title: 'Seni duyamadım',
                  body: 'Telefonu biraz daha yakın tut ve cümleyi net bir '
                      'sesle söyle.',
                ),
              ],
              if (result != null) ...[
                const SizedBox(height: 16),
                _FeedbackCard(
                  good: result.passed,
                  title: result.score >= .99
                      ? 'Mükemmel! Her kelime anlaşıldı.'
                      : result.passed
                          ? 'Çok iyi! %${(result.score * 100).round()} doğru.'
                          : 'Neredeyse! %${(result.score * 100).round()} doğru.',
                  body: result.passed
                      ? 'Kırmızı kelimeye dokunup tek başına dinleyebilirsin.'
                      : 'Kırmızı kelimelere dokunup dinle, sonra tekrar dene. İstersen '
                          'sonraki cümleye de geçebilirsin.',
                  heard: _heard,
                ),
              ],
            ],
          ),
        ),
        _BottomAction(
          busy: widget.busy,
          label: _isLast ? 'Diyaloğu bitir' : 'Sonraki cümle',
          icon: _isLast ? Icons.check_rounded : Icons.arrow_forward_rounded,
          onPressed: _next,
        ),
      ],
    );
  }
}

class _SentenceCard extends StatelessWidget {
  const _SentenceCard({
    required this.line,
    required this.result,
    required this.tappedWord,
    required this.tappedMeaning,
    required this.lookingUpWord,
    required this.onSpeakWord,
  });

  final DialogueLine line;
  final PronunciationResult? result;
  final String? tappedWord;
  final DialogueWordMeaning? tappedMeaning;
  final bool lookingUpWord;
  final ValueChanged<String> onSpeakWord;

  @override
  Widget build(BuildContext context) {
    final result = this.result;
    final words = result?.words ??
        [
          for (final w in line.textEn.split(RegExp(r'\s+')))
            if (w.isNotEmpty) (word: w, heard: true),
        ];
    final baseStyle = TextStyle(
      color: context.appOnSurface,
      fontSize: 22,
      height: 1.4,
      fontWeight: FontWeight.w700,
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        border: Border.all(color: context.appOutline),
        boxShadow: AppTheme.softShadow(context.isDarkMode),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Each word is its own button so the learner can hear it alone.
          Wrap(
            spacing: 2,
            runSpacing: 4,
            children: [
              for (final entry in words)
                _WordChip(
                  word: entry.word,
                  state: result == null
                      ? null
                      : entry.heard
                          ? true
                          : false,
                  style: baseStyle,
                  onTap: () => onSpeakWord(
                      entry.word.replaceAll(RegExp(r"[^A-Za-z0-9'’-]"), '')),
                ),
            ],
          ),
          if (tappedWord != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.accent.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppTheme.accent.withValues(alpha: .35),
                ),
              ),
              child: Row(
                children: [
                  Text(
                    tappedMeaning?.word ?? tappedWord!,
                    style: AppTheme.font(
                      color: context.heroAccent,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: lookingUpWord
                        ? Text(
                            'Anlam aranıyor…',
                            style: TextStyle(
                              color: context.appOnSurfaceMuted,
                              fontSize: 13,
                            ),
                          )
                        : Text(
                            tappedMeaning?.meaningTr ??
                                'Sözlükte bulunamadı',
                            style: TextStyle(
                              color: context.appOnSurface,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 6),
          Row(children: [
            Icon(Icons.touch_app_rounded,
                size: 14, color: context.appOnSurfaceMuted),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                result != null && result.score < 1
                    ? 'Kırmızı kelimeye dokun, dinle ve anlamını gör.'
                    : 'Kelimeyi dinlemek ve anlamını görmek için üstüne dokun.',
                style:
                    TextStyle(color: context.appOnSurfaceMuted, fontSize: 12),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          Text(line.textTr,
              style: TextStyle(
                  color: context.appOnSurfaceVariant,
                  fontSize: 14,
                  height: 1.4)),
        ],
      ),
    );
  }
}

/// One tappable word of the target sentence. [state] is null before the
/// learner speaks, true when the word was heard and false when it was missed.
class _WordChip extends StatelessWidget {
  const _WordChip({
    required this.word,
    required this.state,
    required this.style,
    required this.onTap,
  });

  final String word;
  final bool? state;
  final TextStyle style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final missed = state == false;
    final color = switch (state) {
      true => AppTheme.tealDark,
      false => AppTheme.coral,
      null => style.color,
    };
    return Semantics(
      button: true,
      label: '$word kelimesini dinle',
      child: Material(
        color:
            missed ? AppTheme.coral.withValues(alpha: .12) : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(word, style: style.copyWith(color: color)),
              if (missed) ...[
                const SizedBox(width: 3),
                const Icon(Icons.volume_up_rounded,
                    size: 16, color: AppTheme.coral),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

class _MicButton extends StatelessWidget {
  const _MicButton({
    required this.listening,
    required this.pulse,
    required this.onTap,
  });

  final bool listening;
  final Animation<double> pulse;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color =
        listening ? AppTheme.coral : Theme.of(context).colorScheme.primary;
    return Semantics(
      button: true,
      label: listening ? 'Dinlemeyi bitir' : 'Konuşmaya başla',
      child: AnimatedBuilder(
        animation: pulse,
        builder: (context, child) => Container(
          width: 112,
          height: 112,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(
                alpha: listening ? .1 + pulse.value * .14 : .08),
          ),
          child: child,
        ),
        child: Material(
          color: color,
          shape: const CircleBorder(),
          elevation: 3,
          shadowColor: color.withValues(alpha: .4),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 80,
              height: 80,
              child: Icon(
                listening ? Icons.stop_rounded : Icons.mic_rounded,
                size: 38,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FeedbackCard extends StatelessWidget {
  const _FeedbackCard({
    required this.good,
    required this.title,
    required this.body,
    this.heard,
  });

  final bool good;
  final String title;
  final String body;
  final String? heard;

  @override
  Widget build(BuildContext context) {
    final color = good ? AppTheme.teal : AppTheme.accentDark;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(good ? Icons.check_circle_rounded : Icons.hearing_rounded,
              color: color, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        color: good ? AppTheme.tealDark : AppTheme.accentDark,
                        fontSize: 15,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 3),
                Text(body,
                    style: TextStyle(
                        color: context.appOnSurfaceVariant,
                        fontSize: 13,
                        height: 1.4)),
                if (heard != null) ...[
                  const SizedBox(height: 6),
                  Text('Duyduğum: “$heard”',
                      style: TextStyle(
                          color: context.appOnSurfaceMuted,
                          fontSize: 12,
                          fontStyle: FontStyle.italic)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MicUnavailableCard extends StatelessWidget {
  const _MicUnavailableCard({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.accent.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.mic_off_rounded, color: AppTheme.accentDark),
            const SizedBox(width: 10),
            Expanded(
              child: Text('Mikrofon kullanılamıyor',
                  style: TextStyle(
                      color: context.appOnSurface,
                      fontSize: 15,
                      fontWeight: FontWeight.w800)),
            ),
          ]),
          const SizedBox(height: 6),
          Text(
            'Mikrofon izni verilmedi ya da bu telefonda konuşma tanıma yok. '
            'Cümleleri dinleyip kendi kendine tekrar edebilir, '
            'alttaki butonla devam edebilirsin.',
            style: TextStyle(
                color: context.appOnSurfaceVariant, fontSize: 13, height: 1.45),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('İzni yeniden iste'),
          ),
        ],
      ),
    );
  }
}
