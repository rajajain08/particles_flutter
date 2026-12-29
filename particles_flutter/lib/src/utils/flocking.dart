import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:particles_flutter/src/component/particle/particle.dart';

/// Makes particles move as a flock — birds, fish, a swarm of insects — with
/// the classic "boids" rules: every particle looks at the neighbours within
/// [perceptionRadius] and
///
/// * keeps a little distance from the ones that are too close
///   ([separation]),
/// * turns to fly the way they fly ([alignment]),
/// * and drifts toward the middle of the group ([cohesion]).
///
/// Nothing leads the flock; groups form, turn together, split and rejoin by
/// themselves.
///
/// [update] has the shape of `Particles.onTick`, so a flock is one line:
///
/// ```dart
/// class Birds extends StatefulWidget {
///   const Birds({super.key});
///
///   @override
///   State<Birds> createState() => _BirdsState();
/// }
///
/// class _BirdsState extends State<Birds> {
///   // Keep the flock (and the particles) in the State, not in build.
///   final flock = Flock(perceptionRadius: 60, minSpeed: 70, maxSpeed: 150);
///   final rng = Random();
///   late final birds = List.generate(
///     200,
///     (_) => TriangularParticle(
///       width: 6,
///       height: 10,
///       color: Colors.white,
///       velocity: Offset.fromDirection(rng.nextDouble() * 2 * pi, 100),
///       alignToVelocity: true, // the tip points where the bird is going
///     ),
///   );
///
///   @override
///   Widget build(BuildContext context) {
///     return LayoutBuilder(
///       builder: (context, constraints) {
///         // Lets birds see their neighbours across the wrap-around edges.
///         flock.worldSize = constraints.biggest;
///         return Particles(
///           boundType: BoundType.wrapAround,
///           onTick: flock.update,
///           particles: birds,
///         );
///       },
///     );
///   }
/// }
/// ```
///
/// A flock only steers: every frame it gives each particle a new
/// `currentVelocity`, between [minSpeed] and [maxSpeed], and the engine
/// moves the particles as usual. Bounds, `ParticlePhysics` (a little
/// `turbulence` makes a flock meander) and trails all keep working.
///
/// Every setting can be changed while the flock is flying — from a slider,
/// say. Set [avoid] to the pointer position and the flock parts around it.
///
/// Neighbours are found through a uniform grid, not by comparing every
/// pair, so the cost grows with the number of birds rather than its square:
/// a couple of thousand birds take a fraction of a millisecond per frame.
///
/// `ParticleEffect.swarm` is a ready-made flock built on this class.
class Flock {
  /// Creates a flock. The defaults give a loose, lively flock for particles
  /// about ten pixels long; see each property for what it does.
  Flock({
    this.separation = 2,
    this.alignment = 1,
    this.cohesion = 1,
    this.perceptionRadius = 60,
    double? separationDistance,
    this.minSpeed = 70,
    this.maxSpeed = 150,
    this.maxForce = 240,
    this.wander = 0,
    this.worldSize,
    this.avoid,
    this.avoidRadius = 120,
    Random? random,
  })  : assert(perceptionRadius >= 0, 'perceptionRadius cannot be negative'),
        assert(separationDistance == null || separationDistance >= 0,
            'separationDistance cannot be negative'),
        assert(minSpeed >= 0, 'minSpeed cannot be negative'),
        assert(maxSpeed >= minSpeed, 'maxSpeed must be at least minSpeed'),
        assert(maxForce >= 0, 'maxForce cannot be negative'),
        assert(wander >= 0, 'wander cannot be negative'),
        assert(avoidRadius >= 0, 'avoidRadius cannot be negative'),
        separationDistance = separationDistance ?? perceptionRadius * 0.5,
        _rng = random ?? Random();

  /// How strongly a bird steers away from neighbours closer than
  /// [separationDistance]. `0` lets them pile up; higher values space the
  /// flock out.
  double separation;

