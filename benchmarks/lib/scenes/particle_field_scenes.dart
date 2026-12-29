import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:particle_field/particle_field.dart';

import '../scenario.dart';

const _package = 'particle_field';

/// A white disc drawn once at start-up, used as the single sprite frame.
///
/// particle_field draws sprites only; its `ImageFrameProvider` interface is
/// the documented way to supply frames that do not come from an image file.
class _DiscSprite with ImageFrameProvider {
  _DiscSprite() {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawCircle(
      const Offset(extent / 2, extent / 2),
      discRadius,
      Paint()..color = Colors.white,
    );
    final picture = recorder.endRecording();
    _image = picture.toImageSync(extent.toInt(), extent.toInt());
    picture.dispose();
  }

  /// Sprite size in pixels. A 4 px radius particle on a 2x display covers
  /// 16 px, so the disc is never magnified.
  static const double extent = 32;
  static const double discRadius = 15;

  late final ui.Image _image;

  @override
  ui.Image get image => _image;

  @override
  bool get isReady => true;

  @override
  int get length => 1;

  @override
  Rect getFrame(int index) => const Rect.fromLTWH(0, 0, extent, extent);

  void dispose() => _image.dispose();
}

class _Field extends StatefulWidget {
  const _Field(this.count);

  final int count;

  @override
  State<_Field> createState() => _FieldState();
}

class _FieldState extends State<_Field> {
  final _sprite = _DiscSprite();
  final _rng = Random(1);
  Duration _last = Duration.zero;

  @override
  void dispose() {
    _sprite.dispose();
    super.dispose();
  }

  // The package only renders: the list is filled on the first tick (when the
  // canvas size is known) and moved on every later one, as its README shows.
  // Every entry of `controller.particles` is drawn each frame in one
  // drawAtlas call (particle_field.dart, paint), so the list length is the
  // particle count.
  void _fill(List<Particle> particles, Size size) {
    for (var i = 0; i < widget.count; i++) {
      final radius = 1 + _rng.nextDouble() * 3;
      particles.add(Particle(
        x: _rng.nextDouble() * size.width,
        y: _rng.nextDouble() * size.height,
        scale: radius / _DiscSprite.discRadius,
        color: Color.fromRGBO(255, 255, 255, 0.4 + _rng.nextDouble() * 0.6),
        // Pixels per second; the package's own `update()` would add this
        // per frame.
        vx: (_rng.nextDouble() - 0.5) * 80,
        vy: (_rng.nextDouble() - 0.5) * 80,
      ));
    }
  }

  void _tick(ParticleController controller, Duration elapsed, Size size) {
    final particles = controller.particles;
    if (particles.isEmpty) {
      _fill(particles, size);
      _last = elapsed;
      return;
    }
    var dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    if (dt > 0.1) dt = 0.1;
    final width = size.width, height = size.height;
    for (var i = 0; i < particles.length; i++) {
      final p = particles[i];
      // Wrap around the edges.
      var x = p.x + p.vx * dt, y = p.y + p.vy * dt;
      if (x < 0) {
        x += width;
      } else if (x > width) {
        x -= width;
      }
      if (y < 0) {
        y += height;
      } else if (y > height) {
        y -= height;
      }
      p.x = x;
      p.y = y;
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: ParticleField(
        spriteSheet: _sprite,
        origin: Alignment.topLeft,
        onTick: _tick,
      ),
    );
  }
}

Scenario _circles(int count) => Scenario(
      package: _package,
      scene: 'circles',
      count: count,
      note: 'renderer only: the package draws a sprite per particle, the '
          'movement loop is benchmark code; discs are a 32 px sprite',
      build: () => _Field(count),
    );

final particleFieldScenarios = <Scenario>[
  for (final n in const [1000, 5000, 10000, 20000]) _circles(n),
];
