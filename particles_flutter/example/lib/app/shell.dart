import 'package:flutter/material.dart';

import '../effects/effects_section.dart';
import '../engine/engine_section.dart';
import '../in_apps/in_apps_section.dart';
import '../stress/stress_section.dart';
import 'theme.dart';
import 'top_bar.dart';

/// The frame of the playground: the top bar and whichever section is open.
/// Only the open section is in the tree, so only its particles run.
class PlaygroundShell extends StatefulWidget {
  const PlaygroundShell({super.key});

  @override
  State<PlaygroundShell> createState() => _PlaygroundShellState();
}

class _PlaygroundShellState extends State<PlaygroundShell> {
  Section _section = Section.effects;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Pg.bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TopBar(
              section: _section,
              onSection: (s) => setState(() => _section = s),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: Pg.medium,
                switchInCurve: Curves.easeOut,
                child: KeyedSubtree(
                  key: ValueKey(_section),
                  child: switch (_section) {
                    Section.effects => const EffectsSection(),
                    Section.stress => const StressSection(),
                    Section.inApps => const InAppsSection(),
                    Section.engine => const EngineSection(),
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
