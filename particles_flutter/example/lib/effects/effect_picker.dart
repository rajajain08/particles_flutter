import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../widgets/controls.dart';
import '../widgets/surfaces.dart';
import 'effect_catalog.dart';

/// The side panel listing every effect (wide layouts).
class EffectList extends StatelessWidget {
  const EffectList({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final EffectId selected;
  final ValueChanged<EffectId> onSelected;

  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: const EdgeInsets.fromLTRB(8, 14, 8, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
            child: Row(
              children: [
                Expanded(child: Text('EFFECTS', style: Pg.overline())),
                Text(
                  '${effectSpecs.length}',
                  style: Pg.mono(size: 11, color: Pg.textFaint),
                ),
              ],
            ),
          ),
          Expanded(
            // Every row is built, in view or not: the list is short.
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final spec in effectSpecs)
                    _EffectRow(
                      spec: spec,
                      selected: spec.id == selected,
                      onTap: () => onSelected(spec.id),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EffectRow extends StatelessWidget {
  const _EffectRow({
    required this.spec,
    required this.selected,
    required this.onTap,
  });

  final EffectSpec spec;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? Pg.text : Pg.textMuted;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(Pg.radiusSmall),
          child: AnimatedContainer(
            duration: Pg.fast,
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: selected ? Pg.surfaceActive : Colors.transparent,
              borderRadius: BorderRadius.circular(Pg.radiusSmall),
            ),
            child: Row(
              children: [
                Icon(spec.icon, size: 16, color: color),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    spec.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Pg.ui(
                      size: 13.5,
                      weight: selected ? FontWeight.w500 : FontWeight.w400,
                      color: color,
                    ),
                  ),
                ),
                if (selected)
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: Pg.accentGradient,
                    ),
                    child: SizedBox(width: 6, height: 6),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The same choice as one scrolling row of chips (stacked layouts). The
/// selected chip is kept in view.
class EffectChips extends StatefulWidget {
  const EffectChips({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final EffectId selected;
  final ValueChanged<EffectId> onSelected;

  @override
  State<EffectChips> createState() => _EffectChipsState();
}

class _EffectChipsState extends State<EffectChips> {
  final _chips = {for (final spec in effectSpecs) spec.id: GlobalKey()};

  @override
  void didUpdateWidget(EffectChips oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected == widget.selected) return;
    final chip = _chips[widget.selected]!.currentContext;
    if (chip != null) {
      Scrollable.ensureVisible(
        chip,
        alignment: 0.5,
        duration: Pg.medium,
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: Pg.gap),
      child: Row(
        children: [
          for (final spec in effectSpecs)
            Padding(
              key: _chips[spec.id],
              padding: const EdgeInsets.only(right: 6),
              child: PillChip(
                label: spec.title,
                icon: spec.icon,
                selected: spec.id == widget.selected,
                onTap: () => widget.onSelected(spec.id),
              ),
            ),
        ],
      ),
    );
  }
}
