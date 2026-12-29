/// Rounds a particle count to a number that reads well: 5,000 rather
/// than 4,987.
int roundCount(double value) {
  if (value < 20) return value.round();
  if (value < 100) return (value / 5).round() * 5;
  if (value < 1000) return (value / 10).round() * 10;
  if (value < 10000) return (value / 100).round() * 100;
  return (value / 1000).round() * 1000;
}

/// `20000` as `20,000`.
String formatCount(int value) {
  final digits = value.toString();
  final out = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
    out.write(digits[i]);
  }
  return out.toString();
}
