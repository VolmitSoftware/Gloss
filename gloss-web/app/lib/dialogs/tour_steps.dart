import 'dart:math' as math;

import 'package:arcane_ui/arcane_ui.dart';

import '../frame/document_header.dart';
import '../frame/places.dart';
import '../frame/toolbar.dart';
import '../l10n/hui_localizations.dart';
import '../session/editor_session.dart';

/// One stop of the tour.
final class TourStep {
  const TourStep(this.title, this.body, this.targets, {this.command});

  final String Function() title, body;

  /// The boxes it can point at. The first one on the screen counts; a column
  /// that is folded or a drawer has the button that opens it instead.
  final List<String> Function(EditorSession session) targets;

  /// The command whose keys stand under the text.
  final String? command;
}

final List<TourStep> tourSteps = <TourStep>[
  TourStep(
    () => huiText('Your library'),
    () => huiText(
      'Every document in this browser, by kind. '
      'Contents lists the parts of the open one.',
    ),
    (EditorSession session) => <String>[
      if (session.ui.sideShown) Places.side,
      Toolbar.sideButton,
    ],
  ),
  TourStep(
    () => huiText('The stage'),
    () => huiText('The open document, drawn the way players will see it.'),
    (EditorSession session) => const <String>[Places.stage, Places.middle],
  ),
  TourStep(
    () => huiText('Properties'),
    () => huiText(
      'Every setting of the open document. The (i) buttons explain a field.',
    ),
    (EditorSession session) => <String>[
      if (session.ui.dockShown) Places.dock,
      DocumentHeader.dockButton,
      DocumentHeader.tabsId,
    ],
  ),
  TourStep(
    () => huiText('Views'),
    () => huiText('Edit in Design, try it in Play. Code shows the JSON.'),
    (EditorSession session) => const <String>[DocumentHeader.tabsId],
  ),
  TourStep(
    () => huiText('Search'),
    () => huiText('Run any command or open any document by name.'),
    (EditorSession session) => const <String>['search-button'],
    command: 'search.open',
  ),
  TourStep(
    () => huiText('Your server'),
    () => huiText(
      'Pair with the link from /gloss editor pair, or export files to copy '
      'into plugins/Gloss.',
    ),
    (EditorSession session) => const <String>['workspace-menu'],
  ),
  TourStep(
    () => huiText('Help and settings'),
    () => huiText(
      'Help, shortcuts, this tour and settings. Simple mode hides expert '
      'fields; Advanced shows them all.',
    ),
    (EditorSession session) => const <String>['app-menu', 'more-menu'],
  ),
];

/// Where things stand in a window of the size [width] by [height].
abstract final class TourPlace {
  static const double cardWidth = 340;

  /// Between the card and what it points at, and around the ring.
  static const double _gap = 12, _pad = 4;

  /// Between the card and the edge of the window.
  static const double _edge = 16;

  /// The area of a step with some room around it, inside the window. Null
  /// where nothing of it is in sight.
  static BoxArea? around(BoxArea? area, double width, double height) {
    if (area == null) return null;
    final double left = (area.left - _pad).clamp(0, width);
    final double top = (area.top - _pad).clamp(0, height);
    final double right = (area.right + _pad).clamp(0, width);
    final double bottom = (area.bottom + _pad).clamp(0, height);
    if (right - left < 1 + _pad || bottom - top < 1 + _pad) return null;
    return BoxArea(left, top, right - left, bottom - top);
  }

  /// The card is under its target, else over it, else beside it, and in the
  /// middle of one that fills the window.
  static BoxArea card(
    BoxArea? target,
    double width,
    double height,
    double cardHeight,
  ) {
    final double wide = math.min(cardWidth, math.max(0, width - 2 * _edge));
    double across(double left) =>
        left.clamp(_edge, math.max(_edge, width - wide - _edge));
    double down(double top) =>
        top.clamp(_edge, math.max(_edge, height - cardHeight - _edge));
    BoxArea at(double left, double top) =>
        BoxArea(across(left), down(top), wide, cardHeight);

    if (target == null) {
      return at((width - wide) / 2, (height - cardHeight) / 2);
    }
    final double left = target.width > wide
        ? target.left + (target.width - wide) / 2
        : target.left;
    if (target.bottom + _gap + cardHeight <= height - _edge) {
      return at(left, target.bottom + _gap);
    }
    if (target.top - _gap - cardHeight >= _edge) {
      return at(left, target.top - _gap - cardHeight);
    }
    final double middle = target.top + (target.height - cardHeight) / 2;
    if (target.right + _gap + wide <= width - _edge) {
      return at(target.right + _gap, middle);
    }
    if (target.left - _gap - wide >= _edge) {
      return at(target.left - _gap - wide, middle);
    }
    return at(target.left + (target.width - wide) / 2, middle);
  }
}