  /// How strongly a bird turns to match the direction and speed of the
  /// neighbours it can see. This is what makes a group turn as one; `0`
  /// gives a milling cloud of insects instead of a flock.
  double alignment;

  /// How strongly a bird steers toward the middle of the neighbours it can
  /// see. This is what holds a group together; `0` lets it thin out.
  double cohesion;

  /// How far a bird can see, in pixels. Only particles within this distance
  /// count as its neighbours. Larger values give bigger, more unanimous
  /// flocks (and more work per frame).
  double perceptionRadius;

  /// Neighbours closer than this many pixels are "too close" and are
  /// steered away from, with the weight [separation]. Birds in a flock end
  /// up about two thirds of this distance apart. Defaults to half the
  /// [perceptionRadius] given to the constructor.
  double separationDistance;

  /// The slowest a bird flies, in px/s. Birds do not hover: a particle
  /// slower than this is sped up.
  double minSpeed;

  /// The fastest a bird flies, in px/s.
  double maxSpeed;

  /// The hardest a bird can turn or accelerate for any one of the rules, in
  /// px/s². Low values give wide, lazy turns; high values make the flock
  /// twitchy.
  double maxForce;

  /// Strength, in px/s², of a small push that slowly changes direction, a
  /// different one for every bird. It keeps a flock from ever settling into
  /// a straight line. `0` (the default) switches it off.
  double wander;

  /// The size of the canvas when it wraps around
  /// (`BoundType.wrapAround`): with it, a bird near one edge sees its
  /// neighbours near the opposite edge, so a flock crossing an edge stays
  /// one flock. Leave `null` for any other kind of bounds.
  Size? worldSize;

  /// A point the flock flees from — the pointer, a predator — or `null`
  /// (the default) for none. Birds within [avoidRadius] of it steer away,
  /// harder the closer they are.
  ///
  /// ```dart
  /// Listener(
  ///   behavior: HitTestBehavior.opaque,
  ///   onPointerHover: (event) => flock.avoid = event.localPosition,
  ///   child: Particles(onTick: flock.update, particles: birds),
  /// )
  /// ```
  Offset? avoid;

  /// How close, in pixels, a bird has to be to [avoid] to react to it.
  double avoidRadius;

  /// Finds neighbours by comparing every pair of particles instead of
  /// through the grid. Much slower, and exactly what the grid must agree
  /// with: it is here so that tests can check one against the other.
  @visibleForTesting
  bool debugCompareAllPairs = false;

  final Random _rng;

  /// How quickly a bird closes the gap between the velocity it has and the
  /// one a rule asks for, per second (until [maxForce] caps it).
  static const double _response = 8;

  /// However crowded a bird is, the push apart is never more than this
  /// many times [maxForce].
  static const double _crowdLimit = 3;

  /// A grid never has more cells than this along one side.
  static const int _maxCellsPerSide = 256;

  // Per-bird working state, reused from frame to frame.
  int _capacity = 0;
  Float64List _px = Float64List(0), _py = Float64List(0);
  Float64List _vx = Float64List(0), _vy = Float64List(0);

  /// What each bird saw: how many neighbours, their summed velocity, the
  /// summed offsets to them, and the push away from the close ones.
  Int32List _seen = Int32List(0);
  Float64List _sumVx = Float64List(0), _sumVy = Float64List(0);
  Float64List _sumDx = Float64List(0), _sumDy = Float64List(0);
  Float64List _pushX = Float64List(0), _pushY = Float64List(0);
  Float32List _heading = Float32List(0);

  // The grid: bird indices sorted by cell.
  Int32List _cellOf = Int32List(0);
  Int32List _sorted = Int32List(0);
  Int32List _cellStart = Int32List(0);
  int _birds = 0;

  /// How many neighbours the particle at [index] of the list could see on
  /// the last [update] — `0` for a loner, more in the thick of a flock.
  /// Handy for colouring or sizing birds by how crowded they are.
  int neighborCount(int index) =>
      index >= 0 && index < _birds ? _seen[index] : 0;

