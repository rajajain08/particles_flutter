import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/theme.dart';

/// The line above a control: its name on the left, its value on the right.
class ControlLabel extends StatelessWidget {
  const ControlLabel(
    this.label, {
    super.key,
    this.value,
    this.trailing,
    this.numeric = false,
  });

  final String label;
  final String? value;
  final Widget? trailing;

  /// Whether [value] is a number (set in the monospace face) or a name.
  final bool numeric;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Pg.ui(size: 12.5, color: Pg.textMuted),
          ),
        ),
        if (trailing != null) trailing!,
        if (value != null)
          Text(
            value!,
            style: numeric
                ? Pg.mono(size: 12, color: Pg.text)
                : Pg.ui(size: 12.5, color: Pg.text),
          ),
      ],
    );
  }
}

/// A labelled slider. With [logarithmic] the thumb moves through orders of
/// magnitude evenly, which suits particle counts.
class SliderRow extends StatefulWidget {
  const SliderRow({
    super.key,
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.onChangeEnd,
    this.onReset,
    this.resetLabel = 'reset',
    this.logarithmic = false,
    this.dragLabel,
  });

  final String label;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeEnd;

  /// When set, a small button next to the value puts the default back.
  final VoidCallback? onReset;
  final String resetLabel;
  final bool logarithmic;

  /// When set, the slider holds a drag back: only this label follows the
  /// thumb, and [onChanged] is called once, on release. For values that
  /// are expensive to apply.
  final String Function(double value)? dragLabel;

  @override
  State<SliderRow> createState() => _SliderRowState();
}

class _SliderRowState extends State<SliderRow> {
  /// The value under the thumb while a held-back drag is going on.
  double? _held;

  double _toSlider(double v) {
    final clamped = v.clamp(widget.min, widget.max).toDouble();
    if (!widget.logarithmic) return clamped;
    return log(clamped / widget.min) / log(widget.max / widget.min);
  }

  double _fromSlider(double t) => widget.logarithmic
      ? widget.min * pow(widget.max / widget.min, t).toDouble()
      : t;

  void _onChanged(double t) {
    final value = _fromSlider(t);
    if (widget.dragLabel == null) {
      widget.onChanged(value);
    } else {
      setState(() => _held = value);
    }
  }

  void _onChangeEnd(double t) {
    final value = _fromSlider(t);
    if (widget.dragLabel != null) {
      setState(() => _held = null);
      widget.onChanged(value);
    }
    widget.onChangeEnd?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    final held = _held;
    final onReset = widget.onReset;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ControlLabel(
          widget.label,
          value: held == null ? widget.valueLabel : widget.dragLabel!(held),
          numeric: true,
          trailing: onReset == null || held != null
              ? null
              : Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _ResetChip(label: widget.resetLabel, onTap: onReset),
                ),
        ),
        SizedBox(
          height: 30,
          child: Slider(
            value: _toSlider(held ?? widget.value),
            min: widget.logarithmic ? 0 : widget.min,
            max: widget.logarithmic ? 1 : widget.max,
            onChanged: _onChanged,
            onChangeEnd: _onChangeEnd,
          ),
        ),
      ],
    );
  }
}

class _ResetChip extends StatelessWidget {
  const _ResetChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Pg.surfaceRaised,
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          child: Text(label, style: Pg.ui(size: 10.5, color: Pg.textMuted)),
        ),
      ),
    );
  }
}

