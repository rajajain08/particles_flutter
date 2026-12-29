import 'package:flutter/material.dart';
import 'package:particles_flutter/particles_flutter.dart';

import '../../app/theme.dart';

const _reactions = ['❤️', '🔥', '👏', '😂'];

/// A live stream: every reaction button pops its own emoji.
class LiveMock extends StatefulWidget {
  const LiveMock({super.key});

  static const code = '''
final fire = BurstEmitterController();

// Wrapped around the button, the effect
// pops from it and floats up the screen.
ParticleEffect.emoji(
  emojis: const ['🔥'],
  controller: fire, // pops on demand
  child: IconButton(
    onPressed: fire.trigger,
    icon: const Text('🔥'),
  ),
)''';

  @override
  State<LiveMock> createState() => _LiveMockState();
}

class _LiveMockState extends State<LiveMock> {
  final _controllers = [
    for (final _ in _reactions) BurstEmitterController(),
  ];

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF241046), Color(0xFF0C0B1D)],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 58, 18, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE11D48),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'LIVE',
                    style: Pg.ui(
                      size: 11,
                      weight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.visibility_outlined,
                    size: 15, color: Colors.white70),
                const SizedBox(width: 4),
                Text('2,418', style: Pg.ui(size: 12.5, color: Colors.white70)),
              ],
            ),
            const SizedBox(height: 28),
            Center(
              child: Container(
                width: 116,
                height: 116,
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFA78BFA), width: 2),
                ),
                child: Container(
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF8B5CF6), Color(0xFFEC4899)],
                    ),
                  ),
                  child: Text('RJ', style: Pg.display(size: 34)),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Building a particle system',
              textAlign: TextAlign.center,
              style: Pg.display(size: 19),
            ),
            const SizedBox(height: 4),
            Text(
              'Raja is live · 48 min',
              textAlign: TextAlign.center,
              style: Pg.ui(size: 13, color: Colors.white60),
            ),
            // The chat fills what is left; older messages slide out of
            // view at the top.
            const Expanded(
              child: ClipRect(
                child: OverflowBox(
                  alignment: Alignment.bottomLeft,
                  minHeight: 0,
                  maxHeight: double.infinity,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Message(name: 'nia', text: 'twenty thousand?!'),
                      _Message(name: 'tomas', text: 'and it is this smooth'),
                      _Message(name: 'sam', text: 'the trails though'),
                      _Message(name: 'ada', text: 'ship it'),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < _reactions.length; i++)
                  ParticleEffect.emoji(
                    emojis: [_reactions[i]],
                    controller: _controllers[i],
                    child: Material(
                      color: const Color(0x1FFFFFFF),
                      shape: const CircleBorder(
                        side: BorderSide(color: Color(0x29FFFFFF)),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: _controllers[i].trigger,
                        child: SizedBox(
                          width: 58,
                          height: 58,
                          child: Center(
                            child: Text(
                              _reactions[i],
                              style: const TextStyle(fontSize: 26),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.name, required this.text});

  final String name;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: const Color(0x1FFFFFFF),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '$name  ',
                style: Pg.ui(
                  size: 13,
                  weight: FontWeight.w600,
                  color: const Color(0xFFC4B5FD),
                ),
              ),
              TextSpan(text: text),
            ],
          ),
          style: Pg.ui(size: 13),
        ),
      ),
    );
  }
}
