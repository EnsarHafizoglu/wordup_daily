part of 'learning_path_screen.dart';

// ── Learning path map ───────────────────────────────────────────────────────
//
// The path is a mountain climb: a winding asphalt road runs from the
// foothills (first stop, at the bottom) up to the snowy summit (the end, at
// the top). Every level is a region with its own sign, stops sit on the road,
// and the learner's car climbs up to the current stop.

const double _kNodeExtent = 128;
const double _kRegionExtent = 150;
const double _kSummaryExtent = 140;
const double _kEndExtent = 170;

// The map follows the app theme: warm parchment in light mode, a night map
// in dark mode. Set by LearningPathScreen before the map builds.
bool _mapDark = false;
Color get _mapBase =>
    _mapDark ? const Color(0xFF100F0D) : const Color(0xFFF8F2E6);
const Color _mapGold = AppTheme.accent;
Color get _mapGoldLight =>
    _mapDark ? const Color(0xFFE8C77A) : AppTheme.accentDark;
Color _mapInk([double alpha = 1]) =>
    (_mapDark ? Colors.white : AppTheme.ink).withValues(alpha: alpha);
Color _mapShadow(double alpha) => _mapDark
    ? Colors.black.withValues(alpha: alpha)
    : const Color(0xFF6B5320).withValues(alpha: alpha * .28);
Color get _mapCard => _mapDark ? const Color(0xFF1C1A16) : Colors.white;
Color get _mapCurrentFill =>
    _mapDark ? const Color(0xFF2A251B) : const Color(0xFFFFF6E2);
Color get _mapLockedFill =>
    _mapDark ? const Color(0xFF1A1916) : const Color(0xFFF1EBDF);
Color get _mapTomorrowFill =>
    _mapDark ? const Color(0xFF1D1C24) : const Color(0xFFEDEBF7);
Color get _mapTomorrowInk =>
    _mapDark ? const Color(0xFFC9C3F0) : const Color(0xFF6A62A6);

const Map<String, (String, IconData)> _regionInfo = {
  'A1': ('Başlangıç vadisi', Icons.spa_rounded),
  'A2': ('Temel ormanı', Icons.park_rounded),
  'B1': ('Orta tepeler', Icons.terrain_rounded),
  'B2': ('Rüzgârlı geçit', Icons.landscape_rounded),
  'C1': ('İleri kale', Icons.castle_rounded),
  'C2': ('Ustalık zirvesi', Icons.auto_awesome_rounded),
};

Color _regionColor(String level) => switch (level) {
      'A1' => AppTheme.levelA1,
      'A2' => AppTheme.levelA2,
      'B1' => AppTheme.levelB1,
      'B2' => AppTheme.levelB2,
      'C1' => AppTheme.levelC1,
      'C2' => AppTheme.levelC2,
      _ => AppTheme.accent,
    };

/// Horizontal position of stop [index], as a fraction of the width. Near the
/// summit ([fromTop] stops below it) the bends tighten so the road stays on
/// the narrowing mountain.
double _trailX(int index, int fromTop) =>
    .5 + .26 * math.sin(index * .9) * math.min(1.0, (fromTop + 1) / 3);

sealed class _MapEntry {
  const _MapEntry();
  double get extent;
}

class _RegionEntry extends _MapEntry {
  const _RegionEntry(this.level, this.done, this.total,
      {required this.roadX, required this.roadStarts, required this.travelled});
  final String level;
  final int done;
  final int total;

  /// Where the road crosses this banner, as a fraction of the width.
  final double roadX;

  /// The road begins in this banner (the very first region).
  final bool roadStarts;
  final bool travelled;
  @override
  double get extent => _kRegionExtent;
}

class _StopEntry extends _MapEntry {
  const _StopEntry(this.step, this.index,
      {required this.x,
      required this.belowX,
      required this.aboveX,
      required this.alpine});
  final LearningUnitStep step;
  final int index;

  /// Road position at this stop, and where the road meets the rows below
  /// (towards the start) and above (towards the summit).
  final double x;
  final double belowX;
  final double aboveX;

  /// High up near the summit: rocks instead of trees.
  final bool alpine;
  @override
  double get extent => _kNodeExtent;
}

class _EndEntry extends _MapEntry {
  const _EndEntry({required this.roadX, required this.travelled});
  final double roadX;
  final bool travelled;
  @override
  double get extent => _kEndExtent;
}

class _LearningPathMap extends StatefulWidget {
  const _LearningPathMap({required this.snapshot, required this.onRefresh});

  final LearningPathSnapshot snapshot;
  final Future<void> Function() onRefresh;

  @override
  State<_LearningPathMap> createState() => _LearningPathMapState();
}

class _LearningPathMapState extends State<_LearningPathMap> {
  final _controller = ScrollController();
  late List<_MapEntry> _entries;
  late List<double> _offsets;
  double _totalHeight = 0;
  double? _currentOffset;

  @override
  void initState() {
    super.initState();
    _build();
    WidgetsBinding.instance.addPostFrameCallback((_) => _jumpToCurrent());
  }

