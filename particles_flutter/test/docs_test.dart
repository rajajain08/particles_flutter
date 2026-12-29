// Keeps the prose in step with the code: the docs must mention every effect
// and every public class, and the version must agree everywhere.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

void main() {
  final version = RegExp(r'^version:\s*(\S+)', multiLine: true)
      .firstMatch(_read('pubspec.yaml'))!
      .group(1)!;

  const effects = [
    'snow',
    'rain',
    'starfield',
    'fireflies',
    'bubbles',
    'embers',
    'confetti',
    'fireworks',
    'network',
    'emoji',
    'hearts',
    'sparkles',
    'petals',
    'shootingStars',
    'images',
    'fire',
    'text',
    'shape',
    'swarm',
    'bokeh',
    'smoke',
    'warp',
    'trail',
  ];

  const publicClasses = [
    'Particles',
    'ParticleEffect',
    'ConfettiStyle',
    'BoundType',
    'ConnectionStyle',
    'CircularParticle',
    'RectangularParticle',
    'RoundRectangularParticle',
    'TriangularParticle',
    'OvoidalParticle',
    'ImageParticle',
    'PathParticle',
    'ParticlePaths',
    'TextParticle',
    'ConfettiParticle',
    'ParticlePhysics',
    'Attractor',
    'Emitter',
    'BurstEmitter',
    'BurstEmitterController',
    'RadialBurst',
    'ConeBurst',
    'DirectionalBurst',
    'CustomBurst',
    'ParticleInteraction',
    'PointerMode',
    'Flock',
    'ParticleShapeSampler',
    'ParticleOverlayHandle',
    'showConfetti',
    'showParticleEffect',
  ];

  test('the effect list above matches the ParticleEffect constructors', () {
    final source = _read('lib/src/presets/particle_effect.dart');
    final constructors = RegExp(r'const ParticleEffect\.(\w+)\(\{')
        .allMatches(source)
        .map((m) => m.group(1)!)
        .toSet();
    expect(constructors, effects.toSet());
  });

  for (final doc in const [
    'README.md',
    'example/web/llms-full.txt',
  ]) {
    test('$doc covers every effect and public class', () {
      final text = _read(doc);
      for (final effect in effects) {
        expect(text, contains('ParticleEffect.$effect('),
            reason: '$doc does not show ParticleEffect.$effect()');
      }
      for (final name in publicClasses) {
        expect(text, contains(name), reason: '$doc never mentions $name');
      }
    });
  }

  test('the changelog has an entry for the current version', () {
    expect(_read('CHANGELOG.md'), startsWith('## [$version]'));
  });

  test('llms files state the current version', () {
    expect(
        _read('example/web/llms.txt'), contains('Current version: $version'));
    expect(_read('example/web/llms-full.txt'), contains('Version $version'));
  });

  test('the repository README is a copy of the package README', () {
    final root = File('../README.md');
    if (!root.existsSync()) return; // published package: no repository root
    expect(root.readAsStringSync(), _read('README.md'),
        reason: 'run: cp README.md ../README.md');
  });

  test('every preview image the README links to exists', () {
    // Only the pubspec screenshots are published; the rest live in the
    // repository.
    if (!File('../README.md').existsSync()) return;
    final names = RegExp(r'doc/previews/(\w+\.gif)')
        .allMatches(_read('README.md'))
        .map((m) => m.group(1)!)
        .toSet();
    expect(names, isNotEmpty);
    for (final name in names) {
      expect(File('doc/previews/$name').existsSync(), isTrue,
          reason: 'doc/previews/$name is missing');
    }
  });
}
