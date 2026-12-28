part of '../preview_card_scene.dart';

// ---------------------------------------------------------------------------
// Card chrome
// ---------------------------------------------------------------------------

List<CardItem> _framed(
  HuiPreviewDoc doc,
  List<CardItem> content,
  PreviewSim sim,
  void Function(String) sink,
) {
  final HuiPreviewCard? card = doc.card;
  if (card == null || !_cardFramed(card, sim, sink)) return content;
  // Both evaluated once per build, not per frame: a card's title and accent are
  // chrome, and the golden snapshots record them as fixed values.
  return _frame(
    content,
    _cardTitle(card, sim, sink),
    _cardAccent(card, sim, sink),
    card.minHalfWidth ?? _minPanelHalfWidth,
    card,
    doc.textStyle,
  );
}

bool _cardFramed(
  HuiPreviewCard card,
  PExprScope scope,
  void Function(String) sink,
) {
  try {
    return _bool(previewShowExpression(card.show), true, scope, 'card.show') &&
        _bool(card.framed, true, scope, 'card.framed');
  } catch (failure) {
    sink(
      huiText('card framed: {reason}', <String, Object?>{
        'reason': _reason(failure),
      }),
    );
    return false;
  }
}

List<StyledTextRun> _cardTitle(
  HuiPreviewCard card,
  PExprScope scope,
  void Function(String) sink,
) {
  final String? title = card.title;
  if (title == null) return const <StyledTextRun>[];
  try {
    return _parseRuns(_string(title, scope, 'card.title'));
  } catch (failure) {
    sink(
      huiText('card title: {reason}', <String, Object?>{
        'reason': _reason(failure),
      }),
    );
    return const <StyledTextRun>[];
  }
}

int _cardAccent(
  HuiPreviewCard card,
  PExprScope scope,
  void Function(String) sink,
) {
  final String? accent = card.accent;
  if (accent == null) return previewDefaultAccentColor;
  try {
    return _color(accent, 0, scope, 'card.accent');
  } catch (failure) {
    sink(
      huiText('card accent: {reason}', <String, Object?>{
        'reason': _reason(failure),
      }),
    );
    return previewDefaultAccentColor;
  }
}

// --- CardFramer port -------------------------------------------------------
//
// Every constant below was read off
// `src/main/java/art/arcane/gloss/preview/doc/CardFramer.java`
// except `_minPanelHalfWidth`, which lives in the parser as
// `PreviewDocumentParser.DEFAULT_MIN_HALF_WIDTH` and reaches the framer as its
// `minHalfWidth` argument.

const int _well = 18;
const int _line = 12;

const int _minPanelHalfWidth = 82;

const int _zFrame = 0;
const int _zPanel = 1;
const int _zTray = 2;
const int _zTitleBar = 3;
const int _zLabel = 6;

const int _panelColor = 0xF21B1B22;
const int _trayColor = 0xFF33333E;
const int _frameAlpha = 0xCC;
const int _titleBarAlpha = 0xE6;

