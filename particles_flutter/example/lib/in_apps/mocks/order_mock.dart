import 'package:flutter/material.dart';
import 'package:particles_flutter/particles_flutter.dart';

import '../../app/theme.dart';

const _ink = Color(0xFF15161A);
const _muted = Color(0xFF7A7D87);
const _line = Color(0xFFECEAE5);

/// A checkout screen: placing the order sets off confetti.
class OrderMock extends StatefulWidget {
  const OrderMock({super.key});

  static const code = '''
FilledButton(
  onPressed: () {
    placeOrder();
    showConfetti(context); // that is all
  },
  child: const Text('Place order'),
)

// The demo adds rootOverlay: false, to
// keep the confetti inside the phone.''';

  @override
  State<OrderMock> createState() => _OrderMockState();
}

class _OrderMockState extends State<OrderMock> {
  bool _placed = false;

  void _placeOrder() {
    setState(() => _placed = true);
    showConfetti(context, rootOverlay: false);
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFFF6F5F1),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 60, 20, 24),
        child: AnimatedSwitcher(
          duration: Pg.medium,
          child: _placed ? _confirmation() : _basket(),
        ),
      ),
    );
  }

  Widget _basket() {
    return Column(
      key: const ValueKey('basket'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Your order', style: Pg.display(size: 26, color: _ink)),
        const SizedBox(height: 4),
        Text(
          'Kaffebar Nord · ready in 15 min',
          style: Pg.ui(size: 13, color: _muted),
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _line),
          ),
          child: Column(
            children: [
              const _Item(
                icon: Icons.coffee_rounded,
                tint: Color(0xFF9A6B4B),
                name: 'Oat flat white',
                detail: 'Large · 2',
                price: r'$9.00',
              ),
              const SizedBox(height: 14),
              const _Item(
                icon: Icons.bakery_dining_rounded,
                tint: Color(0xFFD99A2B),
                name: 'Almond croissant',
                detail: 'Warmed · 1',
                price: r'$4.50',
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Divider(height: 1, color: _line),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Total',
                      style: Pg.ui(
                        size: 15,
                        weight: FontWeight.w600,
                        color: _ink,
                      ),
                    ),
                  ),
                  Text(
                    r'$13.50',
                    style: Pg.ui(
                      size: 15,
                      weight: FontWeight.w600,
                      color: _ink,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _line),
          ),
          child: const Column(
            children: [
              _Detail(
                icon: Icons.storefront_outlined,
                label: 'Pick up',
                value: 'Storgata 12',
              ),
              SizedBox(height: 12),
              _Detail(
                icon: Icons.credit_card_rounded,
                label: 'Pay with',
                value: 'Visa ·· 4242',
              ),
            ],
          ),
        ),
        const Spacer(),
        _Button(label: r'Place order · $13.50', onTap: _placeOrder),
      ],
    );
  }

  Widget _confirmation() {
    return Column(
      key: const ValueKey('confirmation'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Spacer(),
        Center(
          child: Container(
            width: 76,
            height: 76,
            decoration: const BoxDecoration(
              color: Color(0xFFDDF5E5),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_rounded,
              size: 40,
              color: Color(0xFF1E9E55),
            ),
          ),
        ),
        const SizedBox(height: 22),
        Text(
          'Order placed',
          textAlign: TextAlign.center,
          style: Pg.display(size: 26, color: _ink),
        ),
        const SizedBox(height: 6),
        Text(
          'We will ping you when it is ready.',
          textAlign: TextAlign.center,
          style: Pg.ui(size: 14, color: _muted),
        ),
        const Spacer(),
        _Button(
          label: 'Order again',
          outlined: true,
          onTap: () => setState(() => _placed = false),
        ),
      ],
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({
    required this.icon,
    required this.tint,
    required this.name,
    required this.detail,
    required this.price,
  });

  final IconData icon;
  final Color tint;
  final String name;
  final String detail;
  final String price;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: tint.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 22, color: tint),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: Pg.ui(size: 14, weight: FontWeight.w500, color: _ink),
              ),
              const SizedBox(height: 2),
              Text(detail, style: Pg.ui(size: 12, color: _muted)),
            ],
          ),
        ),
        Text(price, style: Pg.ui(size: 14, color: _ink)),
      ],
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 19, color: _muted),
        const SizedBox(width: 10),
        Expanded(child: Text(label, style: Pg.ui(size: 13.5, color: _muted))),
        Text(
          value,
          style: Pg.ui(size: 13.5, weight: FontWeight.w500, color: _ink),
        ),
      ],
    );
  }
}

class _Button extends StatelessWidget {
  const _Button({
    required this.label,
    required this.onTap,
    this.outlined = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: outlined ? Colors.transparent : _ink,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: outlined ? const BorderSide(color: _ink) : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 54,
          child: Center(
            child: Text(
              label,
              style: Pg.ui(
                size: 15,
                weight: FontWeight.w600,
                color: outlined ? _ink : Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
