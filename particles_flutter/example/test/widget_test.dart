import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:example/app/top_bar.dart';
import 'package:example/effects/effect_catalog.dart';
import 'package:example/effects/effect_settings.dart';
import 'package:example/effects/effect_stage.dart';
import 'package:example/in_apps/mocks/campfire_mock.dart';
import 'package:example/in_apps/mocks/like_mock.dart';
import 'package:example/in_apps/mocks/live_mock.dart';
import 'package:example/in_apps/mocks/order_mock.dart';
import 'package:example/in_apps/mocks/reward_mock.dart';
import 'package:example/in_apps/mocks/sign_in_mock.dart';
import 'package:example/in_apps/mocks/sleep_mock.dart';
import 'package:example/in_apps/mocks/weather_mock.dart';
import 'package:example/main.dart';
import 'package:example/minimal.dart';
import 'package:example/widgets/code_panel.dart';
import 'package:example/widgets/phone_frame.dart';

const _sizes = {
  'desktop 1440x900': Size(1440, 900),
  'laptop 1024x768': Size(1024, 768),
  'phone 390x844': Size(390, 844),
};

/// A few frames, so tickers run and layout problems surface.
Future<void> _frames(WidgetTester tester, [int count = 8]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// Taps the widget showing [label], scrolling it into view first.
Future<void> _tap(WidgetTester tester, String label) async {
  final target = find.text(label);
  expect(target, findsOneWidget);
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await _frames(tester);
  expect(tester.takeException(), isNull, reason: 'after tapping "$label"');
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
        expect(effectSpecs, hasLength(16));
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
        for (final label in const ['Word', 'Comets', 'Follow']) {
          await _tap(tester, label);
        }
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
    });
  }

  group('effectCode', () {
    test('leaves out everything that is at its default', () {
      for (final spec in effectSpecs) {
        if (spec.firesOnDemand ||
            spec.id == EffectId.shootingStars ||
            spec.id == EffectId.images) {
          continue;
        }
        expect(
          effectCode(spec, EffectSettings(spec)),
          'const ParticleEffect.${spec.constructor}()',
        );
      }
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
