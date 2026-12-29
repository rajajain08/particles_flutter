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
//   PREVIEW_SIZE=1200x800        render at this size instead of each
//                                preview's own (to see how a default
//                                looks on a big or a narrow canvas)
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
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
    this.pointer,
  });

  final String name;
  final Widget effect;
  final Gradient background;
  final double seconds;
  final double warmUp;
  final Size size;

  /// Where the mouse is [time] seconds into the preview on a canvas of
  /// [size] (`null`: it has left), for the effects that follow the
  /// pointer.
  final Offset? Function(double time, Size size)? pointer;
}

/// Shows [builder]'s widget for one word after the other, [every] seconds
/// each: the morph of ParticleEffect.text.
class _Cycle extends StatefulWidget {
  const _Cycle({
    required this.words,
    required this.builder,
    this.every = 2.2,
  });

  final List<String> words;
  final Widget Function(String word) builder;
  final double every;

  @override
  State<_Cycle> createState() => _CycleState();
}

class _CycleState extends State<_Cycle> {
  late final Timer _timer;
  var _index = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(
      Duration(milliseconds: (widget.every * 1000).round()),
      (_) => setState(() => _index = (_index + 1) % widget.words.length),
    );
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(widget.words[_index]);
}

/// A logo for the image preview: three overlapping discs on nothing.
Future<ImageProvider> _logo() async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  const colors = [Color(0xFFFF5C7A), Color(0xFFFFC857), Color(0xFF5CE1E6)];
  for (var i = 0; i < 3; i++) {
    final angle = -math.pi / 2 + i * 2 * math.pi / 3;
    canvas.drawCircle(
      Offset(100 + math.cos(angle) * 38, 104 + math.sin(angle) * 38),
      52,
      Paint()..color = colors[i].withValues(alpha: 0.94),
    );
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(200, 200);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  picture.dispose();
  image.dispose();
  return MemoryImage(bytes!.buffer.asUint8List());
}

late final ImageProvider _logoImage;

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

/// A slow sweep across the middle of the preview and back.
Offset? _sweep(double time, Size size, {double period = 3.2}) {
  final t = (time % period) / period;
  final across = t < 0.5 ? t * 2 : 2 - t * 2;
  return Offset(
    size.width * (0.08 + 0.84 * across),
    size.height * (0.5 + 0.16 * math.sin(time * 2.1)),
  );
}

/// A looping scribble, as a hand would draw one.
Offset? _scribble(double time, Size size) {
  // Rests for the last second, so the trail can be seen to die away.
  final t = math.min(time, 3.4);
  return Offset(
    size.width * (0.5 + 0.36 * math.sin(t * 2.3)),
    size.height * (0.5 + 0.3 * math.sin(t * 3.7 + 0.6)),
  );
}

const _sky = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF16213E), Color(0xFF2A3A63), Color(0xFF7A5C7E)],
);
const _velvet = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF0D0A1A), Color(0xFF221436)],
);
const _slate = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF14171C), Color(0xFF242A33)],
);

