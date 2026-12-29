// Renders the README preview frames for every ParticleEffect preset.
//
// Not a test (and not named *_test.dart): it uses the test harness only
// because that gives deterministic, frame-exact offscreen rendering.
//
//   flutter test tool/render_previews.dart
//   tool/make_gifs.sh            # frames -> doc/previews/*.gif
//
// Environment:
//   PREVIEW_ONLY=snow,confetti   render just these
//   PREVIEW_OUT=build/previews   output directory
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';

class Preview {
  const Preview(
    this.name,
    this.effect, {
    required this.background,
    this.seconds = 4,
    this.warmUp = 0,
    this.size = const Size(480, 300),
  });

  final String name;
  final Widget effect;
  final Gradient background;
  final double seconds;
  final double warmUp;
  final Size size;
}

const _night = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF0B1026), Color(0xFF1B2A4A)],
);
const _storm = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF1C2431), Color(0xFF3A4658)],
);
const _space = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF05060F), Color(0xFF12122B)],
);
const _forest = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF07130F), Color(0xFF12281C)],
);
const _ocean = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF0E7FB8), Color(0xFF063A63)],
);
const _fire = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF120806), Color(0xFF3A1206)],
);
const _paper = LinearGradient(
  colors: [Color(0xFFFFFFFF), Color(0xFFF4F1EA)],
);
const _ink = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF0F172A), Color(0xFF1E1B4B)],
);
const _blush = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF2A0F2E), Color(0xFF5B1A4A)],
);

const _dusk = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF243B55), Color(0xFF3F5E78)],
);
const _plum = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF1A1033), Color(0xFF3B1E5C)],
);

final previews = <Preview>[
  const Preview('fire', ParticleEffect.fire(seed: 7),
      background: _fire, seconds: 4, warmUp: 2),
  const Preview('hearts', ParticleEffect.hearts(seed: 7),
      background: _blush, warmUp: 5),
  const Preview('sparkles', ParticleEffect.sparkles(seed: 7),
      background: _plum, seconds: 4),
  const Preview('petals', ParticleEffect.petals(seed: 7, wind: 24),
      background: _dusk, seconds: 5),
  const Preview(
    'shooting_stars',
    Stack(
      fit: StackFit.expand,
      children: [
        ParticleEffect.starfield(seed: 7, count: 90),
        ParticleEffect.shootingStars(seed: 11),
      ],
    ),
    background: _space,
    seconds: 6,
    warmUp: 0.4,
  ),
  Preview(
    'confetti_shapes',
    ParticleEffect.confetti(
      seed: 7,
      shapes: [
        ParticlePaths.star(radius: 7),
        ParticlePaths.heart(radius: 7),
        ParticlePaths.polygon(radius: 6, sides: 3),
      ],
    ),
    background: _paper,
    seconds: 3.6,
  ),
  const Preview(
    'confetti_rain',
    ParticleEffect.confetti(seed: 7, style: ConfettiStyle.rain, count: 170),
    background: _paper,
    seconds: 4.2,
    warmUp: 0.4,
  ),
  const Preview('snow', ParticleEffect.snow(seed: 7), background: _night),
  const Preview('rain', ParticleEffect.rain(seed: 7, wind: -140),
      background: _storm, seconds: 3),
  const Preview('starfield', ParticleEffect.starfield(seed: 7),
      background: _space, seconds: 5),
  const Preview('fireflies', ParticleEffect.fireflies(seed: 7),
      background: _forest, seconds: 5),
  const Preview('bubbles', ParticleEffect.bubbles(seed: 7), background: _ocean),
  const Preview('embers', ParticleEffect.embers(seed: 7),
      background: _fire, warmUp: 4),
  const Preview('confetti', ParticleEffect.confetti(seed: 7),
      background: _paper, seconds: 3.6),
  const Preview(
    'confetti_burst',
    ParticleEffect.confetti(seed: 7, style: ConfettiStyle.burst),
    background: _paper,
    seconds: 3.6,
  ),
  const Preview('fireworks', ParticleEffect.fireworks(seed: 7),
      background: _space, seconds: 6, warmUp: 0.2),
  const Preview('network', ParticleEffect.network(seed: 7, interactive: false),
      background: _ink, seconds: 5),
  const Preview(
    'emoji',
    ParticleEffect.emoji(
      seed: 7,
      count: 18,
      emojis: ['❤️', '💖', '✨', '🎉'],
      rising: true,
      textStyle: TextStyle(fontFamily: 'PreviewEmoji'),
    ),
    background: _blush,
  ),
];

const _fps = 30;

void main() {
  final only = Platform.environment['PREVIEW_ONLY']?.split(',').toSet();
  final outRoot = Platform.environment['PREVIEW_OUT'] ?? 'build/previews';

  setUpAll(() async {
    // The test font draws every glyph as a box; load a real emoji font
    // where one is available so the emoji preview is recognisable.
    const candidates = [
      '/System/Library/Fonts/Apple Color Emoji.ttc',
      '/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf',
    ];
    for (final path in candidates) {
      final file = File(path);
      if (!file.existsSync()) continue;
      final loader = FontLoader('PreviewEmoji')
        ..addFont(Future.value(ByteData.view(file.readAsBytesSync().buffer)));
      await loader.load();
      break;
    }
  });

  for (final preview in previews) {
    if (only != null && !only.contains(preview.name)) continue;

    testWidgets('render ${preview.name}', (tester) async {
      tester.view.physicalSize = preview.size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final key = GlobalKey();
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: DefaultTextStyle(
            style: const TextStyle(fontFamily: 'PreviewEmoji'),
            child: RepaintBoundary(
              key: key,
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: preview.background),
                child: SizedBox.expand(child: preview.effect),
              ),
            ),
          ),
        ),
      );

      Future<void> advance(double seconds) async {
        final ticks = (seconds * 60).round();
        for (var i = 0; i < ticks; i++) {
          await tester.pump(const Duration(microseconds: 16667));
        }
      }

      await tester.pump();
      await advance(preview.warmUp);

      final dir = Directory('$outRoot/${preview.name}');
      if (dir.existsSync()) dir.deleteSync(recursive: true);
      dir.createSync(recursive: true);

      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final frames = (preview.seconds * _fps).round();
      for (var frame = 0; frame < frames; frame++) {
        await advance(1 / _fps);
        await tester.runAsync(() async {
          final image = await boundary.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          File('${dir.path}/f_${frame.toString().padLeft(4, '0')}.png')
              .writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      }
    });
  }
}
