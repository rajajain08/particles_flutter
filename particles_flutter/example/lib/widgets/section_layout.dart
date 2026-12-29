import 'package:flutter/material.dart';

import '../app/theme.dart';
import 'code_panel.dart';
import 'surfaces.dart';

/// Width of the panel beside a stage, for a section of the given width.
double sidePanelWidth(double sectionWidth, {double roomy = 388}) =>
    sectionWidth >= 1240 ? roomy : roomy - 44;

/// The panel beside a stage on wide layouts: controls on top, the code
/// for what is on the stage underneath.
///
/// The controls take the height they need and scroll if that is more than
/// about two thirds of the panel; the code gets the rest.
class SidePanel extends StatelessWidget {
  const SidePanel({
    super.key,
    required this.controls,
    required this.code,
    this.dense = false,
  });

  final Widget controls;
  final String code;

  /// Slightly smaller code, for the narrower panel.
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: EdgeInsets.zero,
      child: LayoutBuilder(
        builder: (context, box) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: box.maxHeight * 0.69),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                child: controls,
              ),
            ),
            const Divider(height: 1, color: Pg.border),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(Pg.gap),
                child: CodePanel(code: code, expand: true, dense: dense),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A section on a narrow screen: the stage stays on top, and everything
/// else scrolls underneath it, so a control can be changed with the effect
/// in view.
class StackedSection extends StatelessWidget {
  const StackedSection({
    super.key,
    required this.stage,
    required this.controls,
    required this.code,
    this.picker,
  });

  final Widget stage;

  /// An optional row between the stage and the scrolling part.
  final Widget? picker;
  final Widget controls;
  final String code;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Pg.gap),
            child: SizedBox(
              height: (box.maxHeight * 0.42).clamp(140.0, 460.0),
              child: stage,
            ),
          ),
          const SizedBox(height: 10),
          if (picker != null) ...[picker!, const SizedBox(height: 10)],
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(Pg.gap, 0, Pg.gap, Pg.gap),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Panel(child: controls),
                  const SizedBox(height: Pg.gap),
                  CodePanel(code: code),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
