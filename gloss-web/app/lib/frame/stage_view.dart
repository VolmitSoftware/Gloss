import 'package:arcane_ui/arcane_ui.dart';

import '../property/property_context.dart';
import '../doctype/unread_reason.dart';
import '../property/specs.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/open_workspace.dart';
import '../session/watch.dart';
import '../state/editor_store.dart';
import '../state/notifier.dart';
import 'unread_file.dart';

/// Draws a part of the open kind that follows the document: its stage, Play
/// or a page of the dock.
///
/// It is built again after a change of the document, of the open part, of the
/// sample or of the catalogs. What moves by itself reads `session.playback`.
class StageView extends StatelessWidget {
  const StageView(this.draw, {super.key});

  /// The stage of the kind.
  const StageView.stage({super.key}) : draw = _stage;

  /// The kind in Play.
  const StageView.play({super.key}) : draw = _play;

  final Widget? Function(KindSpec spec, PropertyContext context) draw;

  static Widget? _stage(KindSpec spec, PropertyContext context) =>
      spec.stage(context);
  static Widget? _play(KindSpec spec, PropertyContext context) =>
      spec.play(context);

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    return WatchOpen<Object>(
      also: (EditorSession session, OpenWorkspace open) => <Listenable>[
        session.sample,
        open.images,
        open.workspace,
      ],
      pick: (EditorSession session, OpenWorkspace open) => (
        open.workspace.activeId,
        open.store.documentRevision,
        open.workspace.contentRevision,
        open.images.revision,
        session.ui.part,
        session.sample.revision,
        session.catalogs,
        session.advanced,
        open.locked,
        open.store.unread,
        open.store.unread == null ? null : open.store.view,
      ),
      builder: (BuildContext context, OpenWorkspace open, Object _) {
        if (open.store.unread case final UnreadReason unread) {
          return UnreadFile(unread);
        }
        final KindSpec? spec = session.spec;
        final PropertyContext? document = session.stageContext;
        return spec == null || document == null
            ? const SizedBox.shrink()
            : draw(spec, document) ?? const SizedBox.shrink();
      },
    );
  }
}
