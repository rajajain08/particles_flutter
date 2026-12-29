import 'package:flutter/material.dart';
import 'package:particles_flutter/particles_flutter.dart';

import '../widgets/surfaces.dart';
import 'effect_catalog.dart';
import 'effect_settings.dart';

/// The window the selected effect plays in. A tap fires the effects that
/// can be fired; the corner buttons pause it and hide the side panels.
class EffectStage extends StatelessWidget {
  const EffectStage({
    super.key,
    required this.spec,
    required this.settings,
    required this.controller,
    required this.paused,
    required this.onTogglePaused,
    this.expanded,
    this.onToggleExpanded,
  });

  final EffectSpec spec;
  final EffectSettings settings;

  /// Fires the effect; `null` for effects that cannot be fired.
  final BurstEmitterController? controller;
  final bool paused;
  final VoidCallback onTogglePaused;

  /// Whether the side panels are hidden. `null` where there are none.
  final bool? expanded;
  final VoidCallback? onToggleExpanded;

  @override
  Widget build(BuildContext context) {
    final tapMode = settings.tapModeFor(spec);
    final hint = _hint(tapMode);
    Widget effect = buildEffect(
      spec,
      settings,
      controller: controller,
      paused: paused,
    );
    if (tapMode != TapMode.none) {
      effect = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (details) => controller!.trigger(
          at: tapMode == TapMode.atPoint ? details.localPosition : null,
        ),
        child: effect,
      );
    }
    return Stage(
      backdrop: backdrops[settings.backdrop].colors,
      overlays: [
        Positioned(
          top: 12,
          right: 12,
          child: Row(
            children: [
              StageButton(
                icon: paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                tooltip: paused ? 'Resume' : 'Pause',
                onPressed: onTogglePaused,
              ),
              if (expanded != null) ...[
                const SizedBox(width: 8),
                StageButton(
                  icon: expanded!
                      ? Icons.close_fullscreen_rounded
                      : Icons.open_in_full_rounded,
                  tooltip: expanded! ? 'Show panels' : 'Hide panels',
                  onPressed: onToggleExpanded!,
                ),
              ],
            ],
          ),
        ),
        if (hint != null)
          Positioned(
            left: 12,
            right: 12,
            bottom: 14,
            child: IgnorePointer(
              child: Center(
                child: StagePill(
                  label: hint,
                  icon: Icons.touch_app_outlined,
                ),
              ),
            ),
          ),
      ],
      // One element per effect: switching effects starts the new one
      // fresh, while a changed option reaches the running effect.
      child: KeyedSubtree(key: ValueKey(spec.id), child: effect),
    );
  }

  String? _hint(TapMode tapMode) {
    if (spec.id == EffectId.network && !settings.interactive) return null;
    if (spec.id == EffectId.confetti && tapMode == TapMode.atPoint) {
      return 'Tap anywhere to pop it there';
    }
    return spec.stageHint;
  }
}
