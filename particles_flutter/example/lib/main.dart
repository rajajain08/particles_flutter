import 'package:flutter/material.dart';
import 'guide/index_screen.dart';
import 'guide/theme.dart';

void main() {
  runApp(const FieldGuideApp());
}

class FieldGuideApp extends StatelessWidget {
  const FieldGuideApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      // Also the browser tab title on the web, so say what the page is.
      title: 'particles_flutter — particle effects for Flutter (live demo)',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: GuideTheme.paper,
        colorScheme: ColorScheme.fromSeed(seedColor: GuideTheme.rust),
        useMaterial3: true,
      ),
      home: const IndexScreen(),
    );
  }
}
