import 'package:flutter/material.dart';

import '../app/theme.dart';

/// A phone-shaped frame around a mock screen.
///
/// The screen is laid out at [screenSize] logical pixels and scaled to
/// whatever width the frame is given, so a mock is written once, at a
/// real phone's proportions. The frame brings its own [Overlay], which
/// keeps overlay effects such as `showConfetti(rootOverlay: false)` inside
/// the phone.
class PhoneFrame extends StatefulWidget {
  const PhoneFrame({
    super.key,
    required this.child,
    this.lightScreen = false,
  });

  /// The size every mock screen is designed for.
  static const screenSize = Size(320, 660);
  static const _bezel = 8.0;

  /// Height over width of the whole frame.
  static final aspectRatio =
      (screenSize.width + _bezel * 2) / (screenSize.height + _bezel * 2);

  final Widget child;

  /// Whether the screen is light, and so needs dark status bar icons.
  final bool lightScreen;

  @override
  State<PhoneFrame> createState() => _PhoneFrameState();
}

class _PhoneFrameState extends State<PhoneFrame> {
  late final OverlayEntry _screen = OverlayEntry(
    builder: (context) => widget.child,
  );

  @override
  void didUpdateWidget(PhoneFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.child != widget.child) _screen.markNeedsBuild();
  }

  @override
  void dispose() {
    _screen
      ..remove()
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const size = PhoneFrame.screenSize;
    final ink = widget.lightScreen ? const Color(0xFF15161A) : Colors.white;
    return AspectRatio(
      aspectRatio: PhoneFrame.aspectRatio,
      child: FittedBox(
        child: Container(
          padding: const EdgeInsets.all(PhoneFrame._bezel),
          decoration: BoxDecoration(
            color: const Color(0xFF111218),
            borderRadius: BorderRadius.circular(46),
            border: Border.all(color: Pg.borderStrong, width: 1.2),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(38),
            child: SizedBox.fromSize(
              size: size,
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  size: size,
                  padding: const EdgeInsets.only(top: 44),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Overlay(initialEntries: [_screen]),
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: IgnorePointer(child: _StatusBar(ink: ink)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The clock, the camera cut-out and the usual three icons.
class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.ink});

  final Color ink;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(26, 6, 22, 0),
        child: Row(
          children: [
            Text(
              '9:41',
              style: Pg.ui(size: 13, weight: FontWeight.w600, color: ink),
            ),
            const Spacer(),
            Container(
              width: 76,
              height: 22,
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(11),
              ),
            ),
            const Spacer(),
            Icon(Icons.signal_cellular_alt_rounded, size: 14, color: ink),
            const SizedBox(width: 4),
            Icon(Icons.wifi_rounded, size: 14, color: ink),
            const SizedBox(width: 4),
            Icon(Icons.battery_full_rounded, size: 15, color: ink),
          ],
        ),
      ),
    );
  }
}
