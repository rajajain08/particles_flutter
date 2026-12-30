import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:particles_flutter/particles_flutter.dart';

import 'package:example/app/top_bar.dart';
import 'package:example/effects/effect_catalog.dart';
import 'package:example/effects/effect_settings.dart';
import 'package:example/effects/effect_stage.dart';
import 'package:example/in_apps/mocks/campfire_mock.dart';
import 'package:example/in_apps/mocks/like_mock.dart';
import 'package:example/in_apps/mocks/live_mock.dart';
import 'package:example/in_apps/mocks/music_mock.dart';
import 'package:example/in_apps/mocks/order_mock.dart';
import 'package:example/in_apps/mocks/reward_mock.dart';
import 'package:example/in_apps/mocks/sign_in_mock.dart';
import 'package:example/in_apps/mocks/sleep_mock.dart';
import 'package:example/in_apps/mocks/weather_mock.dart';
import 'package:example/in_apps/mocks/welcome_mock.dart';
import 'package:example/main.dart';
import 'package:example/minimal.dart';
import 'package:example/widgets/code_panel.dart';
import 'package:example/widgets/controls.dart';
import 'package:example/widgets/phone_frame.dart';
import 'package:example/widgets/surfaces.dart';

const _sizes = {
  'desktop 1440x900': Size(1440, 900),
  'laptop 1024x768': Size(1024, 768),
  'phone 390x844': Size(390, 844),
  'small phone 360x640': Size(360, 640),
};

/// A few frames, so tickers run and layout problems surface.
Future<void> _frames(WidgetTester tester, [int count = 8]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// Taps the widget showing [label], scrolling it into view first.
Future<void> _tap(WidgetTester tester, String label) =>
    _press(tester, find.text(label), 'after tapping "$label"');

/// Taps the one widget [target] finds, scrolling it into view first.
Future<void> _press(WidgetTester tester, Finder target, String reason) async {
  expect(target, findsOneWidget);
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await _frames(tester);
  expect(tester.takeException(), isNull, reason: reason);
}

/// Picks an effect in the list (wide) or the row of chips (stacked). Its
/// title is shown a second time, as the heading of the inspector.
Future<void> _pick(WidgetTester tester, String title) async {
  final entry = find.text(title).first;
  await tester.ensureVisible(entry);
  await tester.pump();
  await tester.tap(entry);
  await _frames(tester);
  expect(tester.takeException(), isNull, reason: 'after picking "$title"');
}

/// Opens a section and waits until the one before it has faded out.
Future<void> _open(WidgetTester tester, Section section) async {
  await _tap(tester, section.label);
  await _frames(tester, 20);
  expect(tester.takeException(), isNull);
}

String _shownCode(WidgetTester tester) =>
    tester.widget<CodePanel>(find.byType(CodePanel).first).code;

/// Time for real asynchronous work to finish (decoding an image, turning a
/// word into points), then a few frames with what came of it.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump(const Duration(milliseconds: 16));
  }
  await _frames(tester);
  expect(tester.takeException(), isNull);
}

/// The slider labelled [label], with its name and its value.
Finder _control(String label) =>
    find.byWidgetPredicate((w) => w is SliderRow && w.label == label);

/// Drags the slider labelled [label] by [dx] pixels, scrolling it into
/// view first.
Future<void> _slide(WidgetTester tester, String label, double dx) async {
  final slider = find.descendant(
    of: _control(label),
    matching: find.byType(Slider),
  );
  expect(slider, findsOneWidget, reason: 'the slider "$label"');
  await tester.ensureVisible(slider);
  await tester.pump();
  await tester.drag(slider, Offset(dx, 0));
  await _frames(tester);
  expect(tester.takeException(), isNull, reason: 'after sliding "$label"');
}