  @override
  void didUpdateWidget(covariant _LearningPathMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.snapshot != widget.snapshot) _build();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _build() {
    final steps = widget.snapshot.visibleSteps;
    final current = widget.snapshot.currentStep;
    final entries = <_MapEntry>[];
    final n = steps.length;
    final xs = [for (var i = 0; i < n; i++) _trailX(i, n - 1 - i)];
    double offset = _kSummaryExtent;
    _currentOffset = null;
    final offsets = <double>[];
    void add(_MapEntry entry) {
      entries.add(entry);
      offsets.add(offset);
      offset += entry.extent;
    }

    // The summit is at the top; the road climbs from the last row upwards.
    add(_EndEntry(
      roadX: n == 0 ? .5 : (xs[n - 1] + .5) / 2,
      travelled: current == null && n > 0,
    ));
    for (var i = n - 1; i >= 0; i--) {
      final step = steps[i];
      if (step.id == current?.id) _currentOffset = offset;
      add(_StopEntry(
        step,
        i,
        x: xs[i],
        belowX: i == 0 ? xs[i] : xs[i - 1],
        aboveX: i == n - 1 ? .5 : xs[i + 1],
        alpine: n - 1 - i < 2,
      ));
      // A region's sign stands where the road enters it, below its first stop.
      final newRegion = i == 0 || steps[i - 1].levelCode != step.levelCode;
      if (newRegion) {
        final region = steps.where((s) => s.levelCode == step.levelCode);
        add(_RegionEntry(
          step.levelCode,
          region.where((s) => s.dialogueCompleted).length,
          region.length,
          roadX: i == 0 ? xs[0] : (xs[i - 1] + xs[i]) / 2,
          roadStarts: i == 0,
          travelled: _isTravelled(step, current),
        ));
      }
    }
    _offsets = offsets;
    _totalHeight = offset;
    _entries = entries;
  }

  static bool _isTravelled(LearningUnitStep step, LearningUnitStep? current) =>
      _stateOf(step) == _StopState.done || step.id == current?.id;

  void _jumpToCurrent({bool animate = false}) {
    final target = _currentOffset;
    if (target == null || !_controller.hasClients) return;
    final viewport = _controller.position.viewportDimension;
    final offset = (target - viewport / 2 + _kNodeExtent / 2)
        .clamp(0.0, _controller.position.maxScrollExtent);
    if (animate) {
      _controller.animateTo(offset,
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeInOutCubic);
    } else {
      _controller.jumpTo(offset);
    }
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = widget.snapshot;
    final current = snapshot.currentStep;
    return Stack(
      children: [
        Positioned.fill(child: ColoredBox(color: _mapSky)),
        RefreshIndicator(
          onRefresh: widget.onRefresh,
          color: _mapGold,
          child: CustomScrollView(
            controller: _controller,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: SizedBox(
                  height: _kSummaryExtent,
                  child: _MountainSlice(
                    top: 0,
                    total: _totalHeight,
                    child: _MapSummary(
                      completed: snapshot.completedCount,
                      total: snapshot.visibleSteps.length,
                      startLevel: snapshot.startLevel,
                    ),
                  ),
                ),
              ),
              SliverList.builder(
                itemCount: _entries.length,
                itemBuilder: (context, index) {
                  final entry = _entries[index];
                  return SizedBox(
                    height: entry.extent,
                    child: _MountainSlice(
                      top: _offsets[index],
                      total: _totalHeight,
                      child: switch (entry) {
                        _RegionEntry() => _RegionBanner(entry: entry),
                        _StopEntry() => _TrailStop(
                            entry: entry,
                            isCurrent: entry.step.id == current?.id,
                          ),
                        _EndEntry() => _TrailEnd(
                            allDone: current == null,
                            roadX: entry.roadX,
                            travelled: entry.travelled,
                          ),
                      },
                    ),
                  );
                },
              ),
              // Foothills fill the rest of the screen below a short road.
              SliverFillRemaining(
                hasScrollBody: false,
                child: ColoredBox(
                  color: _mapFoothill,
                  child: SizedBox(
                      height: MediaQuery.paddingOf(context).bottom + 24),
                ),
              ),
            ],
          ),
        ),
        if (current != null)
          Positioned(
            right: 16,
            bottom: MediaQuery.paddingOf(context).bottom + 18,
            child: FloatingActionButton.extended(
              heroTag: 'path-locate',
              backgroundColor: AppTheme.purple(_mapDark),
              foregroundColor: AppTheme.onPurple(_mapDark),
              onPressed: () => _jumpToCurrent(animate: true),
              icon: const Icon(Icons.my_location_rounded),
              label: const Text('Durağıma git',
                  style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
      ],
    );
  }
}

class _MapSummary extends StatelessWidget {
  const _MapSummary({
    required this.completed,
    required this.total,
    required this.startLevel,
  });

  final int completed;
  final int total;
  final String startLevel;

  @override
  Widget build(BuildContext context) {
    final progress = total == 0 ? 0.0 : completed / total;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(
            colors: _mapDark
                ? const [Color(0xFF26221B), Color(0xFF16140F)]
                : const [Color(0xFFFFFDF8), Color(0xFFF6EBD3)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(color: _mapGold.withValues(alpha: .35)),
        ),
        child: Row(children: [
          SizedBox(
            width: 64,
            height: 64,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox.expand(
                child: CircularProgressIndicator(
                  value: progress,
                  strokeWidth: 6,
                  backgroundColor: _mapInk(.08),
                  valueColor: const AlwaysStoppedAnimation(_mapGold),
                ),
              ),
              Text('${(progress * 100).round()}%',
                  style: TextStyle(
                      color: _mapInk(),
                      fontSize: 14,
                      fontWeight: FontWeight.w900)),
            ]),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$startLevel SEVİYESİNDEN ZİRVEYE',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: _mapGoldLight.withValues(alpha: .9),
                        fontSize: 11,
                        letterSpacing: 1,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text('$completed / $total durak geçildi',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: _mapInk(),
                        fontSize: 18,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text('Her gün bir durak: kelimeleri öğren, diyaloğu oyna.',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: _mapInk(.6), fontSize: 12, height: 1.3)),
              ],
            ),
          ),
        ]),
      ),
    ).animate().fadeIn(duration: 350.ms).slideY(begin: -.08, end: 0);
  }
}