/// Two to four mutually exclusive options in one bar.
class Segmented<T> extends StatelessWidget {
  const Segmented({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  /// Value to label.
  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 36,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Pg.surfaceRaised,
        borderRadius: BorderRadius.circular(Pg.radiusSmall),
      ),
      child: Row(
        children: [
          for (final entry in options.entries)
            Expanded(
              child: _Segment(
                label: entry.value,
                selected: entry.key == value,
                onTap: () => onChanged(entry.key),
              ),
            ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(7),
        child: AnimatedContainer(
          duration: Pg.fast,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: selected ? Pg.surfaceActive : Colors.transparent,
            borderRadius: BorderRadius.circular(7),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Pg.ui(
              size: 12.5,
              weight: FontWeight.w500,
              color: selected ? Pg.text : Pg.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}

/// A wrapping row of pills, one selected.
class ChoiceChips extends StatelessWidget {
  const ChoiceChips({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelected,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (var i = 0; i < labels.length; i++)
          PillChip(
            label: labels[i],
            selected: i == selected,
            onTap: () => onSelected(i),
          ),
      ],
    );
  }
}

/// One pill: an option in [ChoiceChips], or an entry in a scrolling picker.
class PillChip extends StatelessWidget {
  const PillChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? Pg.text : Pg.textMuted;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: Pg.fast,
          padding: EdgeInsets.fromLTRB(icon == null ? 12 : 10, 6, 12, 6),
          decoration: BoxDecoration(
            color: selected ? Pg.surfaceActive : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? Pg.borderStrong : Pg.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 14, color: color),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: Pg.ui(
                  size: 12.5,
                  weight: FontWeight.w500,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A row of round color swatches, one selected. Each swatch shows a list of
/// colors as a gradient ([blend]: top to bottom, or left to right with
/// [sideways]) or as equal stripes.
class SwatchPicker extends StatelessWidget {
  const SwatchPicker({
    super.key,
    required this.swatches,
    required this.names,
    required this.selected,
    required this.onSelected,
    this.blend = false,
    this.sideways = false,
  });

  final List<List<Color>> swatches;
  final List<String> names;
  final int selected;
  final ValueChanged<int> onSelected;
  final bool blend;
  final bool sideways;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var i = 0; i < swatches.length; i++)
          Tooltip(
            message: names[i],
            child: GestureDetector(
              onTap: () => onSelected(i),
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: AnimatedContainer(
                  duration: Pg.fast,
                  width: 30,
                  height: 30,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      width: 1.5,
                      color: i == selected ? Pg.text : Colors.transparent,
                    ),
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Pg.borderStrong),
                      gradient:
                          blend ? _blend(swatches[i]) : _stripes(swatches[i]),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  LinearGradient _blend(List<Color> colors) => LinearGradient(
        begin: sideways ? Alignment.centerLeft : Alignment.topCenter,
        end: sideways ? Alignment.centerRight : Alignment.bottomCenter,
        // A gradient needs two colors, even for a plain one.
        colors: colors.length == 1 ? [colors.first, colors.first] : colors,
      );

  /// Hard-edged diagonal stripes, one per color.
  static LinearGradient _stripes(List<Color> colors) {
    final shown = colors.length > 4 ? colors.sublist(0, 4) : colors;
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        for (final color in shown) ...[color, color],
      ],
      stops: [
        for (var i = 0; i < shown.length; i++) ...[
          i / shown.length,
          (i + 1) / shown.length,
        ],
      ],
    );
  }
}

/// A labelled on/off switch.
class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.caption,
    this.captionIsCode = false,
  });

  final String label;
  final String? caption;

  /// Whether [caption] is an identifier, to be set in the monospace face.
  final bool captionIsCode;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(!value),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: Pg.ui(size: 12.5, color: Pg.textMuted)),
                  if (caption != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        caption!,
                        style: captionIsCode
                            ? Pg.mono(size: 11, color: Pg.textFaint)
                            : Pg.ui(size: 11.5, color: Pg.textFaint),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            AnimatedContainer(
              duration: Pg.fast,
              width: 38,
              height: 22,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: value ? Pg.violet : Pg.surfaceActive,
                borderRadius: BorderRadius.circular(11),
              ),
              child: AnimatedAlign(
                duration: Pg.fast,
                curve: Curves.easeOut,
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: SizedBox(width: 16, height: 16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A one-line text field in a well.
///
/// The field keeps what is typed in it. [value] only replaces that when it
/// is changed from outside, by a reset say.
class TextEntry extends StatefulWidget {
  const TextEntry({
    super.key,
    required this.value,
    required this.onChanged,
    this.hint,
    this.maxLength = 12,
    this.allowSpaces = true,
  });

  final String value;
  final ValueChanged<String> onChanged;
  final String? hint;
  final int maxLength;
  final bool allowSpaces;

  @override
  State<TextEntry> createState() => _TextEntryState();
}

class _TextEntryState extends State<TextEntry> {
  late final _controller = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(TextEntry oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != _controller.text) _controller.text = widget.value;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      onChanged: widget.onChanged,
      maxLength: widget.maxLength,
      inputFormatters: [
        if (!widget.allowSpaces)
          FilteringTextInputFormatter.deny(RegExp(r'\s')),
      ],
      cursorColor: Pg.accent,
      style: Pg.ui(size: 14),
      decoration: InputDecoration(
        isDense: true,
        counterText: '',
        hintText: widget.hint,
        hintStyle: Pg.ui(size: 14, color: Pg.textFaint),
        filled: true,
        fillColor: Pg.well,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Pg.radiusSmall),
          borderSide: const BorderSide(color: Pg.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Pg.radiusSmall),
          borderSide: const BorderSide(color: Pg.accent),
        ),
      ),
    );
  }
}
