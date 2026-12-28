import 'package:gloss_editor/logic/gloss_show.dart';
import 'package:gloss_editor/logic/scoreboard_selection.dart';

/// Somebody called [name] with [permissions], as conditions on names see them.
GlossConditionContext identityContext(
  String name, [
  Set<String> permissions = const <String>{},
]) => GlossConditionContext(
  variables: <String, Object?>{
    ...glossScopedSampleValues,
    'subject.name': name,
    'subject.uuid': 'sample-subject',
    'viewer.uuid': 'sample-viewer',
  },
  permissionsByRole: <String, Set<String>>{'subject': permissions},
);