/// The sign at the entrance of a level region.
class _RegionBanner extends StatelessWidget {
  const _RegionBanner({required this.entry});

  final _RegionEntry entry;

  @override
  Widget build(BuildContext context) {
    final color = _regionColor(entry.level);
    final (name, icon) =
        _regionInfo[entry.level] ?? ('${entry.level} bölgesi', Icons.flag);
    return SizedBox.expand(
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _StraightRoadPainter(
                x: entry.roadX,
                fromCenter: entry.roadStarts,
                travelled: entry.travelled,
              ),
            ),
          ),
          Center(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 24),
              padding: const EdgeInsets.fromLTRB(14, 12, 18, 12),
              decoration: BoxDecoration(
                color: _mapCard,
                borderRadius: BorderRadius.circular(18),
                border:
                    Border.all(color: color.withValues(alpha: .7), width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: .25),
                    blurRadius: 22,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color.withValues(alpha: .22),
                  ),
                  child: Icon(icon, color: _mapGoldLight, size: 24),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${entry.level} · $name',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: _mapInk(),
                              fontSize: 17,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 3),
                      Text('${entry.done} / ${entry.total} durak',
                          style: TextStyle(
                              color: _mapInk(.65),
                              fontSize: 12,
                              fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _TrailStop extends StatelessWidget {
  const _TrailStop({required this.entry, required this.isCurrent});

  final _StopEntry entry;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    final step = entry.step;
    final state = _stateOf(step);
    final x = entry.x;
    final prevX = entry.belowX;
    final nextX = entry.aboveX;
    final walked = state == _StopState.done;
    return SizedBox.expand(
      child: LayoutBuilder(builder: (context, constraints) {
        final width = constraints.maxWidth;
        final nodeSize = isCurrent ? 74.0 : 60.0;
        final cx = width * x;
        final labelOnRight = x < .5;
        final labelWidth = labelOnRight
            ? width - cx - nodeSize / 2 - 26
            : cx - nodeSize / 2 - 26;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _TrailPainter(
                  seed: entry.index,
                  x: x,
                  prevX: prevX,
                  nextX: nextX,
                  walkedIn: walked || isCurrent,
                  walkedOut: walked,
                  alpine: entry.alpine,
                ),
              ),
            ),
            Positioned(
              left: cx - nodeSize / 2,
              top: (_kNodeExtent - nodeSize) / 2,
              child: GestureDetector(
                onTap: () => _openStep(context, step),
                child: _TrailNode(
                  step: step,
                  state: state,
                  size: nodeSize,
                  isCurrent: isCurrent,
                ),
              ),
            ),
            if (isCurrent)
              _RoadCar(
                road: _roadCurve(
                  Offset(width * (prevX + x) / 2, _kNodeExtent),
                  Offset(cx, _kNodeExtent / 2),
                ),
                stopAt: nodeSize / 2 + 26,
              ),
            if (labelWidth > 70)
              Positioned(
                left: labelOnRight ? cx + nodeSize / 2 + 14 : null,
                right: labelOnRight ? null : width - cx + nodeSize / 2 + 14,
                top: 0,
                bottom: 0,
                width: math.min(labelWidth, 220),
                child: Align(
                  alignment: labelOnRight
                      ? Alignment.centerLeft
                      : Alignment.centerRight,
                  child: GestureDetector(
                    onTap: () => _openStep(context, step),
                    child: _TrailLabel(
                      step: step,
                      state: state,
                      isCurrent: isCurrent,
                      alignEnd: !labelOnRight,
                    ),
                  ),
                ),
              ),
          ],
        );
      }),
    );
  }
}

class _TrailPainter extends CustomPainter {
  _TrailPainter({
    required this.seed,
    required this.x,
    required this.prevX,
    required this.nextX,
    required this.walkedIn,
    required this.walkedOut,
    required this.alpine,
  });

  final int seed;
  final double x;
  final double? prevX;
  final double? nextX;
  final bool walkedIn;
  final bool walkedOut;
  final bool alpine;

  @override
  void paint(Canvas canvas, Size size) {
    _paintScenery(canvas, size, seed, x, alpine: alpine);
    final center = Offset(size.width * x, size.height / 2);
    final prev = prevX;
    if (prev != null) {
      _paintRoad(canvas,
          _roadCurve(Offset(size.width * (prev + x) / 2, size.height), center),
          travelled: walkedIn);
    }
    final next = nextX;
    if (next != null) {
      _paintRoad(
          canvas, _roadCurve(center, Offset(size.width * (x + next) / 2, 0)),
          travelled: walkedOut);
    }
  }

  @override
  bool shouldRepaint(covariant _TrailPainter old) =>
      old.x != x ||
      old.prevX != prevX ||
      old.nextX != nextX ||
      old.walkedIn != walkedIn ||
      old.walkedOut != walkedOut;
}

class _TrailNode extends StatelessWidget {
  const _TrailNode({
    required this.step,
    required this.state,
    required this.size,
    required this.isCurrent,
  });

