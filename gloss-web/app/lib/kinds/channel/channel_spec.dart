import 'package:arcane_ui/arcane_ui.dart' show Widget;

import '../../l10n/hui_localizations.dart';
import '../../logic/channel_preview.dart';
import '../../logic/gloss_text.dart';
import '../../model/gloss_channel.dart';
import '../../model/gloss_doc.dart';
import '../../model/gloss_names.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/shared_groups.dart';
import '../../property/specs.dart';
import '../../stage/sample.dart';
import '../../state/editor_store.dart';
import '../../state/workspace.dart' show WorkspaceDocKind;
import '../../value/value_rows.dart';
import 'channel_rows.dart';
import 'channel_stage.dart';

const JsonPath _audience = JsonPath('channel.scope');
const JsonPath _permission = JsonPath('channel.permission');
const JsonPath _radius = JsonPath('channel.radius');

/// It decides who may send, whatever the audience is.
bool _hasPermission(PropertyContext channel) =>
    channel.text(_audience) == 'permission' ||
    channel.text(_permission).isNotEmpty ||
    channel.advanced && channel.isWritten(_permission);

/// The other audiences leave the number in the file.
bool _hasRadius(PropertyContext channel) =>
    channel.text(_audience) == 'radius' ||
    channel.advanced && channel.isWritten(_radius);

final class ChannelSpec extends KindSpec {
  const ChannelSpec();

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.channel;

  @override
  PageSpec get page => _page;
  static const PageSpec _page = PageSpec(<GroupSpec>[
    GroupSpec(
      id: 'channel',
      label: Words('Channel'),
      open: true,
      rows: <RowSpec>[
        TextRow(JsonPath('channel.name'), Words('Channel name'), code: true),
        SwitchRow(JsonPath('channel.default'), Words('Default chat channel')),
        AliasesRow(JsonPath('channel.aliases'), Words('Aliases')),
        ChoiceRow(
          _audience,
          Words('Audience'),
          options: <Choice>[
            ('global', Words('global')),
            ('world', Words('world')),
            ('radius', Words('radius')),
            ('permission', Words('permission')),
            ('direct', Words('direct')),
          ],
        ),
        TextRow(
          _permission,
          Words('Audience permission'),
          code: true,
          shownWhen: _hasPermission,
        ),
        NumberRow(
          _radius,
          Words('Radius in blocks'),
          rule: NumberRule(min: 1, whole: true),
          shownWhen: _hasRadius,
        ),
        NumberRow(
          JsonPath('channel.priority'),
          Words('Priority'),
          rule: NumberRule(whole: true),
          advanced: true,
        ),
        TimeRow(
          JsonPath('channel.cooldownTicks'),
          Words('Cooldown'),
          rule: NumberRule(min: 0, whole: true),
          advanced: true,
        ),
      ],
    ),
    ..._message,
    visibilityGroup,
    inheritanceGroup,
  ]);

  @override
  LookSpec? get looks => _looks;
  static final LookSpec _looks = LookSpec(
    values: JsonPath.document,
    defaults: JsonPath.document,
    page: const PageSpec(_message),
    follows: <String>{for (final GroupSpec group in _message) group.id},
    same: const Words('Same as the channel'),
    sampleCondition: "inGroup('viewer', 'vip')",
  );

