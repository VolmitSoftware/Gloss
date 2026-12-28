import 'package:arcane_ui/arcane_ui.dart';

import '../../l10n/hui_localizations.dart';
import '../../model/gloss_connections.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/parts_row.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/rows/property_row.dart';
import '../../property/shared_groups.dart';
import '../../property/specs.dart';
import '../../state/workspace.dart' show WorkspaceDocKind;
import '../../value/value_rows.dart';
import 'connections_stage.dart';

final class ConnectionsSpec extends KindSpec {
  const ConnectionsSpec();

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.connections;

  @override
  PageSpec get page => _page;
  static final PageSpec _page = PageSpec(<GroupSpec>[
    partsOnPage(_messages),
    visibilityGroup,
    inheritanceGroup,
  ]);

  @override
  List<PartGroup> get parts => <PartGroup>[_messages];

  @override
  Widget stage(PropertyContext context) => ConnectionsStage(context);
}

bool _isThere(PropertyContext message) => message.isWritten(JsonPath.document);

/// The messages of a server. One that is not in the file is never sent.
const Map<String, IconData> _icons = <String, IconData>{
  'join': ArcaneIcon.logIn,
  'leave': ArcaneIcon.logOut,
  'firstJoin': ArcaneIcon.userPlus,
};

final PartGroup _messages = PartGroup(
  id: 'messages',
  label: const Words('Messages'),
  list: JsonPath.document,
  ordered: false,
  fixed: true,
  entries: (PropertyContext _) => const <PartEntry>[
    (key: 'join', path: JsonPath('join')),
    (key: 'leave', path: JsonPath('leave')),
    (key: 'firstJoin', path: JsonPath('firstJoin')),
  ],
  line: (PropertyContext message) => _isThere(message)
      ? PartLine(
          connectionName(message.part.key),
          icon: _icons[message.part.key],
          muted: !message.flag(const JsonPath('enabled'), fallback: true),
        )
      : PartLine(
          switch (message.part.key) {
            'leave' => huiText('Leave, not sent'),
            'firstJoin' => huiText('First join, not sent'),
            _ => huiText('Join, not sent'),
          },
          icon: _icons[message.part.key],
          muted: true,
        ),
  page: (PropertyContext message) => _isThere(message) ? _message : _missing,
  actions: <PartAction>[
    PartAction(
      const Words('Delete'),
      (PropertyContext message) => _tell(
        message,
        message.document.remove(message.root, step: 'delete message'),
      ),
      icon: ArcaneIcon.trash2,
      shownWhen: _isThere,
    ),
  ],
  below: <PartGroup>[_looks],
);

String connectionName(String key) => switch (key) {
  'leave' => huiText('Leave'),
  'firstJoin' => huiText('First join'),
  _ => huiText('Join'),
};

/// What a look at the place [index] is called.
String connectionLookName(String condition, int index) =>
    condition.trim().isEmpty
    ? huiText('Entry {number}', <String, Object?>{'number': index + 1})
    : condition;

const JsonPath _text = JsonPath('presentation.text');

const TextRow _textRow = TextRow(
  _text,
  Words('Text'),
  preview: true,
  placeholder: Words('&a+ &f{{ subject.name }} &7joined'),
);

const PageSpec _message = PageSpec(<GroupSpec>[
  GroupSpec(
    id: 'message',
    label: Words('Message'),
    open: true,
    rows: <RowSpec>[
      SwitchRow(JsonPath('enabled'), Words('Enabled'), fallback: true),
      ChoiceRow(
        JsonPath('audience'),
        Words('Audience on Velocity'),
        options: <Choice>[
          (glossConnectionsAudienceNetwork, Words('Whole network')),
          (glossConnectionsAudienceServer, Words('This server only')),
        ],
      ),
      _textRow,
    ],
  ),
  visibilityGroup,
]);

const PageSpec _missing = PageSpec(<GroupSpec>[
  GroupSpec(
    id: 'missing',
    label: Words('Message'),
    open: true,
    rows: <RowSpec>[_AddRow()],
  ),
]);

/// What a new message says.
Map<String, Object?> _starts(String key) => <String, Object?>{
  'enabled': true,
  'audience': glossConnectionsAudienceNetwork,
  'presentation': <String, Object?>{
    'text': key == 'leave'
        ? '&c- &f{{ subject.name }} &7left'
        : '&a+ &f{{ subject.name }} &7joined',
  },
  'variants': <Object?>[],
};

final class _AddRow extends RowSpec {
  const _AddRow() : super(JsonPath.document, const Words('Text'));

  @override
  List<JsonPath> get paths => const <JsonPath>[];

  @override
  Widget build(PropertyContext context) => PropertyRow(
    context,
    this,
    (RowEdit edit) => Button.outline(
      label: huiText('Add the block'),
      icon: ArcaneIcon.plus(size: IconSize.sm),
      size: ButtonSize.sm,
      onPressed: edit.locked
          ? null
          : () => edit.refuse(edit.write(_starts(context.part.key))),
    ),
    hasControlId: false,
  );
}

/// Other words for some players. They have no id in the file, so their
/// condition names them.
final PartGroup _looks = PartGroup(
  id: 'looks',
  label: const Words('Looks'),
  list: const JsonPath('variants'),
  line: (PropertyContext look) => PartLine(
    connectionLookName(
      look.text(const JsonPath('when')),
      look.root.last! as int,
    ),
    icon: ArcaneIcon.layers,
  ),
  page: (PropertyContext _) => _look,
  add: <PartAdd>[
    const PartAdd.by(Words('Look'), icon: ArcaneIcon.layers, run: _addLook),
  ],
);

const PageSpec _look = PageSpec(<GroupSpec>[
  GroupSpec(
    id: 'when',
    label: Words('When'),
    open: true,
    rows: <RowSpec>[
      ConditionRow(JsonPath('when'), Words('Condition')),
      NumberRow(
        JsonPath('priority'),
        Words('Priority'),
        rule: NumberRule(whole: true),
        advanced: true,
      ),
    ],
  ),
  GroupSpec(
    id: 'text',
    label: Words('Message'),
    open: true,
    rows: <RowSpec>[_textRow],
  ),
]);

/// Starts with the words of the message. A message that was not in the file
/// comes with it.
String? _addLook(PropertyContext message) {
  const JsonPath list = JsonPath('variants');
  final Map<String, Object?> starts = _starts(message.part.key);
  final Object? looks = message.value(list);
  final int at = looks is List<Object?> ? looks.length : 0;
  final Map<String, Object?> look = <String, Object?>{
    'priority': 10,
    'when': "inGroup('subject', 'staff')",
    'presentation':
        message.value(const JsonPath('presentation')) ?? starts['presentation'],
  };
  final String? refused = _isThere(message)
      ? message.document.insert(
          message.root.join(list),
          at,
          look,
          step: 'add look',
        )
      : message.document.write(message.root, <String, Object?>{
          ...starts,
          'variants': <Object?>[look],
        }, step: 'add look');
  _tell(message, refused);
  return refused == null ? '$at' : null;
}

void _tell(PropertyContext message, String? problem) {
  if (problem != null) message.session.messages.problem(problem);
}