  final LearningUnitStep step;
  final _StopState state;
  final double size;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    final (Gradient? gradient, Color fill, Color border, Widget child) =
        switch (state) {
      _StopState.done => (
          const LinearGradient(
            colors: [Color(0xFFE8C77A), AppTheme.accentDark],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          _mapGold,
          const Color(0xFFE8C77A),
          const Icon(Icons.check_rounded,
              color: AppTheme.primaryDark, size: 30),
        ),
      _StopState.dialogueReady => (
          null,
          _mapCurrentFill,
          _mapGold,
          Icon(Icons.play_arrow_rounded, color: _mapGoldLight, size: 34),
        ),
      _StopState.wordsNeeded => (
          null,
          _mapCurrentFill,
          _mapGold,
          Icon(Icons.school_rounded, color: _mapGoldLight, size: 28),
        ),
      _StopState.tomorrow => (
          null,
          _mapTomorrowFill,
          const Color(0xFF8C86B8),
          Icon(Icons.nightlight_round, color: _mapTomorrowInk, size: 26),
        ),
      _ => (
          null,
          _mapLockedFill,
          _mapInk(.18),
          Text('${step.sequenceNo}',
              style: TextStyle(
                  color: _mapInk(.45),
                  fontSize: 17,
                  fontWeight: FontWeight.w800)),
        ),
    };
    final node = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: fill,
        gradient: gradient,
        border: Border.all(color: border, width: isCurrent ? 3 : 2),
        boxShadow: [
          BoxShadow(
            color: _mapShadow(.45),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
          if (state == _StopState.done || isCurrent)
            BoxShadow(
              color: _mapGold.withValues(alpha: .35),
              blurRadius: 18,
            ),
        ],
      ),
      child: child,
    );
    if (!isCurrent) return node;
    return _PulsingHalo(size: size, child: node);
  }
}

/// The "you are here" marker: a soft pulse around the learner's stop.
class _PulsingHalo extends StatefulWidget {
  const _PulsingHalo({required this.size, required this.child});

  final double size;
  final Widget child;

  @override
  State<_PulsingHalo> createState() => _PulsingHaloState();
}

class _PulsingHaloState extends State<_PulsingHalo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat();

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: _pulse,
            builder: (context, _) {
              final t = _pulse.value;
              return Container(
                width: size * (1 + .55 * t),
                height: size * (1 + .55 * t),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _mapGold.withValues(alpha: (1 - t) * .7),
                    width: 3,
                  ),
                ),
              );
            },
          ),
          widget.child,
          Positioned(
            top: -30,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: _mapGold,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: _mapShadow(.4),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Text('SEN BURADASIN',
                  style: TextStyle(
                      color: AppTheme.primaryDark,
                      fontSize: 10,
                      letterSpacing: .6,
                      fontWeight: FontWeight.w900)),
            ).animate(onPlay: (c) => c.repeat(reverse: true)).moveY(
                begin: 0, end: -4, duration: 900.ms, curve: Curves.easeInOut),
          ),
        ],
      ),
    );
  }
}

class _TrailLabel extends StatelessWidget {
  const _TrailLabel({
    required this.step,
    required this.state,
    required this.isCurrent,
    required this.alignEnd,
  });

  final LearningUnitStep step;
  final _StopState state;
  final bool isCurrent;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final dim = state == _StopState.locked || state == _StopState.notReady;
    final status = switch (state) {
      _StopState.done => 'Tamamlandı · tekrar oyna',
      _StopState.dialogueReady => 'Diyalog hazır',
      _StopState.wordsNeeded => '${step.unlearnedWordIds.length} kelime öğren',
      _StopState.tomorrow => 'Yarın açılacak',
      _StopState.locked => 'Kilitli',
      _StopState.notReady => 'Hazırlanıyor',
    };
    final statusColor = switch (state) {
      _StopState.done => _mapGold,
      _StopState.dialogueReady || _StopState.wordsNeeded => _mapGoldLight,
      _StopState.tomorrow => _mapTomorrowInk,
      _ => _mapInk(.4),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: isCurrent ? _mapCurrentFill : _mapShadow(dim ? .18 : .32),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isCurrent ? _mapGold.withValues(alpha: .8) : _mapInk(.06),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment:
            alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Text('${step.levelCode} · DURAK ${step.sequenceNo}',
              maxLines: 1,
              style: TextStyle(
                  color: _mapInk(dim ? .3 : .5),
                  fontSize: 9.5,
                  letterSpacing: .8,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(step.displayTitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: alignEnd ? TextAlign.end : TextAlign.start,
              style: TextStyle(
                  color: _mapInk(dim ? .5 : .95),
                  fontSize: 13.5,
                  height: 1.2,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: 3),
          Text(status,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: statusColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _TrailEnd extends StatelessWidget {
  const _TrailEnd({
    required this.allDone,
    required this.roadX,
    required this.travelled,
  });

  final bool allDone;
  final double roadX;
  final bool travelled;

  @override
  Widget build(BuildContext context) => Stack(children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _SummitRoadPainter(fromX: roadX, travelled: travelled),
          ),
        ),
        // The sign sits beside the peak so the flag stays in view.
        Positioned(
          left: 16,
          top: 8,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 140),
            padding: const EdgeInsets.fromLTRB(10, 8, 12, 9),
            decoration: BoxDecoration(
              color: _mapCard.withValues(alpha: .92),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _mapGold.withValues(alpha: .6)),
              boxShadow: [
                BoxShadow(
                  color: _mapShadow(.35),
                  blurRadius: 12,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(
                  allDone
                      ? Icons.emoji_events_rounded
                      : Icons.landscape_rounded,
                  color: _mapGoldLight,
                  size: 22),
              const SizedBox(width: 8),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(allDone ? 'Zirvedesin!' : 'Zirve',
                        style: TextStyle(
                            color: _mapInk(),
                            fontSize: 15,
                            fontWeight: FontWeight.w800)),
                    Text(
                        allDone
                            ? 'Tüm durakları tamamladın.'
                            : 'Yolun sonunda seni bekliyor.',
                        style: TextStyle(color: _mapInk(.6), fontSize: 11)),
                  ],
                ),
              ),
            ]),
          ),
        ),
      ]);
}

