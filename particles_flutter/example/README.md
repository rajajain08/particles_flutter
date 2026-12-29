# Particles in the Wild — the particles_flutter demo

The example app is a field guide: a shelf of every ready-made `ParticleEffect`, then eleven scenes that put the engine to work in real interfaces — a checkout success screen, a weather card, a streak badge, a word made of grains, a music player, a storybook and more. Each scene's label opens its field notes with the code behind it.

It is deployed as the [live demo](https://particles-flutter.vercel.app).

```sh
flutter run                      # the field guide
flutter run -t lib/minimal.dart  # the smallest possible app: snow + a confetti button
flutter run -d chrome            # on the web
```

- [`lib/minimal.dart`](lib/minimal.dart) — start here.
- [`lib/scenes/shelf_scene.dart`](lib/scenes/shelf_scene.dart) — the one-line effects, side by side.
- [`lib/scenes/`](lib/scenes) — the hand-built scenes.
- [`example.md`](example.md) — copy-paste snippets (shown on pub.dev).