List<Preview> _newPreviews() => <Preview>[
      const Preview(
        'text',
        ParticleEffect.text(text: 'HELLO', seed: 7, fontFamily: 'PreviewSans'),
        background: _ink,
        seconds: 4,
      ),
      Preview(
        'text_morph',
        _Cycle(
          words: const ['HELLO', 'WORLD', 'PARTICLES', '2027'],
          builder: (word) => ParticleEffect.text(
            text: word,
            seed: 7,
            fontFamily: 'PreviewSans',
            colors: const [
              Color(0xFF7DD3FC),
              Color(0xFFA78BFA),
              Color(0xFFF472B6),
            ],
          ),
        ),
        background: _ink,
        seconds: 8.8,
      ),
      Preview(
        'text_pointer',
        const ParticleEffect.text(
            text: 'HELLO', seed: 7, fontFamily: 'PreviewSans'),
        background: _ink,
        warmUp: 2.2,
        seconds: 4.2,
        pointer: (time, size) => time > 3.3 ? null : _sweep(time, size),
      ),
      const Preview(
        'text_small',
        ParticleEffect.text(text: 'HELLO', seed: 7, fontFamily: 'PreviewSans'),
        background: _ink,
        size: Size(300, 160),
        seconds: 3,
      ),
      const Preview(
        'text_wide',
        ParticleEffect.text(text: 'HELLO', seed: 7, fontFamily: 'PreviewSans'),
        background: _ink,
        size: Size(1200, 420),
        seconds: 3,
      ),
      const Preview(
        'shape',
        ParticleEffect.shape(
          icon: Icons.favorite,
          seed: 7,
          colors: [Color(0xFFFF8FA3), Color(0xFFFF4D6D), Color(0xFFC9184A)],
        ),
        background: _blush,
        seconds: 4,
      ),
      Preview(
        'shape_image',
        // The image is made in setUpAll, after this list.
        Builder(
          builder: (_) => ParticleEffect.shape(image: _logoImage, seed: 7),
        ),
        background: _space,
        seconds: 4,
      ),
      const Preview(
        'swarm',
        ParticleEffect.swarm(seed: 7),
        background: _sky,
        warmUp: 6,
        seconds: 8,
      ),
      Preview(
        'swarm_pointer',
        const ParticleEffect.swarm(seed: 7),
        background: _sky,
        warmUp: 6,
        seconds: 6,
        pointer: (time, size) => _sweep(time, size, period: 4),
      ),
      const Preview('bokeh', ParticleEffect.bokeh(seed: 7),
          background: _velvet, warmUp: 6, seconds: 6),
      const Preview('smoke', ParticleEffect.smoke(seed: 7),
          background: _slate, warmUp: 5, seconds: 5),
      const Preview('smoke_light', ParticleEffect.smoke(seed: 7),
          background: _paper, warmUp: 5, seconds: 5),
      const Preview(
        'smoke_plume',
        ParticleEffect.smoke(seed: 7, origin: Alignment(0, 0.7)),
        background: _slate,
        warmUp: 5,
        seconds: 5,
      ),
      const Preview(
        'smoke_plume_light',
        ParticleEffect.smoke(seed: 7, origin: Alignment(0, 0.7)),
        background: _paper,
        warmUp: 5,
        seconds: 5,
      ),
      const Preview('warp', ParticleEffect.warp(seed: 7),
          background: _space, seconds: 5),
      Preview(
        'warp_accelerating',
        _Cycle(
          words: const ['0.3', '1', '4', '8'],
          every: 1.5,
          builder: (speed) =>
              ParticleEffect.warp(seed: 7, speed: double.parse(speed)),
        ),
        background: _space,
        seconds: 6,
      ),
      const Preview(
        'fireworks_plain',
        ParticleEffect.fireworks(seed: 7, rockets: false),
        background: _space,
        seconds: 6,
        warmUp: 0.2,
      ),
      const Preview(
        'trail',
        ParticleEffect.trail(seed: 7),
        background: _plum,
        seconds: 4.6,
        pointer: _scribble,
      ),
      const Preview(
        'trail_light',
        ParticleEffect.trail(seed: 7),
        background: _paper,
        seconds: 4.6,
        pointer: _scribble,
      ),
    ];

const _fps = 30;

void main() {
  final only = Platform.environment['PREVIEW_ONLY']?.split(',').toSet();
  final outRoot = Platform.environment['PREVIEW_OUT'] ?? 'build/previews';
  final forced = Platform.environment['PREVIEW_SIZE']?.split('x');
  final forcedSize = forced == null
      ? null
      : Size(double.parse(forced[0]), double.parse(forced[1]));

  setUpAll(() async {
    // The test font draws every glyph as a box. The Flutter SDK ships
    // Roboto and the Material icons; use them for the text and icon
    // previews.
    final root = Platform.environment['FLUTTER_ROOT'];
    if (root != null) {
      final fonts = '$root/bin/cache/artifacts/material_fonts';
      for (final (family, file) in const [
        ('PreviewSans', 'Roboto-Black.ttf'),
        ('MaterialIcons', 'MaterialIcons-Regular.otf'),
      ]) {
        final font = File('$fonts/$file');
        if (!font.existsSync()) continue;
        final loader = FontLoader(family)
          ..addFont(Future.value(ByteData.view(font.readAsBytesSync().buffer)));
        await loader.load();
      }
    }
    _logoImage = await _logo();

    // Load a real emoji font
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

  for (final preview in [...previews, ..._newPreviews()]) {
    if (only != null && !only.contains(preview.name)) continue;

    testWidgets('render ${preview.name}', (tester) async {
      final size = forcedSize ?? preview.size;
      tester.view.physicalSize = size;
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

      // The mouse, for the effects that follow it.
      final follow = preview.pointer;
      TestGesture? mouse;
      var clock = 0.0;
      Future<void> movePointer() async {
        if (follow == null) return;
        final at = follow(clock, size);
        if (at == null) {
          await mouse?.removePointer();
          mouse = null;
          return;
        }
        if (mouse == null) {
          mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
          await mouse!.addPointer(location: at);
        } else {
          await mouse!.moveTo(at);
        }
      }

      Future<void> advance(double seconds, {bool pointer = true}) async {
        final ticks = (seconds * 60).round();
        for (var i = 0; i < ticks; i++) {
          if (pointer) {
            clock += 1 / 60;
            await movePointer();
          }
          await tester.pump(const Duration(microseconds: 16667));
        }
      }

      await tester.pump();
      // Text, icons and images are turned into points off the frame
      // clock; give that the real time it needs.
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
      }
      await advance(preview.warmUp, pointer: false);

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
      await mouse?.removePointer();
    });
  }
}