  void _reserve(int count) {
    if (count <= _capacity) return;
    final wandering = _heading;
    _capacity = count + (count >> 2) + 16;
    _px = Float64List(_capacity);
    _py = Float64List(_capacity);
    _vx = Float64List(_capacity);
    _vy = Float64List(_capacity);
    _seen = Int32List(_capacity);
    _sumVx = Float64List(_capacity);
    _sumVy = Float64List(_capacity);
    _sumDx = Float64List(_capacity);
    _sumDy = Float64List(_capacity);
    _pushX = Float64List(_capacity);
    _pushY = Float64List(_capacity);
    _cellOf = Int32List(_capacity);
    _sorted = Int32List(_capacity);
    // Every bird wanders its own way; the ones already flying keep theirs.
    _heading = Float32List(_capacity)..setRange(0, wandering.length, wandering);
    for (var i = wandering.length; i < _capacity; i++) {
      _heading[i] = _rng.nextDouble() * 2 * pi;
    }
  }

  /// Steers every particle of [particles] for a frame of [deltaTime]
  /// seconds. Pass it to `Particles.onTick`:
  ///
  /// ```dart
  /// Particles(onTick: flock.update, particles: birds)
  /// ```
  ///
  /// It reads each particle's `position` and `currentVelocity` and writes a
  /// new `currentVelocity`; it never moves a particle itself.
  void update(List<Particle> particles, double deltaTime) {
    final count = particles.length;
    if (count == 0) {
      _birds = 0;
      return;
    }
    // No time has passed (the first frame, or the first after a pause):
    // nothing to steer, and what the birds saw last still stands.
    if (!(deltaTime > 0)) return;
    _reserve(count);
    _birds = count;
    final px = _px, py = _py, vx = _vx, vy = _vy;

    final world = worldSize;
    final wraps =
        world != null && world.isFinite && world.width > 0 && world.height > 0;
    final worldWidth = wraps ? world.width : 0.0;
    final worldHeight = wraps ? world.height : 0.0;

    var finite = true;
    for (var i = 0; i < count; i++) {
      final p = particles[i];
      final position = p.position, velocity = p.currentVelocity;
      var x = position.dx, y = position.dy;
      if (!x.isFinite || !y.isFinite) {
        // A particle that is nowhere can be nobody's neighbour.
        finite = false;
        x = y = double.nan;
      } else if (wraps) {
        x %= worldWidth;
        y %= worldHeight;
      }
      px[i] = x;
      py[i] = y;
      vx[i] = velocity.dx.isFinite ? velocity.dx : 0;
      vy[i] = velocity.dy.isFinite ? velocity.dy : 0;
    }

    _seen.fillRange(0, count, 0);
    _sumVx.fillRange(0, count, 0);
    _sumVy.fillRange(0, count, 0);
    _sumDx.fillRange(0, count, 0);
    _sumDy.fillRange(0, count, 0);
    _pushX.fillRange(0, count, 0);
    _pushY.fillRange(0, count, 0);

    final radius = perceptionRadius;
    if (count > 1 && radius > 0 && radius.isFinite) {
      final viaGrid = !debugCompareAllPairs &&
          finite &&
          _meetThroughGrid(count, radius, wraps, worldWidth, worldHeight);
      if (!viaGrid) {
        _meetAllPairs(count, radius, wraps, worldWidth, worldHeight);
      }
    }

    _steer(particles, count, deltaTime);
  }

