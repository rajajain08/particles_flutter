# The particles_flutter playground

The example app is a playground for the package, deployed as the [live demo](https://particles-flutter.vercel.app). It has four sections:

- **Effects**: all twenty-three ready-made `ParticleEffect`s, from confetti and snow to text made of particles, a flock and a pointer trail, with live controls and the Dart code for exactly what is on screen.
- **Stress test**: up to 50,000 particles with a live frame-rate readout, and a switch for batched drawing.
- **In apps**: ten small mock screens (checkout, like button, welcome tour, music player, weather, sign-in, …) next to the few lines of particle code each one needs.
- **Engine**: toys built directly on `Particles`, each with its controls and its code: particles the pointer gathers, stirs or parts (`ParticleInteraction`), shapes that morph into each other (`target` and `ParticlePhysics.spring`), a flock of birds (`Flock`), balls that bounce and come to rest (`BoundType.bounce`, `restitution`, a particle list edited while it runs), comets with trails.

```sh
flutter run                      # the playground
flutter run -t lib/minimal.dart  # the smallest possible app: snow + a confetti button
flutter run -d chrome            # on the web
```

Where to look:

- [`lib/minimal.dart`](lib/minimal.dart): start here.
- [`lib/effects/effect_catalog.dart`](lib/effects/effect_catalog.dart): every effect and its options; [`lib/effects/effect_settings.dart`](lib/effects/effect_settings.dart) builds each one from its settings.
- [`lib/in_apps/mocks/`](lib/in_apps/mocks): the mock screens.
- [`lib/engine/toys/`](lib/engine/toys): scenes built on the engine.
- [`example.md`](example.md): copy-paste snippets (shown on pub.dev).
