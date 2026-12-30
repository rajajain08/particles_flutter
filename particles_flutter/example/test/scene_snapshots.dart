import 'dart:io';
import 'dart:math';
import 'dart:ui' show FrameTiming;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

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
import 'package:example/widgets/surfaces.dart';

/// Dev-aid snapshots: renders every section of the playground at desktop,
/// laptop and phone size, so layout, type and particles can be judged as
/// images. Not named *_test.dart on purpose; run it explicitly:
///
///   flutter test --update-goldens test/scene_snapshots.dart
///
/// That writes a dozen images to test/snapshots/. Environment:
///
///   SNAPSHOT_ALL=1                 also the close-ups: more effects, every
///                                  mock screen, the scrolled pages. They
///                                  go to test/snapshots/extra/.
///   SNAPSHOT_ONLY=effects,stress   only shots whose name contains one of
///                                  these
///   SNAPSHOT_FONTS=/path/to/fonts  a folder of the real Google Fonts files,
///                                  named as google_fonts asks for them
///                                  (Inter_regular.ttf, SpaceGrotesk_600.ttf,
///                                  JetBrainsMono_500.ttf, ...)
///
/// Google Fonts cannot be fetched in a test. Without SNAPSHOT_FONTS, system
/// fonts stand in for the three families (macOS paths; elsewhere text is
/// drawn as boxes). Emoji always are boxes: the test font has no fallback.
/// So is the word of `ParticleEffect.text`, which is written in the
/// platform's own font: it comes out as a block of particles.
void main() {
  final only = Platform.environment['SNAPSHOT_ONLY']?.split(',');
  final all = Platform.environment['SNAPSHOT_ALL'] != null;
  final fontsDir = Platform.environment['SNAPSHOT_FONTS'];

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await _loadFont('MaterialIcons', [
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/'
          'material_fonts/MaterialIcons-Regular.otf',
    ]);
    if (fontsDir != null) {
      for (final file in Directory(fontsDir).listSync().whereType<File>()) {
        if (!file.path.endsWith('.ttf')) continue;
        final family = file.uri.pathSegments.last.replaceAll('.ttf', '');
        await _loadFont(family, [file.path]);
      }
    } else {
      // google_fonts falls back to the bare family name.
      const supplemental = '/System/Library/Fonts/Supplemental';
      await _loadFont('Inter', [
        '/System/Library/Fonts/SFNS.ttf',
        '$supplemental/Arial.ttf',
      ]);
      await _loadFont('SpaceGrotesk', [
        '$supplemental/Arial Bold.ttf',
        '$supplemental/Arial.ttf',
      ]);
      await _loadFont('JetBrainsMono', [
        '/System/Library/Fonts/SFNSMono.ttf',
        '$supplemental/Courier New.ttf',
      ]);
    }
  });

  const desktop = Size(1440, 900);
  const laptop = Size(1024, 768);
  const phone = Size(390, 844);

  /// Renders the app at [size] after [act], as `snapshots/<name>.png`; an
  /// [extra] shot only with SNAPSHOT_ALL, as `snapshots/extra/<name>.png`.
  void shot(
    String name,
    Size size, {
    _Act? act,
    int settleMs = 2400,
    bool extra = false,
  }) {
    if (only == null ? (extra && !all) : !only.any(name.contains)) return;
    testWidgets(name, (tester) async {
      // Desktop at 1x and phone at 2x come out at a similar pixel size.
      final ratio = size.width < 600 ? 2.0 : 1.0;
      tester.view.physicalSize = size * ratio;
      tester.view.devicePixelRatio = ratio;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const PlaygroundApp());
      await tester.pump();
      if (act != null) await act(tester);
      await _tick(tester, settleMs);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('snapshots/${extra ? 'extra/' : ''}$name.png'),
      );
    });
  }

  // --- Effects -------------------------------------------------------------

  shot('effects_desktop', desktop);
  shot('effects_laptop', laptop);
  shot('effects_phone', phone);
  shot('effects_confetti_desktop', desktop,
      act: _pick('Confetti'), settleMs: 900);

  shot('effects_confetti_laptop', laptop,
      act: _pick('Confetti'), settleMs: 900, extra: true);
  shot('effects_confetti_phone', phone,
      act: _pick('Confetti'), settleMs: 900, extra: true);
  shot('effects_snow_desktop', desktop, act: _pick('Snow'), extra: true);
  shot('effects_network_laptop', laptop, act: _pick('Network'), extra: true);
  shot('effects_fire_phone', phone, act: _pick('Fire'), extra: true);
  shot('effects_hearts_desktop', desktop,
      act: _pick('Hearts'), settleMs: 5000, extra: true);
  shot('effects_emoji_desktop', desktop, act: _pick('Emoji'), extra: true);
  shot('effects_images_desktop', desktop,
      act: _settled(_pick('Images')), extra: true);
  // The effects that came with 3.6. A word or a shape has to be turned
  // into points first, and a trail needs a pointer to follow.
  shot('effects_text_desktop', desktop,
      act: _settled(_pick('Text')), extra: true);
  shot('effects_text_phone', phone, act: _settled(_pick('Text')), extra: true);
  shot('effects_shape_desktop', desktop,
      act: _settled(_pick('Shape')), extra: true);
  shot('effects_shape_image_laptop', laptop,
      act: _settled(_both(_pick('Shape'), _tap('Coin'))), extra: true);
  shot('effects_swarm_desktop', desktop,
      act: _pick('Swarm'), settleMs: 4000, extra: true);
  shot('effects_swarm_phone', phone,
      act: _pick('Swarm'), settleMs: 4000, extra: true);
  shot('effects_trail_desktop', desktop,
      act: _both(_pick('Trail'), _swept<EffectStage>()),
      settleMs: 60,
      extra: true);
  shot('effects_trail_phone', phone, act: _pick('Trail'), extra: true);
  shot('effects_warp_desktop', desktop,
      act: _pick('Warp'), settleMs: 3000, extra: true);
  shot('effects_bokeh_laptop', laptop,
      act: _pick('Bokeh'), settleMs: 6000, extra: true);
  shot('effects_smoke_desktop', desktop,
      act: _pick('Smoke'), settleMs: 5000, extra: true);
  shot('effects_smoke_plume_phone', phone,
      act: _both(_pick('Smoke'), _tap('Plume from one spot')),
      settleMs: 5000,
      extra: true);
  shot(
    'effects_petals_expanded_desktop',
    desktop,
    extra: true,
    act: (tester) async {
      await _pick('Petals')(tester);
      await tester.tap(find.byTooltip('Hide panels'));
      await tester.pump();
    },
  );

  // --- Stress test ---------------------------------------------------------

  shot('stress_desktop', desktop, act: _tap('Stress test'));
  shot('stress_phone', phone, act: _tap('Stress test'));

  shot('stress_20k_desktop', desktop,
      act: _both(_tap('Stress test'), _tap('20k')), extra: true);
  shot('stress_confetti_laptop', laptop,
      act: _both(_tap('Stress test'), _tap('Confetti')), extra: true);
  // The test binding reports no frame timings; hand it some, to see the
  // readout and the chart the way a browser shows them.
  shot(
    'stress_timings_laptop',
    laptop,
    settleMs: 1200,
    extra: true,
    act: (tester) async {
      await _tap('Stress test')(tester);
      await _tick(tester, 600);
      tester.binding.platformDispatcher.onReportTimings!([
        for (var i = 0; i < 90; i++)
          FrameTiming(
            vsyncStart: 0,
            buildStart: 0,
            buildFinish: 900 + (i * 37) % 500,
            rasterStart: 2000,
            rasterFinish: 2600 + (i * 53) % 700 + (i == 61 ? 16000 : 0),
            rasterFinishWallTime: 0,
          ),
      ]);
    },
  );

  // --- In apps -------------------------------------------------------------

  // (Settled, for the word the welcome tour writes in particles.)
  shot('in_apps_desktop', desktop, act: _settled(_tap('In apps')));
  shot('in_apps_laptop', laptop, act: _settled(_tap('In apps')));
  shot('in_apps_phone', phone, act: _settled(_tap('In apps')));

  for (var page = 2; page <= 5; page++) {
    shot('in_apps_desktop_$page', desktop,
        act: _settled(_scrolled(_tap('In apps'), 190 + (page - 1) * 531)),
        extra: true);
  }
  shot('in_apps_laptop_2', laptop,
      act: _settled(_scrolled(_tap('In apps'), 700)), extra: true);

  /// One mock, close up: scrolls to it, then taps [tapping] inside it.
  /// With [sampled] it is given the time to turn a word into points.
  void mock<T extends Widget>(
    String name, {
    String? tapping,
    bool sampled = false,
  }) {
    shot(
      'mock_$name',
      phone,
      settleMs: 900,
      extra: true,
      act: (tester) async {
        await _tap('In apps')(tester);
        await tester.pump(const Duration(milliseconds: 300));
        final list = find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(find.byType(T), 300, scrollable: list);
        Scrollable.ensureVisible(
          tester.element(find.byType(T)),
          alignment: 0.5,
        );
        if (sampled) await _settle(tester);
        await _tick(tester, 1200);
        if (tapping != null) {
          await tester.tap(
            find.descendant(of: find.byType(T), matching: find.text(tapping)),
          );
          if (sampled) await _settle(tester);
        }
      },
    );
  }

  mock<OrderMock>('order', tapping: r'Place order · $13.50');
  mock<LikeMock>('like');
  mock<WelcomeMock>('welcome', sampled: true);
  mock<WelcomeMock>('welcome_next', tapping: 'Next', sampled: true);
  mock<MusicMock>('music');
  mock<WeatherMock>('weather', tapping: 'Rain');
  mock<SignInMock>('sign_in');
  mock<RewardMock>('reward', tapping: 'Claim 50 gems');
  mock<SleepMock>('sleep');
  mock<CampfireMock>('campfire');
  mock<LiveMock>('live', tapping: '🔥');

  // --- Engine --------------------------------------------------------------

  // The first toy follows the pointer: give it one.
  shot('engine_desktop', desktop,
      act: _both(_tap('Engine'), _pointerOn<Stage>()), settleMs: 3200);
  shot('engine_morph_desktop', desktop,
      act: _settled(_both(_tap('Engine'), _tap('Morph'))), settleMs: 3000);
  shot('engine_phone', phone,
      act: _settled(_both(_tap('Engine'), _tap('Morph'))), settleMs: 3000);

  shot('engine_laptop', laptop,
      act: _both(_tap('Engine'), _pointerOn<Stage>()),
      settleMs: 3200,
      extra: true);
  shot('engine_swirl_phone', phone,
      act: _both(
        _both(_tap('Engine'), _tap('Swirl')),
        _pointerOn<Stage>(),
      ),
      settleMs: 3200,
      extra: true);
  shot('engine_morph_spiral_laptop', laptop,
      act: _both(_tap('Engine'), _both(_tap('Morph'), _tap('Spiral'))),
      settleMs: 3000,
      extra: true);
  shot('engine_flock_desktop', desktop,
      act: _both(_tap('Engine'), _tap('Flock')), settleMs: 8000, extra: true);
  shot('engine_flock_phone', phone,
      act: _both(_tap('Engine'), _tap('Flock')), settleMs: 8000, extra: true);
  shot('engine_bounce_desktop', desktop,
      act: _both(_tap('Engine'), _tap('Bounce')), settleMs: 900, extra: true);
  shot('engine_bounce_phone', phone,
      act: _both(_tap('Engine'), _tap('Bounce')), settleMs: 900, extra: true);
  shot('engine_comets_desktop', desktop,
      act: _both(_tap('Engine'), _tap('Comets')), extra: true);
}

