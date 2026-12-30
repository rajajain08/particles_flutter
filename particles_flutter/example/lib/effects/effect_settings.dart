import 'package:flutter/material.dart';
import 'package:particles_flutter/particles_flutter.dart';

import 'effect_catalog.dart';

/// The state of one effect's controls. [buildEffect] turns it into the
/// widget on the stage and [effectCode] into the Dart that makes it.
class EffectSettings {
  EffectSettings(EffectSpec spec)
      : backdrop = spec.backdrop,
        wind = spec.windDefault,
        // A gradient shows a word off better than the white it is written
        // in by default.
        palette = spec.id == EffectId.text ? 1 : 0,
        // Rising emoji read as reactions; falling is the constructor default.
        rising = spec.id == EffectId.emoji;

  /// `null` leaves the count to the effect.
  int? count;
  double speed = 1;
  double scale = 1;
  double wind;

  /// Index into the effect's palettes; `0` is the effect's own colors.
  int palette;

  /// Index into [backdrops]. Not part of the effect: it only dresses the
  /// stage.
  int backdrop;

  ConfettiStyle style = ConfettiStyle.cannons;

  /// Index into [shapeSets].
  int shapes = 0;

  /// Whether shells ride up on rockets; `null` leaves that to the effect.
  bool? rockets;

  /// Whether the pointer moves the particles (network, text, shape, swarm).
  bool interactive = true;
  PointerMode pointerMode = PointerMode.repel;
  bool connectPointer = false;
  double connectDistance = 130;

  /// What `ParticleEffect.text` writes.
  String text = 'HELLO';

  /// `null` makes the text as large as fits the stage.
  double? fontSize;

  /// Index into [shapeSources].
  int shapeSource = 0;

  /// Index into [warpOrigins].
  int origin = 0;

  /// Smoke as one plume instead of a bed along the bottom edge, and how
  /// wide the plume is, as a fraction of the width of the stage.
  bool plume = false;
  double spread = plumeSpread;

  /// Index into [emojiSets] and [imageSets].
  int emojiSet = 0;
  int imageSet = 0;
  bool rising;

  List<Color>? colorsFor(EffectSpec spec) =>
      palette == 0 ? null : spec.palettes[palette].colors;

  /// Whether a tap on the stage fires the effect, and where.
  TapMode tapModeFor(EffectSpec spec) {
    if (!spec.firesOnDemand) return TapMode.none;
    if (spec.id == EffectId.confetti && style != ConfettiStyle.burst) {
      return TapMode.anywhere;
    }
    return TapMode.atPoint;
  }
}