  /// Records that birds [i] and [j] see each other. ([dx], [dy]) is the
  /// way from [i] to [j] and [distanceSquared] its squared length.
  void _meet(int i, int j, double dx, double dy, double distanceSquared) {
    _seen[i]++;
    _seen[j]++;
    _sumVx[i] += _vx[j];
    _sumVy[i] += _vy[j];
    _sumVx[j] += _vx[i];
    _sumVy[j] += _vy[i];
    _sumDx[i] += dx;
    _sumDy[i] += dy;
    _sumDx[j] -= dx;
    _sumDy[j] -= dy;

    final near = separationDistance;
    if (distanceSquared >= near * near) return;
    double ux, uy, closeness;
    if (distanceSquared > 1e-12) {
      final distance = sqrt(distanceSquared);
      ux = dx / distance;
      uy = dy / distance;
      // Nothing at the edge of the comfortable distance, 1 at half of it,
      // and more and more the nearer they get.
      closeness = near / distance - 1;
      if (closeness > _crowdLimit) closeness = _crowdLimit;
    } else {
      // On top of each other: there is no direction to part in, so make
      // one up (the same one every time, for a given pair).
      final angle = (i * 0.618 + j * 0.382) * 2 * pi;
      ux = cos(angle);
      uy = sin(angle);
      closeness = _crowdLimit;
    }
    _pushX[i] -= ux * closeness;
    _pushY[i] -= uy * closeness;
    _pushX[j] += ux * closeness;
    _pushY[j] += uy * closeness;
  }

  /// Neighbour search the obvious way: every pair once.
  void _meetAllPairs(
    int count,
    double radius,
    bool wraps,
    double worldWidth,
    double worldHeight,
  ) {
    final px = _px, py = _py;
    final radiusSquared = radius * radius;
    final halfWidth = worldWidth / 2, halfHeight = worldHeight / 2;
    for (var i = 0; i < count; i++) {
      final x = px[i], y = py[i];
      for (var j = i + 1; j < count; j++) {
        var dx = px[j] - x, dy = py[j] - y;
        if (wraps) {
          if (dx > halfWidth) {
            dx -= worldWidth;
          } else if (dx < -halfWidth) {
            dx += worldWidth;
          }
          if (dy > halfHeight) {
            dy -= worldHeight;
          } else if (dy < -halfHeight) {
            dy += worldHeight;
          }
        }
        final distanceSquared = dx * dx + dy * dy;
        // NaN compares false: a particle that is nowhere meets nobody.
        if (distanceSquared < radiusSquared) {
          _meet(i, j, dx, dy, distanceSquared);
        }
      }
    }
  }

