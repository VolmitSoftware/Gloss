import 'dart:math' as math;

import 'package:block_stage/block_stage.dart' show ScreenPoint, StageFrame;
import 'package:gloss_editor/stage/slots.dart';
import 'package:gloss_editor/stage/world_corners.dart';
import 'package:jaspr/dom.dart' as dom;
import 'package:jaspr/jaspr.dart';
import 'package:web/web.dart' as web;

/// The boxes of a [WorldPicture] for a screen reader and for the focus. The
/// pointer goes through them to the canvas.
final class WorldMarks {
  final GlobalNodeKey<web.HTMLElement> _layer =
      GlobalNodeKey<web.HTMLElement>();

  void place(List<WorldMark> marks, StageFrame frame) {
    final web.HTMLElement? layer = _layer.currentNode;
    if (layer == null) return;
    final web.HTMLCollection boxes = layer.children;
    for (int i = 0; i < boxes.length && i < marks.length; i++) {
      final web.CSSStyleDeclaration style =
          (boxes.item(i)! as web.HTMLElement).style;
      final List<ScreenPoint>? corners = frame.cornersOf(marks[i].key);
      if (corners == null) {
        if (style.visibility != 'hidden') style.visibility = 'hidden';
        continue;
      }
      double left = double.infinity, top = double.infinity;
      double right = double.negativeInfinity, bottom = double.negativeInfinity;
      for (final ScreenPoint corner in corners) {
        left = math.min(left, corner.x);
        top = math.min(top, corner.y);
        right = math.max(right, corner.x);
        bottom = math.max(bottom, corner.y);
      }
      style
        ..visibility = 'visible'
        ..left = '${left.round()}px'
        ..top = '${top.round()}px'
        ..width = '${(right - left).round()}px'
        ..height = '${(bottom - top).round()}px';
    }
  }

  static const Map<String, String> _box = <String, String>{
    'position': 'absolute',
    'visibility': 'hidden',
    'pointer-events': 'none',
    'background': 'none',
    'border': '0',
    'padding': '0',
    'margin': '0',
    'border-radius': '2px',
  };

  Component build(List<WorldMark> marks) => dom.div(
    key: _layer,
    styles: const dom.Styles(
      raw: <String, String>{
        'position': 'absolute',
        'inset': '0',
        'overflow': 'hidden',
        'pointer-events': 'none',
      },
    ),
    <Component>[
      for (final WorldMark mark in marks)
        switch (mark.onPress) {
          final void Function() press => dom.button(
            key: ValueKey<String>(mark.key),
            onClick: press,
            attributes: <String, String>{
              'type': 'button',
              'aria-label': mark.label,
            },
            styles: const dom.Styles(raw: _box),
            const <Component>[],
          ),
          null => dom.div(
            key: ValueKey<String>(mark.key),
            attributes: <String, String>{
              'role': 'img',
              'aria-label': mark.label,
            },
            styles: const dom.Styles(raw: _box),
            const <Component>[],
          ),
        },
    ],
  );
}
