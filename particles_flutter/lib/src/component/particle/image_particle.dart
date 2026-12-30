import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/painting.dart'
    show ImageConfiguration, ImageProvider, ImageStreamListener;
import 'package:particles_flutter/src/component/particle/particle.dart';

/// A particle that draws a `dart:ui` [Image] — snowflakes, logos, photos,
/// sprites.
///
/// Load the image once with [ImageParticle.loadImage] and share it between
/// particles:
///
/// ```dart
/// final image = await ImageParticle.loadImage(
///   const AssetImage('assets/snowflake.png'),
/// );
///
/// ImageParticle(
///   particleImage: image,
///   width: 24,
///   height: 24,
///   color: Colors.white, // opacity comes from this color's alpha
///   velocity: const Offset(0, 40),
/// )
/// ```
///
/// Only the alpha of [color] (and the opacity-over-lifetime animation) is
/// applied; the image keeps its own colors.
///
/// For a complete effect made of your own images — falling leaves, a logo
/// shower — see `ParticleEffect.images`, which does the loading for you.
class ImageParticle extends Particle {
  /// Creates an image particle drawn at [width] × [height].
  ImageParticle({
    required this.particleImage,
    required this.height,
    required this.width,
    this.filterQuality = FilterQuality.low,
    required super.color,
    required super.velocity,
    super.rotationSpeed,
    super.alignToVelocity,
    super.target,
    super.startPosition,
    super.lifetime,
    super.endColor,
    super.colorGradient,
    super.colorCurve,
    super.startScale,
    super.endScale,
    super.scaleCurve,
    super.startOpacity,
    super.endOpacity,
    super.opacityCurve,
    super.trailEnabled,
    super.trailLength,
    super.trailFade,
    super.trailWidth,
  });

  /// Creates an image particle sized as a fraction of the image's own pixel
  /// size: `sizeRatio: 0.5` draws it at half size.
  ImageParticle.ratio({
    required this.particleImage,
    required double sizeRatio,
    this.filterQuality = FilterQuality.low,
    required super.color,
    required super.velocity,
    super.rotationSpeed,
    super.alignToVelocity,
    super.target,
    super.startPosition,
    super.lifetime,
    super.endColor,
    super.colorGradient,
    super.colorCurve,
    super.startScale,
    super.endScale,
    super.scaleCurve,
    super.startOpacity,
    super.endOpacity,
    super.opacityCurve,
    super.trailEnabled,
    super.trailLength,
    super.trailFade,
    super.trailWidth,
  })  : height = particleImage.height.toDouble() * sizeRatio,
        width = particleImage.width.toDouble() * sizeRatio;

  /// Loads the image behind any [ImageProvider] — `AssetImage`,
  /// `NetworkImage`, `FileImage`, `MemoryImage` — as the `dart:ui` [Image]
  /// an [ImageParticle] draws.
  ///
  /// ```dart
  /// final leaf =
  ///     await ImageParticle.loadImage(const AssetImage('assets/leaf.png'));
  /// ```
  ///
  /// Pass `createLocalImageConfiguration(context)` as [configuration] to
  /// pick the asset variant for the device's pixel ratio. For an animated
  /// image the first frame is returned.
  ///
  /// The caller owns the returned image and should `dispose()` it when the
  /// particles using it are gone. The future completes with an error if the
  /// image cannot be loaded.
  static Future<Image> loadImage(
    ImageProvider provider, {
    ImageConfiguration configuration = ImageConfiguration.empty,
  }) {
    final completer = Completer<Image>();
    final stream = provider.resolve(configuration);
    late final ImageStreamListener listener;
    listener = ImageStreamListener(
      (info, _) {
        if (!completer.isCompleted) {
          // Our own handle: the image cache is free to drop its copy.
          completer.complete(info.image.clone());
        }
        info.dispose();
        stream.removeListener(listener);
      },
      onError: (error, stackTrace) {
        if (!completer.isCompleted) completer.completeError(error, stackTrace);
        stream.removeListener(listener);
      },
    );
    stream.addListener(listener);
    return completer.future;
  }

  /// The decoded image to draw. The particle does not dispose it.
  final Image particleImage;

  /// Drawn height in logical pixels.
  final double height;

  /// Drawn width in logical pixels.
  final double width;

  @override
  late final Size bodySize = Size(width, height);

  /// How the image is sampled when it is scaled or rotated. The default,
  /// [FilterQuality.low], smooths it; use [FilterQuality.none] to keep pixel
  /// art crisp.
  final FilterQuality filterQuality;

  /// Whether the engine may draw this particle as a quad in a batch instead
  /// of calling [paint]: the plain class, sampled the plain way.
  @internal
  late final bool isSpriteBatchable = runtimeType == ImageParticle &&
      (filterQuality == FilterQuality.low ||
          filterQuality == FilterQuality.none);

  static final Paint _imagePaint = Particle.sharedPaint();

  @override
  void drawParticle(Canvas canvas, Size size) {
    final src = Rect.fromLTWH(
        0, 0, particleImage.width.toDouble(), particleImage.height.toDouble());
    final dest =
        Rect.fromCenter(center: Offset.zero, width: width, height: height);
    canvas.drawImageRect(
      particleImage,
      src,
      dest,
      _imagePaint
        ..color = paintColor
        ..filterQuality = filterQuality,
    );
  }
}
