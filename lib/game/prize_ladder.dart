/// Prize for each level, index 0 = level 1.
const prizes = <int>[
  100, 200, 300, 500, 1000, //
  2000, 4000, 8000, 16000, 32000, //
  64000, 125000, 250000, 500000, 1000000,
];

/// Levels (1-based) that guarantee their prize once reached.
const safeLevels = {5, 10, 15};

String formatPrize(int amount) {
  final s = amount.toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
    buf.write(s[i]);
  }
  return '$buf \$';
}

/// Money kept when answering wrong after having cleared [levelsCleared] levels.
int guaranteedPrize(int levelsCleared) {
  var best = 0;
  for (final l in safeLevels) {
    if (l <= levelsCleared) best = prizes[l - 1];
  }
  return best;
}

/// Money banked after clearing [levelsCleared] levels (for walking away).
int bankedPrize(int levelsCleared) =>
    levelsCleared == 0 ? 0 : prizes[levelsCleared - 1];
