# The particles_flutter playground

The example app is a playground for the package, deployed as the [live demo](https://particles-flutter.vercel.app). It has four sections:

- **Effects**: every ready-made `ParticleEffect`, with live controls and the Dart code for exactly what is on screen.
- **Stress test**: up to 50,000 particles with a live frame-rate readout, and a switch for batched drawing.
- **In apps**: eight small mock screens (checkout, like button, weather, sign-in, …) next to the few lines of particle code each one needs.
- **Engine**: toys built directly on `Particles`: a swarm that follows the pointer, a word made of particles, comets with trails.

```sh
flutter run                      # the playground
flutter run -t lib/minimal.dart  # the smallest possible app: snow + a confetti button
flutter run -d chrome            # on the web
```

Where to look:

- [`lib/minimal.dart`](lib/minimal.dart): start here.
- [`lib/effects/effect_catalog.dart`](lib/effects/effect_catalog.dart): how each effect is built from its settings.
- [`lib/in_apps/mocks/`](lib/in_apps/mocks): the mock screens.
- [`lib/engine/toys/`](lib/engine/toys): scenes built on the engine.
- [`example.md`](example.md): copy-paste snippets (shown on pub.dev).
