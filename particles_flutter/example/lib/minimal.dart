// The smallest complete app using particles_flutter: snow over the screen, a
// button, and confetti when you press it.
//
// Run it with:  flutter run -t lib/minimal.dart
//
// (The full demo — `lib/main.dart` — is a field guide of a dozen scenes.)
import 'package:flutter/material.dart';
import 'package:particles_flutter/particles_flutter.dart';

void main() => runApp(const MinimalApp());

class MinimalApp extends StatelessWidget {
  const MinimalApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: CelebrationScreen(),
    );
  }
}

class CelebrationScreen extends StatelessWidget {
  const CelebrationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // 1. Wrap any widget in a ready-made effect. The snow is drawn over the
    //    whole screen and never blocks a tap.
    return ParticleEffect.snow(
      child: Scaffold(
        backgroundColor: const Color(0xFF0B1026),
        body: Center(
          child: FilledButton(
            // 2. Confetti over the whole screen in one call: no widget, no
            //    controller, and it removes itself when the paper has
            //    landed.
            onPressed: () => showConfetti(context),
            child: const Text('Celebrate'),
          ),
        ),
      ),
    );
  }
}
