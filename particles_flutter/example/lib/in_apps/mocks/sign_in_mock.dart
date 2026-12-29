import 'package:flutter/material.dart';
import 'package:particles_flutter/particles_flutter.dart';

import '../../app/theme.dart';

const _indigo = Color(0xFF6366F1);

/// A sign-in screen over a particle network that the pointer pushes around.
class SignInMock extends StatefulWidget {
  const SignInMock({super.key});

  static const code = '''
DecoratedBox(
  decoration: const BoxDecoration(
    gradient: nightSky,
  ),
  // The form must not paint a background.
  child: const ParticleEffect.network(
    behind: true, // drawn under the form
    child: SignInForm(),
  ),
)''';

  @override
  State<SignInMock> createState() => _SignInMockState();
}

class _SignInMockState extends State<SignInMock> {
  bool _signedIn = false;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0B1022), Color(0xFF1E1B4B)],
        ),
      ),
      child: ParticleEffect.network(
        behind: true,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(flex: 3),
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [_indigo, Color(0xFFA855F7)],
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.hub_rounded, color: Colors.white),
                ),
              ),
              const SizedBox(height: 22),
              Text('Welcome back', style: Pg.display(size: 28)),
              const SizedBox(height: 6),
              Text(
                'Sign in to pick up where you left off.',
                style: Pg.ui(size: 14, color: Colors.white70),
              ),
              const SizedBox(height: 26),
              const _Field(label: 'Email', value: 'ada@lovelace.dev'),
              const SizedBox(height: 12),
              const _Field(label: 'Password', value: '••••••••••••'),
              const SizedBox(height: 18),
              Material(
                color: _signedIn ? const Color(0xFF1E9E55) : _indigo,
                borderRadius: BorderRadius.circular(14),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => setState(() => _signedIn = !_signedIn),
                  child: SizedBox(
                    height: 50,
                    child: Center(
                      child: Text(
                        _signedIn ? 'Signed in' : 'Sign in',
                        style: Pg.ui(size: 15, weight: FontWeight.w600),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Forgot your password?',
                textAlign: TextAlign.center,
                style: Pg.ui(size: 13, color: Colors.white70),
              ),
              const Spacer(flex: 2),
            ],
          ),
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 9, 14, 10),
      decoration: BoxDecoration(
        color: const Color(0xB3111533),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0x29FFFFFF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Pg.ui(size: 11, color: Colors.white60)),
          const SizedBox(height: 3),
          Text(value, style: Pg.ui(size: 14.5)),
        ],
      ),
    );
  }
}
