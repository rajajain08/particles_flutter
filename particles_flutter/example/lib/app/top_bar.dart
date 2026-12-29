import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../widgets/buttons.dart';
import 'links.dart';
import 'theme.dart';

/// The four parts of the playground.
enum Section {
  effects('Effects'),
  stress('Stress test'),
  inApps('In apps'),
  engine('Engine');

  const Section(this.label);

  final String label;
}

/// The slim bar across the top: wordmark, sections, links.
class TopBar extends StatelessWidget {
  const TopBar({super.key, required this.section, required this.onSection});

  final Section section;
  final ValueChanged<Section> onSection;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width < Pg.wideBreakpoint) return _narrow();
    return SizedBox(
      height: 60,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            const Wordmark(),
            const SizedBox(width: 28),
            // The sections scroll rather than overflow when text is set
            // much larger than usual.
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final s in Section.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 2),
                        child: _Tab(
                          label: s.label,
                          selected: s == section,
                          onTap: () => onSection(s),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            if (width >= 1240) ...[
              const _InstallChip(),
              const SizedBox(width: 10),
            ],
            ..._links(),
          ],
        ),
      ),
    );
  }

  /// Two rows: wordmark and links, then the sections as one bar.
  Widget _narrow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Pg.gap, 6, Pg.gap, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 40,
            child: Row(
              children: [
                const SizedBox(width: 4),
                const Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Wordmark(),
                  ),
                ),
                ..._links(),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Container(
            height: 38,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: Pg.surface,
              borderRadius: BorderRadius.circular(Pg.radiusSmall + 2),
              border: Border.all(color: Pg.border),
            ),
            child: Row(
              children: [
                for (final s in Section.values)
                  Expanded(
                    child: _Tab(
                      label: s.label,
                      selected: s == section,
                      onTap: () => onSection(s),
                      dense: true,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _links() => [
        QuietButton(
          label: 'pub.dev',
          trailingIcon: Icons.north_east_rounded,
          onPressed: () => Links.open(Links.pubDev),
        ),
        QuietButton(
          label: 'GitHub',
          trailingIcon: Icons.north_east_rounded,
          onPressed: () => Links.open(Links.gitHub),
        ),
      ];
}

/// Three dots and the package name, in the accent gradient.
class Wordmark extends StatelessWidget {
  const Wordmark({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(
          width: 20,
          height: 20,
          child: CustomPaint(painter: _MarkPainter()),
        ),
        const SizedBox(width: 9),
        ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (bounds) => Pg.accentGradient.createShader(bounds),
          child: Text(
            'particles_flutter',
            style: Pg.display(size: 17, weight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / 20;
    final paint = Paint()..isAntiAlias = true;
    canvas
      ..drawCircle(
          const Offset(6, 12) * unit, 5 * unit, paint..color = Pg.violet)
      ..drawCircle(
          const Offset(15, 6) * unit, 3.4 * unit, paint..color = Pg.pink)
      ..drawCircle(
          const Offset(15.5, 15.5) * unit, 2 * unit, paint..color = Pg.amber);
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) => false;
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.label,
    required this.selected,
    required this.onTap,
    this.dense = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(dense ? 9 : Pg.radiusSmall);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: AnimatedContainer(
          duration: Pg.fast,
          height: dense ? null : 34,
          alignment: Alignment.center,
          padding: EdgeInsets.symmetric(horizontal: dense ? 2 : 14),
          decoration: BoxDecoration(
            color: selected ? Pg.surfaceActive : Colors.transparent,
            borderRadius: radius,
          ),
          child: Text(
            label,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.fade,
            style: Pg.ui(
              size: dense ? 12.5 : 13.5,
              weight: FontWeight.w500,
              color: selected ? Pg.text : Pg.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}

/// The install command; a click copies it.
class _InstallChip extends StatefulWidget {
  const _InstallChip();

  @override
  State<_InstallChip> createState() => _InstallChipState();
}

class _InstallChipState extends State<_InstallChip> {
  bool _copied = false;
  Timer? _revert;

  void _copy() {
    Clipboard.setData(const ClipboardData(text: Links.install));
    _revert?.cancel();
    setState(() => _copied = true);
    _revert = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  void dispose() {
    _revert?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Copy the install command',
      child: Material(
        color: Pg.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(9),
          side: const BorderSide(color: Pg.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _copy,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 7, 10, 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(r'$ ', style: Pg.mono(size: 12, color: Pg.textFaint)),
                Text(
                  Links.install,
                  style: Pg.mono(size: 12, color: Pg.textMuted),
                ),
                const SizedBox(width: 10),
                Icon(
                  _copied ? Icons.check_rounded : Icons.content_copy_rounded,
                  size: 13,
                  color: _copied ? Pg.codeString : Pg.textFaint,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