  /// Neighbour search over a uniform grid whose cells are at least
  /// [radius] wide: a bird's neighbours are all in its own cell or one of
  /// the eight around it. Returns false, having recorded nothing, when the
  /// birds cannot be put in a grid; the caller then compares every pair.
  bool _meetThroughGrid(
    int count,
    double radius,
    bool wraps,
    double worldWidth,
    double worldHeight,
  ) {
    final px = _px, py = _py;
    double left = 0, top = 0, cellWidth, cellHeight;
    int cols, rows;
    if (wraps) {
      cols = (worldWidth / radius).floor();
      rows = (worldHeight / radius).floor();
      // With fewer than three cells across, a cell's left and right
      // neighbours are the same cell and pairs would be met twice.
      if (cols < 3 || rows < 3) return false;
      if (cols > _maxCellsPerSide) cols = _maxCellsPerSide;
      if (rows > _maxCellsPerSide) rows = _maxCellsPerSide;
      cellWidth = worldWidth / cols;
      cellHeight = worldHeight / rows;
    } else {
      var right = double.negativeInfinity, bottom = double.negativeInfinity;
      left = top = double.infinity;
      for (var i = 0; i < count; i++) {
        final x = px[i], y = py[i];
        if (x < left) left = x;
        if (x > right) right = x;
        if (y < top) top = y;
        if (y > bottom) bottom = y;
      }
      final spanX = right - left, spanY = bottom - top;
      if (!spanX.isFinite || !spanY.isFinite) return false;
      // A stray bird far away must not blow the grid up: grow the cells
      // instead.
      cellWidth = cellHeight = radius;
      if (spanX / cellWidth >= _maxCellsPerSide) {
        cellWidth = spanX / (_maxCellsPerSide - 1);
      }
      if (spanY / cellHeight >= _maxCellsPerSide) {
        cellHeight = spanY / (_maxCellsPerSide - 1);
      }
      cols = (spanX / cellWidth).floor() + 1;
      rows = (spanY / cellHeight).floor() + 1;
    }
    final cellCount = cols * rows;
    if (_cellStart.length < cellCount + 2) {
      _cellStart = Int32List(cellCount + 2);
    } else {
      _cellStart.fillRange(0, cellCount + 2, 0);
    }
    final cellOf = _cellOf, sorted = _sorted, cellStart = _cellStart;

    // Counting sort of the birds by cell.
    for (var i = 0; i < count; i++) {
      var cx = ((px[i] - left) / cellWidth).floor();
      var cy = ((py[i] - top) / cellHeight).floor();
      if (cx < 0) {
        cx = 0;
      } else if (cx >= cols) {
        cx = cols - 1;
      }
      if (cy < 0) {
        cy = 0;
      } else if (cy >= rows) {
        cy = rows - 1;
      }
      final cell = cy * cols + cx;
      cellOf[i] = cell;
      cellStart[cell + 2]++;
    }
    // After this, cellStart[c + 1] is where cell c begins…
    for (var c = 0; c < cellCount; c++) {
      cellStart[c + 2] += cellStart[c + 1];
    }
    // …and filling moves it to where cell c ends, which leaves cell c
    // spanning cellStart[c] .. cellStart[c + 1].
    for (var i = 0; i < count; i++) {
      sorted[cellStart[cellOf[i] + 1]++] = i;
    }

    final radiusSquared = radius * radius;
    final halfWidth = worldWidth / 2, halfHeight = worldHeight / 2;
    for (var cy = 0; cy < rows; cy++) {
      for (var cx = 0; cx < cols; cx++) {
        final cell = cy * cols + cx;
        final from = cellStart[cell], to = cellStart[cell + 1];
        if (from == to) continue;

        // The four neighbouring cells "ahead" of this one: right,
        // down-left, down, down-right. The other four meet this cell when
        // their own turn comes, so every pair of cells is visited once.
        var right = cx + 1, below = cy + 1, behind = cx - 1;
        if (wraps) {
          if (right == cols) right = 0;
          if (below == rows) below = 0;
          if (behind < 0) behind = cols - 1;
        }
        final hasRight = right < cols;
        final hasBelow = below < rows;
        final hasBehind = behind >= 0;
        final n0 = hasRight ? cy * cols + right : -1;
        final n1 = hasBelow && hasBehind ? below * cols + behind : -1;
        final n2 = hasBelow ? below * cols + cx : -1;
        final n3 = hasBelow && hasRight ? below * cols + right : -1;

        for (var s = from; s < to; s++) {
          final i = sorted[s];
          final x = px[i], y = py[i];

          // Its own cell: each pair once.
          for (var t = s + 1; t < to; t++) {
            final j = sorted[t];
            final dx = px[j] - x, dy = py[j] - y;
            final distanceSquared = dx * dx + dy * dy;
            if (distanceSquared < radiusSquared) {
              _meet(i, j, dx, dy, distanceSquared);
            }
          }

          for (var k = 0; k < 4; k++) {
            final other = k == 0 ? n0 : (k == 1 ? n1 : (k == 2 ? n2 : n3));
            if (other < 0) continue;
            final end = cellStart[other + 1];
            for (var t = cellStart[other]; t < end; t++) {
              final j = sorted[t];
              var dx = px[j] - x, dy = py[j] - y;
              if (wraps) {
                if (dx > halfWidth) {
                  dx -= worldWidth;
                } else if (dx < -halfWidth) {
                  dx += worldWidth;
                }
                if (dy > halfHeight) {
                  dy -= worldHeight;
                } else if (dy < -halfHeight) {
                  dy += worldHeight;
                }
              }
              final distanceSquared = dx * dx + dy * dy;
              if (distanceSquared < radiusSquared) {
                _meet(i, j, dx, dy, distanceSquared);
              }
            }
          }
        }
      }
    }
    return true;
  }