/// A straight stretch of road under a region sign.
class _StraightRoadPainter extends CustomPainter {
  const _StraightRoadPainter({
    required this.x,
    required this.fromCenter,
    required this.travelled,
  });

  final double x;
  final bool fromCenter;
  final bool travelled;

  @override
  void paint(Canvas canvas, Size size) {
    final dx = size.width * x;
    _paintRoad(
      canvas,
      Path()
        ..moveTo(dx, fromCenter ? size.height / 2 : size.height)
        ..lineTo(dx, 0),
      travelled: travelled,
    );
  }

  @override
  bool shouldRepaint(covariant _StraightRoadPainter old) =>
      old.x != x || old.fromCenter != fromCenter || old.travelled != travelled;
}

/// The last switchback up to the peak, crowned with a flag.
class _SummitRoadPainter extends CustomPainter {
  const _SummitRoadPainter({required this.fromX, required this.travelled});

  final double fromX;
  final bool travelled;

  @override
  void paint(Canvas canvas, Size size) {
    final peak = Offset(size.width / 2, _kPeakInset);
    final end = peak.translate(0, 26);
    _paintRoad(canvas, _roadCurve(Offset(size.width * fromX, size.height), end),
        travelled: travelled);
    // Flag on the peak.
    final pole = Paint()
      ..color = _mapDark ? const Color(0xFFE9E4DA) : const Color(0xFF4B4844)
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    final base = end.translate(0, -4);
    final top = base.translate(0, -46);
    canvas.drawLine(base, top, pole);
    canvas.drawPath(
      Path()
        ..moveTo(top.dx, top.dy)
        ..quadraticBezierTo(top.dx + 14, top.dy + 2, top.dx + 26, top.dy + 9)
        ..quadraticBezierTo(top.dx + 14, top.dy + 14, top.dx, top.dy + 18)
        ..close(),
      Paint()..color = AppTheme.purple(_mapDark),
    );
    canvas.drawCircle(top, 3, Paint()..color = _roadGoldLine);
  }

  @override
  bool shouldRepaint(covariant _SummitRoadPainter old) =>
      old.fromX != fromX || old.travelled != travelled;
}

/// A large, inviting entry to the map, shown on the Learn tab.
class LearningPathMapButton extends StatelessWidget {
  const LearningPathMapButton({
    super.key,
    required this.completed,
    required this.total,
    this.compact = false,
  });

