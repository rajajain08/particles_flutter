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
          min: 0.2,
          max: 3,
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
            valueLabel: '${s.wind.round()} px/s',
            value: s.wind,
            min: -300,
            max: 300,
            onChanged: (v) =>
                onChanged(() => s.wind = (v / 10).roundToDouble() * 10),
          ),
        ],
        if (spec.palettes.isNotEmpty) ...[
          _gap,
          ControlLabel('Colors', value: spec.palettes[s.palette].name),
          const SizedBox(height: 8),
          SwatchPicker(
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

  /// The controls only this effect has.
  List<Widget> _ownControls() {
    final s = settings;
    switch (spec.id) {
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
          SwitchRow(
            label: 'Interactive',
            caption: 'Taps and the pointer push the dots',
            value: s.interactive,
            onChanged: (v) => onChanged(() => s.interactive = v),
          ),
          _gap,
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
