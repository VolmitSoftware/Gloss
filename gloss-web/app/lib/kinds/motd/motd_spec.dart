import 'package:arcane_ui/arcane_ui.dart' show ArcaneIcon, Widget;

import '../../logic/gloss_text.dart' show GlossTextExpressionSamples;
import '../../logic/motd_preview.dart';
import '../../model/gloss_motd.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/parts_row.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/shared_groups.dart';
import '../../property/specs.dart';
import '../../state/workspace.dart' show WorkspaceDocKind;
import '../../value/value_rows.dart';
import '../scoreboard/game_text.dart';
import 'motd_links.dart';
import 'motd_ping.dart';
import 'motd_stage.dart';

const ({int width, int height}) _iconSize = (width: 64, height: 64);

final class MotdSpec extends KindSpec {
  const MotdSpec();

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.motd;

  @override
  PageSpec get page => _page;
  static final PageSpec _page = PageSpec(
    <GroupSpec>[
      partsOnPage(_entryGroup),
      const GroupSpec(
        id: 'icon',
        label: Words('Server icon'),
        open: true,
        rows: <RowSpec>[
          ImageRow(JsonPath('favicon'), Words('Image'), size: _iconSize),
        ],
      ),
      const GroupSpec(
        id: 'rotation',
        label: Words('Rotation'),
        advanced: true,
        rows: <RowSpec>[
          ChoiceRow(
            JsonPath('rotation.mode'),
            Words('Rotation mode'),
            options: <Choice>[
              ('weighted', Words('Weighted')),
              ('sequence', Words('In order')),
              ('time', Words('By time')),
              ('first', Words('First match')),
            ],
          ),
          NumberRow(
            _interval,
            Words('Rotation interval seconds'),
            rule: NumberRule(min: 1, max: 86400, whole: true),
            shownWhen: _byTime,
          ),
          TextRow(JsonPath('state'), Words('Server state'), code: true),
          ImageRow(
            JsonPath('icons'),
            Words('Document icon set'),
            several: true,
            size: _iconSize,
          ),
        ],
      ),
      motdLinkGroup,
      visibilityGroup,
      inheritanceGroup,
    ],
    known: const <JsonPath>[JsonPath('serverLinks.links')],
  );

  static const JsonPath _interval = JsonPath('rotation.intervalSeconds');
  static bool _byTime(PropertyContext document) =>
      document.text(const JsonPath('rotation.mode')) == 'time' ||
      document.isWritten(_interval);

  @override
  List<PartGroup> get parts => <PartGroup>[_entryGroup, motdLinks];
  static const JsonPath _entries = JsonPath('entries');
  static const JsonPath _lines = JsonPath('lines');
  static final PartGroup _entryGroup = PartGroup(
    id: 'entries',
    label: const Words('Entries'),
    list: _entries,
    line: (PropertyContext entry) => PartLine(
      partName(entry),
      note: switch (entry.value(_lines)) {
        [final String line, ...] => plainGlossText(line),
        _ => null,
      },
      icon: ArcaneIcon.rows2,
    ),
    page: (PropertyContext _) => _entry,
    add: <PartAdd>[
      PartAdd(
        const Words('Entry'),
        make: (PropertyContext _) => <String, Object?>{
          'lines': <Object?>[''],
        },
      ),
    ],
  );