  /// What happens to a message. A look has any of it for itself.
  static const List<GroupSpec> _message = <GroupSpec>[
    GroupSpec(
      id: 'format',
      label: Words('Format'),
      open: true,
      rows: <RowSpec>[
        TextRow(
          JsonPath('format'),
          Words('Normal message format'),
          insert: true,
          limit: 4096,
        ),
      ],
    ),
    GroupSpec(
      id: 'mentions',
      label: Words('Player mentions'),
      open: true,
      rows: <RowSpec>[
        SwitchRow(
          JsonPath('mentions.enabled'),
          Words('Enabled'),
          within: Words('Player mentions'),
        ),
        TextRow(
          JsonPath('mentions.permission'),
          Words('Sender permission'),
          code: true,
        ),
        TextRow(
          JsonPath('mentions.pattern'),
          Words('Mention pattern'),
          code: true,
        ),
        TextRow(
          JsonPath('mentions.render'),
          Words('Tagged name style'),
          preview: true,
          limit: 4096,
        ),
        TextRow(
          JsonPath('mentions.messageFormat'),
          Words('Tagged message format'),
          insert: true,
          limit: 4096,
        ),
        SoundOrSilentRow(JsonPath('mentions.sound'), Words('Mention sound')),
      ],
    ),
    GroupSpec(
      id: 'items',
      label: Words('Item links'),
      rows: <RowSpec>[
        SwitchRow(
          JsonPath('items.enabled'),
          Words('Enabled'),
          within: Words('Item links'),
        ),
        TextRow(JsonPath('items.token'), Words('Item token'), code: true),
        TextRow(
          JsonPath('items.permission'),
          Words('Item permission'),
          code: true,
        ),
        TextRow(JsonPath('items.render'), Words('Item text'), preview: true),
      ],
    ),
    GroupSpec(
      id: 'links',
      label: Words('Web links'),
      rows: <RowSpec>[
        SwitchRow(
          JsonPath('links.enabled'),
          Words('Enabled'),
          within: Words('Web links'),
        ),
        TextRow(JsonPath('links.render'), Words('Link text'), preview: true),
      ],
    ),
    GroupSpec(
      id: 'card',
      label: Words('Hover card'),
      count: JsonPath('card'),
      rows: <RowSpec>[
        LinesRow(JsonPath('card'), Words('Card lines'), limit: 16),
      ],
    ),
    GroupSpec(
      id: 'limits',
      label: Words('Message limits'),
      rows: <RowSpec>[
        TimeRow(
          JsonPath('throttle.minIntervalTicks'),
          Words('Minimum interval'),
          rule: NumberRule(min: 0, whole: true),
        ),
        TimeRow(
          JsonPath('throttle.repeatWindowTicks'),
          Words('Repeat window'),
          rule: NumberRule(min: 0, whole: true),
        ),
        NumberRow(
          JsonPath('throttle.maxRepeats'),
          Words('Maximum repeats'),
          rule: NumberRule(min: 0, whole: true),
        ),
      ],
    ),
    GroupSpec(
      id: 'filters',
      label: Words('Message filters'),
      advanced: true,
      count: JsonPath('filters'),
      rows: <RowSpec>[
        FiltersRow(JsonPath('filters'), Words('Message filters')),
      ],
    ),
    GroupSpec(
      id: 'policy',
      label: Words('Filter policy'),
      advanced: true,
      rows: <RowSpec>[
        SyntaxRow(JsonPath('filtering.syntax'), Words('Pattern syntax')),
        NumberRow(
          JsonPath('filtering.maxInputCharacters'),
          Words('Maximum input characters'),
          rule: NumberRule(min: 1, max: 32768, whole: true),
        ),
        NumberRow(
          JsonPath('filtering.maxOutputCharacters'),
          Words('Maximum output characters'),
          rule: NumberRule(min: 1, max: 262144, whole: true),
        ),
        NumberRow(
          JsonPath('filtering.maxPatternCharacters'),
          Words('Maximum pattern characters'),
          rule: NumberRule(min: 1, max: 4096, whole: true),
        ),
        NumberRow(
          JsonPath('filtering.maxReplacementCharacters'),
          Words('Maximum replacement characters'),
          rule: NumberRule(min: 0, max: 16384, whole: true),
        ),
        NumberRow(
          JsonPath('filtering.maxFilters'),
          Words('Maximum filters'),
          rule: NumberRule(min: 0, max: 256, whole: true),
        ),
        NumberRow(
          JsonPath('filtering.maxMatches'),
          Words('Maximum matches'),
          rule: NumberRule(min: 1, max: 65536, whole: true),
        ),
        NumberRow(
          JsonPath('filtering.maxProgramSize'),
          Words('Maximum expression program size'),
          rule: NumberRule(min: 16, max: 1000000, whole: true),
        ),
        NumberRow(
          JsonPath('filtering.maxNestingDepth'),
          Words('Maximum expression nesting'),
          rule: NumberRule(min: 1, max: 128, whole: true),
        ),
        NumberRow(
          JsonPath('filtering.maxWorkUnits'),
          Words('Maximum search work units'),
          rule: NumberRule(min: 1, max: 100000000, whole: true),
        ),
        NumberRow(
          JsonPath('filtering.budgetMicros'),
          Words('Elapsed target in microseconds'),
          rule: NumberRule(min: 1, max: 100000, whole: true),
        ),
        ChoiceRow(
          JsonPath('filtering.onLimit'),
          Words('When a filter limit is reached'),
          options: <Choice>[
            ('drop', Words('Drop message')),
            ('keep-completed', Words('Keep completed')),
          ],
        ),
      ],
    ),
  ];

  @override
  Widget stage(PropertyContext context) => ChannelStage(context);

  @override
  List<SampleRow> get sampleRows => ChatSample.rows;

  @override
  GlossTextExpressionSamples textSamples(PropertyContext part) {
    final Sample sample = part.session.sample;
    final GlossNamesCatalog names = part.workspace.store.workspaceNames;
    const String viewer = 'Steve';
    const String host = 'example.com';
    final GlossDoc? channel = part.workspace.store.glossDoc;
    return GlossTextExpressionSamples(
      names: names,
      values: <String, Object>{
        ...channelValues(
          channel is GlossChannelDoc ? channel : GlossChannelDoc(),
          viewer: viewer,
          names: names,
          sample: sample.variables,
        ),
        ...channelItemValues(names),
        'mention.name': viewer,
        'mention.username': viewer,
        'link.host': host,
        'link.url': 'https://$host',
        'message': huiText('The garden is open'),
      },
    );
  }
}
