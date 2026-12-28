/// The one line that all texts over the hotbar share: `HudComposer.java` of
/// VolmLib.
library;

/// `HudPriority.java`.
const Map<String, int> surfacePriorities = <String, int>{
  'ambient': 10,
  'notice': 30,
  'status': 40,
  'progress': 60,
  'interactive': 80,
  'modal': 100,
  'pinned': 1000,
};

/// Between two texts, after the colours of the first one end.
const String surfaceSeparator = '  ';

final class SurfaceSegment<T> {
  const SurfaceSegment(
    this.value, {
    required this.letters,
    this.slots = const <String>['center'],
    this.priority = 40,
    this.since = 0,
    this.owner = '',
  });

  final T value;

  /// How many letters it shows. One without any takes no part.
  final int letters;

  /// The places it takes, the first free one of them.
  final List<String> slots;
  final int priority;

  /// When it came. The older one goes first.
  final int since;
  final String owner;
}

const int _budget = 150;
const List<String> _slots = <String>['left', 'center', 'right'];

/// Who stands in the line, from left to right.
List<SurfaceSegment<T>> composeSurfaceLine<T>(
  Iterable<SurfaceSegment<T>> segments,
) {
  final List<SurfaceSegment<T>> live =
      <SurfaceSegment<T>>[
        for (final SurfaceSegment<T> segment in segments)
          if (segment.letters > 0) segment,
      ]..sort((SurfaceSegment<T> a, SurfaceSegment<T> b) {
        if (a.priority != b.priority) return b.priority.compareTo(a.priority);
        if (a.since != b.since) return a.since.compareTo(b.since);
        return a.owner.compareTo(b.owner);
      });
  final Map<String, List<({int rank, SurfaceSegment<T> segment})>> lanes =
      <String, List<({int rank, SurfaceSegment<T> segment})>>{};
  int letters = 0;
  for (final SurfaceSegment<T> segment in live) {
    if (letters > 0 && letters + segment.letters > _budget) continue;
    final List<String> wanted = segment.slots.isEmpty
        ? const <String>['center']
        : segment.slots;
    final int free = wanted.indexWhere((String slot) => lanes[slot] == null);
    final int rank = free < 0 ? wanted.length - 1 : free;
    final List<({int rank, SurfaceSegment<T> segment})> lane =
        lanes[wanted[rank]] ??= <({int rank, SurfaceSegment<T> segment})>[];
    int at = lane.length;
    while (at > 0 && lane[at - 1].rank > rank) {
      at--;
    }
    lane.insert(at, (rank: rank, segment: segment));
    letters += segment.letters;
  }
  return <SurfaceSegment<T>>[
    for (final String slot in _slots)
      for (final ({int rank, SurfaceSegment<T> segment}) placed
          in lanes[slot] ?? <({int rank, SurfaceSegment<T> segment})>[])
        placed.segment,
  ];
}