  final int completed;
  final int total;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    _mapDark = context.isDarkMode;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => context.push('/dialogues'),
        child: Ink(
          height: compact ? 76 : 112,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(
              colors: [AppTheme.purpleTint(_mapDark), _mapBase],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(
                color: AppTheme.purple(_mapDark).withValues(alpha: .45),
                width: 1.5),
            boxShadow: [
              BoxShadow(
                color: AppTheme.purple(_mapDark).withValues(alpha: .16),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Stack(children: [
            // A miniature trail as the card's illustration.
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: compact ? 96 : 128,
              child: CustomPaint(
                painter: _MiniTrailPainter(
                  progress: total == 0 ? 0 : completed / total,
                ),
              ),
            ),
            Positioned.fill(
              left: compact ? 100 : 132,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                    0, compact ? 8 : 14, 14, compact ? 8 : 14),
                child: Row(children: [
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Yol haritanı aç',
                            style: AppTheme.display(
                                color: _mapInk(), fontSize: compact ? 17 : 19)),
                        const SizedBox(height: 4),
                        Text('$completed / $total durak · zirveye yolculuk',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: _mapInk(.65),
                                fontSize: 12,
                                fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppTheme.purple(_mapDark),
                    ),
                    child: Icon(Icons.arrow_forward_rounded,
                        color: AppTheme.onPurple(_mapDark)),
                  ).animate(onPlay: (c) => c.repeat(reverse: true)).moveX(
                      begin: 0,
                      end: 4,
                      duration: 800.ms,
                      curve: Curves.easeInOut),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _MiniTrailPainter extends CustomPainter {
  const _MiniTrailPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final points = [
      Offset(size.width * .18, size.height * .82),
      Offset(size.width * .55, size.height * .66),
      Offset(size.width * .3, size.height * .42),
      Offset(size.width * .72, size.height * .22),
    ];
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1];
      final b = points[i];
      path.cubicTo(
          a.dx, (a.dy + b.dy) / 2, b.dx, (a.dy + b.dy) / 2, b.dx, b.dy);
    }
    // A little mountain the road climbs, summit at the flag.
    final peak = points.last.translate(0, -2);
    final hill = Path()
      ..moveTo(peak.dx, peak.dy)
      ..lineTo(size.width * 1.05, size.height)
      ..lineTo(-size.width * .05, size.height)
      ..close();
    canvas.drawPath(
        hill,
        Paint()
          ..color = _mapDark ? const Color(0xFF3A3530) : const Color(0xFFD6CCBA));
    canvas.drawPath(
      Path()
        ..moveTo(peak.dx, peak.dy)
        ..lineTo(peak.dx + size.height * .18, peak.dy + size.height * .3)
        ..lineTo(peak.dx + 2, peak.dy + size.height * .22)
        ..lineTo(peak.dx - size.height * .12, peak.dy + size.height * .3)
        ..close(),
      Paint()..color = _mapDark ? const Color(0xFFD9DEE6) : Colors.white,
    );
    _paintRoad(canvas, path, travelled: false, width: 12);
    final reached = (progress * points.length).ceil().clamp(1, points.length);
    for (var i = 0; i < points.length - 1; i++) {
      final done = i < reached;
      canvas.drawCircle(points[i], 5,
          Paint()..color = done ? AppTheme.purple(_mapDark) : Colors.white);
      canvas.drawCircle(
          points[i],
          5,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = AppTheme.purple(_mapDark));
    }
    // A tiny car on the road, at the learner's progress.
    final metric = path.computeMetrics().first;
    final t = metric.getTangentForOffset(
        metric.length * (.12 + .7 * progress.clamp(0.0, 1.0)));
    if (t != null) {
      canvas.save();
      canvas.translate(t.position.dx, t.position.dy);
      canvas.rotate(math.atan2(t.vector.dy, t.vector.dx) + math.pi / 2);
      const car = Size(10, 17);
      canvas.translate(-car.width / 2, -car.height / 2);
      const _CarPainter(body: _carColor).paint(canvas, car);
      canvas.restore();
    }
    final flag = points.last;
    canvas.drawLine(
        flag,
        flag.translate(0, -18),
        Paint()
          ..color = AppTheme.purple(_mapDark)
          ..strokeWidth = 2);
    canvas.drawPath(
      Path()
        ..moveTo(flag.dx, flag.dy - 18)
        ..lineTo(flag.dx + 12, flag.dy - 14)
        ..lineTo(flag.dx, flag.dy - 10)
        ..close(),
      Paint()..color = AppTheme.purple(_mapDark),
    );
  }

  @override
  bool shouldRepaint(covariant _MiniTrailPainter old) =>
      old.progress != progress;
}

// ── Road drawing ────────────────────────────────────────────────────────────

const double _kRoadWidth = 34;

Color get _roadAsphalt =>
    _mapDark ? const Color(0xFF2E2C29) : const Color(0xFF4B4844);
Color get _roadShoulder =>
    _mapDark ? const Color(0xFF3F3A31) : const Color(0xFFD8CFBD);
Color get _roadEdge => Colors.white.withValues(alpha: _mapDark ? .32 : .55);
const Color _roadGoldLine = Color(0xFFE6C576);

/// The curve between two points of the road, shared by the painters and the
/// car so the car stays exactly on the asphalt.
Path _roadCurve(Offset from, Offset to) => Path()
  ..moveTo(from.dx, from.dy)
  ..cubicTo(from.dx, (from.dy + to.dy) / 2, to.dx, (from.dy + to.dy) / 2, to.dx,
      to.dy);

/// Paints a stretch of asphalt road with shoulders, edge lines and a dashed
/// centre line. Travelled stretches get a golden centre line and glow.
void _paintRoad(Canvas canvas, Path path,
    {required bool travelled, double width = _kRoadWidth}) {
  Paint stroke(Color color, double w) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.butt
    ..color = color;
  if (travelled) {
    canvas.drawPath(
        path, stroke(_roadGoldLine.withValues(alpha: .20), width + 22));
  }
  canvas.drawPath(path, stroke(_roadShoulder, width + 10));
  canvas.drawPath(path, stroke(_roadAsphalt, width));
  canvas.drawPath(path, stroke(_roadEdge, width - 5));
  canvas.drawPath(path, stroke(_roadAsphalt, width - 8));
  final dash = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width * .08
    ..strokeCap = StrokeCap.round
    ..color = travelled
        ? _roadGoldLine
        : Colors.white.withValues(alpha: _mapDark ? .45 : .8);
  for (final metric in path.computeMetrics()) {
    final step = width * .62;
    for (double d = step * .3; d < metric.length; d += step) {
      canvas.drawPath(
          metric.extractPath(d, math.min(d + step * .5, metric.length)), dash);
    }
  }
}

/// Roadside scenery: pine trees on the slopes, rocks up high.
void _paintScenery(Canvas canvas, Size size, int seed, double roadX,
    {bool alpine = false}) {
  final random = math.Random(seed * 7919 + 17);
  final pine = Paint()
    ..color = _mapDark ? const Color(0xFF25302A) : const Color(0xFF9AA28C);
  final pineHi = Paint()
    ..color = _mapDark ? const Color(0xFF2E3A31) : const Color(0xFFADB39E);
  final trunk = Paint()
    ..color = _mapDark ? const Color(0xFF3B3328) : const Color(0xFF9C8B70);
  final rock = Paint()
    ..color = _mapDark ? const Color(0xFF55504A) : const Color(0xFFA79D8E);
  for (var i = 0; i < 4; i++) {
    final fx = random.nextDouble();
    final sy = 18 + random.nextDouble() * (size.height - 36);
    final r = 7 + random.nextDouble() * 6;
    if ((fx - roadX).abs() < .2) continue;
    final base = Offset(fx * size.width, sy);
    // High up there is only rock and snow: no trees.
    if (alpine) return;
    canvas.drawRect(
        Rect.fromCenter(
            center: base.translate(0, r * 1.1), width: 3, height: r * .8),
        trunk);
    for (final (dy, scale, paint) in [
      (0.0, 1.0, pine),
      (-r * .7, .72, pineHi)
    ]) {
      final top = base.translate(0, dy - r * 1.2 * scale);
      canvas.drawPath(
        Path()
          ..moveTo(top.dx, top.dy)
          ..lineTo(base.dx + r * .8 * scale, base.dy + dy + r * .6)
          ..lineTo(base.dx - r * .8 * scale, base.dy + dy + r * .6)
          ..close(),
        paint,
      );
    }
  }
}

/// A small top-down car. Points up; rotate to drive in other directions.
class _CarPainter extends CustomPainter {
  const _CarPainter({required this.body});

  final Color body;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    // Soft shadow on the asphalt.
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * .06, h * .1, w * .94, h * .94),
          Radius.circular(w * .4)),
      Paint()
        ..color = Colors.black.withValues(alpha: .35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    // Wheels.
    final wheel = Paint()..color = const Color(0xFF1B1A18);
    for (final y in [h * .2, h * .7]) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(0, y, w * .18, h * .18), const Radius.circular(2)),
          wheel);
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(w * .82, y, w * .18, h * .18),
              const Radius.circular(2)),
          wheel);
    }
    // Body.
    final bodyRect = RRect.fromRectAndCorners(
      Rect.fromLTWH(w * .08, 0, w * .84, h),
      topLeft: Radius.circular(w * .42),
      topRight: Radius.circular(w * .42),
      bottomLeft: Radius.circular(w * .28),
      bottomRight: Radius.circular(w * .28),
    );
    canvas.drawRRect(
      bodyRect,
      Paint()
        ..shader = LinearGradient(
          colors: [Color.lerp(body, Colors.white, .25)!, body],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ).createShader(bodyRect.outerRect),
    );
    // Windscreen, roof and rear window.
    final glass = Paint()..color = const Color(0xFF26303B);
    canvas.drawPath(
      Path()
        ..moveTo(w * .22, h * .34)
        ..quadraticBezierTo(w * .5, h * .22, w * .78, h * .34)
        ..lineTo(w * .72, h * .44)
        ..lineTo(w * .28, h * .44)
        ..close(),
      glass,
    );
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(w * .26, h * .46, w * .48, h * .26),
            Radius.circular(w * .12)),
        Paint()..color = Color.lerp(body, Colors.black, .12)!);
    canvas.drawPath(
      Path()
        ..moveTo(w * .28, h * .76)
        ..lineTo(w * .72, h * .76)
        ..lineTo(w * .76, h * .86)
        ..quadraticBezierTo(w * .5, h * .9, w * .24, h * .86)
        ..close(),
      glass,
    );
    // Headlights and tail lights.
    final head = Paint()..color = const Color(0xFFFFF1C2);
    canvas.drawCircle(Offset(w * .28, h * .06), w * .08, head);
    canvas.drawCircle(Offset(w * .72, h * .06), w * .08, head);
    final tail = Paint()..color = const Color(0xFFB3261E);
    canvas.drawRect(Rect.fromLTWH(w * .18, h * .955, w * .16, h * .035), tail);
    canvas.drawRect(Rect.fromLTWH(w * .66, h * .955, w * .16, h * .035), tail);
  }

  @override
  bool shouldRepaint(covariant _CarPainter old) => old.body != body;
}

