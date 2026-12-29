// Runs every widget test with leak tracking on: a test fails when it leaves
// behind a ticker, controller, painter, picture or image that was never
// disposed.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:leak_tracker_flutter_testing/leak_tracker_flutter_testing.dart';
import 'package:particles_flutter/src/painters/caches.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  LeakTesting.enable();
  LeakTesting.settings = LeakTesting.settings
      .withIgnored(createdByTestHelpers: true)
      .withCreationStackTrace();
  // The sprite sheet and the pictures of text outlive a test on purpose:
  // every engine shares them. Hand them back before the leaks are counted,
  // along with what the framework's own image cache still holds.
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  // What a test decoded stays in the framework's image cache; empty it, so
  // that those images are not counted against the test. (The cache lets go
  // of an image at the end of the next frame, hence the frame.)
  tearDown(() {
    binding.imageCache
      ..clear()
      ..clearLiveImages();
    binding
      ..handleBeginFrame(null)
      ..handleDrawFrame();
  });
  tearDownAll(releaseParticleCaches);
  await testMain();
}
