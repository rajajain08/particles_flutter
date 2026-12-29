import 'dart:math';

import 'package:flutter/material.dart';
import 'package:particles_flutter/particles_flutter.dart';

import '../app/format.dart';
import '../app/theme.dart';
import '../widgets/controls.dart';
import '../widgets/section_layout.dart';
import '../widgets/surfaces.dart';
import 'frame_meter.dart';

/// What the stress test fills the stage with.
enum StressKind {
  circles('Circles'),
  glow('Glow'),
  confetti('Confetti'),
  snow('Snow');

  const StressKind(this.label);

  final String label;
}

const _minCount = 200;
const _maxCount = 50000;
const _quickCounts = [1000, 5000, 10000, 20000, 50000];

const _colors = [
  Color(0xFFA78BFA),
  Color(0xFFF472B6),
  Color(0xFFFBBF24),
  Color(0xFF7DD3FC),
  Color(0xFFFFFFFF),
];

/// How far the particle count can go: a stage, a count slider and a live
/// readout of the frame rate and frame times.
class StressSection extends StatefulWidget {
  const StressSection({super.key});

  @override
  State<StressSection> createState() => _StressSectionState();
}

class _StressSectionState extends State<StressSection>
    with SingleTickerProviderStateMixin {
  int _count = 5000;
  StressKind _kind = StressKind.circles;
  bool _batching = true;

  /// The list the engine draws. It is filled and trimmed in place, so the
  /// count follows the slider without restarting the scene.
  final List<Particle> _particles = [];
  final _rng = Random();
  late final FrameMeter _meter;

  @override
  void initState() {
    super.initState();
    _meter = FrameMeter(this);
  }

  @override
  void dispose() {
    _meter.dispose();
    // The switch is app-wide; leave it the way the rest of the demo
    // expects it.
    Particles.batchingEnabled = true;
    super.dispose();
  }

  void _setKind(StressKind kind) {
    setState(() {
      _kind = kind;
      _particles.clear();
    });
    _meter.restart();
  }

  void _setBatching(bool value) {
    Particles.batchingEnabled = value;
    setState(() => _batching = value);
    _meter.restart();
  }

  double _between(double min, double max) =>
      min + _rng.nextDouble() * (max - min);

  Particle _make(Size stage) {
    final color = _colors[_particles.length % _colors.length];
    final Particle particle;
    switch (_kind) {
      case StressKind.confetti:
        particle = ConfettiParticle(
          width: _between(5, 8),
          height: _between(7, 12),
          color: color,
          velocity: Offset(_between(-20, 20), _between(40, 140)),
          rotationSpeed: _between(-4, 4),
          flipSpeed: _between(5, 12),
        );
      case StressKind.glow:
        particle = CircularParticle(
          radius: _between(1, 2.6),
          glowSigma: 3,
          color: color,
          velocity: Offset(_between(-40, 40), _between(-40, 40)),
        );
      default:
        particle = CircularParticle(
          radius: _between(1, 2.6),
          color: color,
          velocity: Offset(_between(-40, 40), _between(-40, 40)),
        );
    }
    // The engine scatters the list it starts with; later arrivals are
    // placed here.
    return particle
      ..position = Offset(
        _rng.nextDouble() * stage.width,
        _rng.nextDouble() * stage.height,
      );
  }

  /// Brings [_particles] to [_count] for a stage of the given size.
  void _fill(Size stage) {
    if (_particles.length > _count) {
      _particles.removeRange(_count, _particles.length);
    }
    while (_particles.length < _count) {
      _particles.add(_make(stage));
    }
  }

  String get _code {
    final count = _count;
    if (_kind == StressKind.snow) {
      return '${_batchingLine}const ParticleEffect.snow(count: $count)';
    }
    final particle = switch (_kind) {
      StressKind.confetti => '''
    (i) => ConfettiParticle(
      width: 5 + rng.nextDouble() * 3,
      height: 7 + rng.nextDouble() * 5,
      color: colors[i % colors.length],
      velocity: Offset(
        rng.nextDouble() * 40 - 20,
        40 + rng.nextDouble() * 100,
      ),
      rotationSpeed: rng.nextDouble() * 8 - 4,
      flipSpeed: 5 + rng.nextDouble() * 7,
    ),''',
      _ => '''
    (i) => CircularParticle(
      radius: 1 + rng.nextDouble() * 1.6,${_kind == StressKind.glow ? '\n      glowSigma: 3,' : ''}
      color: colors[i % colors.length],
      velocity: Offset(
        rng.nextDouble() * 80 - 40,
        rng.nextDouble() * 80 - 40,
      ),
    ),''',
    };
    return '''
${_batchingLine}final rng = Random();

Particles(
  boundType: BoundType.wrapAround,
  particles: List.generate(
    $count,
$particle
  ),
)''';
  }

  String get _batchingLine => _batching
      ? ''
      : '// Draw every particle on its own.\n'
          'Particles.batchingEnabled = false;\n\n';

  Widget _stage({required bool compact}) {
    return Stage(
      backdrop: const [Color(0xFF05060F), Color(0xFF12122B)],
      overlays: [
        Positioned(
          left: 12,
          top: 12,
          right: 12,
          child: Align(
            alignment: Alignment.topLeft,
            child: ValueListenableBuilder<FrameStats>(
              valueListenable: _meter,
              builder: (context, stats, _) => _Readout(
                count: _count,
                stats: stats,
                compact: compact,
              ),
            ),
          ),
        ),
      ],
      child: _kind == StressKind.snow
          ? ParticleEffect.snow(count: _count)
          : LayoutBuilder(
              builder: (context, constraints) {
                _fill(constraints.biggest);
                return Particles(
                  particles: _particles,
                  boundType: BoundType.wrapAround,
                );
              },
            ),
    );
  }

  Widget _controls() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Stress test', style: Pg.display(size: 24)),
        const SizedBox(height: 6),
        Text(
          'Push the count up and watch the frame rate. Circles, glows and '
          'confetti are stamped from a sprite sheet in one draw call; '
          'switch batching off to feel the difference.',
          style: Pg.ui(size: 13, color: Pg.textMuted, height: 1.45),
        ),
        const SizedBox(height: 20),
        SliderRow(
          label: 'Particles',
          valueLabel: formatCount(_count),
          value: _count.toDouble(),
          min: _minCount.toDouble(),
          max: _maxCount.toDouble(),
          logarithmic: true,
          onChanged: (v) => setState(() => _count = roundCount(v)),
        ),
        const SizedBox(height: 6),
        ChoiceChips(
          labels: [for (final n in _quickCounts) '${n ~/ 1000}k'],
          selected: _quickCounts.indexOf(_count),
          onSelected: (i) => setState(() => _count = _quickCounts[i]),
        ),
        const SizedBox(height: 18),
        const ControlLabel('Draw'),
        const SizedBox(height: 8),
        Segmented<StressKind>(
          options: {for (final kind in StressKind.values) kind: kind.label},
          value: _kind,
          onChanged: _setKind,
        ),
        const SizedBox(height: 18),
        SwitchRow(
          label: 'Batched drawing',
          caption: 'Particles.batchingEnabled',
          captionIsCode: true,
          value: _batching,
          onChanged: _setBatching,
        ),
        // Only where the platform reports frame timings.
        ValueListenableBuilder<FrameStats>(
          valueListenable: _meter,
          builder: (context, stats, _) => stats.frameMs.isEmpty
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(top: 18),
                  child: _FrameChart(frameMs: stats.frameMs),
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (width < Pg.wideBreakpoint) {
          return StackedSection(
            stage: _stage(compact: true),
            controls: _controls(),
            code: _code,
          );
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(Pg.gap, 0, Pg.gap, Pg.gap),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _stage(compact: false)),
              const SizedBox(width: Pg.gap),
              SizedBox(
                width: sidePanelWidth(width),
                child: SidePanel(
                  controls: _controls(),
                  code: _code,
                  dense: width < 1240,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// The numbers over the stage: particles on screen, frame rate and, where
/// the platform reports them, the UI and GPU time of a frame.
class _Readout extends StatelessWidget {
  const _Readout({
    required this.count,
    required this.stats,
    required this.compact,
  });

  final int count;
  final FrameStats stats;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final fps = stats.fps;
    final cells = [
      _Stat(label: 'Particles', value: formatCount(count), compact: compact),
      _Stat(
        label: 'FPS',
        value: fps == null ? '–' : fps.round().toString(),
        compact: compact,
      ),
      if (stats.uiMs != null)
        _Stat(
          label: 'UI',
          value: stats.uiMs!.toStringAsFixed(1),
          unit: 'ms',
          compact: compact,
        ),
      if (stats.gpuMs != null)
        _Stat(
          label: 'GPU',
          value: stats.gpuMs!.toStringAsFixed(1),
          unit: 'ms',
          compact: compact,
        ),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Pg.scrim,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Pg.border),
      ),
      child: IntrinsicHeight(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < cells.length; i++) ...[
              if (i > 0) const VerticalDivider(width: 1, color: Pg.border),
              cells[i],
            ],
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    required this.compact,
    this.unit,
  });

  final String label;
  final String value;
  final String? unit;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final numerals = Pg.display(size: compact ? 20 : 30).copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 12 : 18,
        vertical: compact ? 8 : 12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label.toUpperCase(), style: Pg.overline()),
          SizedBox(height: compact ? 2 : 4),
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(value, style: numerals),
              if (unit != null) ...[
                const SizedBox(width: 4),
                Text(unit!, style: Pg.ui(size: 12, color: Pg.textMuted)),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// The time each recent frame took, as bars under the line a 60 Hz
/// display allows.
class _FrameChart extends StatelessWidget {
  const _FrameChart({required this.frameMs});

  final List<double> frameMs;

  @override
  Widget build(BuildContext context) {
    final average = frameMs.reduce((a, b) => a + b) / frameMs.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ControlLabel(
          'Frame time',
          value: '${average.toStringAsFixed(1)} ms',
          numeric: true,
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 52,
          child: CustomPaint(painter: _FrameChartPainter(frameMs)),
        ),
      ],
    );
  }
}

