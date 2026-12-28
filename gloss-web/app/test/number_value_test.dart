import 'package:gloss_editor/logic/number_value.dart';
import 'package:test/test.dart';

void main() {
  test('the bounds still apply when a value is committed', () {
    expect(normalizeNumber(0, decimals: 2, min: 0.25, max: 4), 0.25);
    expect(normalizeNumber(12, decimals: 2, min: 0.25, max: 4), 4);
  });

  group('number value', () {
    test('should parse finite numbers only', () {
      expect(parseNumber(' 1.5 '), 1.5);
      expect(parseNumber('-0'), 0);
      expect(parseNumber(''), isNull);
      expect(parseNumber('1e400'), isNull);
      expect(parseNumber('abc'), isNull);
    });

    test('should format without float noise or trailing zeros', () {
      expect(formatNumber(1.5000, decimals: 3), '1.5');
      expect(formatNumber(0.1 + 0.2, decimals: 3), '0.3');
      expect(formatNumber(-0.0001, decimals: 3), '0');
      expect(formatNumber(2.6, integer: true), '3');
      expect(formatNumber(double.nan), '0');
    });

    test('should round to the decimals and clamp to the bounds', () {
      expect(normalizeNumber(1.23456, decimals: 2), 1.23);
      expect(normalizeNumber(7.6, integer: true), 8);
      expect(normalizeNumber(12, min: 0, max: 10), 10);
      expect(normalizeNumber(-3, min: 0), 0);
      expect(normalizeNumber(99), 99);
    });

    test('should snap a slider value onto its step', () {
      expect(snapToStep(0.537, step: 0.05, decimals: 3), 0.55);
      expect(snapToStep(3.2, step: 0, decimals: 3), 3.2);
      expect(snapToStep(7, step: 2, decimals: 0), 8);
    });
  });
}
