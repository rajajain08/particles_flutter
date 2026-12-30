part of 'particle_effect.dart';

/// The way of one rocket: from the bottom edge to where its shell bursts.
class _Flight {
  const _Flight(this.from, this.to);

  final Offset from;
  final Offset to;
}

/// Launches the rockets of [ParticleEffect.fireworks]. Each carries a shell
/// up — the sparks and the flash, which are emitters of their own — and
/// sets it off where it burns out.
class _RocketLauncher extends BurstEmitter {
  _RocketLauncher({
    required this.shell,
    required this.flash,
    required super.position,
    required super.particleCount,
    required super.particleFactory,
    required super.maxPoolSize,
    required super.onParticleExpired,
    super.pattern,
    super.initialDelay,
    super.repeatCount,
    super.repeatInterval,
    super.enableTrails,
    super.controller,
  });

  final BurstEmitter shell;
  final BurstEmitter flash;

  /// Sets the shell off at [at].
  void burst(Offset at) {
    shell.trigger(at: at);
    flash.trigger(at: at);
  }

  /// To whoever holds the controller, a rocket and the shell it carried up
  /// are one firework: `controller.clear()` has to remove both. It reaches
  /// the rockets; the shells, which hang off a controller of their own, it
  /// reaches through here.
  @override
  void clear() {
    super.clear();
    shell.clear();
    flash.clear();
  }
}

extension _FireworkScenes on _ParticleEffectState {
  static const _fireworkPalette = [
    Color(0xFFFF5C7A),
    Color(0xFFFFC857),
    Color(0xFF5CE1E6),
    Color(0xFF9B7BFF),
    Color(0xFF7CFFB2),
    Color(0xFFFF8A3D),
  ];

  _Scene _fireworks(Size size) {
    final s = widget.scale;
    final palette = (widget.colors == null || widget.colors!.isEmpty)
        ? _fireworkPalette
        : widget.colors!;
    final sparks = max(0, widget.count ?? 70);
    if (sparks == 0) return _Scene();
    final reach = (size.shortestSide / 600).clamp(0.6, 1.7).toDouble();
    // Sparks fly out fast, drag brakes them into a sphere, gravity makes it
    // sag.
    const physics = ParticlePhysics(gravityScale: 95, drag: 1.7);
    // How many shells of one launcher can be in the air at once before the
    // newest takes its sparks from the oldest. A shell of the show has the
    // sky to itself, or nearly: eight is plenty. Shells fired through the
    // controller come as fast as they are asked for — a finale, a quick
    // finger — and get room for 64, or for as many as come to a few
    // thousand sparks when that is fewer.
    const showRoom = 8;
    final volleyRoom = (4800 ~/ sparks).clamp(showRoom, 64).toInt();

    final bursts = <BurstEmitter>[];
    final launchers = <_RocketLauncher>[];

    // A shell is two emitters that fire together from the same point: the
    // sparks and a brief flash at the center. With a rocket, a third one
    // launches the rocket, and the rocket sets the other two off when it
    // burns out.
    void addShell({
      required Color? color,
      required bool rocket,
      BurstEmitterController? controller,
      Duration initialDelay = Duration.zero,
      Duration interval = Duration.zero,
      int room = showRoom,
    }) {
      var center = Offset.zero;
      Offset pickCenter(Size size) => center = Offset(
            size.width * _between(0.14, 0.86),
            size.height * _between(0.12, 0.52),
          );
      Color sparkColor(int index) => color ?? palette[index % palette.length];
      // Fired by its rocket and by nothing else: a controller of its own
      // keeps it off any schedule.
      final fuse = rocket ? BurstEmitterController() : controller;

      final shell = BurstEmitter(
        controller: fuse,
        position: pickCenter,
        particleCount: sparks,
        // Room for every shell that can be in the air at once (a spark
        // lives up to 1.9 s; a one-color show, or a volley, launches
        // several shells in that time) so none is cut short.
        maxPoolSize: sparks * room,
        repeatCount: 0,
        initialDelay: initialDelay,
        repeatInterval: interval,
        pattern: RadialBurst(minSpeed: 90 * reach, maxSpeed: 520 * reach),
        physics: physics,
        enableTrails: true,
        particleFactory: (index, _) {
          final c = sparkColor(index);
          return CircularParticle(
            radius: _between(1.3, 2.2) * s,
            color: c,
            velocity: Offset.zero,
            lifetime: _between(1.1, 1.9),
            colorGradient: [const Color(0xFFFFFFFF), c, c],
            endOpacity: 0,
            opacityCurve: Curves.easeInCubic,
            endScale: 0.5,
            trailEnabled: true,
            trailLength: 7,
            trailWidth: 2.2 * s,
          );
        },
      );
      final flash = BurstEmitter(
        controller: fuse,
        // Fires right after the sparks, from the point they just picked.
        position: (_) => center,
        particleCount: 1,
        maxPoolSize: room,
        repeatCount: 0,
        initialDelay: initialDelay,
        repeatInterval: interval,
        pattern: const RadialBurst(minSpeed: 0, maxSpeed: 0),
        particleFactory: (_, __) => CircularParticle(
          radius: 4 * reach * s,
          color: const Color(0xD9FFFFFF),
          glowSigma: 9 * reach * s,
          velocity: Offset.zero,
          lifetime: 0.3,
          endColor: color ?? palette.first,
          endScale: 3.2,
          endOpacity: 0,
        ),
      );

      if (rocket) {
        // The glow of its motor, with a hint of the color to come.
        final tint = Color.lerp(
          const Color(0xFFFFE9B8),
          color ?? const Color(0xFFFFE9B8),
          0.3,
        )!;
        late final _RocketLauncher launcher;
        launcher = _RocketLauncher(
          shell: shell,
          flash: flash,
          controller: controller,
          // The emitter is told where the shell is to burst, so that
          // `trigger(at: point)` means that point. The rocket is brought
          // down to the bottom edge the moment it appears (see
          // [_flyRockets]) and flies up from there.
          position: pickCenter,
          particleCount: 1,
          // A rocket is in the air for a second at most, so this is far
          // more than a show or a finger can have up at once: a volley of
          // dozens fired in one go all fly. Past it the engine takes the
          // oldest rocket for the new launch, and [_flyRockets] sees to it
          // that the shell of that one is not lost.
          maxPoolSize: 128,
          repeatCount: 0,
          initialDelay: initialDelay,
          repeatInterval: interval,
          pattern: const RadialBurst(minSpeed: 0, maxSpeed: 0),
          enableTrails: true,
          particleFactory: (_, __) => CircularParticle(
            radius: 1.7 * s,
            color: tint,
            velocity: Offset.zero,
            lifetime: _between(0.72, 1.02),
            // Unseen until it has been brought down to the launch point.
            startOpacity: 0,
            trailEnabled: true,
            trailLength: 12,
            trailWidth: 2.8 * s,
          ),
          onParticleExpired: (burnt) {
            // Exactly where it was sent, not a frame's flight short of it.
            final at = _flights[burnt]?.to ?? burnt.position;
            _flights[burnt] = null;
            launcher.burst(at);
          },
        );
        // Ahead of its shell in the list, so that the shell bursts in the
        // very frame the rocket burns out.
        bursts.add(launcher);
        launchers.add(launcher);
      }
      bursts
        ..add(shell)
        ..add(flash);
    }

    if (widget.autoPlay) {
      final rocket = widget.rockets ?? true;
      // One launcher per color, each on its own slightly different beat so
      // the show never falls into a rhythm.
      for (var i = 0; i < palette.length; i++) {
        addShell(
          color: palette[i],
          rocket: rocket,
          // A rocket is under way for most of a second before its shell
          // shows; it leaves a little earlier to make up for it.
          initialDelay: Duration(milliseconds: (rocket ? 40 : 250) + i * 620),
          interval: Duration(
            milliseconds: (palette.length * 560 + _between(-260, 420)).round(),
          ),
        );
      }
    }
    // Shells fired through the controller mix every color. They burst at
    // once unless rockets were asked for: a tap should be answered now.
    if (widget.controller != null) {
      addShell(
        color: null,
        rocket: widget.rockets ?? false,
        controller: widget.controller,
        room: volleyRoom,
      );
    }
    return _Scene(
      bursts: bursts,
      onTick: launchers.isEmpty ? null : (_, __) => _flyRockets(launchers),
    );
  }

