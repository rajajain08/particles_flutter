import 'package:flutter/material.dart';
import 'package:particles_flutter/particles_flutter.dart';

import '../app/theme.dart';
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
    final backdrop = backdrops[settings.backdrop].colors;
    if (spec.id == EffectId.trail) {
      // A trail draws nothing until the pointer moves: the stage says what
      // to do, under the effect.
      effect = Stack(
        fit: StackFit.expand,
        children: [
          _Invitation(onLight: backdrop.first.computeLuminance() > 0.5),
          effect,
        ],
      );
    }
    return Stage(
      backdrop: backdrop,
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
    if (spec.followsPointer && !settings.interactive) return null;
    if (spec.id == EffectId.confetti && tapMode == TapMode.atPoint) {
      return 'Tap anywhere to pop it there';
    }
    return spec.stageHint;
  }
}

/// What the stage of the trail shows while there is no trail: where to
/// move the pointer.
class _Invitation extends StatelessWidget {
  const _Invitation({required this.onLight});

  /// Whether the backdrop is a light one, and so needs dark type.
  final bool onLight;

  @override
  Widget build(BuildContext context) {
    final ink = onLight ? const Color(0xFF15161A) : Pg.text;
    return Padding(
      padding: const EdgeInsets.all(20),
      // Scaled down rather than cut off on a very small stage.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.gesture_rounded,
              size: 34,
              color: ink.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 12),
            Text(
              'Move the pointer here',
              style: Pg.display(size: 20, color: ink.withValues(alpha: 0.86)),
            ),
            const SizedBox(height: 4),
            Text(
              'or drag a finger across the stage',
              style: Pg.ui(size: 13, color: ink.withValues(alpha: 0.5)),
            ),
          ],
        ),
      ),
    );
  }
}