/// Measures [content] and wraps it in the card chrome: outer frame, panel,
/// optional tray behind the cell grid, title bar, title label. A line-for-line
/// port of `CardFramer.frame`.
List<CardItem> _frame(
  List<CardItem> content,
  List<StyledTextRun> title,
  int accentColor,
  int minHalfWidth,
  HuiPreviewCard card,
  HuiIconStyle? textStyle,
) {
  bool hasGrid = false;
  int gridLeft = 0;
  int gridRight = 0;
  int gridBottom = 0;
  int gridTop = 0;
  bool hasContent = false;
  int contentTop = 0;
  int contentBottom = 0;
  for (final CardItem element in content) {
    final int halfHeight = element is CardLabel ? _line ~/ 2 : _well ~/ 2;
    if (!hasContent) {
      contentTop = element.y + halfHeight;
      contentBottom = element.y - halfHeight;
      hasContent = true;
    } else {
      contentTop = _max(contentTop, element.y + halfHeight);
      contentBottom = _min(contentBottom, element.y - halfHeight);
    }
    final bool isCell = element is CardSlot || element is CardCell;
    if (isCell) {
      final int left = element.x - _well ~/ 2;
      final int right = element.x + _well ~/ 2;
      final int bottom = element.y - _well ~/ 2;
      final int top = element.y + _well ~/ 2;
      if (!hasGrid) {
        gridLeft = left;
        gridRight = right;
        gridBottom = bottom;
        gridTop = top;
        hasGrid = true;
      } else {
        gridLeft = _min(gridLeft, left);
        gridRight = _max(gridRight, right);
        gridBottom = _min(gridBottom, bottom);
        gridTop = _max(gridTop, top);
      }
    }
  }
  if (!hasContent) {
    contentTop = _well ~/ 2;
    contentBottom = -_well ~/ 2;
  }

  final int panelHalfWidth = _max(
    minHalfWidth,
    (hasGrid ? (gridRight - gridLeft) ~/ 2 : _well ~/ 2) +
        (card.padding ?? 7).clamp(0, 256),
  );
  final int titleBarBottom = contentTop + (card.titleGap ?? 6).clamp(0, 256);
  final int panelTop = titleBarBottom + (card.titleHeight ?? 17).clamp(0, 256);
  final int panelBottom = contentBottom - (card.padding ?? 7).clamp(0, 256);
  final int panelCenterY = (panelTop + panelBottom) ~/ 2;
  final int panelWidth = panelHalfWidth * 2;
  final int panelHeight = panelTop - panelBottom;

  final int accent = accentColor;
  final int frameColor = card.borderArgb == null
      ? (_frameAlpha << 24) | (accent & 0xFFFFFF)
      : _cardArgb(card.borderArgb!, (_frameAlpha << 24) | (accent & 0xFFFFFF));
  final int titleBarColor = card.titleArgb == null
      ? (_titleBarAlpha << 24) | (accent & 0xFFFFFF)
      : _cardArgb(
          card.titleArgb!,
          (_titleBarAlpha << 24) | (accent & 0xFFFFFF),
        );

  final List<CardItem> styled = <CardItem>[];
  styled.add(
    CardPanel(
      0,
      panelCenterY,
      _zFrame,
      panelWidth + (card.borderWidth ?? 3).clamp(0, 256) * 2,
      panelHeight + (card.borderWidth ?? 3).clamp(0, 256) * 2,
      frameColor,
      style: textStyle,
    ),
  );
  styled.add(
    CardPanel(
      0,
      panelCenterY,
      _zPanel,
      panelWidth,
      panelHeight,
      _cardArgb(card.backgroundArgb, _panelColor),
      style: textStyle,
    ),
  );
  if (hasGrid) {
    final int trayWidth =
        (gridRight - gridLeft) + (card.trayPadding ?? 4).clamp(0, 256) * 2;
    final int trayHeight =
        (gridTop - gridBottom) + (card.trayPadding ?? 4).clamp(0, 256) * 2;
    final int trayCenterX = (gridRight + gridLeft) ~/ 2;
    final int trayCenterY = (gridTop + gridBottom) ~/ 2;
    styled.add(
      CardPanel(
        trayCenterX,
        trayCenterY,
        _zTray,
        trayWidth,
        trayHeight,
        _cardArgb(card.trayArgb, _trayColor),
        style: textStyle,
      ),
    );
  }
  final int titleBarCenterY = (panelTop + titleBarBottom) ~/ 2;
  styled.add(
    CardPanel(
      0,
      titleBarCenterY,
      _zTitleBar,
      panelWidth,
      (card.titleHeight ?? 17).clamp(0, 256),
      titleBarColor,
      style: textStyle,
    ),
  );
  styled.add(
    CardLabel(0, titleBarCenterY, _zLabel, title, 0, style: textStyle),
  );
  styled.addAll(content);
  return styled;
}

int _min(int a, int b) => a < b ? a : b;

int _max(int a, int b) => a > b ? a : b;

// ---------------------------------------------------------------------------
// Extent
// ---------------------------------------------------------------------------

int _width(List<CardItem> items) {
  int left = 0;
  int right = 0;
  bool any = false;
  for (final CardItem item in items) {
    final int half = _halfWidth(item);
    if (half < 0) continue;
    if (!any) {
      left = item.x - half;
      right = item.x + half;
      any = true;
    } else {
      left = _min(left, item.x - half);
      right = _max(right, item.x + half);
    }
  }
  return any ? right - left : 0;
}

int _height(List<CardItem> items) {
  int bottom = 0;
  int top = 0;
  bool any = false;
  for (final CardItem item in items) {
    final int half = _halfHeight(item);
    if (!any) {
      bottom = item.y - half;
      top = item.y + half;
      any = true;
    } else {
      bottom = _min(bottom, item.y - half);
      top = _max(top, item.y + half);
    }
  }
  return any ? top - bottom : 0;
}

/// Negative for a label: the format carries no rendered width, so a label is
/// left out of the horizontal extent entirely rather than guessed at.
int _halfWidth(CardItem item) => switch (item) {
  CardPanel() => item.width ~/ 2,
  CardCell() => item.size ~/ 2,
  CardSlot() => item.size ~/ 2,
  CardLabel() => -1,
};

int _halfHeight(CardItem item) => switch (item) {
  CardPanel() => item.height ~/ 2,
  CardCell() => item.size ~/ 2,
  CardSlot() => item.size ~/ 2,
  CardLabel() => _line ~/ 2,
};
