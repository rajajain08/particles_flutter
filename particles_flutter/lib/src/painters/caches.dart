import 'package:particles_flutter/src/component/particle/text_particle.dart';
import 'package:particles_flutter/src/painters/sprite_batch.dart';

/// Lets go of the images the engine keeps between frames and shares
/// between every `Particles` widget: the sprite sheet that batched
/// circles, boxes and lines are stamped from, and the pictures of text
/// particles. Whatever is still on screen builds its own again on the next
/// frame.
///
/// The engine calls this when the platform reports memory pressure.
/// Internal: not exported.
void releaseParticleCaches() {
  SpriteSheet.reset();
  TextParticle.releaseGlyphs();
}
