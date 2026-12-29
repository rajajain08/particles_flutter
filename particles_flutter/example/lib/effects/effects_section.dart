import 'package:flutter/material.dart';
import 'package:particles_flutter/particles_flutter.dart';

import '../app/theme.dart';
import '../widgets/section_layout.dart';
import 'effect_catalog.dart';
import 'effect_inspector.dart';
import 'effect_picker.dart';
import 'effect_settings.dart';
import 'effect_stage.dart';

/// Every ready-made effect: pick one, change it while it runs, copy the
/// code for exactly what is on the stage.
class EffectsSection extends StatefulWidget {
  const EffectsSection({super.key});

  @override
  State<EffectsSection> createState() => _EffectsSectionState();
}

class _EffectsSectionState extends State<EffectsSection> {
  EffectId _selected = EffectId.fireworks;
  bool _paused = false;
  bool _expanded = false;

  /// Each effect keeps its own settings, so coming back to one finds it
  /// the way it was left.
  final _settings = {
    for (final spec in effectSpecs) spec.id: EffectSettings(spec),
  };

  final _controllers = {
    for (final spec in effectSpecs)
      if (spec.firesOnDemand) spec.id: BurstEmitterController(),
  };

  EffectSpec get _spec => specOf(_selected);
  EffectSettings get _current => _settings[_selected]!;

  void _select(EffectId id) {
    if (id == _selected) return;
    setState(() {
      _selected = id;
      _paused = false;
    });
    // Confetti waits for a trigger: show a volley straight away.
    if (id == EffectId.confetti) _fire();
  }

  void _fire() => _controllers[_selected]?.trigger();

  void _change(VoidCallback change, {bool replay = false}) {
    setState(change);
    if (replay && _selected == EffectId.confetti) {
      // One volley at a time while trying things out.
      _controllers[_selected]!.clear();
      _fire();
    }
  }

  void _reset() {
    setState(() => _settings[_selected] = EffectSettings(_spec));
    if (_selected == EffectId.confetti) _fire();
  }

  Widget _stage({required bool wide}) => EffectStage(
        spec: _spec,
        settings: _current,
        controller: _controllers[_selected],
        paused: _paused,
        onTogglePaused: () => setState(() => _paused = !_paused),
        expanded: wide ? _expanded : null,
        onToggleExpanded: () => setState(() => _expanded = !_expanded),
      );

  Widget _inspector() => EffectInspector(
        spec: _spec,
        settings: _current,
        onChanged: _change,
        onFire: _fire,
        onReset: _reset,
      );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (width < Pg.wideBreakpoint) {
          return StackedSection(
            stage: _stage(wide: false),
            picker: EffectChips(selected: _selected, onSelected: _select),
            controls: _inspector(),
            code: effectCode(_spec, _current),
          );
        }
        final roomy = width >= 1240;
        return Padding(
          padding: const EdgeInsets.fromLTRB(Pg.gap, 0, Pg.gap, Pg.gap),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!_expanded) ...[
                SizedBox(
                  width: roomy ? 216 : 184,
                  child: EffectList(selected: _selected, onSelected: _select),
                ),
                const SizedBox(width: Pg.gap),
              ],
              Expanded(child: _stage(wide: true)),
              if (!_expanded) ...[
                const SizedBox(width: Pg.gap),
                SizedBox(
                  width: sidePanelWidth(width),
                  child: SidePanel(
                    controls: _inspector(),
                    // The narrower panel holds fewer characters to a line.
                    code: effectCode(_spec, _current, width: roomy ? 46 : 40),
                    dense: !roomy,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
