import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:particles_flutter/particles_flutter.dart';

import '../../app/theme.dart';

const _grains = 2000;

/// Pull of a grain toward its place in the word, and how quickly its
/// velocity dies down again.
const _spring = 30.0;
const _damping = 5.0;

/// Parked far away, so the repulsor does nothing until a pointer arrives.
const _nowhere = Offset(-100000, -100000);

/// A word made of particles. [ParticleShapeSampler] turns the text into
/// points; every grain is sprung to one of them, and the pointer pushes
/// the grains away. A new [word] sends them to their new places.
class WordToy extends StatefulWidget {
  const WordToy({super.key, required this.word});

  final String word;

  static const code = '''
// Text in, points out.
final dots =
    await ParticleShapeSampler.fromText(
  word,
  style: style, // any TextStyle
  step: 3, // sampling stride in pixels
);
final homes = ParticleShapeSampler.centered(
  dots,
  canvasSize,
);

Particles(
  particles: [
    for (final home in homes)
      CircularParticle(
        radius: 1.3,
        color: Colors.white,
        velocity: Offset.zero,
        startPosition: home, // stays exactly here
      ),
  ],
  // The pointer pushes the grains away.
  particlePhysics: ParticlePhysics(
    gravityScale: 0,
    maxSpeed: 900,
    attractors: [
      Attractor(
        position: () => pointer,
        strength: -3600,
        radius: 110,
      ),
    ],
  ),
)

// Every frame, a spring pulls each grain home:
for (var i = 0; i < particles.length; i++) {
  final p = particles[i];
  p.currentVelocity +=
      (homes[i] - p.position) * (30 * dt);
  p.currentVelocity *= exp(-5 * dt);
}

// A new word only changes `homes`: the
// same grains fly to their new places.
// (The demo also picks `step` to get about
// one point for each grain.)''';

  @override
  State<WordToy> createState() => _WordToyState();
}

class _WordToyState extends State<WordToy> with SingleTickerProviderStateMixin {
  late final List<Particle> _particles;
  late final ParticlePhysics _physics;
  late final Ticker _springs;

  /// Where each grain belongs; empty until the first word is sampled.
  List<Offset> _homes = const [];
  Size _size = Size.zero;
  Size _sampledSize = Size.zero;
  String _sampledWord = '';
  int _request = 0;

  Offset _pointer = _nowhere;
  Duration _lastTick = Duration.zero;

  @override
  void initState() {
    super.initState();
    _particles = List.generate(
      _grains,
      (i) => CircularParticle(
        radius: 1.3,
        // Grains are handed out left to right, so the word takes the
        // colors of the wordmark.
        color: _tint(i / (_grains - 1)),
        velocity: Offset.zero,
      ),
    );
    _physics = ParticlePhysics(
      gravityScale: 0,
      maxSpeed: 900,
      attractors: [
        Attractor(position: () => _pointer, strength: -3600, radius: 110),
      ],
    );
    _springs = createTicker(_pull)..start();
  }

  /// The accent gradient at [t], from violet at 0 to amber at 1.
  static Color _tint(double t) => t < 0.5
      ? Color.lerp(Pg.violet, Pg.pink, t * 2)!
      : Color.lerp(Pg.pink, Pg.amber, t * 2 - 1)!;

  @override
  void dispose() {
    _springs.dispose();
    super.dispose();
  }

  void _pull(Duration elapsed) {
    final dt =
        (elapsed - _lastTick).inMicroseconds / Duration.microsecondsPerSecond;
    _lastTick = elapsed;
    if (_homes.isEmpty || dt <= 0 || dt > 0.1) return;
    final keep = exp(-_damping * dt);
    for (var i = 0; i < _particles.length; i++) {
      final particle = _particles[i];
      particle.currentVelocity = (particle.currentVelocity +
              (_homes[i] - particle.position) * (_spring * dt)) *
          keep;
    }
  }

  /// Samples the word for the current canvas, unless that is what the
  /// grains are already showing.
  Future<void> _sample() async {
    final word = widget.word.trim();
    final size = _size;
    if (size.isEmpty || (word == _sampledWord && size == _sampledSize)) return;
    _sampledWord = word;
    _sampledSize = size;
    final request = ++_request;
    if (word.isEmpty) {
      // Nothing to spell: let the grains go where they like.
      _homes = const [];
      return;
    }

    var style = GoogleFonts.spaceGrotesk(
      fontSize: 200,
      fontWeight: FontWeight.w700,
    );
    try {
      // The glyphs must be there before they are measured and sampled.
      await GoogleFonts.pendingFonts([style]);
    } on Object {
      // No network: the fallback font spells the word just as well.
    }
    if (!mounted || request != _request) return;

    // As big as fits the canvas.
    final painter = TextPainter(
      text: TextSpan(text: word, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    final fit = min(
      size.width * 0.84 / painter.width,
      size.height * 0.5 / painter.height,
    );
    painter.dispose();
    style = style.copyWith(fontSize: 200 * min(fit, 1.5));

    // Sample finely to learn how much ink there is, then again at the
    // smallest whole stride that gives no more points than grains: an even
    // lattice reads better than a dense one thinned at random.
    final ink =
        await ParticleShapeSampler.fromText(word, style: style, step: 2);
    if (!mounted || request != _request || ink.isEmpty) return;
    final stride = max(2, (2 * sqrt(ink.length / _grains)).ceil());
    final points = await ParticleShapeSampler.fromText(
      word,
      style: style,
      step: stride.toDouble(),
    );
    if (!mounted || request != _request || points.isEmpty) return;
    final homes = ParticleShapeSampler.centered(points, size)
      ..sort((a, b) => a.dx.compareTo(b.dx));
    // Hand the points out in order; where there are fewer points than
    // grains, neighbours share one.
    _homes = [
      for (var i = 0; i < _grains; i++) homes[i * homes.length ~/ _grains],
    ];
  }

  void _track(PointerEvent event) => _pointer = event.localPosition;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _size = constraints.biggest;
        _sample();
        return MouseRegion(
          onExit: (_) => _pointer = _nowhere,
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: _track,
            onPointerMove: _track,
            onPointerHover: _track,
            onPointerUp: (_) => _pointer = _nowhere,
            onPointerCancel: (_) => _pointer = _nowhere,
            child: Particles(
              particles: _particles,
              particlePhysics: _physics,
            ),
          ),
        );
      },
    );
  }
}
