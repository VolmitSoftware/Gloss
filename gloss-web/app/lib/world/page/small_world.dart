import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../property/property_context.dart';
import '../../state/workspace.dart' show WorkspaceDoc;
import '../world_play.dart';
import 'world_picture.dart';

/// The meadow as the stage of one document: only what [holds] takes stands in
/// it.
class SmallWorld extends StatefulWidget {
  const SmallWorld(
    this.context, {
    required this.of,
    required this.holds,
    required this.said,
    required this.tools,
    this.arrived,
    super.key,
  });

  final PropertyContext context;

  /// What it is about. The player comes in anew for another one.
  final String of;
  final bool Function(WorkspaceDoc document) holds;

  /// What the bar names, and what it offers.
  final String? Function(WorldPlay play) said;
  final List<WorkTool> Function(WorldPlay play) tools;

  /// The player has come in, for the first time or for another one.
  final void Function(WorldPlay play)? arrived;

  @override
  State<SmallWorld> createState() => _SmallWorldState();
}

class _SmallWorldState extends State<SmallWorld> {
  WorldPlay? _play;
  String? _of;

  @override
  void dispose() {
    widget.context.session.playback.moves(this, false);
    _play?.dispose();
  }

  void _come(BuildContext context) {
    _of = widget.of;
    if (!identical(_play?.run.workspace, widget.context.workspace)) {
      _play?.dispose();
      _play = null;
    }
    final WorldPlay play = _play ??= WorldPlay(
      widget.context.session,
      widget.context.workspace,
      only: (WorkspaceDoc document) => widget.holds(document),
    );
    PageWindow.of(context).afterBuild(() {
      if (!mounted || !identical(play, _play)) return;
      if (play.isBegun) {
        play.run.join();
      } else {
        play.begin();
        widget.context.session.playback.moves(this, true);
      }
      widget.arrived?.call(play);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_of != widget.of) _come(context);
    final WorldPlay play = _play!;
    return WorldPicturePane(
      play,
      said: () => widget.said(play),
      tools: () => widget.tools(play),
    );
  }
}
