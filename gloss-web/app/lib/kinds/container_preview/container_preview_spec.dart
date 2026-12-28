import 'package:arcane_ui/arcane_ui.dart' show ArcaneIcon, Widget;

import '../../config/links.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/shared_groups.dart';
import '../../property/specs.dart';
import '../../session/open_workspace.dart';
import '../../state/editor_store.dart' show StoreSelection, StoreNames;
import '../../state/workspace.dart' show WorkspaceDocKind;
import '../../value/value_rows.dart';
import 'card_color_row.dart';
import 'card_parts.dart';
import 'card_play.dart';
import 'card_stage.dart';
import 'card_target_row.dart';
import 'presence_row.dart';
import 'simulation_pane.dart';

final class ContainerPreviewSpec extends KindSpec {
  const ContainerPreviewSpec();

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.containerPreview;

  @override
  PageSpec get page => _page;
  static final PageSpec _page = PageSpec(<GroupSpec>[
    matchGroup(
      help: 'preview.match',
      label: const Words('Match'),
      base: const JsonPath('match'),
      more: <RowSpec>[
        ...ownMatchRows,
        const ConditionRow(
          JsonPath('show'),
          Words('Show condition'),
          help: 'preview.show',
          advanced: true,
        ),
      ],
    ),
    variablesGroup(
      help: 'preview.match.vars',
      path: const JsonPath('match.vars'),
    ),
    GroupSpec(
      id: 'card',
      label: const Words('Card'),
      open: true,
      rows: <RowSpec>[
        const PresenceRow(
          JsonPath('card'),
          Words('Draw card chrome'),
          help: 'preview.card',
          starts: <String, Object?>{'framed': true},
        ),
        const ConditionRow(
          JsonPath('card.show'),
          Words('Show condition'),
          help: 'preview.card.show',
          advanced: true,
          shownWhen: _hasCard,
        ),
        const ExpressionRow(
          JsonPath('card.framed'),
          Words('Framed'),
          help: 'preview.card.framed',
          result: ExpressionKind.yesNo,
          shownWhen: _hasCard,
        ),
        const ExpressionRow(
          JsonPath('card.title'),
          Words('Title'),
          help: 'preview.card.title',
          result: ExpressionKind.text,
          shownWhen: _hasCard,
        ),
        const CardColorRow(
          JsonPath('card.accent'),
          Words('Accent'),
          help: 'preview.card.accent',
          shownWhen: _hasCard,
        ),
        _color('backgroundArgb', const Words('Background')),
        _color('trayArgb', const Words('Tray color')),
        _color('borderArgb', const Words('Border color')),
        _color('titleArgb', const Words('Title background')),
        _size('minHalfWidth', const Words('Min half width'), max: 2000),
        _size('padding', const Words('Padding')),
        _size('borderWidth', const Words('Border width')),
        _size('trayPadding', const Words('Tray padding')),
        _size('titleHeight', const Words('Title height')),
        _size('titleGap', const Words('Title gap')),
      ],
    ),
    const GroupSpec(
      id: 'settings',
      label: Words('Settings'),
      rows: <RowSpec>[
        NumberRow(
          JsonPath('scale'),
          Words('Scale'),
          help: 'preview.scale',
          rule: NumberRule(min: .25, max: 4, decimals: 2, step: .05),
        ),
        NumberRow(
          JsonPath('viewDistance'),
          Words('View distance'),
          help: 'preview.viewDistance',
          rule: NumberRule(min: 1, max: 24, decimals: 2, step: .5),
        ),
        TimeRow(
          JsonPath('contentRefreshTicks'),
          Words('Content refresh ticks'),
          help: 'preview.contentRefreshTicks',
          rule: _ticks,
          advanced: true,
        ),
        TimeRow(
          JsonPath('accessCheckTicks'),
          Words('Access check ticks'),
          help: 'preview.accessCheckTicks',
          rule: _ticks,
          advanced: true,
        ),
      ],
    ),
    const GroupSpec(
      id: 'text-style',
      label: Words('Text style'),
      rows: <RowSpec>[
        DisplayRows(
          JsonPath('textStyle'),
          Words('Text style'),
          help: 'preview.textStyle',
        ),
      ],
    ),
    const GroupSpec(
      id: 'item-style',
      label: Words('Item style'),
      rows: <RowSpec>[
        DisplayRows(
          JsonPath('itemStyle'),
          Words('Item style'),
          help: 'preview.itemStyle',
        ),
      ],
    ),
    const GroupSpec(
      id: 'particles',
      label: Words('Particle layers'),
      count: JsonPath('particleLayers'),
      rows: <RowSpec>[
        ParticleRows(
          JsonPath('particleLayers'),
          Words('Particle layers'),
          help: 'preview.particleLayers',
          component: CardTargetRow(),
          never: <String>{'model'},
        ),
      ],
    ),
    inheritanceGroup,
    GroupSpec(
      id: 'server',
      label: const Words('On the server'),
      rows: <RowSpec>[
        FactRow(
          const Words('Preview file'),
          (PropertyContext context) =>
              '$huiPreviewFolder${context.workspace.store.menuId}.json',
        ),
        FactRow(
          const Words('Permission'),
          (PropertyContext _) => 'gloss.preview',
        ),
      ],
    ),
  ]);

  static const NumberRule _ticks = NumberRule(
    min: 1,
    max: 1200,
    whole: true,
    optional: true,
  );

  static bool _hasCard(PropertyContext document) =>
      document.isWritten(const JsonPath('card'));

  static RowSpec _color(String key, Words label) => ColorRow(
    JsonPath('card.$key'),
    label,
    help: 'preview.card.$key',
    alpha: true,
    advanced: true,
    shownWhen: _hasCard,
  );

  static RowSpec _size(String key, Words label, {double max = 256}) =>
      NumberRow(
        JsonPath('card.$key'),
        label,
        help: 'preview.card.$key',
        rule: NumberRule(min: 0, max: max, whole: true, optional: true),
        advanced: true,
        shownWhen: _hasCard,
      );

  @override
  List<PartGroup> get parts => <PartGroup>[cardElements, cardTargets];

  /// The store keeps the element that the code view and the commands mean.
  @override
  void onOpen(OpenWorkspace workspace, PartRef part) =>
      workspace.store.selectPreviewElement(
        part.group == cardElements.id ? int.tryParse(part.key) : null,
      );

  @override
  Widget stage(PropertyContext context) => CardStage(context);

  @override
  Widget play(PropertyContext context) => CardPlay(context);

  @override
  List<SampleRow> get sampleRows => const <SampleRow>[CardPlay.locked];

  static const DockPage _simulation = DockPage(
    'simulation',
    Words('Simulation'),
    SimulationPane.new,
    icon: ArcaneIcon.slidersHorizontal,
  );

  @override
  DockPage get playPage => _simulation;

  @override
  List<DockPage> get dockPages => const <DockPage>[_simulation];
}
