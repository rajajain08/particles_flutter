import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../widgets/code_panel.dart';
import '../widgets/phone_frame.dart';
import '../widgets/surfaces.dart';
import 'mocks/campfire_mock.dart';
import 'mocks/like_mock.dart';
import 'mocks/live_mock.dart';
import 'mocks/music_mock.dart';
import 'mocks/order_mock.dart';
import 'mocks/reward_mock.dart';
import 'mocks/sign_in_mock.dart';
import 'mocks/sleep_mock.dart';
import 'mocks/weather_mock.dart';
import 'mocks/welcome_mock.dart';

/// One mock screen and what there is to say about it.
class _UseCase {
  const _UseCase({
    required this.kind,
    required this.title,
    required this.blurb,
    required this.code,
    required this.screen,
    this.lightScreen = false,
  });

  final String kind;
  final String title;
  final String blurb;
  final String code;
  final Widget screen;
  final bool lightScreen;
}

const _useCases = <_UseCase>[
  _UseCase(
    kind: 'Checkout',
    title: 'Confetti when the order goes through',
    blurb: 'Press the button. One call plays the confetti over the screen '
        'and removes it when the last piece has landed.',
    code: OrderMock.code,
    screen: OrderMock(),
    lightScreen: true,
  ),
  _UseCase(
    kind: 'Social',
    title: 'Hearts on a like',
    blurb: 'Tap the heart, or double tap the photo: hearts pop from the '
        'point you touched and float away.',
    code: LikeMock.code,
    screen: LikeMock(),
  ),
  _UseCase(
    kind: 'Welcome',
    title: 'A headline written in particles',
    blurb: 'Press Next. Each page hands the effect a new word, and the '
        'particles that spelled the last one rearrange into it.',
    code: WelcomeMock.code,
    screen: WelcomeMock(),
  ),
  _UseCase(
    kind: 'Music',
    title: 'Soft lights behind a player',
    blurb: 'Bokeh drawn under the whole screen. Pause the track and the '
        'lights hold still with it.',
    code: MusicMock.code,
    screen: MusicMock(),
  ),
  _UseCase(
    kind: 'Weather',
    title: 'A sky that matches the forecast',
    blurb: 'Switch between rain, snow and a clear night. Each sky is one '
        'effect behind the content.',
    code: WeatherMock.code,
    screen: WeatherMock(),
  ),
  _UseCase(
    kind: 'Onboarding',
    title: 'A sign-in screen over a network',
    blurb: 'The dots drift under the form and move out of the way of the '
        'pointer. The form stays fully usable.',
    code: SignInMock.code,
    screen: SignInMock(),
  ),
  _UseCase(
    kind: 'Rewards',
    title: 'Sparkles on a streak, fireworks on a reward',
    blurb: 'The badge twinkles by itself. Claim the reward and a shell goes '
        'up over the page.',
    code: RewardMock.code,
    screen: RewardMock(),
  ),
  _UseCase(
    kind: 'Wellbeing',
    title: 'A sleep timer under the stars',
    blurb: 'Two effects stacked: a slow starfield, and a shooting star every '
        'few seconds.',
    code: SleepMock.code,
    screen: SleepMock(),
  ),
  _UseCase(
    kind: 'Ambience',
    title: 'A campfire',
    blurb: 'Fire fills the box it is given, so a narrow one is a campfire. '
        'Embers drift over the rest of the screen.',
    code: CampfireMock.code,
    screen: CampfireMock(),
  ),
  _UseCase(
    kind: 'Live',
    title: 'Emoji reactions on a stream',
    blurb: 'Each button is wrapped in its own emoji effect and pops on tap.',
    code: LiveMock.code,
    screen: LiveMock(),
  ),
];

/// How a card arranges its phone, words and code.
enum _CardLayout {
  /// Phone on the left, words and code on the right.
  sideBySide,

  /// Phone, words, code, top to bottom, in a row of cards of one height.
  stackedInRow,