class _FrameChartPainter extends CustomPainter {
  _FrameChartPainter(this.frameMs);

  final List<double> frameMs;

  /// What one frame may take at 60 Hz.
  static const _budgetMs = 1000 / 60;

  /// Bars the chart has room for; matches what [FrameMeter] remembers.
  static const _slots = 90;

  @override
  void paint(Canvas canvas, Size size) {
    final top = max(_budgetMs * 1.3, frameMs.reduce(max) * 1.1);
    double y(double ms) => size.height * (1 - ms / top);

    final label = TextPainter(
      text: TextSpan(
        text: '16.7 ms at 60 Hz',
        style: Pg.mono(size: 10, color: Pg.textFaint),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final budget = y(_budgetMs);
    canvas.drawLine(
      Offset(0, budget),
      Offset(size.width - label.width - 8, budget),
      Paint()..color = Pg.borderStrong,
    );
    label
      ..paint(
        canvas,
        Offset(size.width - label.width, budget - label.height / 2),
      )
      ..dispose();

    final slot = size.width / _slots;
    final bar = Paint();
    for (var i = 0; i < frameMs.length; i++) {
      final ms = frameMs[i];
      bar.color = ms > _budgetMs ? Pg.amber : Pg.accent;
      canvas.drawRect(
        Rect.fromLTRB(
          i * slot,
          min(y(ms), size.height - 1.5),
          (i + 1) * slot - 1,
          size.height,
        ),
        bar,
      );
    }
  }

  @override
  bool shouldRepaint(_FrameChartPainter oldDelegate) =>
      oldDelegate.frameMs != frameMs;
}
