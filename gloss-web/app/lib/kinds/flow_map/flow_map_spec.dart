import 'package:arcane_ui/arcane_ui.dart' show ArcaneIcon, Widget;
import 'package:arcane_ui/workbench.dart' show WorkChoice, WorkOption, WorkTool;

import '../../l10n/hui_localizations.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/specs.dart';
import '../../state/workspace.dart' show WorkspaceDocKind;
import '../menu/menu_action_log.dart';
import '../menu/menu_play.dart';
import 'flow_facts.dart';
import 'flow_map_stage.dart';
import 'flow_parts.dart';
import 'panel_document.dart';
import 'panel_stage.dart';
import 'world_panel.dart';

final class FlowMapSpec extends KindSpec {
  const FlowMapSpec();

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.panel;

  @override
  List<PartGroup> get parts => const <PartGroup>[flowMenus, worldPanelGroup];

  @override
  PageSpec get page => const PageSpec(
    <GroupSpec>[
      GroupSpec(
        id: 'routes',
        label: Words('Routes'),
        open: true,
        rows: <RowSpec>[FlowFactsRow()],
      ),
    ],
    // The map writes these. Its server reads none of them.
    known: <JsonPath>[
      JsonPath('view'),
      JsonPath('scopeFolderId'),
      JsonPath('positions'),
      JsonPath('runtimeBoardId'),
      JsonPath('runtimeBoard'),
      JsonPath('syncMenuIds'),
      JsonPath('syncImagePaths'),
    ],
  );

  /// The panel hangs in the world while its page is open.
  @override
  Widget stage(PropertyContext context) =>
      context.part.group == worldPanelGroup.id && _hasPanel(context)
      ? _panel(context)
      : FlowMapStage(
          context,
          switches: _hasPanel(context)
              ? _sides(context, false)
              : const <Widget>[],
        );

  /// On a phone the bar has no room for the choice beside the two cameras.
  static Widget _panel(PropertyContext context) {
    final bool narrow = context.session.ui.sideCovers;
    return PanelStage(
      context,
      edits: true,
      switches: narrow ? const <Widget>[] : _sides(context, true),
      tools: <WorkTool>[
        if (narrow)
          WorkTool(
            huiText('Flow map'),
            icon: ArcaneIcon.workflow,
            onPressed: () => context.session.ui.openPart(PartRef.document),
            priority: 5,
          ),
      ],
    );
  }

  static bool _hasPanel(PropertyContext context) =>
      panelOf(context.workspace.store) != null;

  static List<Widget> _sides(PropertyContext context, bool inWorld) => <Widget>[
    WorkChoice<bool>(
      label: huiText('View'),
      value: inWorld,
      options: <WorkOption<bool>>[
        WorkOption<bool>(false, huiText('Flow map')),
        WorkOption<bool>(true, huiText('World panel')),
      ],
      onChanged: (bool world) => context.session.ui.openPart(
        world ? worldPanelPart : PartRef.document,
      ),
    ),
  ];

  @override
  Widget play(PropertyContext context) => PanelStage(context);

  @override
  DockPage get playPage => menuActions;

  @override
  List<SampleRow> get sampleRows => const <SampleRow>[
    PanelStage.access,
    MenuPlay.isPoor,
  ];
}
