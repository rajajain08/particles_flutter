import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:particles_flutter/particles_flutter.dart';

import '../../app/theme.dart';

const _accent = Color(0xFF8B7CFF);

/// One page of the tour: the word in particles and the words under it.
class _Page {
  const _Page(this.word, this.title, this.body);

  final String word;
  final String title;
  final String body;
}

const _pages = [
  _Page(
    'HELLO',
    'Meet your new routine',
    'A calm place for the three things that matter today.',
  ),
  _Page(
    'FOCUS',
    'One thing at a time',
    'Start the timer and everything else waits its turn.',
  ),
  _Page(
    'DONE',
    'Watch it add up',
    'Every finished day is another link in your streak.',
  ),
];

/// A welcome tour whose headline is written in particles. Each page gives
/// the effect a new word, and the same particles rearrange into it.
class WelcomeMock extends StatefulWidget {
  const WelcomeMock({super.key});

  static const code = '''
// The headline. Give it another word and
// the same particles rearrange into it.
ParticleEffect.text(
  text: pages[page].word,
  textStyle: brandFont, // any typeface
  // A gradient, from left to right.
  colors: const [
    Color(0xFF7CF7FF),
    Color(0xFFB69CFF),
  ],
  height: 140,
)

// "Next" only has to change the page:
setState(() => page++);''';

  @override
  State<WelcomeMock> createState() => _WelcomeMockState();
}

class _WelcomeMockState extends State<WelcomeMock> {
  static final _brandFont = GoogleFonts.spaceGrotesk(
    fontWeight: FontWeight.w700,
  );

  int _page = 0;

  bool get _last => _page == _pages.length - 1;

  @override
  Widget build(BuildContext context) {
    final page = _pages[_page];
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF070A18), Color(0xFF1A1740)],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 58, 24, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                'Skip',
                style: Pg.ui(size: 13.5, color: Colors.white60),
              ),
            ),
            const Spacer(flex: 2),
            ParticleEffect.text(
              text: page.word,
              // The typeface of the headings, with no size of its own: the
              // word is set as large as fits.
              textStyle: _brandFont,
              colors: const [Color(0xFF7CF7FF), Color(0xFFB69CFF)],
              height: 140,
            ),
            const SizedBox(height: 18),
            Text(
              page.title,
              textAlign: TextAlign.center,
              style: Pg.display(size: 24, height: 1.2),
            ),
            const SizedBox(height: 10),
            Text(
              page.body,
              textAlign: TextAlign.center,
              style: Pg.ui(size: 14, color: Colors.white70, height: 1.45),
            ),
            const Spacer(flex: 3),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < _pages.length; i++)
                  AnimatedContainer(
                    duration: Pg.medium,
                    width: i == _page ? 22 : 7,
                    height: 7,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: i == _page ? _accent : const Color(0x33FFFFFF),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 22),
            Material(
              color: _accent,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                // After the last page the tour starts over.
                onTap: () => setState(() => _page = _last ? 0 : _page + 1),
                child: SizedBox(
                  height: 52,
                  child: Center(
                    child: Text(
                      _last ? 'Get started' : 'Next',
                      style: Pg.ui(
                        size: 15,
                        weight: FontWeight.w600,
                        color: const Color(0xFF0B0A1F),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
