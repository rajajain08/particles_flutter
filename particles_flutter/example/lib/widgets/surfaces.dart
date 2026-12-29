import 'package:flutter/material.dart';

import '../app/theme.dart';

/// A translucent panel: the surface every group of controls sits on.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Pg.surface,
        borderRadius: BorderRadius.circular(Pg.radius),
        border: Border.all(color: Pg.border),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// The rounded window an effect plays in, over a backdrop gradient that
/// cross-fades when it changes.
class Stage extends StatelessWidget {
  const Stage({
    super.key,
    required this.backdrop,
    required this.child,
    this.overlays = const [],
  });

  /// Two colors, top to bottom.
  final List<Color> backdrop;

  /// The effect.
  final Widget child;

  /// Chips and buttons drawn over the effect.
  final List<Widget> overlays;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Pg.radius),
        border: Border.all(color: Pg.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Pg.radius),
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedContainer(
              duration: Pg.medium,
              curve: Curves.easeOut,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: backdrop,
                ),
              ),
            ),
            child,
            ...overlays,
          ],
        ),
      ),
    );
  }
}

/// A line of text on a dark chip, readable over any effect.
class StagePill extends StatelessWidget {
  const StagePill({super.key, required this.label, this.icon});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Pg.scrim,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Pg.border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: Pg.textMuted),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: Pg.ui(size: 12, color: Pg.text),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A square icon button on a dark chip, for the corner of a stage.
class StageButton extends StatelessWidget {
  const StageButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Pg.scrim,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Pg.radiusSmall),
          side: const BorderSide(color: Pg.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            width: 34,
            height: 34,
            child: Icon(icon, size: 17, color: Pg.text),
          ),
        ),
      ),
    );
  }
}