  /// Moves every rocket along its way. A rocket's place is a function of
  /// its age alone — fast off the ground, slowing as it nears the top — so
  /// it arrives exactly where its shell is to burst, at any frame rate.
  void _flyRockets(List<_RocketLauncher> launchers) {
    final size = _canvas;
    for (final launcher in launchers) {
      for (final rocket in launcher.particles) {
        if (rocket.isExpired) continue;
        var flight = _flights[rocket];
        if (flight == null || rocket.currentOpacity == 0) {
          // Launched again while it was still flying: every rocket was in
          // the air, and the engine took the oldest for the new launch.
          // The shell it was carrying bursts now, where it was to burst,
          // rather than never.
          if (flight != null) launcher.burst(flight.to);
          // Just launched: it sits where it is to burst. Take it down to
          // the bottom edge, a little to one side.
          final to = rocket.position;
          final lean = _between(-0.14, 0.14) * size.width;
          flight = _flights[rocket] = _Flight(
            Offset(
              (to.dx + lean).clamp(-8.0, size.width + 8),
              max(size.height, to.dy) + 6,
            ),
            to,
          );
          rocket
            ..clearTrail()
            ..updateCurrentOpacity = 1;
        }
        final lifetime = rocket.lifetime ?? 1;
        final t = (rocket.age / lifetime).clamp(0.0, 1.0);
        final left = 1 - t;
        // Sideways it drifts evenly; upward it is thrown and slows down.
        final across = 1 - pow(left, 1.3).toDouble();
        final up = 1 - pow(left, 2.6).toDouble();
        rocket.position = Offset(
          flight.from.dx + (flight.to.dx - flight.from.dx) * across,
          flight.from.dy + (flight.to.dy - flight.from.dy) * up,
        );
        // The motor burns out toward the top.
        rocket.updateCurrentOpacity = 1 - 0.55 * t * t * t;
      }
    }
  }
}
