// Each public entry point must compile and expose what its name promises.
// The prefixes keep the libraries from masking each other.
import 'package:flutter_test/flutter_test.dart';
import 'package:particles_flutter/engine.dart' as engine;
import 'package:particles_flutter/interactions.dart' as interactions;
import 'package:particles_flutter/particles_flutter.dart' as all;
import 'package:particles_flutter/physics.dart' as physics;
import 'package:particles_flutter/presets.dart' as presets;
import 'package:particles_flutter/shapes.dart' as shapes;

void main() {
  test('particles_flutter.dart exports the whole public API', () {
    // Engine
    expect(all.Particles, isNotNull);
    expect(all.Particle, isNotNull);
    expect(all.BoundType.values, hasLength(3));
    expect(const all.ConnectionStyle().maxDistance, 110);
    expect(all.Emitter, isNotNull);
    expect(all.BurstEmitter, isNotNull);
    expect(all.BurstEmitterController(), isNotNull);
    expect(const all.RadialBurst(), isA<all.BurstPattern>());
    expect(const all.ConeBurst(), isA<all.BurstPattern>());
    expect(const all.DirectionalBurst(), isA<all.BurstPattern>());
    expect(all.ParticleShapeSampler, isNotNull);
    // Shapes
    expect(all.CircularParticle, isNotNull);
    expect(all.RectangularParticle, isNotNull);
    expect(all.RoundRectangularParticle, isNotNull);
    expect(all.TriangularParticle, isNotNull);
    expect(all.OvoidalParticle, isNotNull);
    expect(all.ImageParticle, isNotNull);
    expect(all.PathParticle, isNotNull);
    expect(all.ParticlePaths, isNotNull);
    expect(all.TextParticle, isNotNull);
    expect(all.ConfettiParticle, isNotNull);
    // Physics, interaction, presets
    expect(const all.ParticlePhysics().gravityScale, 9.8);
    expect(all.Attractor, isNotNull);
    expect(const all.ParticleInteraction(), isNotNull);
    expect(const all.ParticleEffect.snow(), isNotNull);
    expect(all.ConfettiStyle.values, hasLength(3));
    expect(all.showConfetti, isNotNull);
    expect(all.showParticleEffect, isNotNull);
    expect(all.ParticleOverlayHandle, isNotNull);
  });

  test('the original split entry points still work', () {
    expect(engine.Particles, isNotNull);
    expect(engine.CircularParticle, isNotNull);
    expect(engine.BoundType.WrapAround, engine.BoundType.wrapAround);
    expect(engine.BurstEmitterController(), isNotNull);
    expect(shapes.RectangularParticle, isNotNull);
    expect(shapes.ImageParticle, isNotNull);
    expect(const interactions.ParticleInteraction.none(), isNotNull);
    expect(const physics.ParticlePhysics(gravityScale: 30).gravityScale, 30);
    expect(const presets.ParticleEffect.rain(), isNotNull);
  });
}
