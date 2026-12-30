import 'package:flutter/material.dart';
import 'package:particles_flutter/particles_flutter.dart';

import '../app/format.dart';
import '../app/theme.dart';
import '../widgets/buttons.dart';
import '../widgets/controls.dart';
import 'effect_catalog.dart';
import 'effect_settings.dart';

/// Applies a change to the settings. With `replay`, an effect that only
/// plays when fired (confetti) is fired again so the change can be seen.
typedef SettingsChange = void Function(VoidCallback change, {bool replay});

/// The live controls for one effect, generated from its [EffectSpec].
class EffectInspector extends StatelessWidget {
  const EffectInspector({
    super.key,
    required this.spec,
    required this.settings,
    required this.onChanged,
    required this.onFire,
    required this.onReset,
  });

  final EffectSpec spec;
  final EffectSettings settings;
  final SettingsChange onChanged;
  final VoidCallback onFire;
  final VoidCallback onReset;

  static const _gap = SizedBox(height: 18);

  @override
  Widget build(BuildContext context) {
    final s = settings;
    final count = s.count;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(spec.title, style: Pg.display(size: 24))),
            QuietButton(
              label: 'Reset',
              icon: Icons.refresh_rounded,
              onPressed: onReset,
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          spec.blurb,
          style: Pg.ui(size: 13, color: Pg.textMuted, height: 1.45),
        ),
        if (spec.fireLabel != null) ...[
          const SizedBox(height: 16),
          GradientButton(
            label: spec.fireLabel!,
            icon: Icons.bolt_rounded,
            onPressed: onFire,
          ),
        ],
        const SizedBox(height: 20),
        ..._ownControls(),
        SliderRow(
          label: spec.countLabel,
          valueLabel: count == null
              ? (spec.countDefault == null ? 'auto' : '${spec.countDefault}')
              : formatCount(count),
          value: (count ?? spec.countShown).toDouble(),
          min: spec.countMin.toDouble(),
          max: spec.countMax.toDouble(),
          logarithmic: true,
          dragLabel: spec.streams ? (v) => formatCount(roundCount(v)) : null,
          onReset: count == null ? null : () => _setCount(null),
          resetLabel: spec.countDefault == null ? 'auto' : 'default',
          onChanged: (v) => _setCount(roundCount(v), replay: false),
          onChangeEnd: (v) => _setCount(roundCount(v)),
        ),
        const SizedBox(height: 10),
        SliderRow(
          label: 'Speed',
          valueLabel: _times(s.speed),
          value: s.speed,
          min: spec.speedMin,
          max: spec.speedMax,
          // A range as wide as the one of warp is only covered evenly on
          // a logarithmic scale.
          logarithmic: spec.speedMax > 3,
          onChanged: (v) => onChanged(() => s.speed = _tenth(v)),
        ),
        const SizedBox(height: 10),
        SliderRow(
          label: 'Scale',
          valueLabel: _times(s.scale),
          value: s.scale,
          min: 0.4,
          max: 3,
          dragLabel: spec.streams ? _times : null,
          onChanged: (v) => onChanged(() => s.scale = _tenth(v)),
          onChangeEnd: (_) => onChanged(() {}, replay: true),
        ),
        if (spec.hasWind) ...[
          const SizedBox(height: 10),
          SliderRow(
            label: 'Wind',
            valueLabel: _pace(s.wind),
            value: s.wind,
            min: -spec.windMax,
            max: spec.windMax,
            dragLabel: spec.streams ? (v) => _pace(_windStep(v)) : null,
            // Only where the default is not the middle of the slider.
            onReset: spec.windDefault == 0 || s.wind == spec.windDefault
                ? null
                : () => onChanged(() => s.wind = spec.windDefault),
            resetLabel: 'default',
            onChanged: (v) => onChanged(() => s.wind = _windStep(v)),
          ),
        ],
        if (spec.palettes.isNotEmpty) ...[
          _gap,
          ControlLabel('Colors', value: spec.palettes[s.palette].name),
          const SizedBox(height: 8),
          SwatchPicker(
            blend: spec.blendsColors,
            sideways: spec.blendsColors,
            swatches: [for (final p in spec.palettes) p.colors],
            names: [for (final p in spec.palettes) p.name],
            selected: s.palette,
            onSelected: (i) => onChanged(() => s.palette = i, replay: true),
          ),
        ],
        _gap,
        ControlLabel('Backdrop', value: backdrops[s.backdrop].name),
        const SizedBox(height: 8),
        SwatchPicker(
          blend: true,
          swatches: [for (final b in backdrops) b.colors],
          names: [for (final b in backdrops) b.name],
          selected: s.backdrop,
          onSelected: (i) => onChanged(() => s.backdrop = i),
        ),
      ],
    );
  }

  /// A count equal to the documented default is the same as leaving it out.
  void _setCount(int? value, {bool replay = true}) {
    final next = value == spec.countDefault ? null : value;
    onChanged(() => settings.count = next, replay: replay);
  }

  static double _tenth(double v) => (v * 10).round() / 10;

  static String _times(double v) => '${_tenth(v).toStringAsFixed(1)}×';

  static String _pace(double v) => '${v.round()} px/s';

  static double _fiftieth(double v) => (v * 50).round() / 50;

  static String _percent(double v) => '${(v * 100).round()}%';

  /// The wind the slider stands for at [v]. (Adding zero turns a negative
  /// zero into a plain one.)
  double _windStep(double v) =>
      (v / spec.windStep).roundToDouble() * spec.windStep + 0;

  /// The controls only this effect has.
  List<Widget> _ownControls() {
    final s = settings;
    switch (spec.id) {
      case EffectId.fireworks:
        return [
          ControlLabel(
            'Rockets',
            value: switch (s.rockets) {
              null => 'for the show',
              true => 'for every shell',
              false => 'none',
            },
          ),
          const SizedBox(height: 8),
          Segmented<bool?>(
            options: const {null: 'Auto', true: 'On', false: 'Off'},
            value: s.rockets,
            onChanged: (v) => onChanged(() => s.rockets = v),
          ),
          _gap,
        ];
      case EffectId.confetti:
        return [
          const ControlLabel('Style'),
          const SizedBox(height: 8),
          Segmented<ConfettiStyle>(
            options: const {
              ConfettiStyle.cannons: 'Cannons',
              ConfettiStyle.burst: 'Burst',
              ConfettiStyle.rain: 'Rain',
            },
            value: s.style,
            onChanged: (v) => onChanged(() => s.style = v, replay: true),
          ),
          _gap,
          const ControlLabel('Shapes'),
          const SizedBox(height: 8),
          ChoiceChips(
            labels: [for (final set in shapeSets) set.name],
            selected: s.shapes,
            onSelected: (i) => onChanged(() => s.shapes = i, replay: true),
          ),
          _gap,
        ];
      case EffectId.network:
        return [
          ..._interactive('Taps and the pointer move the dots'),
          if (s.interactive) ...[
            const ControlLabel('Pointer'),
            const SizedBox(height: 8),
            Segmented<PointerMode>(
              options: const {
                PointerMode.repel: 'Repel',
                PointerMode.attract: 'Attract',
                PointerMode.swirl: 'Swirl',
              },
              value: s.pointerMode,
              onChanged: (v) => onChanged(() => s.pointerMode = v),
            ),
            _gap,
            SwitchRow(
              label: 'Lines to pointer',
              caption: 'connectPointer',
              captionIsCode: true,
              value: s.connectPointer,
              onChanged: (v) => onChanged(() => s.connectPointer = v),
            ),
            _gap,
          ],
          SliderRow(
            label: 'Connect distance',
            valueLabel: '${s.connectDistance.round()} px',
            value: s.connectDistance,
            min: 40,
            max: 260,
            onChanged: (v) => onChanged(
              () => s.connectDistance = (v / 10).roundToDouble() * 10,
            ),
          ),
          const SizedBox(height: 10),
        ];
      case EffectId.text:
        final fontSize = s.fontSize;
        return [
          TextEntry(
            value: s.text,
            hint: 'Type a word',
            maxLength: 14,
            onChanged: (v) => onChanged(() => s.text = v),
          ),
          _gap,
          SliderRow(
            label: 'Font size',
            valueLabel: fontSize == null ? 'auto' : '${fontSize.round()} px',
            value: fontSize ?? 120,
            min: 24,
            max: 240,
            onReset: fontSize == null
                ? null
                : () => onChanged(() => s.fontSize = null),
            resetLabel: 'auto',
            // Every size is a new set of points: move in steps.
            onChanged: (v) =>
                onChanged(() => s.fontSize = (v / 4).roundToDouble() * 4),
          ),
          _gap,
          ..._interactive('The pointer parts the particles'),
        ];
      case EffectId.shape:
        return [
          ControlLabel(
            'Icon or image',
            value: shapeSources[s.shapeSource].name,
          ),
          const SizedBox(height: 8),
          ChoiceChips(
            labels: [for (final source in shapeSources) source.name],
            selected: s.shapeSource,
            onSelected: (i) => onChanged(() => s.shapeSource = i),
          ),
          _gap,
          ..._interactive('The pointer parts the particles'),
        ];
      case EffectId.swarm:
        return _interactive('The flock parts around the pointer');
      case EffectId.warp:
        return [
          const ControlLabel('Origin'),
          const SizedBox(height: 8),
          Segmented<int>(
            options: {
              for (var i = 0; i < warpOrigins.length; i++)
                i: warpOrigins[i].name,
            },
            value: s.origin,
            onChanged: (v) => onChanged(() => s.origin = v),
          ),
          _gap,
        ];
      case EffectId.smoke:
        return [
          SwitchRow(
            label: 'Plume from one spot',
            caption: 'origin, spread',
            captionIsCode: true,
            value: s.plume,
            onChanged: (v) => onChanged(() => s.plume = v),
          ),
          _gap,
          if (s.plume) ...[
            SliderRow(
              label: 'Spread',
              valueLabel: _percent(s.spread),
              value: s.spread,
              min: 0.04,
              max: 1,
              dragLabel: (v) => _percent(_fiftieth(v)),
              onChanged: (v) => onChanged(() => s.spread = _fiftieth(v)),
            ),
            const SizedBox(height: 10),
          ],
        ];
      case EffectId.emoji:
        return [
          const ControlLabel('Emoji'),
          const SizedBox(height: 8),
          ChoiceChips(
            labels: [for (final set in emojiSets) set.name],
            selected: s.emojiSet,
            onSelected: (i) => onChanged(() => s.emojiSet = i),
          ),
          _gap,
          ..._direction(),
        ];
      case EffectId.images:
        return [
          const ControlLabel('Images'),
          const SizedBox(height: 8),
          ChoiceChips(
            labels: [for (final set in imageSets) set.name],
            selected: s.imageSet,
            onSelected: (i) => onChanged(() => s.imageSet = i),
          ),
          _gap,
          ..._direction(),
        ];
      default:
        return const [];
    }
  }

  /// The switch of the effects the pointer moves.
  List<Widget> _interactive(String caption) => [
        SwitchRow(
          label: 'Interactive',
          caption: caption,
          value: settings.interactive,
          onChanged: (v) => onChanged(() => settings.interactive = v),
        ),
        _gap,
      ];

  List<Widget> _direction() => [
        const ControlLabel('Direction'),
        const SizedBox(height: 8),
        Segmented<bool>(
          options: const {false: 'Falling', true: 'Rising'},
          value: settings.rising,
          onChanged: (v) => onChanged(() => settings.rising = v),
        ),
        _gap,
      ];
}
