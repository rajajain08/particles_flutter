import 'package:flutter/material.dart';
import 'package:particles_flutter/particles_flutter.dart';

import '../../app/theme.dart';

const _length = Duration(minutes: 3, seconds: 45);

/// A now-playing screen over bokeh lights that rest when the music does.
class MusicMock extends StatefulWidget {
  const MusicMock({super.key});

  static const code = '''
DecoratedBox(
  decoration: const BoxDecoration(
    gradient: night,
  ),
  // The player must not paint a background.
  child: ParticleEffect.bokeh(
    behind: true, // drawn under the player
    paused: !playing, // rests with the music
    child: const Player(),
  ),
)''';

  @override
  State<MusicMock> createState() => _MusicMockState();
}

class _MusicMockState extends State<MusicMock>
    with SingleTickerProviderStateMixin {
  late final AnimationController _track = AnimationController(
    vsync: this,
    duration: _length,
    value: 0.32,
  )..forward();

  @override
  void dispose() {
    _track.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() {
      if (_track.isAnimating) {
        _track.stop();
      } else {
        _track.forward(from: _track.isCompleted ? 0 : null);
      }
    });
  }

  static String _clock(Duration time) {
    final seconds = (time.inSeconds % 60).toString().padLeft(2, '0');
    return '${time.inMinutes}:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final playing = _track.isAnimating;
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0B0614), Color(0xFF2A1238)],
        ),
      ),
      child: ParticleEffect.bokeh(
        behind: true,
        paused: !playing,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 58, 24, 30),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.keyboard_arrow_down_rounded,
                      color: Colors.white70),
                  Expanded(
                    child: Text(
                      'NOW PLAYING',
                      textAlign: TextAlign.center,
                      style: Pg.ui(
                        size: 11,
                        weight: FontWeight.w600,
                        color: Colors.white70,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ),
                  const Icon(Icons.more_horiz_rounded, color: Colors.white70),
                ],
              ),
              const Spacer(flex: 2),
              const Center(child: _Cover()),
              const Spacer(flex: 2),
              Text('Night Drive', style: Pg.display(size: 26)),
              const SizedBox(height: 4),
              Text(
                'Lumen · Afterglow',
                style: Pg.ui(size: 14, color: Colors.white70),
              ),
              const SizedBox(height: 22),
              AnimatedBuilder(
                animation: _track,
                builder: (context, _) => _Progress(
                  played: _track.value,
                  elapsed: _clock(_length * _track.value),
                  left: _clock(_length * (1 - _track.value)),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  const Icon(Icons.skip_previous_rounded,
                      size: 34, color: Colors.white),
                  Material(
                    color: Colors.white,
                    shape: const CircleBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: _toggle,
                      child: SizedBox(
                        width: 68,
                        height: 68,
                        child: Icon(
                          playing
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          size: 36,
                          color: const Color(0xFF160B22),
                        ),
                      ),
                    ),
                  ),
                  const Icon(Icons.skip_next_rounded,
                      size: 34, color: Colors.white),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The record sleeve: a square of color with a mark on it.
class _Cover extends StatelessWidget {
  const _Cover();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 208,
      height: 208,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFF8A5B), Color(0xFFD9468F), Color(0xFF5B3FD6)],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x66000000),
            blurRadius: 36,
            offset: Offset(0, 18),
          ),
        ],
      ),
      child: const Icon(
        Icons.graphic_eq_rounded,
        size: 84,
        color: Color(0xE6FFFFFF),
      ),
    );
  }
}

/// How far into the track the music is: a bar and two times.
class _Progress extends StatelessWidget {
  const _Progress({
    required this.played,
    required this.elapsed,
    required this.left,
  });

  /// `0` to `1`.
  final double played;
  final String elapsed;
  final String left;

  @override
  Widget build(BuildContext context) {
    final time = Pg.ui(size: 11.5, color: Colors.white60).copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: LinearProgressIndicator(
            value: played,
            minHeight: 4,
            backgroundColor: const Color(0x33FFFFFF),
            valueColor: const AlwaysStoppedAnimation(Colors.white),
          ),
        ),
        const SizedBox(height: 7),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [Text(elapsed, style: time), Text('-$left', style: time)],
        ),
      ],
    );
  }
}
