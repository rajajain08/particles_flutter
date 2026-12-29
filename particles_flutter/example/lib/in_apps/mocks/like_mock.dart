import 'package:flutter/material.dart';
import 'package:particles_flutter/particles_flutter.dart';

import '../../app/format.dart';
import '../../app/theme.dart';

const _pink = Color(0xFFFF4D6D);

/// A photo post: the like button and a double tap on the photo pop hearts.
class LikeMock extends StatefulWidget {
  const LikeMock({super.key});

  static const code = '''
final likes = BurstEmitterController();

ParticleEffect.hearts(
  controller: likes, // pops on demand
  child: Post(
    onLike: (point) {
      likes.trigger(at: point);
    },
  ),
)''';

  @override
  State<LikeMock> createState() => _LikeMockState();
}

class _LikeMockState extends State<LikeMock> {
  final _likes = BurstEmitterController();
  final _screen = GlobalKey();
  bool _liked = false;
  int _count = 1284;

  /// Pops hearts at a point given in global coordinates.
  void _like(Offset global) {
    final box = _screen.currentContext!.findRenderObject()! as RenderBox;
    _likes.trigger(at: box.globalToLocal(global));
    if (!_liked) {
      setState(() {
        _liked = true;
        _count++;
      });
    }
  }

  void _toggle(Offset global) {
    if (_liked) {
      setState(() {
        _liked = false;
        _count--;
      });
    } else {
      _like(global);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      key: _screen,
      color: const Color(0xFF0E0F13),
      child: ParticleEffect.hearts(
        controller: _likes,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 56),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 12, 12),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [Color(0xFFF59E0B), Color(0xFFEC4899)],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'mara.outside',
                          style: Pg.ui(size: 13.5, weight: FontWeight.w600),
                        ),
                        Text(
                          'Lofoten, Norway',
                          style: Pg.ui(size: 11.5, color: Pg.textMuted),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.more_horiz_rounded, color: Pg.textMuted),
                ],
              ),
            ),
            GestureDetector(
              onDoubleTapDown: (details) => _like(details.globalPosition),
              child: const SizedBox(
                height: 330,
                child: CustomPaint(painter: _MidnightSun()),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 14, 0),
              child: Row(
                children: [
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (details) => _toggle(details.globalPosition),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Icon(
                        _liked
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        key: const ValueKey('like'),
                        size: 28,
                        color: _liked ? _pink : Pg.text,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.mode_comment_outlined,
                      size: 25, color: Pg.text),
                  const SizedBox(width: 14),
                  const Icon(Icons.send_outlined, size: 25, color: Pg.text),
                  const Spacer(),
                  const Icon(Icons.bookmark_border_rounded,
                      size: 27, color: Pg.text),
                ],
              ),
            ),
            // Whatever room is left; long text is cut, not pushed out.
            Expanded(
              child: ClipRect(
                child: OverflowBox(
                  alignment: Alignment.topCenter,
                  minHeight: 0,
                  maxHeight: double.infinity,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${formatCount(_count)} likes',
                          style: Pg.ui(size: 13.5, weight: FontWeight.w600),
                        ),
                        const SizedBox(height: 6),
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: 'mara.outside ',
                                style:
                                    Pg.ui(size: 13.5, weight: FontWeight.w600),
                              ),
                              const TextSpan(text: 'Midnight sun, no filter.'),
                            ],
                          ),
                          style: Pg.ui(size: 13.5, height: 1.4),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Double tap the photo to like it',
                          style: Pg.ui(size: 12.5, color: Pg.textMuted),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const Divider(height: 1, color: Color(0x1FFFFFFF)),
            const SizedBox(
              height: 58,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Icon(Icons.home_filled, size: 25, color: Pg.text),
                  Icon(Icons.search_rounded, size: 25, color: Pg.textMuted),
                  Icon(Icons.add_box_outlined, size: 25, color: Pg.textMuted),
                  Icon(Icons.person_outline_rounded,
                      size: 25, color: Pg.textMuted),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The photo: a low sun over water, between two headlands.
class _MidnightSun extends CustomPainter {
  const _MidnightSun();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.clipRect(rect);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF2B1B5A),
            Color(0xFFB8457A),
            Color(0xFFFF9E5E),
            Color(0xFFFFD08A),
          ],
          stops: [0, 0.42, 0.62, 0.7],
        ).createShader(rect),
    );
    final horizon = size.height * 0.7;
    final sun = Offset(size.width * 0.58, horizon - 10);
    canvas.drawCircle(
      sun,
      64,
      Paint()
        ..color = const Color(0x55FFE3A8)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 30),
    );
    canvas.drawCircle(sun, 26, Paint()..color = const Color(0xFFFFF1CF));
    // Water.
    final water = Rect.fromLTRB(0, horizon, size.width, size.height);
    canvas.drawRect(
      water,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFE88A64), Color(0xFF3A2257)],
        ).createShader(water),
    );
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(sun.dx, horizon + 36),
        width: 30,
        height: 72,
      ),
      Paint()
        ..color = const Color(0x66FFE3A8)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    // Headlands.
    final far = Path()
      ..moveTo(0, horizon + 2)
      ..lineTo(0, horizon - 46)
      ..lineTo(size.width * 0.14, horizon - 82)
      ..lineTo(size.width * 0.24, horizon - 40)
      ..lineTo(size.width * 0.34, horizon - 58)
      ..lineTo(size.width * 0.46, horizon + 2)
      ..close();
    canvas.drawPath(far, Paint()..color = const Color(0xFF4A2A63));
    final near = Path()
      ..moveTo(size.width, horizon + 6)
      ..lineTo(size.width, horizon - 110)
      ..lineTo(size.width * 0.86, horizon - 64)
      ..lineTo(size.width * 0.78, horizon - 84)
      ..lineTo(size.width * 0.68, horizon + 6)
      ..close();
    canvas.drawPath(near, Paint()..color = const Color(0xFF2A1741));
  }

  @override
  bool shouldRepaint(_MidnightSun oldDelegate) => false;
}
