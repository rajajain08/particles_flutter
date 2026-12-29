import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:example/main.dart';
import 'package:example/minimal.dart';
import 'package:example/guide/registry.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('field guide index shows all specimens', (tester) async {
    await tester.pumpWidget(const FieldGuideApp());
    await tester.pump();

    expect(find.text('Particles in real interfaces'), findsOneWidget);
    // The shelf of ready-made effects plus eleven hand-built specimens.
    expect(specimens.length, 12);
    // The phone index is a virtualized ListView — scroll each row into view.
    for (final s in specimens) {
      await tester.scrollUntilVisible(find.text(s.title), 80);
      expect(find.text(s.title), findsOneWidget);
    }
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
