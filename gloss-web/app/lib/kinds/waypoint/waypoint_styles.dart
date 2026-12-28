import '../../logic/waypoint_dot.dart';
import '../../model/gloss_glyph.dart';
import '../../model/json_codec.dart';
import '../../session/open_workspace.dart';
import '../../state/workspace.dart';
import 'style_row.dart';

/// A style of a glyph document, by the key that a waypoint writes.
typedef NamedWaypointStyle = ({
  String key,
  String title,
  GlossWaypointStyleAsset style,
});

/// The styles that the glyph documents of the workspace bring.
final class WaypointStyles {
  const WaypointStyles._(this.all);

  factory WaypointStyles.of(OpenWorkspace workspace) =>
      WaypointStyles._(<NamedWaypointStyle>[
        for (final WorkspaceDoc document in workspace.workspace.docs)
          if (document.kind == WorkspaceDocKind.glyph) ..._stylesOf(document),
      ]);

  final List<NamedWaypointStyle> all;

  /// Null for the styles of the client and for one that nobody brings.
  WaypointLook? find(String style) {
    final String key = _keyOf(style);
    for (final NamedWaypointStyle one in all) {
      if (one.key == key && one.style.sprites.isNotEmpty) {
        return WaypointLook.of(one.style);
      }
    }
    return null;
  }

  /// Whether [style] shows as it is, and not as the fallback.
  bool knows(String style) =>
      WaypointStyleRow.isShipped(_keyOf(style)) || find(style) != null;

  static String _keyOf(String style) => style.trim().toLowerCase();

  /// Read once for every text that a glyph document had.
  static final Expando<(String, List<NamedWaypointStyle>)> _read =
      Expando<(String, List<NamedWaypointStyle>)>();

  static List<NamedWaypointStyle> _stylesOf(WorkspaceDoc document) {
    if (_read[document]
        case (final String json, final List<NamedWaypointStyle> styles)
        when identical(json, document.json)) {
      return styles;
    }
    List<NamedWaypointStyle> styles = const <NamedWaypointStyle>[];
    try {
      final GlossGlyphDoc glyphs = decodeGlossGlyphDoc(document.json);
      styles = <NamedWaypointStyle>[
        for (final GlossWaypointStyleAsset style in glyphs.waypointStyles)
          (
            key: '${glyphs.namespace}:${style.id}',
            title: document.title,
            style: style,
          ),
      ];
    } on FormatException {
      // It is half written. Its own page says what is wrong with it.
    } on HuiFormatException {
      // The same.
    }
    _read[document] = (document.json, styles);
    return styles;
  }
}
