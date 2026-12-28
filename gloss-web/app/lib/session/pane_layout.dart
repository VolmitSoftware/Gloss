/// Which panes of the frame are open and how wide they are, and where that is
/// kept.
///
/// ```dart
/// PaneLayout panes = PaneLayout.load();
/// panes = panes.resized(Pane.side, 312, viewport: 1440);
/// panes.persist();
/// ```
library;

import 'dart:convert';

import '../services/storage_service.dart';

enum Pane {
  side(fallback: 280, min: 220, max: 480),
  dock(fallback: 360, min: 320, max: 640),
  problems(fallback: 200, min: 120, max: 480);

  const Pane({required this.fallback, required this.min, required this.max});

  /// Its size at first, and after a double press on its edge.
  final double fallback, min, max;
}

class PaneLayout {
  const PaneLayout({
    this.sideWidth = 280,
    this.dockWidth = 360,
    this.problemsHeight = 200,
    this.sideOpen = true,
    this.dockOpen = true,
  });

  final double sideWidth;
  final double dockWidth;
  final double problemsHeight;
  final bool sideOpen;
  final bool dockOpen;

  static const PaneLayout defaults = PaneLayout();

  /// What the work between the two columns keeps.
  static const double minMiddle = 420;

  /// Up to this width of the window the side column lies over the work, and
  /// there is no dock.
  static const double sideCoversBelow = 760;

  /// Up to this width of the window the dock lies over the work.
  static const double dockCoversBelow = 1080;

  static const String storageKey = 'gloss.panes.v1';

  double sizeOf(Pane pane) => switch (pane) {
    Pane.side => sideWidth,
    Pane.dock => dockWidth,
    Pane.problems => problemsHeight,
  };

  /// The most that [pane] may take in a window of this width, so that the
  /// middle keeps [minMiddle].
  double roomFor(Pane pane, {required double viewport}) {
    if (pane == Pane.problems || viewport <= 0) return pane.max;
    final bool other = pane == Pane.side
        ? dockOpen && viewport > dockCoversBelow
        : sideOpen;
    final double taken = !other
        ? 0
        : pane == Pane.side
        ? dockWidth
        : sideWidth;
    return (viewport - taken - minMiddle).clamp(pane.min, pane.max);
  }

  /// [size] brought inside the limits of [pane]. A value that is no number
  /// leaves it as it is.
  PaneLayout resized(Pane pane, double size, {double viewport = 0}) {
    if (!size.isFinite) return this;
    final double value = size.clamp(
      pane.min,
      roomFor(pane, viewport: viewport),
    );
    return switch (pane) {
      Pane.side => _with(sideWidth: value),
      Pane.dock => _with(dockWidth: value),
      Pane.problems => _with(problemsHeight: value),
    };
  }

  PaneLayout showing({bool? side, bool? dock}) =>
      _with(sideOpen: side, dockOpen: dock);

  PaneLayout _with({
    double? sideWidth,
    double? dockWidth,
    double? problemsHeight,
    bool? sideOpen,
    bool? dockOpen,
  }) => PaneLayout(
    sideWidth: sideWidth ?? this.sideWidth,
    dockWidth: dockWidth ?? this.dockWidth,
    problemsHeight: problemsHeight ?? this.problemsHeight,
    sideOpen: sideOpen ?? this.sideOpen,
    dockOpen: dockOpen ?? this.dockOpen,
  );

  /// `rail` and `inspector` are the names the two columns had before.
  String encode() => jsonEncode(<String, Object>{
    'rail': sideWidth.round(),
    'inspector': dockWidth.round(),
    'problems': problemsHeight.round(),
    'sideOpen': sideOpen,
    'dockOpen': dockOpen,
  });

  /// A value that nobody can read gives [defaults], never a page without
  /// panes.
  static PaneLayout decode(String? raw) {
    if (raw == null || raw.isEmpty) return defaults;
    final Object? json;
    try {
      json = jsonDecode(raw);
    } on FormatException {
      return defaults;
    }
    if (json is! Map<String, Object?>) return defaults;
    return defaults
        .resized(Pane.side, _number(json['rail'], Pane.side))
        .resized(Pane.dock, _number(json['inspector'], Pane.dock))
        .resized(Pane.problems, _number(json['problems'], Pane.problems))
        .showing(
          side: json['sideOpen'] != false,
          dock: json['dockOpen'] != false,
        );
  }

  static double _number(Object? value, Pane pane) =>
      value is num && value.isFinite ? value.toDouble() : pane.fallback;

  static PaneLayout load() => decode(StorageService.read(storageKey));

  /// False when the browser refused it. The pane still has its new size, only
  /// not after a reload.
  bool persist() => StorageService.write(storageKey, encode());

  @override
  bool operator ==(Object other) =>
      other is PaneLayout &&
      other.sideWidth == sideWidth &&
      other.dockWidth == dockWidth &&
      other.problemsHeight == problemsHeight &&
      other.sideOpen == sideOpen &&
      other.dockOpen == dockOpen;

  @override
  int get hashCode =>
      Object.hash(sideWidth, dockWidth, problemsHeight, sideOpen, dockOpen);

  @override
  String toString() => 'PaneLayout(${encode()})';
}
