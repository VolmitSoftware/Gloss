import 'package:arcane_ui/arcane_ui.dart' show ArcaneIcon, IconData;

import '../../l10n/hui_localizations.dart';
import '../../logic/entity_overlay_preview.dart' show entityOverlayVariables;
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/specs.dart';
import '../../value/value_rows.dart';
import '../real_drops/entries_row.dart';
import 'overlay_sample.dart';
import 'token_text_row.dart';

/// The lines of an entity overlay. The document has them as parts, a look as
/// a list inside its page, because it either has all of them or follows
/// Default.
abstract final class OverlayLines {
  static const JsonPath path = JsonPath('lines');

  /// The most lines that the server takes.
  static const int limit = 64;

  static const JsonPath _type = JsonPath('type');
  static const JsonPath _text = JsonPath('text');

  /// What stands for a value of the entity, with an example for each.
  static const Map<String, String> tokens = <String, String>{
    '{name}': 'Zombie',
    '{bar}': '&a|||||||&8|||',
    '{health}': '14',
    '{max_health}': '20',
    '{count}': '4',
    '{damage}': '3',
    '{attack}': '3',
    '{armor}': '2',
    '{insight}': '&7Speed &f0.23',
    '{type}': 'zombie',
    '{distance}': '6',
  };

  static const List<(String, Words, IconData)> _types =
      <(String, Words, IconData)>[
        ('text', Words('Text'), ArcaneIcon.typeIcon),
        ('spacer', Words('Spacer'), ArcaneIcon.separatorHorizontal),
        ('insight', Words('Insight'), ArcaneIcon.scanEye),
      ];

  static const ChoiceRow _typeRow = ChoiceRow(
    _type,
    Words('Type'),
    options: <Choice>[
      ('text', Words('Text')),
      ('spacer', Words('Spacer')),
      ('insight', Words('Insight')),
    ],
    onWrite: _changeType,
  );

  static const List<RowSpec> _rows = <RowSpec>[
    _typeRow,
    TokenTextRow(
      _text,
      Words('Line text'),
      tokens: tokens,
      now: overlayTokens,
      limit: 4096,
      shownWhen: _hasText,
    ),
    ConditionRow(
      JsonPath('show'),
      Words('Show condition'),
      scope: entityOverlayVariables,
      advanced: true,
    ),
  ];

  /// The lines of the document in Contents.
  static const PartGroup parts = PartGroup(
    id: 'lines',
    label: Words('Lines'),
    list: path,
    page: _page,
    line: _part,
    add: <PartAdd>[
      PartAdd.by(Words('Text'), run: _addText, icon: ArcaneIcon.typeIcon),
      PartAdd.by(
        Words('Spacer'),
        run: _addSpacer,
        icon: ArcaneIcon.separatorHorizontal,
      ),
      PartAdd.by(Words('Insight'), run: _addInsight, icon: ArcaneIcon.scanEye),
    ],
  );

  /// The lines of a look.
  static final GroupSpec group = GroupSpec(
    id: 'lines',
    label: const Words('Lines'),
    open: true,
    count: path,
    rows: <RowSpec>[
      EntriesRow(
        path,
        const Words('Lines'),
        entry: 'line',
        empty: const Words('None'),
        limit: limit,
        rows: (PropertyContext _) => const <RowSpec>[TextRow.id(), ..._rows],
        line: (PropertyContext line) =>
            EntryLine(partName(line), note: _note(line)),
        add: <EntryAdd>[
          for (final (String type, Words label, IconData icon) in _types)
            EntryAdd(
              label,
              (PropertyContext holder, int _) =>
                  _made(type, holder.value(path)),
              icon: icon,
            ),
        ],
      ),
    ],
  );

  static const PageSpec _settings = PageSpec(<GroupSpec>[
    GroupSpec(
      id: 'line',
      label: Words('Line'),
      open: true,
      rows: <RowSpec>[NameRow.id(), ..._rows],
    ),
  ]);

  static PageSpec _page(PropertyContext _) => _settings;

  static PartLine _part(PropertyContext line) {
    final String type = _typeOf(line);
    return PartLine(
      partName(line),
      note: _note(line),
      icon: _types
          .where(((String, Words, IconData) one) => one.$1 == type)
          .firstOrNull
          ?.$3,
    );
  }

  static String? _note(PropertyContext line) => switch (_typeOf(line)) {
    'text' => line.text(_text),
    'spacer' => const Words('Spacer').text,
    'insight' => const Words('Insight').text,
    final String other => other,
  };

  static String _typeOf(PropertyContext line) => line.text(_type, 'text');

  static bool _hasText(PropertyContext line) => _typeOf(line) != 'spacer';

  /// An Insight line without a text would stay empty.
  static String? _changeType(PropertyContext line, Object? type) {
    final Object? json = line.value(JsonPath.document);
    if (json is! Map<String, Object?>) return null;
    return line.document.write(line.root, <String, Object?>{
      ...json,
      'type': type ?? 'text',
      if (type == 'insight' && line.text(_text).isEmpty) 'text': '{insight}',
    }, step: 'change type');
  }

  static Map<String, Object?> _made(String type, Object? lines) {
    final List<Object?> list = lines is List<Object?>
        ? lines
        : const <Object?>[];
    final Set<String> taken = <String>{
      for (final Object? line in list)
        if (line case {'id': final String id}) id,
    };
    int number = list.length + 1;
    while (taken.contains('line-$number')) {
      number++;
    }
    return <String, Object?>{
      'id': 'line-$number',
      'type': type,
      if (type != 'spacer')
        'text': type == 'insight' ? '{insight}' : '&f{name}',
      'show': true,
    };
  }

  static String? _addText(PropertyContext holder) => _add('text', holder);
  static String? _addSpacer(PropertyContext holder) => _add('spacer', holder);
  static String? _addInsight(PropertyContext holder) => _add('insight', holder);

  static String? _add(String type, PropertyContext holder) {
    final Object? lines = holder.value(path);
    final int length = lines is List<Object?> ? lines.length : 0;
    final Map<String, Object?> line = _made(type, lines);
    final String? problem = length >= limit
        ? huiText('An entity pane accepts at most 64 lines.')
        : holder.document.insert(
            holder.root.join(path),
            length,
            line,
            step: 'add line',
          );
    if (problem == null) return '${line['id']}';
    holder.session.messages.problem(problem);
    return null;
  }
}
