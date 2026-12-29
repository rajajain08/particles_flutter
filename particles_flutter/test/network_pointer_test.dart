// ParticleEffect.network hands its pointer options to the engine.
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/particles_flutter.dart';

Widget _host(Widget child) => MaterialApp(
      home: Center(child: SizedBox(width: 400, height: 300, child: child)),
    );

ParticleInteraction? _interaction(WidgetTester tester) =>
    tester.widget<Particles>(find.byType(Particles)).interaction;

void main() {
  testWidgets('by default the pointer pushes and draws no lines of its own',
      (tester) async {
    await tester.pumpWidget(_host(const ParticleEffect.network(seed: 1)));
    final interaction = _interaction(tester)!;
    expect(interaction.mode, PointerMode.repel);
    expect(interaction.connectPointer, isFalse);
    expect(interaction.enableHover, isTrue);
  });

  testWidgets('pointerMode and connectPointer reach the engine, live',
      (tester) async {
    await tester.pumpWidget(_host(const ParticleEffect.network(seed: 1)));
    final dots = tester.widget<Particles>(find.byType(Particles)).particles;
    final places = [for (final p in dots) p.position];

    await tester.pumpWidget(_host(const ParticleEffect.network(
      seed: 1,
      pointerMode: PointerMode.attract,
      connectPointer: true,
    )));
    final interaction = _interaction(tester)!;
    expect(interaction.mode, PointerMode.attract);
    expect(interaction.connectPointer, isTrue);
    // Gathering reaches as far under the cursor as under a finger.
    expect(interaction.hoverRadius, interaction.awayRadius);

    // The dots stayed where they were: nothing restarted.
    final after = tester.widget<Particles>(find.byType(Particles)).particles;
    expect(after.length, places.length);
    for (var i = 0; i < places.length; i++) {
      expect((after[i].position - places[i]).distance, lessThan(2));
    }
  });

  testWidgets('a hovering cursor gathers the dots in attract mode',
      (tester) async {
    await tester.pumpWidget(_host(const ParticleEffect.network(
      seed: 3,
      pointerMode: PointerMode.attract,
    )));
    final dots = tester.widget<Particles>(find.byType(Particles)).particles;
    final center = tester.getCenter(find.byType(ParticleEffect));
    final box = tester.getTopLeft(find.byType(ParticleEffect));
    int near() =>
        dots.where((p) => (p.position + box - center).distance < 60).length;
    final before = near();

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: center);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(center + const Offset(1, 0));
    for (var i = 0; i < 180; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(near(), greaterThan(before));
  });

  testWidgets('interactive: false leaves the pointer alone whatever the mode',
      (tester) async {
    await tester.pumpWidget(_host(const ParticleEffect.network(
      interactive: false,
      pointerMode: PointerMode.swirl,
      connectPointer: true,
    )));
    expect(_interaction(tester), isNull);
  });
}
