// Renders the demo site's brand images: the social card (og.png), the
// favicon and the PWA icons.
//
// Not a test (and not named *_test.dart): it uses the test harness only
// because that gives deterministic offscreen rendering.
//
//   flutter test tool/render_brand.dart
//
// Writes into example/web/. Fonts are read from the local machine; where
// one is missing the text falls back to the test font.
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';

const _ink = Color(0xFF1C1A17);
const _paper = Color(0xFFF7F4EE);
const _rust = Color(0xFFD98C5F);

Future<void> _loadFont(String family, List<String> candidates) async {
  for (final path in candidates) {
    final file = File(path);
    if (!file.existsSync()) continue;
    final loader = FontLoader(family)
      ..addFont(Future.value(ByteData.view(file.readAsBytesSync().buffer)));
    await loader.load();
    return;
  }
}

Future<void> _capture(
  WidgetTester tester,
  GlobalKey key,
  String path,
) async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    File(path)
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

/// The mark: a small constellation, drawn by hand so it is identical at
/// every size.
class _Mark extends CustomPainter {
  const _Mark({required this.inset});

  /// Fraction of the canvas kept clear around the figure (maskable icons
  /// need their content inside the middle 80%).
  final double inset;

  static const _stars = <Offset>[
    Offset(0.14, 0.70),
    Offset(0.36, 0.34),
    Offset(0.58, 0.60),
    Offset(0.84, 0.22),
    Offset(0.80, 0.80),
  ];
  static const _links = <(int, int)>[(0, 1), (1, 2), (2, 3), (2, 4), (0, 2)];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = _ink);
    final box = Rect.fromLTWH(
      size.width * inset,
      size.height * inset,
      size.width * (1 - 2 * inset),
      size.height * (1 - 2 * inset),
    );
    Offset at(Offset unit) =>
        Offset(box.left + unit.dx * box.width, box.top + unit.dy * box.height);
    final unit = box.width;
    final line = Paint()
      ..color = _paper.withValues(alpha: 0.42)
      ..strokeWidth = max(1, unit * 0.022)
      ..strokeCap = StrokeCap.round;
    for (final (a, b) in _links) {
      canvas.drawLine(at(_stars[a]), at(_stars[b]), line);
    }
    for (var i = 0; i < _stars.length; i++) {
      final hero = i == 2;
      canvas.drawCircle(
        at(_stars[i]),
        unit * (hero ? 0.105 : 0.062),
        Paint()..color = hero ? _rust : _paper,
      );
    }
  }

  @override
  bool shouldRepaint(_Mark oldDelegate) => false;
}

void main() {
  const out = 'example/web';

  setUpAll(() async {
    await _loadFont('BrandSerif', [
      '/System/Library/Fonts/Supplemental/Georgia Bold.ttf',
      '/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf',
    ]);
    await _loadFont('BrandSerifItalic', [
      '/System/Library/Fonts/Supplemental/Georgia Italic.ttf',
      '/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf',
    ]);
    await _loadFont('BrandMono', [
      '/System/Library/Fonts/Menlo.ttc',
      '/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf',
    ]);
  });

  for (final (name, pixels, inset) in const [
    ('favicon.png', 64, 0.12),
    ('icons/Icon-192.png', 192, 0.14),
    ('icons/Icon-512.png', 512, 0.14),
    ('icons/Icon-maskable-192.png', 192, 0.22),
    ('icons/Icon-maskable-512.png', 512, 0.22),
  ]) {
    testWidgets('icon $name', (tester) async {
      tester.view.physicalSize = Size.square(pixels.toDouble());
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: CustomPaint(
          size: Size.square(pixels.toDouble()),
          painter: _Mark(inset: inset),
        ),
      ));
      await _capture(tester, key, '$out/$name');
    });
  }

  testWidgets('social card og.png', (tester) async {
    tester.view.physicalSize = const Size(1200, 630);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: RepaintBoundary(
        key: key,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF070912), Color(0xFF171A3A)],
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ParticleEffect.starfield(seed: 3, count: 170),
              // The show plays on the right, clear of the type.
              const Positioned(
                left: 520,
                top: 0,
                right: 0,
                bottom: 0,
                child:
                    ParticleEffect.fireworks(seed: 21, count: 90, scale: 1.5),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(72, 0, 0, 0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'FLUTTER PACKAGE  ·  PUB.DEV',
                      style: TextStyle(
                        fontFamily: 'BrandMono',
                        fontSize: 20,
                        letterSpacing: 3,
                        color: _rust,
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'particles_flutter',
                      style: TextStyle(
                        fontFamily: 'BrandSerif',
                        fontSize: 84,
                        height: 1,
                        color: _paper,
                      ),
                    ),
                    const SizedBox(height: 22),
                    const Text(
                      'Confetti, snow, fireworks, rain\nand starfields — in one line.',
                      style: TextStyle(
                        fontFamily: 'BrandSerifItalic',
                        fontSize: 34,
                        height: 1.28,
                        color: Color(0xFFCFC9BA),
                      ),
                    ),
                    const SizedBox(height: 34),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0xFF0B0D1A),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0x33FFFFFF)),
                      ),
                      child: const Padding(
                        padding:
                            EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                        child: Text(
                          'const ParticleEffect.fireworks()',
                          style: TextStyle(
                            fontFamily: 'BrandMono',
                            fontSize: 24,
                            color: Color(0xFFEDE9DF),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ));
    await tester.pump();
    // Run the show until several shells are in the air at once.
    final seconds = double.parse(Platform.environment['OG_SECONDS'] ?? '3.3');
    for (var i = 0; i < (seconds * 60).round(); i++) {
      await tester.pump(const Duration(microseconds: 16667));
    }
    await _capture(tester, key, '$out/og.png');
  });
}