  /// Turns what every bird saw into its new velocity.
  void _steer(List<Particle> particles, int count, double deltaTime) {
    final px = _px, py = _py, vx = _vx, vy = _vy;
    final seen = _seen;
    final wSeparation = separation, wAlignment = alignment;
    final wCohesion = cohesion;
    final top = maxSpeed, slowest = minSpeed < maxSpeed ? minSpeed : maxSpeed;
    final force = maxForce;
    final forceSquared = force * force;
    final fear = avoid;
    final fearRadius = avoidRadius;
    final wandering = wander;
    final heading = _heading;
    final reach = perceptionRadius > 0 ? perceptionRadius / 2 : 1.0;
    // A random walk: its spread grows with the square root of time.
    final turn = wandering > 0 ? 2.2 * sqrt(deltaTime) : 0.0;

    for (var i = 0; i < count; i++) {
      var x = vx[i], y = vy[i];
      var ax = 0.0, ay = 0.0;

      final neighbours = seen[i];
      if (neighbours > 0) {
        if (wAlignment != 0) {
          // Fly the way, and at the pace, the others do.
          var sx = (_sumVx[i] / neighbours - x) * _response;
          var sy = (_sumVy[i] / neighbours - y) * _response;
          final m = sx * sx + sy * sy;
          if (m > forceSquared) {
            final k = force / sqrt(m);
            sx *= k;
            sy *= k;
          }
          ax += sx * wAlignment;
          ay += sy * wAlignment;
        }
        if (wCohesion != 0) {
          // Head for the middle of them: gently when it is near, with all
          // its might once it is half a perception radius away.
          final cx = _sumDx[i] / neighbours, cy = _sumDy[i] / neighbours;
          final distance = sqrt(cx * cx + cy * cy);
          if (distance > 1e-9) {
            final pull = distance >= reach ? 1.0 : distance / reach;
            final k = force * pull * wCohesion / distance;
            ax += cx * k;
            ay += cy * k;
          }
        }
        if (wSeparation != 0) {
          // Away from the ones that are too close: every one of them
          // pushes, the closest hardest. A bird hemmed in on one side is
          // pushed harder than any other rule can pull.
          var ox = _pushX[i], oy = _pushY[i];
          final crowding = ox * ox + oy * oy;
          if (crowding > _crowdLimit * _crowdLimit) {
            final k = _crowdLimit / sqrt(crowding);
            ox *= k;
            oy *= k;
          }
          ax += ox * force * wSeparation;
          ay += oy * force * wSeparation;
        }
      }

      if (fear != null && fearRadius > 0) {
        final dx = px[i] - fear.dx, dy = py[i] - fear.dy;
        final distanceSquared = dx * dx + dy * dy;
        if (distanceSquared < fearRadius * fearRadius) {
          final distance = sqrt(distanceSquared);
          final panic = 1 - distance / fearRadius;
          if (distance > 1e-9) {
            // Stronger than everything else put together: fleeing first.
            final k = force * 5 * panic / distance;
            ax += dx * k;
            ay += dy * k;
          }
        }
      }

      if (wandering > 0) {
        final angle = heading[i] + (_rng.nextDouble() - 0.5) * turn;
        heading[i] = angle;
        ax += cos(angle) * wandering;
        ay += sin(angle) * wandering;
      }

      x += ax * deltaTime;
      y += ay * deltaTime;

      final speedSquared = x * x + y * y;
      if (speedSquared > top * top) {
        final k = top / sqrt(speedSquared);
        x *= k;
        y *= k;
      } else if (speedSquared < slowest * slowest) {
        if (speedSquared > 1e-12) {
          final k = slowest / sqrt(speedSquared);
          x *= k;
          y *= k;
        } else {
          // Standing still: take off in its own direction.
          x = cos(heading[i]) * slowest;
          y = sin(heading[i]) * slowest;
        }
      }
      particles[i].currentVelocity = Offset(x, y);
    }
  }
}
