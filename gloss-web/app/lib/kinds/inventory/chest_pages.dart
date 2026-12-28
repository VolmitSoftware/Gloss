import 'dart:math' as math;

/// The pages of a list, from 0. Every step stays inside.
abstract final class ChestPages {
  /// An empty list still has one page.
  static int count(int entries, int size) =>
      size < 1 || entries <= 0 ? 1 : (entries + size - 1) ~/ size;

  static int clamp(int page, int entries, int size) =>
      page.clamp(0, count(entries, size) - 1);

  static List<T> of<T>(List<T> entries, int page, int size) {
    final int from = math.max(0, page) * size;
    return size < 1 || from >= entries.length
        ? const <Never>[]
        : entries.sublist(from, math.min(entries.length, from + size));
  }

  /// The page that `navigate` with mode `page` goes to: `next`, `prev` or a
  /// number. Everything else stays.
  static int target(String? target, int page, int entries, int size) => clamp(
    switch (target?.toLowerCase()) {
      'next' => page + 1,
      'prev' => page - 1,
      final String number when _number.hasMatch(number.trim()) => int.parse(
        number.trim(),
      ),
      _ => page,
    },
    entries,
    size,
  );

  static final RegExp _number = RegExp(r'^[+-]?\d{1,9}$');
}
