import 'package:flutter/widgets.dart';

/// One thing to measure: a widget that animates [count] particles of
/// [package] on a dark full-window stage.
class Scenario {
  const Scenario({
    required this.package,
    required this.scene,
    required this.count,
    required this.build,
    this.note = '',
  });

  /// Package under test, as named on pub.dev.
  final String package;

  /// What is on screen, e.g. `circles`, `snow`, `confetti`.
  final String scene;

  /// Particles alive at the same time.
  final int count;

  /// Builds the widget. Called once; the stage gives it the whole window.
  final Widget Function() build;

  /// Anything a reader needs to know to judge the comparison.
  final String note;

  String get id => '$package/$scene/$count';
}