/// Something to do to the app before its picture is taken.
typedef _Act = Future<void> Function(WidgetTester tester);

/// Taps a label: a section in the top bar, or an option of the section that
/// is open (the one that was just left is still fading out, and comes first).
_Act _tap(String label) => (tester) async {
      await tester.tap(find.text(label).last);
      await tester.pump();
    };

/// Picks an effect from the list, or from the row of chips.
_Act _pick(String title) => (tester) async {
      final entry = find.text(title).first;
      await tester.ensureVisible(entry);
      await tester.pump();
      await tester.tap(entry);
      await tester.pump();
    };

_Act _both(_Act first, _Act second) => (tester) async {
      await first(tester);
      await second(tester);
    };

/// [act], then time for real asynchronous work to finish: decoding images,
/// sampling text.
_Act _settled(_Act act) => (tester) async {
      await act(tester);
      await _settle(tester);
    };

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// A mouse that comes to rest in the middle of the stage [T], for what
/// follows the pointer to follow.
_Act _pointerOn<T extends Widget>() => (tester) async {
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      // The section that was just opened is the last one in the tree.
      await mouse.moveTo(tester.getCenter(find.byType(T).last));
      await tester.pump();
    };

/// A mouse drawn across the stage [T] in a wave.
_Act _swept<T extends Widget>() => (tester) async {
      final stage = tester.getRect(find.byType(T).last);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: stage.centerLeft);
      addTearDown(mouse.removePointer);
      for (var i = 0; i <= 30; i++) {
        final t = i / 30;
        await mouse.moveTo(Offset(
          stage.left + stage.width * (0.2 + 0.6 * t),
          stage.center.dy + stage.height * 0.18 * sin(t * 2 * pi),
        ));
        await tester.pump(const Duration(milliseconds: 16));
      }
    };

/// [act], then the section's list scrolled down by [by].
_Act _scrolled(_Act act, double by) => (tester) async {
      await act(tester);
      await tester.drag(find.byType(ListView).last, Offset(0, -by));
      await tester.pump();
    };

/// Advances [ms] in 16 ms frames so tickers actually run.
Future<void> _tick(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 16) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// Registers the first of [candidates] that exists as [family].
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
