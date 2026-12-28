const int _word = 0x100000000;
const int _half = 0x10000;

/// A Java `long` in two unsigned 32-bit words. The web has no 64-bit integers
/// and cuts the results of bit operators to 32 bits, so everything here is
/// arithmetic below 2^53.
final class JavaLong {
  const JavaLong(this.hi, this.lo);

  /// [value] has to be exact, so within 2^53 of zero.
  factory JavaLong.of(int value) {
    final int lo = value % _word;
    return JavaLong(((value - lo) ~/ _word) % _word, lo);
  }

  final int hi;
  final int lo;

  /// The number that [digits] spell in base 16, 16 of them at most.
  factory JavaLong.hex(String digits) {
    final String all = digits.padLeft(16, '0');
    return JavaLong(
      int.parse(all.substring(0, 8), radix: 16),
      int.parse(all.substring(8), radix: 16),
    );
  }

  JavaLong operator +(JavaLong other) {
    final int low = lo + other.lo;
    return JavaLong((hi + other.hi + low ~/ _word) % _word, low % _word);
  }

  JavaLong operator ^(JavaLong other) =>
      JavaLong(_xor(hi, other.hi), _xor(lo, other.lo));

  /// `>>>`
  JavaLong operator >>>(int bits) {
    if (bits >= 32) return JavaLong(0, hi ~/ _power(bits - 32));
    final int cut = _power(bits);
    return JavaLong(hi ~/ cut, lo ~/ cut + (hi % cut) * _power(32 - bits));
  }

  JavaLong operator <<(int bits) {
    if (bits >= 32) {
      return JavaLong((lo % _power(64 - bits)) * _power(bits - 32), 0);
    }
    final int kept = _power(32 - bits);
    return JavaLong(
      (hi % kept) * _power(bits) + lo ~/ kept,
      (lo % kept) * _power(bits),
    );
  }

  /// The low 64 bits of the product, in limbs of 16 bits.
  JavaLong operator *(JavaLong other) {
    final List<int> x = _limbs, y = other._limbs;
    final List<int> out = <int>[0, 0, 0, 0];
    for (int i = 0; i < 4; i++) {
      int carry = 0;
      for (int j = 0; i + j < 4; j++) {
        final int sum = out[i + j] + x[i] * y[j] + carry;
        out[i + j] = sum % _half;
        carry = sum ~/ _half;
      }
    }
    return JavaLong(out[3] * _half + out[2], out[1] * _half + out[0]);
  }

  /// `Math.floorMod(this, modulus)` for a positive int.
  int floorMod(int modulus) {
    int rest = 0;
    int pow64 = 1;
    for (final int limb in _limbs.reversed) {
      rest = (rest * _half + limb) % modulus;
      pow64 = (pow64 * _half) % modulus;
    }
    // A set sign bit means the value less 2^64.
    return hi >= _word ~/ 2 ? (rest - pow64) % modulus : rest;
  }

  /// `(this >>> 11) * 0x1.0p-53`, so from 0 up to 1.
  double get fraction => (hi * 0x200000 + lo ~/ 0x800) / 0x20000000000000;

  List<int> get _limbs => <int>[
    lo % _half,
    lo ~/ _half,
    hi % _half,
    hi ~/ _half,
  ];

  static int _xor(int a, int b) =>
      ((a ~/ _half) ^ (b ~/ _half)) * _half + ((a % _half) ^ (b % _half));

  static int _power(int bits) => bits == 32 ? _word : 1 << bits;
}

/// The low 32 bits of `String.hashCode`.
int javaStringHash(String value) {
  int hash = 0;
  for (int i = 0; i < value.length; i++) {
    hash = (hash * 31 + value.codeUnitAt(i)) % _word;
  }
  return hash;
}
