/// The links in the pause menu: one list, which is either part of the server
/// list answer or stands on its own.
library;

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../frame/kit_words.dart';
import '../../l10n/hui_localizations.dart';
import '../../model/gloss_motd.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/rows/property_row.dart';
import '../../property/specs.dart';
import '../scoreboard/game_rows.dart';
import '../scoreboard/game_text.dart';

const JsonPath _links = JsonPath('links');
const JsonPath _own = JsonPath('serverLinks');
const JsonPath _ownLinks = JsonPath('serverLinks.links');
const JsonPath _type = JsonPath('type');
const JsonPath _label = JsonPath('label');
const JsonPath _address = JsonPath('url');

bool _standsAlone(PropertyContext document) => document.isWritten(_own);

JsonPath _listOf(PropertyContext document) =>
    _standsAlone(document) ? _ownLinks : _links;

int _countOf(PropertyContext document) =>
    switch (document.value(_listOf(document))) {
      final List<Object?> links => links.length,
      _ => 0,
    };

/// The names that a client has of its own.
const List<Choice> _types = <Choice>[
  ('report_bug', Words('Report Server Bug')),
  ('community_guidelines', Words('Community Guidelines')),
  ('support', Words('Support')),
  ('status', Words('Status')),
  ('feedback', Words('Feedback')),
  ('community', Words('Community')),
  ('website', Words('Website')),
  ('forums', Words('Forums')),
  ('news', Words('News')),
  ('announcements', Words('Announcements')),
];

bool _ownWording(PropertyContext link) => link.text(_type).trim().isEmpty;
bool _clientWording(PropertyContext link) => !_ownWording(link);

String _nameOf(PropertyContext link) =>
    linkName(link.text(_type), link.text(_label));

/// What the pause menu calls a link.
String linkName(String type, String label) {
  final String known = type.trim().toLowerCase();
  for (final (Object? value, Words name) in _types) {
    if (value == known) return name.text;
  }
  return known.isNotEmpty ? known : plainGlossText(label);
}

final PartGroup motdLinks = PartGroup(
  id: 'links',
  label: const Words('Server links'),
  list: _links,
  entries: (PropertyContext document) => <PartEntry>[
    for (int at = 0; at < _countOf(document); at++)
      (key: '$at', path: _listOf(document).at(at)),
  ],
  line: (PropertyContext link) {
    final String name = _nameOf(link);
    return PartLine(
      name.isEmpty ? huiText('Server link') : name,
      note: link.text(_address),
      icon: ArcaneIcon.link,
    );
  },
  page: (PropertyContext _) => _page,
  add: <PartAdd>[
    PartAdd.by(
      const Words('Server link'),
      run: (PropertyContext document) {
        final int count = _countOf(document);
        if (count >= glossMotdMaxLinks) {
          return listIsFull(document, glossMotdMaxLinks);
        }
        final String? refused = document.document.insert(
          _listOf(document),
          count,
          const <String, Object?>{'type': 'website', 'url': ''},
          step: 'add link',
        );
        if (refused == null) return '$count';
        document.session.messages.problem(refused);
        return null;
      },
    ),
  ],
);

const PageSpec _page = PageSpec(<GroupSpec>[
  GroupSpec(
    id: 'link',
    label: Words('Server link'),
    open: true,
    rows: <RowSpec>[
      _WordingRow(),
      ChoiceRow(
        _type,
        Words('Type'),
        anyCase: true,
        options: _types,
        shownWhen: _clientWording,
      ),
      TextRow(
        _label,
        Words('Label'),
        preview: true,
        placeholder: Words('&bStore'),
        shownWhen: _ownWording,
      ),
      TextRow(
        _address,
        Words('Address'),
        code: true,
        placeholder: Words('https://example.net'),
      ),
    ],
  ),
]);

/// The rows of the document that say where the list stands.
const GroupSpec motdLinkGroup = GroupSpec(
  id: 'serverLinks',
  label: Words('Server links'),
  advanced: true,
  rows: <RowSpec>[
    _AloneRow(),
    SwitchRow(
      JsonPath('serverLinks.enabled'),
      Words('Publish server links'),
      shownWhen: _standsAlone,
      fallback: true,
    ),
  ],
);

/// On copies the links into a list that does not depend on the answer; off
/// goes back to the list of the document.
final class _AloneRow extends RowSpec {
  const _AloneRow() : super(_own, const Words('Manage links independently'));

  @override
  Object? watch(PropertyContext context) => context.isWritten(path);

  @override
  Widget build(PropertyContext context) => PropertyRow(
    context,
    this,
    (RowEdit edit) => ToggleSwitch(
      states: KitWords.onOff,
      id: edit.id,
      value: context.isWritten(path),
      label: '',
      ariaLabel: edit.label,
      onChanged: edit.locked
          ? null
          : (bool on) => edit.refuse(
              on
                  ? edit.write(<String, Object?>{
                      'links': switch (context.value(_links)) {
                        final List<Object?> links => links,
                        _ => const <Object?>[],
                      },
                    })
                  : edit.clear(),
            ),
    ),
  );
}

/// Whether the client words a link in the language of the player, or the
/// server does. One of them leaves nothing of the other behind.
final class _WordingRow extends RowSpec {
  const _WordingRow() : super(JsonPath.document, const Words('Wording'));

  @override
  Object? watch(PropertyContext context) => _ownWording(context);

  /// The two rows below reset themselves.
  @override
  List<JsonPath> get paths => const <JsonPath>[];

  @override
  Widget build(PropertyContext context) => PropertyRow(
    context,
    this,
    (RowEdit edit) => WorkChoice<bool>(
      id: edit.id,
      label: edit.label,
      value: _ownWording(context),
      disabled: edit.locked,
      options: <WorkOption<bool>>[
        WorkOption<bool>(false, huiText('Client label')),
        WorkOption<bool>(true, huiText('My own label')),
      ],
      onChanged: (bool own) {
        final Object? link = context.value(JsonPath.document);
        if (link is! Map<String, Object?>) return;
        edit.refuse(
          edit.write(<String, Object?>{
            if (own) 'label': '' else 'type': 'website',
            for (final MapEntry<String, Object?> entry in link.entries)
              if (entry.key != 'type' && entry.key != 'label')
                entry.key: entry.value,
          }),
        );
      },
    ),
  );
}
