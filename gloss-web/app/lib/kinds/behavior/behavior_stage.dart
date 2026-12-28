import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../l10n/hui_localizations.dart';
import '../../model/model.dart';
import '../../property/property_context.dart';
import '../../property/specs.dart' show PartRef;
import '../../state/document_reading.dart';
import '../../state/editor_store.dart';
import '../../state/workspace.dart' show WorkspaceDoc;
import '../../world/page/small_world.dart';
import '../../world/world_play.dart';
import '../../world/world_run.dart';
import 'behavior_parts.dart' show triggerGroup;
import 'behavior_reach.dart';
import 'trigger_kind.dart';

/// A small world with something for every trigger of the behavior, and the
/// screen of the player that its actions reach. What nobody can cause there,
/// such as the start of the server, starts from the bar.
class BehaviorStage extends StatefulWidget {
  const BehaviorStage(this.context, {super.key});

  final PropertyContext context;

  @override
  State<BehaviorStage> createState() => _BehaviorStageState();
}

class _BehaviorStageState extends State<BehaviorStage> {
  PropertyContext get _part => widget.context;
  EditorStore get _store => _part.workspace.store;
  String get _id => _part.workspace.workspace.activeId ?? '';

  // --- the documents ----------------------------------------------------------------

  BehaviorReach? _reach;
  Object? _reachOf;

  bool _belongs(WorkspaceDoc document) {
    final Object now = (
      _id,
      _store.documentRevision,
      _part.workspace.workspace.contentRevision,
    );
    if (_reachOf != now) {
      _reachOf = now;
      _reach = BehaviorReach.of(
        _part.workspace.workspace,
        _id,
        _store.codeText,
      );
    }
    return _reach!.contains(document);
  }

  GlossBehaviorDoc? get _behavior => switch (_store.glossDoc) {
    final GlossBehaviorDoc behavior => behavior,
    _ => null,
  };

  // --- what starts by itself nowhere ----------------------------------------------------

  /// Does what the entry [at] waits for. A menu opens first, so that it can be
  /// pressed; once it is open the entry runs.
  void _start(WorldPlay play, int at) {
    final WorldRun run = play.run;
    final DocumentReading? reading = run.documents.byId(_id);
    final GlossBehaviorEntry? entry = _behavior?.on.elementAtOrNull(at);
    if (reading == null || entry == null || !play.isBegun) return;
    if (!run.clock.playing) run.clock.play();
    final DocumentReading? opens = switch (entry.trigger) {
      'menu_open' || 'menu_click' => run.documents.named<HuiMenu>(entry.menu),
      'inventory_click' => run.documents.named<GlossInventoryDoc>(entry.menu),
      _ => null,
    };
    if (opens == null || run.isOpen(opens)) {
      run.run(reading, at);
    } else {
      run.open(opens);
    }
  }

  /// The entry that is open beside the picture.
  int? get _open => switch (_part.part) {
    PartRef(group: final String group, :final String key)
        when group == triggerGroup.id =>
      int.tryParse(key),
    _ => null,
  };

  List<WorkTool> _tools(WorldPlay play) {
    final List<GlossBehaviorEntry> entries =
        _behavior?.on ?? const <GlossBehaviorEntry>[];
    if (entries.isEmpty) return const <WorkTool>[];
    final int? at = entries.length == 1 ? 0 : _open;
    final GlossBehaviorEntry? one = at == null
        ? null
        : entries.elementAtOrNull(at);
    return <WorkTool>[
      if (one != null)
        WorkTool(
          huiText('Run'),
          semanticLabel: huiText('Run {name}', <String, Object?>{
            'name': TriggerKind.titleOf(one),
          }),
          icon: ArcaneIcon.zap,
          words: true,
          priority: 3,
          onPressed: () => _start(play, at!),
        )
      else
        WorkTool(
          huiText('Run'),
          icon: ArcaneIcon.zap,
          words: true,
          priority: 3,
          menu: <ArcaneMenuItem>[
            for (final (int at, GlossBehaviorEntry entry) in entries.indexed)
              MenuItemAction(
                label: TriggerKind.titleOf(entry),
                onSelect: () => _start(play, at),
              ),
          ],
        ),
    ];
  }

  /// The trigger that ran last.
  String? _said(WorldPlay play) {
    final ({int entry, String id})? ran = play.run.ranLast;
    if (ran == null) return null;
    final GlossBehaviorEntry? entry = _behavior?.on.elementAtOrNull(ran.entry);
    return entry == null ? null : TriggerKind.titleOf(entry);
  }

  @override
  Widget build(BuildContext context) =>
      SmallWorld(_part, of: _id, holds: _belongs, said: _said, tools: _tools);
}