const Color _carColor = Color(0xFFD9573C);

/// The learner's car: drives in along the road to the current stop, then
/// idles with a gentle engine wobble.
class _RoadCar extends StatefulWidget {
  const _RoadCar({required this.road, required this.stopAt});

  /// The road leading into the current stop.
  final Path road;

  /// Distance from the end of [road] at which the car parks.
  final double stopAt;

  @override
  State<_RoadCar> createState() => _RoadCarState();
}

class _RoadCarState extends State<_RoadCar> with TickerProviderStateMixin {
  late final AnimationController _drive = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  )..forward();
  late final AnimationController _idle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  )..repeat(reverse: true, count: 40);
  late final Animation<double> _progress =
      CurvedAnimation(parent: _drive, curve: Curves.easeOutCubic);

  static const _carSize = Size(24, 41);

  @override
  void dispose() {
    _drive.dispose();
    _idle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final metric = widget.road.computeMetrics().first;
    final end = math.max(0.0, metric.length - widget.stopAt);
    return AnimatedBuilder(
      animation: Listenable.merge([_progress, _idle]),
      builder: (context, _) {
        final tangent = metric.getTangentForOffset(end * _progress.value);
        if (tangent == null) return const SizedBox.shrink();
        final pos = tangent.position;
        final wobble = _drive.isCompleted ? (_idle.value - .5) * .8 : 0.0;
        final angle =
            math.atan2(tangent.vector.dy, tangent.vector.dx) + math.pi / 2;
        return Positioned(
          left: pos.dx - _carSize.width / 2,
          top: pos.dy - _carSize.height / 2 + wobble,
          child: Transform.rotate(
            angle: angle,
            child: CustomPaint(
              size: _carSize,
              painter: const _CarPainter(body: _carColor),
            ),
          ),
        );
      },
    );
  }
}

// ── Mountain backdrop ───────────────────────────────────────────────────────

/// Distance of the peak below the top of the summit row.
const double _kPeakInset = 46;

Color get _mapFoothill =>
    _mapDark ? const Color(0xFF1C1A17) : const Color(0xFFE3DCCB);

Color get _mapSky =>
    _mapDark ? const Color(0xFF0D1220) : const Color(0xFFDCE6EE);

/// Paints this row's slice of one tall mountain scene, so the scene scrolls
/// with the road while rows are still built lazily.
class _MountainSlice extends StatelessWidget {
  const _MountainSlice({
    required this.top,
    required this.total,
    required this.child,
  });

  final double top;
  final double total;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _MountainBackdropPainter(top: top, total: total),
        child: child,
      );
}

class _MountainBackdropPainter extends CustomPainter {
  const _MountainBackdropPainter({required this.top, required this.total});

  final double top;
  final double total;

