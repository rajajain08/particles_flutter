part of 'particle_effect.dart';

/// A particle effect playing above the app, started by [showParticleEffect]
/// or [showConfetti].
///
/// Keep the handle only if you need to end the effect early ([dismiss]) or
/// know when it is gone ([done]); otherwise it cleans up after itself.
final class ParticleOverlayHandle {
  ParticleOverlayHandle._();

  final Completer<void> _done = Completer<void>();
  _ParticleOverlayHostState? _host;
  bool _active = true;

  /// Takes the effect back out before it has been built.
  VoidCallback? _cancel;

  /// Whether the effect is still on screen (or about to be).
  bool get isActive => _active;

  /// Completes when the effect has been removed: it finished, its duration
  /// ran out, or [dismiss] was called.
  Future<void> get done => _done.future;

  /// Ends the effect now. With [fade] (the default) it fades out first;
  /// otherwise it disappears immediately.
  void dismiss({bool fade = true}) {
    if (!_active) return;
    final host = _host;
    if (host == null) {
      // Not on screen yet: there is nothing to fade.
      _cancel?.call();
    } else if (fade) {
      host._fadeOut();
    } else {
      host._remove();
    }
  }

  void _finish() {
    if (!_active) return;
    _active = false;
    _host = null;
    _done.complete();
  }
}

/// Plays [effect] over the whole screen, on top of every route, without
/// adding anything to your widget tree — then removes it again.
///
/// ```dart
/// // Five seconds of snow over the app.
/// showParticleEffect(
///   context,
///   const ParticleEffect.snow(),
///   duration: const Duration(seconds: 5),
/// );
/// ```
///
/// The overlay never blocks touches. How long it stays:
///
/// * A [ParticleEffect.confetti] volley (one that fires by itself) stays
///   until its last piece has gone — or for [duration], if you give one
///   and it is shorter.
/// * Every other effect stays for [duration] (5 seconds when omitted) and
///   then fades out over [fadeOutDuration].
///
/// The returned [ParticleOverlayHandle] can end the effect early or tell you
/// when it is gone.
///
/// The effect is inserted into the nearest root [Overlay] — any `context`
/// below a `MaterialApp`, `CupertinoApp` or `WidgetsApp` has one. Pass
/// `rootOverlay: false` to stay inside the closest overlay instead (e.g. a
/// nested navigator). It is safe to call from `initState` or `build`; the
/// effect then appears right after the current frame.
///
/// For confetti there is a shorter spelling: [showConfetti].
ParticleOverlayHandle showParticleEffect(
  BuildContext context,
  ParticleEffect effect, {
  Duration? duration,
  Duration fadeOutDuration = const Duration(milliseconds: 400),
  bool rootOverlay = true,
}) {
  final overlay = Overlay.of(context, rootOverlay: rootOverlay);
  final handle = ParticleOverlayHandle._();
  // A confetti volley ends by itself; anything else needs a time limit.
  final endsByItself = effect._kind == _EffectKind.confetti && effect.autoPlay;
  // The limit on a self-ending effect is only a safety net; slow motion
  // stretches it.
  final safetyNet = Duration(
    seconds: effect.speed > 0 ? (30 / effect.speed).ceil().clamp(30, 3600) : 30,
  );
  late final OverlayEntry entry;
  var inserted = false;
  entry = OverlayEntry(
    builder: (context) => _ParticleOverlayHost(
      effect: effect,
      duration:
          duration ?? (endsByItself ? safetyNet : const Duration(seconds: 5)),
      fadeOutDuration: fadeOutDuration,
      endsByItself: endsByItself,
      handle: handle,
      onRemove: () {
        entry.remove();
        entry.dispose();
      },
    ),
  );
  // Until the host has been built, dismissing means taking the entry back
  // out.
  handle._cancel = () {
    if (inserted) entry.remove();
    entry.dispose();
    handle._finish();
  };
  void insert() {
    if (!handle._active) return;
    if (!overlay.mounted) {
      handle._cancel!();
      return;
    }
    inserted = true;
    overlay.insert(entry);
  }

  if (SchedulerBinding.instance.schedulerPhase ==
      SchedulerPhase.persistentCallbacks) {
    // Called while the frame is being built (initState, build, layout): the
    // Overlay cannot take a new entry until this frame is done.
    SchedulerBinding.instance.addPostFrameCallback((_) => insert());
    SchedulerBinding.instance.ensureVisualUpdate();
  } else {
    insert();
  }
  return handle;
}

