// Letting go of what every engine shares — the sprite sheet and the
// pictures of text — as the engine does when memory is short: nothing of
// it stays behind, and whatever is still on screen draws again.
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';
import 'package:particles_flutter/src/component/particle_line.dart';
import 'package:particles_flutter/src/painters/caches.dart';
import 'package:particles_flutter/src/painters/image_atlas.dart';
import 'package:particles_flutter/src/painters/particle_painter.dart';
import 'package:particles_flutter/src/painters/sprite_batch.dart';

import 'support/painters.dart';
import 'support/pictures.dart';

Offset _cell(int i) => Offset(14.0 + (i % 8) * 30, 14.0 + (i ~/ 8) * 30);

/// Forty letters, ten different ones.
List<Particle> _letters() => [
      for (var i = 0; i < 40; i++)
        TextParticle(
          text: String.fromCharCode(65 + i % 10),
          fontSize: 14,
          velocity: Offset.zero,
          startPosition: _cell(i),
        ),
    ];

/// The shader the last `drawVertices` call of [calls] filled its triangles
/// with.
ui.ImageShader _lastShader(List<RecordedInvocation> calls) => calls
    .lastWhere((c) => c.invocation.memberName == #drawVertices)
    .invocation
    .positionalArguments
    .whereType<Paint>()
    .single
    .shader! as ui.ImageShader;

void main() {
  test('the sprite sheet goes, and the shader made from it', () {
    final dots = [
      for (var i = 0; i < 40; i++)
        CircularParticle(
          radius: 3,
          color: Colors.white,
          velocity: Offset.zero,
          startPosition: _cell(i),
        ),
    ];
    const style = ConnectionStyle(maxDistance: 400, color: Colors.white);
    // Rectangles and lines are filled with the sheet by a shader.
    final painter = ParticlePainter(
      particles: [
        for (var i = 0; i < 40; i++)
          RectangularParticle(
            width: 6,
            height: 8,
            color: Colors.white,
            velocity: Offset.zero,
            startPosition: _cell(i),
          ),
      ],
      lines: [
        for (var i = 0; i + 1 < 40; i++)
          ParticleLine(dots[i], dots[i + 1], 20, style),
      ],
    );
    var calls = record(painter);
    expect(drawing(calls), [#drawVertices, #drawVertices]);
    final shader = _lastShader(calls);
    final sheet = SpriteSheet.instance.image;
    expect(shader.debugDisposed, isFalse);

    releaseParticleCaches();
    expect(sheet.debugDisposed, isTrue);
    expect(shader.debugDisposed, isTrue,
        reason: 'it would keep the pixels of the sheet alive');

    // The next paint builds both again.
    calls = record(painter);
    expect(drawing(calls), [#drawVertices, #drawVertices]);
    final next = _lastShader(calls);
    expect(identical(next, shader), isFalse);
    expect(next.debugDisposed, isFalse);
    expect(SpriteSheet.instance.image.debugDisposed, isFalse);
    expect(identical(_lastShader(record(painter)), next), isTrue,
        reason: 'and keeps them');
  });

  test('resetting the sheet twice, or before it was used, is harmless', () {
    SpriteSheet.reset();
    SpriteSheet.reset();
    expect(SpriteSheet.instance.image.debugDisposed, isFalse);
  });

  test('the pictures of text go; the atlas forgets them after a while', () {
    final letters = _letters();
    final painter = ParticlePainter(particles: letters, lines: const []);
    addTearDown(() => ImageAtlas.release(letters));
    record(painter);
    expect(drawing(record(painter)), [#drawVertices]);
    final atlas = ImageAtlas.of(letters);
    expect(atlas.length, 10);
    final old = [for (final p in letters.cast<TextParticle>()) p.glyphImage];

    releaseParticleCaches();
    expect([for (final picture in old) picture.debugDisposed],
        everyElement(isTrue));

    // New pictures, batched again from their second paint on. The copies
    // of the old ones are still in the atlas...
    record(painter);
    expect(drawing(record(painter)), [#drawVertices]);
    expect(atlas.length, 20);
    // ...until they have not been drawn for a few seconds of frames.
    for (var i = 0; i < 250; i++) {
      record(painter);
    }
    expect(atlas.length, 10);
    expect(drawing(record(painter)), [#drawVertices]);
  });
}