  static const PageSpec _entry = PageSpec(<GroupSpec>[
    GroupSpec(
      id: 'entry',
      label: Words('Entry'),
      open: true,
      rows: <RowSpec>[
        LinesRow(_lines, Words('Lines'), limit: glossMotdMaxLinesPerEntry),
        NumberRow(
          JsonPath('weight'),
          Words('Weight'),
          rule: NumberRule(min: 1, max: 1000000, whole: true),
        ),
      ],
    ),
    GroupSpec(
      id: 'icon',
      label: Words('Server icon'),
      rows: <RowSpec>[
        ImageRow(JsonPath('favicon'), Words('Icon override'), size: _iconSize),
        ImageRow(
          JsonPath('icons'),
          Words('Entry icon set'),
          several: true,
          size: _iconSize,
          advanced: true,
        ),
      ],
    ),
    GroupSpec(
      id: 'sample',
      label: Words('Hover sample'),
      count: JsonPath('sample'),
      rows: <RowSpec>[
        LinesRow(
          JsonPath('sample'),
          Words('Lines'),
          limit: glossMotdMaxSampleLines,
        ),
        ChoiceRow(
          JsonPath('sampleMode'),
          Words('Sample mode'),
          advanced: true,
          none: Words('Automatic'),
          options: <Choice>[
            ('inherit', Words('Real players')),
            ('replace', Words('These lines')),
            ('hide', Words('Hidden')),
          ],
        ),
      ],
    ),
    GroupSpec(
      id: 'counts',
      label: Words('Counts'),
      rows: <RowSpec>[
        TextRow(
          JsonPath('online'),
          Words('Online count'),
          preview: true,
          placeholder: Words('{{ server.online }}'),
        ),
        TextRow(
          JsonPath('max'),
          Words('Max players'),
          preview: true,
          placeholder: Words('{{ server.maxPlayers }}'),
        ),
        ChoiceRow(
          _onlineMode,
          Words('Online count mode'),
          advanced: true,
          menu: true,
          options: _countModes,
        ),
        NumberRow(
          _onlineValue,
          Words('Online count value'),
          rule: _anyWhole,
          advanced: true,
          shownWhen: _hasOnlineValue,
        ),
        ChoiceRow(
          _maximumMode,
          Words('Maximum count mode'),
          advanced: true,
          menu: true,
          options: _countModes,
        ),
        NumberRow(
          _maximumValue,
          Words('Maximum count value'),
          rule: _anyWhole,
          advanced: true,
          shownWhen: _hasMaximumValue,
        ),
        SwitchRow(
          JsonPath('counts.hide'),
          Words('Hide player counts'),
          advanced: true,
        ),
        TextRow(
          JsonPath('version'),
          Words('Version label'),
          preview: true,
          placeholder: Words('&cOutdated'),
        ),
      ],
    ),
    GroupSpec(
      id: 'when',
      label: Words('When'),
      advanced: true,
      rows: <RowSpec>[
        ConditionRow(JsonPath('show'), Words('Show condition')),
        NamesRow(
          JsonPath('select.hostnames'),
          Words('Hostnames'),
          catalog: Catalog.hostnames,
        ),
        NumberRow(
          JsonPath('select.minProtocol'),
          Words('Minimum protocol'),
          rule: _bound,
        ),
        NumberRow(
          JsonPath('select.maxProtocol'),
          Words('Maximum protocol'),
          rule: _bound,
        ),
        ChipsRow(
          JsonPath('select.days'),
          Words('Weekdays'),
          options: <Choice>[
            (1, Words('Monday')),
            (2, Words('Tuesday')),
            (3, Words('Wednesday')),
            (4, Words('Thursday')),
            (5, Words('Friday')),
            (6, Words('Saturday')),
            (7, Words('Sunday')),
          ],
        ),
        TextRow(JsonPath('select.startTime'), Words('Start time'), code: true),
        TextRow(JsonPath('select.endTime'), Words('End time'), code: true),
        TextRow(JsonPath('select.zone'), Words('Time zone'), code: true),
        LinesRow(
          JsonPath('select.states'),
          Words('Matching states'),
          preview: false,
          entry: 'state',
          add: Words('Add state'),
        ),
        NumberRow(
          JsonPath('select.minOnline'),
          Words('Minimum real online'),
          rule: _bound,
        ),
        NumberRow(
          JsonPath('select.maxOnline'),
          Words('Maximum real online'),
          rule: _bound,
        ),
      ],
    ),
  ]);

  static const NumberRule _bound = NumberRule(
    min: 0,
    max: 2147483647,
    whole: true,
    optional: true,
  );
  static const NumberRule _anyWhole = NumberRule(
    min: -2147483648,
    max: 2147483647,
    whole: true,
  );
  static const JsonPath _onlineMode = JsonPath('counts.onlineMode');
  static const JsonPath _onlineValue = JsonPath('counts.onlineValue');
  static const JsonPath _maximumMode = JsonPath('counts.maximumMode');
  static const JsonPath _maximumValue = JsonPath('counts.maximumValue');
  static const List<Choice> _countModes = <Choice>[
    ('inherit', Words('Automatic')),
    ('fixed', Words('Fixed')),
    ('offset', Words('Offset')),
  ];

  static bool _hasOnlineValue(PropertyContext entry) =>
      _hasValue(entry, _onlineMode, _onlineValue);
  static bool _hasMaximumValue(PropertyContext entry) =>
      _hasValue(entry, _maximumMode, _maximumValue);
  static bool _hasValue(PropertyContext entry, JsonPath mode, JsonPath value) =>
      !const <String>{'', 'inherit'}.contains(entry.text(mode)) ||
      entry.isWritten(value);

  @override
  List<SampleRow> get sampleRows => MotdRequest.rows;

  /// The server does not know yet who asks.
  @override
  GlossTextExpressionSamples textSamples(PropertyContext part) =>
      motdExpressionSamples(
        part.session.sample.online,
        part.session.sample.maxOnline,
      );

  @override
  Widget stage(PropertyContext context) => MotdStage(context);
}
