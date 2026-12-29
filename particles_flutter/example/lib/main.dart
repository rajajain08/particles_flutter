import 'package:flutter/material.dart';

import 'app/shell.dart';
import 'app/theme.dart';

void main() => runApp(const PlaygroundApp());

/// The live demo of particles_flutter: a playground for every effect.
class PlaygroundApp extends StatelessWidget {
  const PlaygroundApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      // Also the browser tab title on the web, so say what the page is.
      title: 'particles_flutter — particle effects for Flutter (live demo)',
      debugShowCheckedModeBanner: false,
      theme: Pg.theme(),
      home: const PlaygroundShell(),
    );
  }
}
