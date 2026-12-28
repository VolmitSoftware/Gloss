import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../frame/document_words.dart' show kindAndTitle;
import '../../l10n/hui_localizations.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/specs.dart' show PartRef;
import '../../state/workspace.dart';
import '../../world/page/small_world.dart';
import '../../world/sighting.dart';
import '../../world/world_play.dart';
import 'preset_document.dart';
import 'preset_users.dart';

/// What a preset does to a document that uses it. Without an open preset it is
/// the first one that some document uses.
class PresetsStage extends StatefulWidget {
  const PresetsStage(this.context, {super.key});

  final PropertyContext context;

  @override
  State<PresetsStage> createState() => _PresetsStageState();
}

class _PresetsStageState extends State<PresetsStage> {
  PropertyContext get _part => widget.context;

  /// The document that was chosen.
  String? _chosen;

  List<WorkspaceDoc> _users() {
    final Object? file = _part.document.read(JsonPath.document);
    if (file is! Map<String, Object?>) return const <WorkspaceDoc>[];
    final PresetUsers users = PresetUsers(_part.workspace.workspace, file);
    final PresetPlace? place = _part.part == PartRef.document
        ? users.first
        : presetPlaceOf(_part.part);
    return place == null ? const <WorkspaceDoc>[] : users.of(place);
  }

  Sighting? _sight(WorldPlay play, String id) =>
      play.run.isJoined ? play.run.sight[id] : null;

  /// What needs a press before it shows, such as a menu, gets it at once.
  void _arrived(WorldPlay play, String id) {
    final Sighting? sighting = _sight(play, id);
    if (sighting?.remedy is ActRemedy) play.help(sighting!);
  }

  List<WorkTool> _tools(
    WorldPlay play,
    WorkspaceDoc shown,
    List<WorkspaceDoc> users,
  ) => <WorkTool>[
    if (_sight(play, shown.id)
        case Sighting(:final SightRemedy remedy) && final Sighting sighting)
      WorkTool(
        remedy.label,
        icon: ArcaneIcon.zap,
        words: true,
        priority: 3,
        onPressed: () => play.help(sighting),
      ),
    if (users.length > 1)
      WorkTool(
        shown.title,
        semanticLabel: huiText('Shown: {name}', <String, Object?>{
          'name': shown.title,
        }),
        icon: ArcaneIcon.fileText,
        words: true,
        priority: 4,
        menu: <ArcaneMenuItem>[
          for (final WorkspaceDoc user in users)
            MenuItemRadio(
              label: user.title,
              group: 'user',
              value: user.id,
              selected: user.id == shown.id,
              onChanged: (String id) => setState(() => _chosen = id),
            ),
        ],
      ),
  ];

  String? _said(WorldPlay play, WorkspaceDoc shown) {
    final String name = kindAndTitle(shown);
    final Sighting? sighting = _sight(play, shown.id);
    return sighting == null || sighting.state == SightState.shown
        ? name
        : '$name · ${sighting.reason}';
  }

  @override
  Widget build(BuildContext context) {
    final List<WorkspaceDoc> users = _users();
    if (users.isEmpty) return WorkEmpty(title: huiText('Not used yet'));
    final WorkspaceDoc shown = users.firstWhere(
      (WorkspaceDoc it) => it.id == _chosen,
      orElse: () => users.first,
    );
    return SmallWorld(
      _part,
      of: shown.id,
      holds: (WorkspaceDoc document) => document.id == shown.id,
      said: (WorldPlay play) => _said(play, shown),
      tools: (WorldPlay play) => _tools(play, shown, users),
      arrived: (WorldPlay play) => _arrived(play, shown.id),
    );
  }
}