/// Moves a mouse across the widget [target] finds, and a finger after it.
Future<void> _sweep(WidgetTester tester, Finder target) async {
  final box = tester.getRect(target);
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: box.centerLeft + const Offset(20, 0));
  for (var i = 1; i <= 6; i++) {
    await mouse.moveTo(Offset.lerp(box.centerLeft, box.centerRight, i / 7)!);
    await tester.pump(const Duration(milliseconds: 16));
  }
  await mouse.removePointer();
  await tester.dragFrom(box.center, Offset(box.width / 5, box.height / 6));
  await _frames(tester);
  expect(tester.takeException(), isNull, reason: 'after a pointer went by');
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  for (final MapEntry(key: name, value: size) in _sizes.entries) {
    group(name, () {
      Future<void> pumpApp(WidgetTester tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(const PlaygroundApp());
        await _frames(tester);
        expect(tester.takeException(), isNull);
      }

      testWidgets('every effect can be selected and fired', (tester) async {
        await pumpApp(tester);
        expect(effectSpecs, hasLength(23));
        for (final spec in effectSpecs) {
          await _pick(tester, spec.title);
          expect(
            _shownCode(tester),
            contains('ParticleEffect.${spec.constructor}('),
          );
          if (spec.fireLabel != null) await _tap(tester, spec.fireLabel!);
        }
      });

      testWidgets('a control changes the running effect and its code',
          (tester) async {
        await pumpApp(tester);
        await _pick(tester, 'Snow');
        expect(_shownCode(tester), 'const ParticleEffect.snow()');

        final effect = find.byWidgetPredicate(
          (widget) => widget.runtimeType.toString() == 'ParticleEffect',
        );
        final before = tester.state(effect);
        await _tap(tester, 'Speed');
        final speed = find.byType(Slider).at(1);
        await tester.ensureVisible(speed);
        await tester.pump();
        await tester.drag(speed, const Offset(60, 0));
        await _frames(tester);

        expect(_shownCode(tester), contains('speed: '));
        // The same State: the effect was changed in place, not rebuilt.
        expect(tester.state(effect), same(before));
        expect(tester.takeException(), isNull);
      });

      testWidgets('the effects of 3.6 take every option of theirs',
          (tester) async {
        await pumpApp(tester);
        final effect = find.byWidgetPredicate(
          (widget) => widget.runtimeType.toString() == 'ParticleEffect',
        );

        // Text: typing rewrites the word with the particles on stage.
        await _pick(tester, 'Text');
        await _settle(tester);
        expect(_shownCode(tester), contains("text: 'HELLO',"));
        final writing = tester.state(effect);
        await tester.enterText(find.byType(TextField), "it's 5");
        await _settle(tester);
        expect(_shownCode(tester), contains(r"text: 'it\'s 5',"));
        expect(tester.state(effect), same(writing));
        // Nothing to write is not an error: the particles leave.
        await tester.enterText(find.byType(TextField), '');
        await _settle(tester);
        expect(_shownCode(tester), contains("text: '',"));
        await tester.enterText(find.byType(TextField), 'OK');
        await _settle(tester);
        // The colors run through the word as a gradient.
        await _press(tester, find.byTooltip('Neon'), 'after picking Neon');
        expect(_shownCode(tester), contains('Color(0xFF7CF7FF),'));
        expect(tester.state(effect), same(writing));
        expect(find.text('auto'), findsNWidgets(2));
        await _slide(tester, 'Font size', 40);
        await _settle(tester);
        expect(_shownCode(tester), contains('fontSize: '));
        // The chip next to the value hands the size back to the effect.
        await _press(
          tester,
          find.descendant(
            of: _control('Font size'),
            matching: find.text('auto'),
          ),
          'after handing the font size back',
        );
        await _settle(tester);
        expect(_shownCode(tester), isNot(contains('fontSize')));
        await _tap(tester, 'Interactive');
        expect(_shownCode(tester), contains('interactive: false'));
        expect(find.text('Move the pointer through the letters'), findsNothing);
        await _tap(tester, 'Interactive');
        await _sweep(tester, find.byType(EffectStage));
        // A reset puts the first word back, in the field as on the stage.
        await _tap(tester, 'Reset');
        await _settle(tester);
        expect(_shownCode(tester), contains("text: 'HELLO',"));
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller!.text,
          'HELLO',
        );
        expect(tester.state(effect), same(writing));

        // Shape: every icon, and the image, which has to be decoded.
        await _pick(tester, 'Shape');
        await _settle(tester);
        expect(_shownCode(tester), contains('icon: Icons.favorite,'));
        final drawing = tester.state(effect);
        for (final source in shapeSources.skip(1)) {
          await _tap(tester, source.name);
          await _settle(tester);
          expect(_shownCode(tester), contains(source.code));
        }
        expect(
          _shownCode(tester),
          contains("image: AssetImage('assets/coin.png'),"),
        );
        await _tap(tester, 'Interactive');
        expect(_shownCode(tester), contains('interactive: false'));
        expect(tester.state(effect), same(drawing));

        await _pick(tester, 'Swarm');
        expect(_shownCode(tester), 'const ParticleEffect.swarm()');
        await _sweep(tester, find.byType(EffectStage));
        await _tap(tester, 'Interactive');
        expect(_shownCode(tester), contains('interactive: false'));
        expect(find.text('Move the pointer through the flock'), findsNothing);

        // Trail: the stage is what the pointer moves over.
        await _pick(tester, 'Trail');
        expect(_shownCode(tester), 'const ParticleEffect.trail()');
        expect(find.text('Move the pointer here'), findsOneWidget);
        await _sweep(tester, find.byType(EffectStage));
        await _slide(tester, 'Glints at once', 60);
        expect(_shownCode(tester), contains('count: '));
        await _sweep(tester, find.byType(EffectStage));

        await _pick(tester, 'Warp');
        expect(_shownCode(tester), 'const ParticleEffect.warp()');
        final flying = tester.state(effect);
        for (final origin in warpOrigins.skip(1)) {
          await _tap(tester, origin.name);
          expect(_shownCode(tester), contains('origin: ${origin.code}'));
        }
        await _tap(tester, warpOrigins.first.name);
        expect(_shownCode(tester), isNot(contains('origin')));
        // The far end of the slider is hyperspace.
        await _slide(tester, 'Speed', 400);
        final speed = RegExp(r'speed: ([\d.]+)').firstMatch(_shownCode(tester));
        expect(double.parse(speed![1]!), greaterThan(3));
        expect(tester.state(effect), same(flying));

        await _pick(tester, 'Bokeh');
        expect(_shownCode(tester), 'const ParticleEffect.bokeh()');
        await _slide(tester, 'Scale', 40);
        expect(_shownCode(tester), contains('scale: '));

        await _pick(tester, 'Smoke');
        expect(_shownCode(tester), 'const ParticleEffect.smoke()');
        expect(find.text('Spread'), findsNothing);
        await _tap(tester, 'Plume from one spot');
        expect(
          _shownCode(tester),
          contains('origin: Alignment.bottomCenter'),
        );
        expect(_shownCode(tester), isNot(contains('spread')));
        await _slide(tester, 'Spread', 30);
        expect(_shownCode(tester), contains('spread: 0.'));
        await _slide(tester, 'Wind', -60);
        expect(_shownCode(tester), contains('wind: -'));
        // Back to the wind the effect has by itself.
        await _tap(tester, 'default');
        expect(_shownCode(tester), isNot(contains('wind')));
        await _tap(tester, 'Plume from one spot');
        expect(_shownCode(tester), 'const ParticleEffect.smoke()');
      });

      testWidgets('fireworks take rockets, the network a pointer mode',
          (tester) async {
        await pumpApp(tester);
        final stage = find.byType(EffectStage);

        expect(_shownCode(tester), isNot(contains('rockets')));
        await _tap(tester, 'On');
        expect(_shownCode(tester), contains('rockets: true,'));
        // With rockets a shell is on its way for a while before it bursts.
        await tester.tapAt(tester.getCenter(stage));
        await _frames(tester, 70);
        await _tap(tester, 'Off');
        expect(_shownCode(tester), contains('rockets: false,'));
        await tester.tapAt(tester.getCenter(stage));
        await _frames(tester, 20);
        await _tap(tester, 'Auto');
        expect(_shownCode(tester), isNot(contains('rockets')));
        expect(tester.takeException(), isNull);

        await _pick(tester, 'Network');
        expect(_shownCode(tester), 'const ParticleEffect.network()');
        for (final mode in const ['Attract', 'Swirl']) {
          await _tap(tester, mode);
          expect(
            _shownCode(tester),
            contains('pointerMode: PointerMode.${mode.toLowerCase()}'),
          );
          await _sweep(tester, stage);
        }
        await _tap(tester, 'Lines to pointer');
        expect(_shownCode(tester), contains('connectPointer: true'));
        await _sweep(tester, stage);
        await _tap(tester, 'Repel');
        expect(_shownCode(tester), isNot(contains('pointerMode')));
        await _sweep(tester, stage);
        // Without the pointer there is nothing for the two to do.
        await _tap(tester, 'Interactive');
        expect(_shownCode(tester), contains('interactive: false'));
        expect(_shownCode(tester), isNot(contains('connectPointer')));
        expect(find.text('Lines to pointer'), findsNothing);
      });

      testWidgets('the stage can be paused, and can take the whole width',
          (tester) async {
        await pumpApp(tester);
        final stage = find.byType(EffectStage);
        final width = tester.getSize(stage).width;

        await tester.tap(find.byTooltip('Pause'));
        await _frames(tester);
        expect(find.byTooltip('Resume'), findsOneWidget);

        // Only the wide layout has side panels to hide.
        final hide = find.byTooltip('Hide panels');
        if (size.width >= 900) {
          await tester.tap(hide);
          await _frames(tester);
          expect(tester.getSize(stage).width, greaterThan(width));
          await tester.tap(find.byTooltip('Show panels'));
          await _frames(tester);
          expect(tester.getSize(stage).width, width);
        } else {
          expect(hide, findsNothing);
        }
        expect(tester.takeException(), isNull);
      });

      testWidgets('the copy button copies the code that is shown',
          (tester) async {
        String? copied;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              copied = (call.arguments as Map)['text'] as String;
            }
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null),
        );

        await pumpApp(tester);
        await _pick(tester, 'Rain');
        await _tap(tester, 'Copy');
        expect(copied, 'const ParticleEffect.rain()');
        expect(find.text('Copied'), findsOneWidget);
        // The label goes back by itself, leaving no timer behind.
        await tester.pump(const Duration(seconds: 2));
        expect(find.text('Copy'), findsOneWidget);
      });

      testWidgets('every section opens', (tester) async {
        await pumpApp(tester);
        for (final section in Section.values) {
          await _open(tester, section);
        }
        await _open(tester, Section.stress);
        for (final label in const ['Glow', 'Confetti', 'Snow', '20k']) {
          await _tap(tester, label);
        }
        await _tap(tester, 'Batched drawing');
        expect(_shownCode(tester), contains('batchingEnabled = false'));

        await _open(tester, Section.engine);
        for (final label in const [
          'Morph',
          'Flock',
          'Bounce',
          'Comets',
          'Follow',
        ]) {
          await _tap(tester, label);
        }
      });

      testWidgets('every toy of the engine runs, and answers its controls',
          (tester) async {
        await pumpApp(tester);
        await _open(tester, Section.engine);
        final stage = find.byType(Stage);

        // Follow: ParticleInteraction in each of its modes.
        expect(_shownCode(tester), contains('mode: PointerMode.attract,'));
        expect(_shownCode(tester), contains('connectPointer: true,'));
        final engine = tester.state(find.byType(Particles));
        await _sweep(tester, stage);
        await _slide(tester, 'Strength', 80);
        expect(_shownCode(tester), isNot(contains('strength: 900,')));
        await _tap(tester, 'Swirl');
        expect(_shownCode(tester), contains('mode: PointerMode.swirl,'));
        await _sweep(tester, stage);
        await _tap(tester, 'Repel');
        expect(_shownCode(tester), contains('mode: PointerMode.repel,'));
        // Repelling is not a force: it has no strength.
        expect(_shownCode(tester), isNot(contains('strength')));
        expect(find.text('Strength'), findsNothing);
        await _sweep(tester, stage);
        await _tap(tester, 'Lines to pointer');
        expect(_shownCode(tester), isNot(contains('connectPointer')));
        await _sweep(tester, stage);
        // The same engine all along: its options changed under it.
        expect(tester.state(find.byType(Particles)), same(engine));

        // Morph: targets and springs.
        await _tap(tester, 'Morph');
        await _settle(tester);
        expect(_shownCode(tester), contains('ParticleShapeSampler.fromText('));
        await tester.enterText(find.byType(TextField), '');
        await _settle(tester);
        await tester.enterText(find.byType(TextField), 'dart');
        await _settle(tester);
        expect(_shownCode(tester), contains("'dart',"));
        await _tap(tester, 'Heart');
        await _settle(tester);
        expect(_shownCode(tester), contains('ParticleShapeSampler.fromIcon('));
        expect(find.byType(TextField), findsNothing);
        await _tap(tester, 'Ring');
        // A tap on the stage moves on to the next shape.
        await tester.tapAt(tester.getCenter(stage));
        await _frames(tester);
        expect(_shownCode(tester), contains('i * 6 * pi / grains.length,'));
        await _slide(tester, 'Stiffness', 60);
        expect(_shownCode(tester), isNot(contains('spring: 30,')));
        await _slide(tester, 'Damping', 90);
        expect(_shownCode(tester), isNot(contains('springDamping: 0.60,')));
        await _sweep(tester, stage);
        final grains = tester.widget<Particles>(find.byType(Particles));
        expect(grains.particles.every((grain) => grain.target != null), isTrue);

        // Flock: every rule is a field the sliders write to.
        await _tap(tester, 'Flock');
        expect(_shownCode(tester), contains('onTick: flock.update,'));
        expect(_shownCode(tester), contains('alignToVelocity: true,'));
        for (final (label, argument, initial) in const [
          ('Separation', 'separation', '1.8'),
          ('Alignment', 'alignment', '1.0'),
          ('Cohesion', 'cohesion', '0.6'),
          ('Perception radius', 'perceptionRadius', '50'),
          ('Speed', 'maxSpeed', '150'),
        ]) {
          expect(_shownCode(tester), contains('  $argument: $initial,'));
          await _slide(tester, label, 70);
          expect(_shownCode(tester), isNot(contains('  $argument: $initial,')));
        }
        await _sweep(tester, stage);
        final birds = tester.widget<Particles>(find.byType(Particles));
        expect(birds.onTick, isNotNull);
        expect(birds.particles.every((bird) => bird.alignToVelocity), isTrue);

        // Bounce: the list the engine draws is edited while it runs.
        await _tap(tester, 'Bounce');
        expect(_shownCode(tester), contains('boundType: BoundType.bounce,'));
        final balls =
            tester.widget<Particles>(find.byType(Particles)).particles;
        expect(balls, hasLength(28));
        expect(find.text('28'), findsOneWidget);
        await tester.tapAt(tester.getCenter(stage));
        await _frames(tester);
        expect(balls, hasLength(34));
        expect(find.text('34'), findsOneWidget);
        await _slide(tester, 'Restitution', -60);
        expect(_shownCode(tester), isNot(contains('restitution: 0.70,')));
        await _slide(tester, 'Gravity', 80);
        expect(_shownCode(tester), isNot(contains('gravityScale: 900,')));
        await _tap(tester, 'Reset');
        expect(balls, hasLength(28));
        // None of the new balls was left where it was made, in a corner.
        final box = tester.getSize(find.byType(Particles));
        expect(
          balls.where((ball) => ball.position.distance < 1),
          isEmpty,
          reason: 'a canvas of $box',
        );
        expect(
          tester.widget<Particles>(find.byType(Particles)).particles,
          same(balls),
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('every mock screen in "In apps" builds and responds',
          (tester) async {
        await pumpApp(tester);
        await _open(tester, Section.inApps);
        // The list's own scrollable; the code panels inside it scroll too.
        final list = find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first;
        // Each mock, and something in it to press.
        final mocks = <Type, Finder>{
          OrderMock: find.text(r'Place order · $13.50'),
          LikeMock: find.byIcon(Icons.favorite_border_rounded),
          WelcomeMock: find.text('Next'),
          MusicMock: find.byIcon(Icons.pause_rounded),
          WeatherMock: find.text('Rain'),
          SignInMock: find.text('Sign in'),
          RewardMock: find.text('Claim 50 gems'),
          SleepMock: find.byIcon(Icons.pause_rounded),
          CampfireMock: find.text('Roaring'),
          LiveMock: find.text('🔥'),
        };
        for (final MapEntry(key: mock, value: button) in mocks.entries) {
          await tester.scrollUntilVisible(
            find.byType(mock),
            300,
            scrollable: list,
          );
          final target = find.descendant(
            of: find.byType(mock),
            matching: button,
          );
          expect(target, findsOneWidget, reason: '$mock');
          await tester.ensureVisible(target);
          await tester.pump();
          await tester.tap(target);
          await _frames(tester, 20);
          expect(tester.takeException(), isNull, reason: 'in $mock');
        }
        expect(find.byType(PhoneFrame), findsWidgets);
      });

      testWidgets('the welcome tour morphs its word, the player rests',
          (tester) async {
        await pumpApp(tester);
        await _open(tester, Section.inApps);
        final list = find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first;
        Finder inside(Type mock, Finder what) =>
            find.descendant(of: find.byType(mock), matching: what);
        Finder effectOf(Type mock) => inside(
              mock,
              find.byWidgetPredicate(
                (widget) => widget.runtimeType.toString() == 'ParticleEffect',
              ),
            );

        await tester.scrollUntilVisible(
          find.byType(WelcomeMock),
          300,
          scrollable: list,
        );
        await tester.ensureVisible(inside(WelcomeMock, find.text('Next')));
        await _settle(tester);
        final headline = tester.state(effectOf(WelcomeMock));
        // Through the pages and around to the first again.
        for (final button in const ['Next', 'Next', 'Get started']) {
          await tester.tap(inside(WelcomeMock, find.text(button)));
          await _settle(tester);
          expect(tester.state(effectOf(WelcomeMock)), same(headline));
        }
        expect(inside(WelcomeMock, find.text('Next')), findsOneWidget);

        await tester.scrollUntilVisible(
          find.byType(MusicMock),
          300,
          scrollable: list,
        );
        final pause = inside(MusicMock, find.byIcon(Icons.pause_rounded));
        await tester.ensureVisible(pause);
        await tester.pump();
        ParticleEffect lights() => tester.widget(effectOf(MusicMock));
        expect(lights().paused, isFalse);
        await tester.tap(pause);
        await _frames(tester);
        expect(lights().paused, isTrue);
        await tester
            .tap(inside(MusicMock, find.byIcon(Icons.play_arrow_rounded)));
        await _frames(tester);
        expect(lights().paused, isFalse);
        expect(tester.takeException(), isNull);
      });
    });
  }

  test('the catalog lists every effect once, in the order of EffectId', () {
    expect(
      [for (final spec in effectSpecs) spec.id],
      EffectId.values,
    );
    expect(
      {for (final spec in effectSpecs) spec.title},
      hasLength(EffectId.values.length),
    );
    // The effects of 3.6 that a first visit should not miss.
    final early = [for (final spec in effectSpecs.take(6)) spec.id];
    expect(
      early,
      containsAll([EffectId.text, EffectId.swarm, EffectId.trail]),
    );
    expect(early, containsAll([EffectId.confetti, EffectId.snow]));
  });

  group('effectCode', () {
    test('leaves out everything that is at its default', () {
      for (final spec in effectSpecs) {
        if (spec.firesOnDemand ||
            spec.id == EffectId.shootingStars ||
            spec.id == EffectId.images ||
            // These two cannot do without an argument.
            spec.id == EffectId.text ||
            spec.id == EffectId.shape) {
          continue;
        }
        expect(
          effectCode(spec, EffectSettings(spec)),
          'const ParticleEffect.${spec.constructor}()',
        );
      }
    });

    test('prints what a text and a shape are made of', () {
      final text = specOf(EffectId.text);
      // A word starts out in a gradient.
      expect(effectCode(text, EffectSettings(text)), '''
const ParticleEffect.text(
  text: 'HELLO',
  colors: [
    Color(0xFF8B5CF6),
    Color(0xFFEC4899),
    Color(0xFFF59E0B),
  ],
)''');
      final plain = EffectSettings(text)..palette = 0;
      expect(
        effectCode(text, plain),
        "const ParticleEffect.text(text: 'HELLO')",
      );
      // Whatever is typed is still a string in the code.
      plain
        ..text = r"5$ 'off' \o/"
        ..fontSize = 96
        ..interactive = false;
      expect(effectCode(text, plain), '''
const ParticleEffect.text(
  text: '5\\\$ \\'off\\' \\\\o/',
  fontSize: 96,
  interactive: false,
)''');

      final shape = specOf(EffectId.shape);
      final settings = EffectSettings(shape);
      expect(effectCode(shape, settings, width: 60),
          'const ParticleEffect.shape(icon: Icons.favorite)');
      settings.shapeSource =
          shapeSources.indexWhere((source) => source.asset != null);
      expect(effectCode(shape, settings), '''
const ParticleEffect.shape(
  image: AssetImage('assets/coin.png'),
)''');
    });

    test('prints the options the effects of 3.6 brought', () {
      final smoke = specOf(EffectId.smoke);
      final plume = EffectSettings(smoke)..plume = true;
      expect(effectCode(smoke, plume), '''
const ParticleEffect.smoke(
  origin: Alignment.bottomCenter,
)''');
      plume
        ..spread = 0.3
        ..wind = -40;
      expect(effectCode(smoke, plume), '''
const ParticleEffect.smoke(
  origin: Alignment.bottomCenter,
  spread: 0.30,
  wind: -40,
)''');
      // The wind smoke has by itself is not zero.
      expect(
        effectCode(smoke, EffectSettings(smoke)..wind = 0),
        'const ParticleEffect.smoke(wind: 0)',
      );

      final warp = specOf(EffectId.warp);
      expect(
        effectCode(
          warp,
          EffectSettings(warp)
            ..origin = 1
            ..speed = 4.5,
        ),
        '''
const ParticleEffect.warp(
  origin: Alignment(-0.6, 0),
  speed: 4.5,
)''',
      );

      final fireworks = specOf(EffectId.fireworks);
      expect(
        effectCode(fireworks, EffectSettings(fireworks)..rockets = true),
        contains('''
    controller: shells,
    autoPlay: true,
    rockets: true,
  ),'''),
      );

      final network = specOf(EffectId.network);
      final settings = EffectSettings(network)
        ..pointerMode = PointerMode.swirl
        ..connectPointer = true;
      expect(effectCode(network, settings), '''
const ParticleEffect.network(
  pointerMode: PointerMode.swirl,
  connectPointer: true,
)''');
      // Switched off, the pointer has no mode to speak of.
      settings.interactive = false;
      expect(
        effectCode(network, settings, width: 60),
        'const ParticleEffect.network(interactive: false)',
      );
    });

    test('prints the options that were changed', () {
      final snow = specOf(EffectId.snow);
      final settings = EffectSettings(snow)
        ..count = 600
        ..wind = -140
        ..scale = 1.5
        ..palette = 1;
      expect(effectCode(snow, settings), '''
const ParticleEffect.snow(
  wind: -140,
  count: 600,
  colors: [
    Color(0xFFE0F2FE),
    Color(0xFF7DD3FC),
    Color(0xFF38BDF8),
  ],
  scale: 1.5,
)''');
    });

    test('shows how an on-demand effect is fired', () {
      final fireworks = specOf(EffectId.fireworks);
      final code = effectCode(fireworks, EffectSettings(fireworks));
      expect(code, contains('final shells = BurstEmitterController();'));
      expect(code, contains('shells.trigger('));
      expect(code, contains('controller: shells,'));

      final confetti = specOf(EffectId.confetti);
      expect(
        effectCode(confetti, EffectSettings(confetti)),
        contains('showConfetti(context);'),
      );
    });
  });

  testWidgets('minimal app: the button fires confetti', (tester) async {
    await tester.pumpWidget(const MinimalApp());
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Celebrate'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(tester.takeException(), isNull);
  });
}
