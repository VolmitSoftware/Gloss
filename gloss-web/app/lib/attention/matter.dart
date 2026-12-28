import 'package:arcane_ui/workbench.dart' show WorkAction, WorkNotice, WorkTone;

/// How urgent a matter is, the most urgent first. The rank gives the colour.
enum MatterRank {
  stopped(WorkTone.problem),
  refused(WorkTone.problem),
  choice(WorkTone.warning),
  waiting(WorkTone.warning),
  soon(WorkTone.warning),
  note(WorkTone.neutral);

  const MatterRank(this.tone);
  final WorkTone tone;
}

/// Something that needs attention, until its cause is gone.
final class Matter {
  const Matter({
    required this.id,
    required this.rank,
    required this.text,
    this.actions = const <WorkAction>[],
    this.dismiss,
  });

  final String id;
  final MatterRank rank;
  final String text;

  /// The first one solves it. A second one, where there is one, keeps the work
  /// safe.
  final List<WorkAction> actions;

  /// Null while only the end of the cause takes it away.
  final void Function()? dismiss;

  WorkNotice get notice => WorkNotice(
    id: id,
    tone: rank.tone,
    text: text,
    actions: actions,
    onDismiss: dismiss,
  );

  /// The actions are functions made anew each time, so only what can be read
  /// counts.
  @override
  bool operator ==(Object other) =>
      other is Matter &&
      other.id == id &&
      other.text == text &&
      (other.dismiss == null) == (dismiss == null) &&
      other.actions.length == actions.length;

  @override
  int get hashCode => Object.hash(id, text, actions.length);
}

/// What a row in a list says about its document, beside its problems.
enum DocMark {
  /// Another document of its kind has the same runtime id.
  duplicate,

  /// Changed here and on the server.
  choice,

  /// Changed here and not published.
  changed,

  /// Not on the server yet.
  added,

  /// Text in Code that is not applied.
  draft,
}
