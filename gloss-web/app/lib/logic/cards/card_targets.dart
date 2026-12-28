import '../../l10n/hui_localizations.dart';
import '../../model/preview_doc.dart';
import '../preview_card_scene.dart';
import '../preview_sim.dart';

/// One drawn thing of a card that a particle layer can follow. The server
/// counts what it built, so its name is a number: `element-5`.
final class CardTargetSpot {
  const CardTargetSpot(
    this.index, {
    required this.element,
    required this.copy,
    required this.copies,
    required this.item,
  });

  /// Its place in the built card.
  final int index;

  /// The place of its element in the document, null for a piece of the frame.
  final int? element;

  /// Which turn of the repeat it is, from 0, out of [copies].
  final int copy, copies;
  final CardItem item;

  String get target => 'element-$index';

  /// What the frame draws, by its layer.
  String? get frameName => element != null
      ? null
      : switch (item) {
          CardLabel() => huiText('Title'),
          _ => switch (item.z) {
            0 => huiText('Border'),
            1 => huiText('Background'),
            2 => huiText('Tray'),
            _ => huiText('Title background'),
          },
        };

  /// Whether it is the same thing in another build of the card.
  bool _isSame(CardTargetSpot other, int? element) =>
      this.element == element &&
      (element != null ||
          item.z == other.item.z && item.runtimeType == other.item.runtimeType);
}

/// Everything that a layer can follow, in the order of the server.
List<CardTargetSpot> cardTargetSpots(PreviewCardScene scene) {
  final Map<int, int> copies = <int, int>{}, seen = <int, int>{};
  for (final int source in scene.sources) {
    copies[source] = (copies[source] ?? 0) + 1;
  }
  return <CardTargetSpot>[
    for (final (int index, CardItem item) in scene.items.indexed)
      if (scene.sources[index] case final int source)
        CardTargetSpot(
          index,
          element: source < 0 ? null : source,
          copy: source < 0 ? 0 : (seen[source] = (seen[source] ?? -1) + 1),
          copies: source < 0 ? 1 : copies[source]!,
          item: item,
        ),
  ];
}

final RegExp _number = RegExp(r'^element-(0|[1-9]\d*)$');

/// The thing that [component] of a particle layer names. Null when nothing has
/// that number.
CardTargetSpot? cardTargetOf(List<CardTargetSpot> spots, String? component) {
  final int? index = _indexOf(component);
  return index == null || index >= spots.length ? null : spots[index];
}

int? _indexOf(String? component) =>
    int.tryParse(_number.firstMatch(component ?? '')?.group(1) ?? '');

/// [next] with the numbers of its particle layers counted anew, so that each
/// follows what it followed in [before]. [placeOf] is where an element of
/// [before] stands now, null for one that was deleted. [json] is what gets the
/// numbers, for a file that says less than [next].
Map<String, Object?> cardTargetsFollowed(
  HuiPreviewDoc before,
  Map<String, Object?> next,
  PreviewSim sim, {
  int? Function(int element)? placeOf,
  Map<String, Object?>? json,
}) {
  final Map<String, Object?> file = json ?? next;
  final Object? layers = file['particleLayers'];
  if (layers is! List<Object?> || !layers.any(_isCounted)) return file;
  final HuiPreviewDoc after;
  try {
    after = HuiPreviewDoc.fromJson(next);
  } on FormatException {
    return file;
  }
  if (placeOf == null && after.elements.length != before.elements.length) {
    return file;
  }
  final List<CardTargetSpot> was = cardTargetSpots(buildCardScene(before, sim));
  final List<CardTargetSpot> now = cardTargetSpots(buildCardScene(after, sim));
  return <String, Object?>{
    ...file,
    'particleLayers': <Object?>[
      for (final Object? layer in layers)
        _isCounted(layer) ? _follow(layer!, was, now, placeOf) : layer,
    ],
  };
}

bool _isCounted(Object? layer) => switch (layer) {
  {'target': {'scope': 'component', 'component': final String name}} =>
    _indexOf(name) != null,
  _ => false,
};

Object _follow(
  Object layer,
  List<CardTargetSpot> was,
  List<CardTargetSpot> now,
  int? Function(int element)? placeOf,
) {
  final Map<String, Object?> json = layer as Map<String, Object?>;
  final Map<String, Object?> target = json['target']! as Map<String, Object?>;
  final int index = _indexOf(target['component']! as String)!;
  final int next = _placeOf(index, was, now, placeOf);
  return next == index
      ? layer
      : <String, Object?>{
          ...json,
          'target': <String, Object?>{...target, 'component': 'element-$next'},
        };
}

/// The new number of [index]. One that named nothing, or names nothing now,
/// stays behind the last one, so that it never names something else.
int _placeOf(
  int index,
  List<CardTargetSpot> was,
  List<CardTargetSpot> now,
  int? Function(int element)? placeOf,
) {
  if (index >= was.length) return index < now.length ? now.length : index;
  final CardTargetSpot old = was[index];
  final int? element = old.element == null || placeOf == null
      ? old.element
      : placeOf(old.element!);
  final bool isGone = old.element != null && element == null;
  final List<CardTargetSpot> same = <CardTargetSpot>[
    if (!isGone)
      for (final CardTargetSpot spot in now)
        if (spot._isSame(old, element)) spot,
  ];
  if (same.isEmpty) return now.length;
  return same[old.copy < same.length ? old.copy : same.length - 1].index;
}