  @override
  void paint(Canvas canvas, Size size) {
    if (total <= 0) return;
    final w = size.width;
    final peakY = _kSummaryExtent + _kPeakInset;
    final full = Rect.fromLTWH(0, 0, w, total);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(0, -top);
    double stop(double y) => (y / total).clamp(0.0, 1.0);

    // Sky.
    canvas.drawRect(
      full,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: _mapDark
              ? const [Color(0xFF0D1220), Color(0xFF151A26), Color(0xFF16140F)]
              : const [Color(0xFFDCE6EE), Color(0xFFEDF1F1), Color(0xFFF5F1E8)],
          stops: [0, stop(peakY + 120), stop(peakY + 520)],
        ).createShader(full),
    );
    if (_mapDark) {
      final random = math.Random(42);
      final star = Paint();
      for (var i = 0; i < 70; i++) {
        final p = Offset(random.nextDouble() * w,
            random.nextDouble() * math.min(total, peakY + 420));
        star.color =
            Colors.white.withValues(alpha: .15 + random.nextDouble() * .4);
        canvas.drawCircle(p, .6 + random.nextDouble() * 1.1, star);
      }
    }

    // Distant ridges for depth.
    Path ridge(double peakX, double ridgeTop, double slope, int seed) {
      final random = math.Random(seed);
      final path = Path()..moveTo(-w * .4, total);
      final reach = w * 1.5 / slope;
      final pointsCount = 9;
      for (var i = 0; i <= pointsCount; i++) {
        final t = i / pointsCount;
        final dy = reach * (1 - (2 * t - 1).abs());
        path.lineTo(
            peakX - w * .75 + t * w * 1.5,
            ridgeTop +
                reach -
                dy +
                (i % pointsCount == 0 ? 0 : random.nextDouble() * 16));
      }
      path
        ..lineTo(w * 1.4, total)
        ..close();
      return path;
    }

    canvas.drawPath(
      ridge(w * .12, peakY + 150, .9, 7),
      Paint()
        ..color = _mapDark ? const Color(0xFF1A2030) : const Color(0xFFC8D3DC),
    );
    canvas.drawPath(
      ridge(w * .9, peakY + 100, .8, 11),
      Paint()
        ..color = _mapDark ? const Color(0xFF1F2433) : const Color(0xFFD3DBE0),
    );

    // The main mountain.
    final random = math.Random(3);
    const slope = .55;
    final spread = w * .9 / slope;
    final right = <Offset>[];
    final left = <Offset>[];
    for (double d = 0; d <= spread; d += 26) {
      final jitter = d == 0 ? 0.0 : (random.nextDouble() - .5) * 14;
      right.add(Offset(w / 2 + d * slope + jitter, peakY + d));
      left.add(Offset(w / 2 - d * slope - jitter * .8, peakY + d));
    }
    final mountain = Path()..moveTo(w / 2, peakY);
    for (final p in right) {
      mountain.lineTo(p.dx, p.dy);
    }
    // Keep the flanks sloping past the screen edges: no flat shoulders.
    final edgeDrop = w / slope;
    mountain
      ..lineTo(w * 1.5, peakY + edgeDrop)
      ..lineTo(w * 1.5, total + 10)
      ..lineTo(-w * .5, total + 10)
      ..lineTo(-w * .5, peakY + edgeDrop);
    for (final p in left.reversed) {
      mountain.lineTo(p.dx, p.dy);
    }
    mountain.close();
    canvas.drawPath(
      mountain,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: _mapDark
              ? const [Color(0xFF4A453E), Color(0xFF2E2B26), Color(0xFF1C1A17)]
              : const [Color(0xFFB4AA9B), Color(0xFFD0C7B6), Color(0xFFE3DCCB)],
          stops: [stop(peakY), stop(peakY + 700), 1],
        ).createShader(full),
    );
    // Shaded east face.
    final face = Path()..moveTo(w / 2, peakY);
    for (final p in right) {
      face.lineTo(p.dx, p.dy);
    }
    face
      ..lineTo(w * .62, peakY + spread)
      ..close();
    canvas.drawPath(face,
        Paint()..color = Colors.black.withValues(alpha: _mapDark ? .14 : .06));

    // Rock strata.
    final strata = Paint()
      ..color = (_mapDark ? Colors.black : const Color(0xFF6E6352))
          .withValues(alpha: _mapDark ? .22 : .08)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    final rocks = math.Random(19);
    canvas.save();
    canvas.clipPath(mountain);
    for (double y = peakY + 160; y < total; y += 46) {
      final x = rocks.nextDouble() * w;
      final len = 18 + rocks.nextDouble() * 30;
      canvas.drawLine(Offset(x, y), Offset(x + len, y + len * .35), strata);
    }
    canvas.restore();

    // Snow cap.
    const snowDepth = 150.0;
    final snowRight = right.where((p) => p.dy <= peakY + snowDepth).toList();
    final snowLeft = left.where((p) => p.dy <= peakY + snowDepth).toList();
    final snow = Path()..moveTo(w / 2, peakY);
    for (final p in snowRight) {
      snow.lineTo(p.dx, p.dy);
    }
    final a = snowRight.last;
    final b = snowLeft.last;
    const teeth = 7;
    for (var i = 1; i <= teeth; i++) {
      final t = i / (teeth + 1);
      final x = a.dx + (b.dx - a.dx) * t;
      final y = peakY + snowDepth - (i.isEven ? 34 : 6) - (t - .5).abs() * 30;
      snow.lineTo(x, y);
    }
    for (final p in snowLeft.reversed) {
      snow.lineTo(p.dx, p.dy);
    }
    snow.close();
    canvas.drawPath(
        snow,
        Paint()
          ..color =
              _mapDark ? const Color(0xFFD9DEE6) : const Color(0xFFFFFFFF));
    canvas.drawPath(
        snow,
        Paint()
          ..shader = LinearGradient(
            colors: [
              Colors.transparent,
              const Color(0xFF8FA3B8).withValues(alpha: .25)
            ],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ).createShader(Rect.fromLTWH(w / 2, peakY, w / 2, snowDepth)));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MountainBackdropPainter old) =>
      old.top != top || old.total != total;
}
