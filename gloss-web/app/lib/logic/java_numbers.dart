import 'dart:math' as math;
import 'dart:typed_data';

const int _digitZero = 0x30;
const int _digitFive = 0x35;
const int _digitNine = 0x39;

/// `Math.round`: halves go up, also below zero.
int javaRound(double value) => (value + 0.5).floor();

/// `Math.rint`: halves go to the even neighbour.
double javaRint(double value) => (value - value.truncateToDouble()).abs() == .5
    ? (value / 2).roundToDouble() * 2
    : value.roundToDouble();

/// The value of a Java `float`.
double javaFloat(double value) => (Float32List(1)..[0] = value)[0];

/// `Math.clamp` for values that may be NaN.
double javaClamp(double value, double low, double high) =>
    math.min(high, math.max(low, value));

/// `String.format("%.Nf")`: the shortest decimal form is rounded half up, not
/// the exact binary value as [double.toStringAsFixed] does.
String javaFixed(double value, int digits) {
  if (!value.isFinite) return value.toString();
  final double magnitude = value.abs();
  // Shortest significant digits, positioned so that magnitude is
  // `0.<sig> * 10^decExp`.
  final String exponential = magnitude.toStringAsExponential();
  final int marker = exponential.indexOf('e');
  final String sig = exponential.substring(0, marker).replaceFirst('.', '');
  final int decExp = int.parse(exponential.substring(marker + 1)) + 1;

  final int keep = decExp + digits;
  final String roundedSig;
  final int roundedExp;
  if (keep >= sig.length) {
    roundedSig = sig;
    roundedExp = decExp;
  } else if (keep < 0) {
    roundedSig = '0';
    roundedExp = 1;
  } else if (keep == 0) {
    // Every significant digit falls outside the precision: the value either
    // rounds up into the last kept place or vanishes.
    roundedSig = sig.codeUnitAt(0) >= _digitFive ? '1' : '0';
    roundedExp = sig.codeUnitAt(0) >= _digitFive ? decExp + 1 : 1;
  } else if (sig.codeUnitAt(keep) < _digitFive) {
    roundedSig = sig.substring(0, keep);
    roundedExp = decExp;
  } else {
    final List<int> units = sig.substring(0, keep).codeUnits.toList();
    int carry = keep - 1;
    while (carry >= 0 && units[carry] == _digitNine) {
      units[carry] = _digitZero;
      carry--;
    }
    if (carry < 0) {
      // All nines: 9.99 at one digit becomes 10.0, one place wider.
      roundedSig = '1';
      roundedExp = decExp + 1;
    } else {
      units[carry]++;
      roundedSig = String.fromCharCodes(units);
      roundedExp = decExp;
    }
  }

  final String integer;
  String fraction;
  if (roundedExp <= 0) {
    integer = '0';
    fraction = '${'0' * -roundedExp}$roundedSig';
  } else if (roundedExp >= roundedSig.length) {
    integer = '$roundedSig${'0' * (roundedExp - roundedSig.length)}';
    fraction = '';
  } else {
    integer = roundedSig.substring(0, roundedExp);
    fraction = roundedSig.substring(roundedExp);
  }
  if (fraction.length < digits) {
    fraction = fraction.padRight(digits, '0');
  }
  final String sign = value.isNegative ? '-' : '';
  return digits == 0 ? '$sign$integer' : '$sign$integer.$fraction';
}

/// `BigDecimal.setScale(N, HALF_UP).stripTrailingZeros().toPlainString()`.
String javaPlain(double value, int digits) {
  final String fixed = javaFixed(value, digits);
  final String short = fixed.contains('.')
      ? fixed.replaceFirst(RegExp(r'\.?0+$'), '')
      : fixed;
  return short == '-0' ? '0' : short;
}
