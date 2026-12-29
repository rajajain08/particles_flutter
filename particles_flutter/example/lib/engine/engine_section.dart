import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/theme.dart';
import '../widgets/controls.dart';
import '../widgets/section_layout.dart';
import '../widgets/surfaces.dart';
import 'toys/comets_toy.dart';
import 'toys/follow_toy.dart';
import 'toys/word_toy.dart';

enum _Toy {
  follow(
    'Follow',
    'Particles that follow the pointer',
    'Two attractors at the pointer: one pulls from a distance, a smaller '
        'one pushes back up close. The swarm circles, then drifts off.',
    'Move the pointer over the stage',
    FollowToy.code,
  ),
  word(
    'Word',
    'A word made of particles',
    'The shape sampler turns text into points and a spring holds a grain '
        'on each. Type a new word, or drag through the letters.',
    'Drag through the letters',
    WordToy.code,
  ),
  comets(
    'Comets',
    'Comets with trails',
    'Color, opacity and a trail over each lifetime. Tap the stage for a '
        'burst of sparks.',
    'Tap anywhere for sparks',
    CometsToy.code,
  );

  const _Toy(this.label, this.title, this.blurb, this.hint, this.code);

  final String label;
  final String title;
  final String blurb;
  final String hint;
  final String code;
}

/// Toys built directly on `Particles`, the widget every effect is made
/// of, each with the code behind it.
class EngineSection extends StatefulWidget {
  const EngineSection({super.key});

  @override
  State<EngineSection> createState() => _EngineSectionState();
}

class _EngineSectionState extends State<EngineSection> {
  _Toy _toy = _Toy.follow;
  final _word = TextEditingController(text: 'flutter');

  @override
  void dispose() {
    _word.dispose();
    super.dispose();
  }

  Widget _stage() {
    return Stage(
      backdrop: const [Color(0xFF05060F), Color(0xFF12122B)],
      overlays: [
        Positioned(
          left: 12,
          right: 12,
          bottom: 14,
          child: IgnorePointer(
            child: Center(
              child: StagePill(
                label: _toy.hint,
                icon: Icons.touch_app_outlined,
              ),
            ),
          ),
        ),
      ],
      child: KeyedSubtree(
        key: ValueKey(_toy),
        child: switch (_toy) {
          _Toy.follow => const FollowToy(),
          _Toy.word => WordToy(word: _word.text),
          _Toy.comets => const CometsToy(),
        },
      ),
    );
  }

  Widget _intro() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('BUILT ON PARTICLES', style: Pg.overline()),
        const SizedBox(height: 10),
        Segmented<_Toy>(
          options: {for (final toy in _Toy.values) toy: toy.label},
          value: _toy,
          onChanged: (toy) => setState(() => _toy = toy),
        ),
        const SizedBox(height: 18),
        Text(_toy.title, style: Pg.display(size: 22, height: 1.2)),
        const SizedBox(height: 6),
        Text(
          _toy.blurb,
          style: Pg.ui(size: 13, color: Pg.textMuted, height: 1.45),
        ),
        if (_toy == _Toy.word) ...[
          const SizedBox(height: 14),
          TextField(
            controller: _word,
            onChanged: (_) => setState(() {}),
            maxLength: 10,
            inputFormatters: [
              FilteringTextInputFormatter.deny(RegExp(r'\s')),
            ],
            cursorColor: Pg.accent,
            style: Pg.ui(size: 14),
            decoration: InputDecoration(
              isDense: true,
              counterText: '',
              hintText: 'Type a word',
              hintStyle: Pg.ui(size: 14, color: Pg.textFaint),
              filled: true,
              fillColor: Pg.well,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(Pg.radiusSmall),
                borderSide: const BorderSide(color: Pg.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(Pg.radiusSmall),
                borderSide: const BorderSide(color: Pg.accent),
              ),
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (width < Pg.wideBreakpoint) {
          return StackedSection(
            stage: _stage(),
            controls: _intro(),
            code: _toy.code,
          );
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(Pg.gap, 0, Pg.gap, Pg.gap),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _stage()),
              const SizedBox(width: Pg.gap),
              SizedBox(
                // The code is the point here: give it a wider panel.
                width: sidePanelWidth(width, roomy: 440),
                child: SidePanel(controls: _intro(), code: _toy.code),
              ),
            ],
          ),
        );
      },
    );
  }
}