/// The effect described by [s], exactly as [effectCode] prints it.
Widget buildEffect(
  EffectSpec spec,
  EffectSettings s, {
  BurstEmitterController? controller,
  bool paused = false,
}) {
  final colors = s.colorsFor(spec);
  switch (spec.id) {
    case EffectId.fireworks:
      return ParticleEffect.fireworks(
        controller: controller,
        autoPlay: true,
        rockets: s.rockets,
        count: s.count,
        colors: colors,
        speed: s.speed,
        scale: s.scale,
        paused: paused,
      );
    case EffectId.confetti:
      return ParticleEffect.confetti(
        controller: controller,
        style: s.style,
        shapes: shapeSets[s.shapes].paths,
        count: s.count,
        colors: colors,
        speed: s.speed,
        scale: s.scale,
        paused: paused,
      );
    case EffectId.snow:
      return ParticleEffect.snow(
        wind: s.wind,
        count: s.count,
        colors: colors,
        speed: s.speed,
        scale: s.scale,
        paused: paused,
      );
    case EffectId.rain:
      return ParticleEffect.rain(
        wind: s.wind,
        count: s.count,
        colors: colors,
        speed: s.speed,
        scale: s.scale,
        paused: paused,
      );
    case EffectId.hearts:
      return ParticleEffect.hearts(
        controller: controller,
        autoPlay: true,
        count: s.count,
        colors: colors,
        speed: s.speed,
        scale: s.scale,
        paused: paused,
      );
    case EffectId.sparkles:
      return ParticleEffect.sparkles(
        count: s.count,
        colors: colors,
        speed: s.speed,
        scale: s.scale,
        paused: paused,
      );
    case EffectId.petals:
      return ParticleEffect.petals(
        wind: s.wind,
        count: s.count,
        colors: colors,
        speed: s.speed,
        scale: s.scale,
        paused: paused,
      );
    case EffectId.fire:
      return ParticleEffect.fire(
        count: s.count,
        colors: colors,
        speed: s.speed,
        scale: s.scale,
        paused: paused,
      );
    case EffectId.embers:
      return ParticleEffect.embers(
        count: s.count,
        colors: colors,
        speed: s.speed,
        scale: s.scale,
        paused: paused,
      );
    case EffectId.starfield:
      return ParticleEffect.starfield(
        count: s.count,
        colors: colors,
        speed: s.speed,
        scale: s.scale,
        paused: paused,
      );
    case EffectId.shootingStars:
      return Stack(
        fit: StackFit.expand,
        children: [
          ParticleEffect.starfield(paused: paused),
          ParticleEffect.shootingStars(
            count: s.count,
            colors: colors,
            speed: s.speed,
            scale: s.scale,
            paused: paused,
          ),
        ],
      );
    case EffectId.fireflies:
      return ParticleEffect.fireflies(
        count: s.count,
        colors: colors,
        speed: s.speed,
        scale: s.scale,
        paused: paused,
      );
    case EffectId.bubbles:
      return ParticleEffect.bubbles(
        count: s.count,
        colors: colors,
        speed: s.speed,
        scale: s.scale,
        paused: paused,
      );
    case EffectId.network:
      return ParticleEffect.network(
        interactive: s.interactive,
        pointerMode: s.pointerMode,
        connectPointer: s.connectPointer,
        connectDistance: s.connectDistance,
        count: s.count,
        colors: colors,
        speed: s.speed,
        scale: s.scale,
        paused: paused,
      );
    case EffectId.text:
      return ParticleEffect.text(
        text: s.text,
        fontSize: s.fontSize,
        interactive: s.interactive,
        count: s.count,
        colors: colors,
        speed: s.speed,
        scale: s.scale,
        paused: paused,
      );
    case EffectId.shape:
      final source = shapeSources[s.shapeSource];
      final asset = source.asset;
      return ParticleEffect.shape(
        icon: source.icon,
        image: asset == null ? null : AssetImage(asset),
        interactive: s.interactive,
        count: s.count,
        colors: colors,
        speed: s.speed,
        scale: s.scale,
        paused: paused,
      );
    case EffectId.swarm:
      return ParticleEffect.swarm(
        interactive: s.interactive,
        count: s.count,
        colors: colors,
        speed: s.speed,
        scale: s.scale,
        paused: paused,
      );
    case EffectId.trail:
      return ParticleEffect.trail(
        count: s.count,
        colors: colors,
        speed: s.speed,
        scale: s.scale,
        paused: paused,
      );
    case EffectId.warp:
      return ParticleEffect.warp(
        origin: warpOrigins[s.origin].alignment,
        count: s.count,
        colors: colors,
        speed: s.speed,
        scale: s.scale,
        paused: paused,
      );
    case EffectId.bokeh:
      return ParticleEffect.bokeh(
        count: s.count,
        colors: colors,
        speed: s.speed,
        scale: s.scale,
        paused: paused,
      );
    case EffectId.smoke:
      return ParticleEffect.smoke(
        origin: s.plume ? plumeOrigin : null,
        spread: s.plume ? s.spread : null,
        wind: s.wind,
        count: s.count,
        colors: colors,
        speed: s.speed,
        scale: s.scale,
        paused: paused,
      );
    case EffectId.emoji:
      return ParticleEffect.emoji(
        emojis: emojiSets[s.emojiSet].emojis,
        rising: s.rising,
        controller: controller,
        autoPlay: true,
        count: s.count,
        speed: s.speed,
        scale: s.scale,
        paused: paused,
      );
    case EffectId.images:
      return ParticleEffect.images(
        images: [
          for (final asset in imageSets[s.imageSet].assets) AssetImage(asset),
        ],
        rising: s.rising,
        count: s.count,
        speed: s.speed,
        scale: s.scale,
        paused: paused,
      );
  }
}