/// Fires confetti over the whole screen — one line, no widget, no
/// controller, and it removes itself when the last piece has gone.
///
/// ```dart
/// FilledButton(
///   onPressed: () => showConfetti(context),
///   child: const Text('Place order'),
/// )
/// ```
///
/// By default two cannons fire from the bottom corners
/// ([ConfettiStyle.cannons]); `style: ConfettiStyle.rain` showers it from
/// the top instead. Pass [at] to pop the confetti from a point — a
/// **global** position, such as `TapDownDetails.globalPosition` — or
/// `style: ConfettiStyle.burst` to pop it from the center of the widget
/// that [context] belongs to:
///
/// ```dart
/// GestureDetector(
///   onTapDown: (details) => showConfetti(context, at: details.globalPosition),
///   child: const Text('Tap me'),
/// )
/// ```
///
/// [count], [colors], [shapes], [speed], [scale] and [seed] are passed to
/// [ParticleEffect.confetti]. See [showParticleEffect] for [rootOverlay] and
/// for playing any other effect the same way.
ParticleOverlayHandle showConfetti(
  BuildContext context, {
  Offset? at,
  ConfettiStyle? style,
  int? count,
  List<Color>? colors,
  List<Path>? shapes,
  double speed = 1,
  double scale = 1,
  int? seed,
  bool rootOverlay = true,
}) {
  assert(
    at == null || style == null || style == ConfettiStyle.burst,
    'A point only makes sense for ConfettiStyle.burst: cannons fire from '
    'the corners and rain falls from the top.',
  );
  final resolvedStyle =
      style ?? (at == null ? ConfettiStyle.cannons : ConfettiStyle.burst);
  var origin = const Alignment(0, -0.2);
  if (resolvedStyle == ConfettiStyle.burst) {
    var global = at;
    if (global == null) {
      // No point given: pop from the middle of the calling widget.
      final box = context.findRenderObject();
      if (box is RenderBox && box.attached && box.hasSize) {
        global = box.localToGlobal(box.size.center(Offset.zero));
      }
    }
    final overlayBox = Overlay.of(context, rootOverlay: rootOverlay)
        .context
        .findRenderObject();
    if (global != null &&
        overlayBox is RenderBox &&
        overlayBox.hasSize &&
        !overlayBox.size.isEmpty) {
      final local = overlayBox.globalToLocal(global);
      origin = Alignment(
        local.dx / overlayBox.size.width * 2 - 1,
        local.dy / overlayBox.size.height * 2 - 1,
      );
    }
  }
  return showParticleEffect(
    context,
    ParticleEffect.confetti(
      style: resolvedStyle,
      origin: origin,
      count: count,
      colors: colors,
      shapes: shapes,
      speed: speed,
      scale: scale,
      seed: seed,
    ),
    rootOverlay: rootOverlay,
  );
}

/// Lets a self-ending effect hosted by [showParticleEffect] report that it
/// has finished.
class _OverlayHooks extends InheritedWidget {
  const _OverlayHooks({
    required this.effect,
    required this.onComplete,
    required super.child,
  });

  final ParticleEffect effect;
  final VoidCallback onComplete;

  @override
  bool updateShouldNotify(_OverlayHooks oldWidget) => false;
}

class _ParticleOverlayHost extends StatefulWidget {
  const _ParticleOverlayHost({
    required this.effect,
    required this.duration,
    required this.fadeOutDuration,
    required this.endsByItself,
    required this.handle,
    required this.onRemove,
  });

  final ParticleEffect effect;
  final Duration duration;
  final Duration fadeOutDuration;

  /// Whether the effect is over when its particles are gone (a confetti
  /// volley) rather than when [duration] runs out.
  final bool endsByItself;
  final ParticleOverlayHandle handle;
  final VoidCallback onRemove;

  @override
  State<_ParticleOverlayHost> createState() => _ParticleOverlayHostState();
}

class _ParticleOverlayHostState extends State<_ParticleOverlayHost>
    with TickerProviderStateMixin {
  // Both run on tickers, like the particles: the clock stops with the app.
  late final AnimationController _life;
  late final AnimationController _fade;
  bool _removed = false;

  @override
  void initState() {
    super.initState();
    widget.handle._host = this;
    _fade = AnimationController(
      vsync: this,
      duration: widget.fadeOutDuration,
      value: 1,
    )..addStatusListener((status) {
        if (status == AnimationStatus.dismissed) _remove();
      });
    _life = AnimationController(vsync: this, duration: widget.duration)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) _fadeOut();
      })
      ..forward();
  }

  void _fadeOut() {
    if (_removed || !mounted) return;
    if (widget.fadeOutDuration <= Duration.zero) {
      _remove();
    } else if (_fade.status != AnimationStatus.reverse) {
      _fade.reverse();
    }
  }

  void _remove() {
    if (_removed) return;
    _removed = true;
    widget.handle._finish();
    widget.onRemove();
  }

  /// The effect's particles are gone. Only a self-ending effect is over at
  /// that point: hearts popped by a controller, say, stay for more pops.
  void _onEffectComplete() {
    // Nothing is left on screen, so there is nothing to fade.
    if (widget.endsByItself) _remove();
  }

  @override
  void dispose() {
    _life.dispose();
    _fade.dispose();
    if (!_removed) {
      // The overlay itself went away before the effect ended.
      _removed = true;
      widget.handle._finish();
      widget.onRemove();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // An effect never takes a pointer event. One that follows the pointer
    // has to see it go by, though, and lets everything through by itself
    // (its child, which would not, it keeps out of the way: see
    // [_ParticleEffectState._buildLayers]).
    return Positioned.fill(
      child: IgnorePointer(
        ignoring: !widget.effect._followsPointer,
        child: FadeTransition(
          opacity: _fade,
          child: _OverlayHooks(
            effect: widget.effect,
            onComplete: _onEffectComplete,
            child: widget.effect,
          ),
        ),
      ),
    );
  }
}
