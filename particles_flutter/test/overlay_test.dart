// showConfetti / showParticleEffect: effects that play above the app and
// clean up after themselves.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';

Future<void> _run(WidgetTester tester, double seconds) async {
  final ticks = (seconds * 30).round();
  for (var i = 0; i < ticks; i++) {
    await tester.pump(const Duration(microseconds: 33333));
  }
}

int _alive(WidgetTester tester) => tester
    .widget<Particles>(find.byType(Particles))
    .burstEmitters
    .expand((e) => e.particles)
    .where((p) => !p.isExpired)
    .length;

/// An app with one button that runs [onPressed] with a context below the
/// navigator.
Widget _app(void Function(BuildContext context) onPressed) => MaterialApp(
      home: Scaffold(
        body: Center(
          child: Builder(
            builder: (context) => FilledButton(
              onPressed: () => onPressed(context),
              child: const Text('Celebrate'),
            ),
          ),
        ),
      ),
    );

void main() {
  testWidgets('showConfetti plays over the screen and removes itself',
      (tester) async {
    ParticleOverlayHandle? handle;
    var done = false;
    await tester.pumpWidget(_app((context) {
      handle = showConfetti(context, seed: 1)..done.then((_) => done = true);
    }));
    expect(find.byType(ParticleEffect), findsNothing);

    await tester.tap(find.text('Celebrate'));
    await tester.pump();
    expect(find.byType(ParticleEffect), findsOneWidget);
    expect(handle!.isActive, isTrue);
    // It covers the whole screen.
    expect(tester.getSize(find.byType(Particles)), const Size(800, 600));

    await _run(tester, 1);
    expect(_alive(tester), greaterThan(100));

    // The longest piece lives 5 seconds; afterwards the overlay is gone.
    await _run(tester, 5);
    expect(find.byType(ParticleEffect), findsNothing);
    expect(handle!.isActive, isFalse);
    expect(done, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the overlay never blocks the app underneath', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_app((context) {
      taps++;
      showConfetti(context);
    }));
    await tester.tap(find.text('Celebrate'));
    await _run(tester, 0.5);
    await tester.tap(find.text('Celebrate'));
    await _run(tester, 0.5);
    expect(taps, 2);
    // Two volleys, each in its own overlay entry.
    expect(find.byType(ParticleEffect), findsNWidgets(2));
    await _run(tester, 6);
    expect(find.byType(ParticleEffect), findsNothing);
  });

  testWidgets('showConfetti(at:) pops at that point of the screen',
      (tester) async {
    await tester.pumpWidget(_app((context) {
      showConfetti(context, at: const Offset(200, 450), seed: 3);
    }));
    await tester.tap(find.text('Celebrate'));
    await tester.pump();
    final effect = tester.widget<ParticleEffect>(find.byType(ParticleEffect));
    expect(effect.style, ConfettiStyle.burst);
    expect(
        effect.origin.alongSize(const Size(800, 600)).dx, closeTo(200, 0.01));
    expect(
        effect.origin.alongSize(const Size(800, 600)).dy, closeTo(450, 0.01));

    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    final pieces = tester
        .widget<Particles>(find.byType(Particles))
        .burstEmitters
        .expand((e) => e.particles)
        .toList();
    expect(pieces, isNotEmpty);
    for (final piece in pieces) {
      expect((piece.position - const Offset(200, 450)).distance, lessThan(80));
    }
    await _run(tester, 6);
    expect(find.byType(ParticleEffect), findsNothing);
  });

  testWidgets('burst style without a point pops from the calling widget',
      (tester) async {
    await tester.pumpWidget(_app((context) {
      showConfetti(context, style: ConfettiStyle.burst);
    }));
    final button = tester.getCenter(find.byType(FilledButton));
    await tester.tap(find.text('Celebrate'));
    await tester.pump();
    final effect = tester.widget<ParticleEffect>(find.byType(ParticleEffect));
    final origin = effect.origin.alongSize(const Size(800, 600));
    expect((origin - button).distance, lessThan(1));
    await _run(tester, 6);
  });

  testWidgets('showConfetti passes its options on', (tester) async {
    final star = ParticlePaths.star(radius: 6);
    await tester.pumpWidget(_app((context) {
      showConfetti(
        context,
        count: 20,
        colors: const [Color(0xFF00FF00)],
        shapes: [star],
        scale: 2,
      );
    }));
    await tester.tap(find.text('Celebrate'));
    await _run(tester, 0.2);
    final pieces = tester
        .widget<Particles>(find.byType(Particles))
        .burstEmitters
        .expand((e) => e.particles)
        .toList();
    expect(pieces, hasLength(20));
    for (final piece in pieces) {
      expect(piece, isA<ConfettiParticle>());
      expect((piece as ConfettiParticle).path, same(star));
      expect(piece.color, const Color(0xFF00FF00));
    }
    await _run(tester, 6);
  });

  testWidgets('an ambient effect stays for its duration, then fades out',
      (tester) async {
    ParticleOverlayHandle? handle;
    await tester.pumpWidget(_app((context) {
      handle = showParticleEffect(
        context,
        const ParticleEffect.snow(),
        duration: const Duration(seconds: 2),
      );
    }));
    await tester.tap(find.text('Celebrate'));
    await tester.pump();
    await _run(tester, 1.9);
    expect(find.byType(ParticleEffect), findsOneWidget);
    expect(handle!.isActive, isTrue);

    // Fading: still there, partly transparent.
    await _run(tester, 0.3);
    expect(find.byType(ParticleEffect), findsOneWidget);
    final fade = tester.widget<FadeTransition>(find.ancestor(
      of: find.byType(ParticleEffect),
      matching: find.byType(FadeTransition),
    ));
    expect(fade.opacity.value, inExclusiveRange(0, 1));

    await _run(tester, 0.4);
    expect(find.byType(ParticleEffect), findsNothing);
    expect(handle!.isActive, isFalse);
  });

  testWidgets('without a duration an ambient effect stays five seconds',
      (tester) async {
    await tester.pumpWidget(_app((context) {
      showParticleEffect(context, const ParticleEffect.fireworks());
    }));
    await tester.tap(find.text('Celebrate'));
    await tester.pump();
    await _run(tester, 4.8);
    expect(find.byType(ParticleEffect), findsOneWidget);
    await _run(tester, 0.8);
    expect(find.byType(ParticleEffect), findsNothing);
  });

  testWidgets('dismiss ends the effect early, with or without a fade',
      (tester) async {
    final handles = <ParticleOverlayHandle>[];
    await tester.pumpWidget(_app((context) {
      handles.add(showParticleEffect(
        context,
        const ParticleEffect.snow(),
        duration: const Duration(minutes: 5),
      ));
    }));
    await tester.tap(find.text('Celebrate'));
    await _run(tester, 0.5);

    handles.single.dismiss(fade: false);
    await tester.pump();
    expect(find.byType(ParticleEffect), findsNothing);
    expect(handles.single.isActive, isFalse);
    // A second dismiss is harmless.
    handles.single.dismiss();

    await tester.tap(find.text('Celebrate'));
    await _run(tester, 0.5);
    handles.last.dismiss();
    await _run(tester, 0.2);
    expect(find.byType(ParticleEffect), findsOneWidget, reason: 'fading');
    await _run(tester, 0.4);
    expect(find.byType(ParticleEffect), findsNothing);
    await expectLater(handles.last.done, completes);
  });

  testWidgets('dismissing straight away never shows the effect for long',
      (tester) async {
    await tester.pumpWidget(_app((context) {
      showConfetti(context).dismiss(fade: false);
    }));
    await tester.tap(find.text('Celebrate'));
    await tester.pump();
    await tester.pump();
    expect(find.byType(ParticleEffect), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tearing the app down mid-effect leaves nothing behind',
      (tester) async {
    ParticleOverlayHandle? handle;
    await tester.pumpWidget(_app((context) {
      handle = showConfetti(context);
    }));
    await tester.tap(find.text('Celebrate'));
    await _run(tester, 0.5);
    await tester.pumpWidget(const SizedBox());
    expect(handle!.isActive, isFalse);
    await expectLater(handle!.done, completes);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a context without an Overlay is reported clearly',
      (tester) async {
    late BuildContext bare;
    await tester.pumpWidget(Builder(builder: (context) {
      bare = context;
      return const SizedBox();
    }));
    expect(() => showConfetti(bare), throwsFlutterError);
  });
}