// --- Code ------------------------------------------------------------------

/// The Dart for the effect on the stage. Arguments left at their defaults
/// are left out, and lines are broken to fit [width] characters.
String effectCode(EffectSpec spec, EffectSettings s, {int width = 46}) =>
    _CodeWriter(width).effect(spec, s);

/// An argument, rendered for a line that starts at the given indent.
typedef _Arg = String Function(int indent);

_Arg _arg(String text) => (_) => text;

String _number(double value) => value == value.roundToDouble()
    ? value.toStringAsFixed(0)
    : value.toStringAsFixed(1);

/// [value] as a Dart string literal.
String _string(String value) {
  final escaped = value
      .replaceAll(r'\', r'\\')
      .replaceAll("'", r"\'")
      .replaceAll(r'$', r'\$')
      .replaceAll('\n', r'\n');
  return "'$escaped'";
}

String _color(Color color) {
  final hex = color.toARGB32().toRadixString(16).toUpperCase().padLeft(8, '0');
  return 'Color(0x$hex)';
}

class _CodeWriter {
  const _CodeWriter(this.width);

  /// Lines longer than this are broken.
  final int width;

  /// `label: [a, b]`, one item per line when it does not fit.
  _Arg list(String label, List<String> items, {required bool isConst}) {
    final open = '$label: ${isConst ? 'const ' : ''}[';
    return (indent) {
      final flat = '$open${items.join(', ')}]';
      // The comma that follows it counts too.
      if (indent + flat.length < width) return flat;
      final pad = ' ' * (indent + 2);
      return '$open\n${[for (final item in items) '$pad$item,\n'].join()}'
          '${' ' * indent}]';
    };
  }

  /// `head(args)`, one argument per line when it does not fit after
  /// [lead] characters on a line indented by [indent].
  String call(String head, List<_Arg> args, {int indent = 0, int lead = 0}) {
    final rendered = [for (final arg in args) arg(indent + 2)];
    final flat = '$head(${rendered.join(', ')})';
    if (!flat.contains('\n') && indent + lead + flat.length < width) {
      return flat;
    }
    final pad = ' ' * (indent + 2);
    return '$head(\n${[for (final arg in rendered) '$pad$arg,\n'].join()}'
        '${' ' * indent})';
  }

  /// The options shared by the effect widget and `showConfetti`.
  List<_Arg> common(EffectSpec spec, EffectSettings s,
      {required bool inConst}) {
    final colors = s.colorsFor(spec);
    return [
      if (s.count != null) _arg('count: ${s.count}'),
      if (colors != null)
        list('colors', colors.map(_color).toList(), isConst: !inConst),
      if (s.speed != 1) _arg('speed: ${_number(s.speed)}'),
      if (s.scale != 1) _arg('scale: ${_number(s.scale)}'),
    ];
  }

  List<_Arg> confettiShapes(EffectSettings s) => [
        if (s.shapes != 0)
          list('shapes', shapeSets[s.shapes].code, isConst: false),
      ];

  /// The icon or the image `ParticleEffect.shape` draws.
  _Arg shapeSource(EffectSettings s) {
    final source = shapeSources[s.shapeSource];
    return _arg('${source.icon == null ? 'image' : 'icon'}: ${source.code}');
  }

  String effect(EffectSpec spec, EffectSettings s) {
    final controller = spec.controllerName;
    final isConst = controller == null;
    final head = 'ParticleEffect.${spec.constructor}';
    final args = <_Arg>[
      if (spec.id == EffectId.text) ...[
        _arg('text: ${_string(s.text)}'),
        if (s.fontSize != null) _arg('fontSize: ${_number(s.fontSize!)}'),
      ],
      if (spec.id == EffectId.shape) shapeSource(s),
      if (spec.id == EffectId.smoke && s.plume) ...[
        _arg('origin: $plumeOriginCode'),
        if (s.spread != plumeSpread)
          _arg('spread: ${s.spread.toStringAsFixed(2)}'),
      ],
      if (spec.id == EffectId.warp && s.origin != 0)
        _arg('origin: ${warpOrigins[s.origin].code}'),
      if (spec.hasWind && s.wind != spec.windDefault)
        _arg('wind: ${_number(s.wind)}'),
      if (spec.followsPointer && !s.interactive) _arg('interactive: false'),
      if (spec.id == EffectId.network) ...[
        // Without `interactive` the pointer does nothing at all.
        if (s.interactive && s.pointerMode != PointerMode.repel)
          _arg('pointerMode: PointerMode.${s.pointerMode.name}'),
        if (s.interactive && s.connectPointer) _arg('connectPointer: true'),
        if (s.connectDistance != 130)
          _arg('connectDistance: ${_number(s.connectDistance)}'),
      ],
      if (spec.id == EffectId.emoji)
        list(
          'emojis',
          [for (final emoji in emojiSets[s.emojiSet].emojis) "'$emoji'"],
          isConst: !isConst,
        ),
      if (spec.id == EffectId.images)
        list(
          'images',
          [
            for (final asset in imageSets[s.imageSet].assets)
              "AssetImage('$asset')",
          ],
          isConst: !isConst,
        ),
      if ((spec.id == EffectId.emoji || spec.id == EffectId.images) && s.rising)
        _arg('rising: true'),
      if (controller != null) _arg('controller: $controller'),
      // Confetti waits for its controller; the others keep playing too.
      if (controller != null && spec.id != EffectId.confetti)
        _arg('autoPlay: true'),
      if (spec.id == EffectId.fireworks && s.rockets != null)
        _arg('rockets: ${s.rockets}'),
      if (spec.id == EffectId.confetti) ...[
        if (s.style != ConfettiStyle.cannons)
          _arg('style: ConfettiStyle.${s.style.name}'),
        ...confettiShapes(s),
      ],
      ...common(spec, s, inConst: isConst),
    ];

    if (spec.id == EffectId.shootingStars) {
      return call('const Stack', [
        _arg('fit: StackFit.expand'),
        (indent) {
          final pad = ' ' * (indent + 2);
          return 'children: [\n'
              '${pad}ParticleEffect.starfield(),\n'
              '$pad${call(head, args, indent: indent + 2)},\n'
              '${' ' * indent}]';
        },
      ]);
    }
    if (controller == null) return call('const $head', args);

    final code = StringBuffer()
      ..writeln('// Keep the controller in your State.')
      ..writeln('final $controller = BurstEmitterController();')
      ..writeln();
    if (s.tapModeFor(spec) == TapMode.atPoint) {
      code.write(call('GestureDetector', [
        _arg('behavior: HitTestBehavior.opaque'),
        (indent) => 'onTapDown: (details) => $controller.trigger(\n'
            '${' ' * (indent + 2)}at: details.localPosition,\n'
            '${' ' * indent})',
        (indent) => 'child: ${call(head, args, indent: indent, lead: 7)}',
      ]));
    } else {
      code
        ..writeln(call(head, args))
        ..writeln()
        ..writeln('// When there is something to celebrate:')
        ..write('$controller.trigger();');
    }
    if (spec.id == EffectId.confetti) {
      code
        ..writeln()
        ..writeln()
        ..writeln('// Or over the whole screen, from anywhere:')
        ..write(call('showConfetti', [
          _arg('context'),
          if (s.style == ConfettiStyle.burst)
            _arg('at: details.globalPosition')
          else if (s.style == ConfettiStyle.rain)
            _arg('style: ConfettiStyle.rain'),
          ...confettiShapes(s),
          ...common(spec, s, inConst: false),
        ]))
        ..write(';');
    }
    return code.toString();
  }
}