  /// Words, phone, code, top to bottom, as tall as they need to be.
  stacked,
}

/// The effects doing a job: small mock screens in phone frames, each next
/// to the few lines that make it.
class InAppsSection extends StatelessWidget {
  const InAppsSection({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final wide = width >= Pg.wideBreakpoint;
        final columns = wide ? 2 : 1;
        final layout = width >= 1240
            ? _CardLayout.sideBySide
            : (wide ? _CardLayout.stackedInRow : _CardLayout.stacked);
        final rows = (_useCases.length / columns).ceil();
        return ListView.builder(
          padding: EdgeInsets.fromLTRB(
            wide ? 20 : Pg.gap,
            wide ? 12 : 4,
            wide ? 20 : Pg.gap,
            24,
          ),
          itemCount: rows + 1,
          itemBuilder: (context, index) {
            if (index == 0) return _Header(wide: wide);
            final first = (index - 1) * columns;
            final row = Row(
              crossAxisAlignment: layout == _CardLayout.stackedInRow
                  ? CrossAxisAlignment.stretch
                  : CrossAxisAlignment.start,
              children: [
                for (var i = first; i < first + columns; i++) ...[
                  if (i > first) const SizedBox(width: 16),
                  Expanded(
                    child: _UseCaseCard(useCase: _useCases[i], layout: layout),
                  ),
                ],
              ],
            );
            return Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: layout == _CardLayout.stackedInRow
                  ? IntrinsicHeight(child: row)
                  : row,
            );
          },
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.wide});

  final bool wide;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(4, wide ? 16 : 8, 4, wide ? 28 : 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Effects doing a job',
            style: Pg.display(size: wide ? 34 : 26),
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Text(
              'Ten screens you have probably built. Tap around in them: '
              'they are live. The code beside each one is all the particle '
              'code it has.',
              style: Pg.ui(size: 14.5, color: Pg.textMuted, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _UseCaseCard extends StatelessWidget {
  const _UseCaseCard({required this.useCase, required this.layout});

  final _UseCase useCase;
  final _CardLayout layout;

  static const _phoneWidth = 236.0;

  /// The phone at a fixed size, so that a row of cards can be measured
  /// without asking the frame.
  static Widget _sized(Widget phone, double width) => SizedBox(
        width: width,
        height: width / PhoneFrame.aspectRatio,
        child: phone,
      );

  @override
  Widget build(BuildContext context) {
    final phone = PhoneFrame(
      lightScreen: useCase.lightScreen,
      child: useCase.screen,
    );
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(useCase.kind.toUpperCase(), style: Pg.overline(color: Pg.accent)),
        const SizedBox(height: 8),
        Text(useCase.title, style: Pg.display(size: 21, height: 1.2)),
        const SizedBox(height: 8),
        Text(
          useCase.blurb,
          style: Pg.ui(size: 13.5, color: Pg.textMuted, height: 1.5),
        ),
      ],
    );
    if (layout == _CardLayout.sideBySide) {
      return Panel(
        padding: const EdgeInsets.all(20),
        child: SizedBox(
          height: _phoneWidth / PhoneFrame.aspectRatio,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _sized(phone, _phoneWidth),
              const SizedBox(width: 24),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 4),
                    words,
                    const SizedBox(height: 16),
                    Expanded(
                      child: CodePanel(code: useCase.code, expand: true),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    final inRow = layout == _CardLayout.stackedInRow;
    return Panel(
      padding: EdgeInsets.all(inRow ? 20 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: inRow
            // Phone first, so the two phones of a row line up.
            ? [
                const SizedBox(height: 4),
                Center(child: _sized(phone, 248)),
                const SizedBox(height: 24),
                words,
                const SizedBox(height: 16),
                Expanded(child: CodePanel(code: useCase.code, expand: true)),
              ]
            : [
                words,
                const SizedBox(height: 20),
                Center(child: _sized(phone, 270)),
                const SizedBox(height: 20),
                CodePanel(code: useCase.code),
              ],
      ),
    );
  }
}
