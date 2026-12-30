// The presets library by itself: everything an effect takes as an argument
// can be written with this one import.
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/presets.dart';

void main() {
  test('presets.dart alone names every option of every effect', () {
    // What the pointer does to a network…
    for (final mode in PointerMode.values) {
      expect(ParticleEffect.network(pointerMode: mode).pointerMode, mode);
    }
    expect(const ParticleEffect.network().pointerMode, PointerMode.repel);
    // …how confetti is launched, and the controller that fires it.
    final controller = BurstEmitterController();
    final confetti = ParticleEffect.confetti(
      controller: controller,
      style: ConfettiStyle.burst,
    );
    expect(confetti.controller, same(controller));
    expect(confetti.style, ConfettiStyle.burst);
  });
}
