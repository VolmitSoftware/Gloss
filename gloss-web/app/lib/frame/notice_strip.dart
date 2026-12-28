import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../attention/attention.dart';
import '../l10n/hui_localizations.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/watch.dart';
import '../state/notifier.dart';
import 'kit_words.dart';

/// What needs an answer, the most urgent first, under the toolbar.
class NoticeStrip extends StatelessWidget {
  const NoticeStrip({super.key});

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    return Watch<_Matters>(
      on: <Listenable>[session.attention],
      pick: () => _Matters(session.attention.matters),
      builder: (BuildContext context, _Matters seen) => WorkNotices(
        <WorkNotice>[for (final Matter matter in seen.all) matter.notice],
        more: KitWords.more,
        less: huiText('Less'),
        dismiss: huiText('Close'),
      ),
    );
  }
}

final class _Matters {
  const _Matters(this.all);

  final List<Matter> all;

  @override
  bool operator ==(Object other) {
    if (other is! _Matters || other.all.length != all.length) return false;
    for (int at = 0; at < all.length; at++) {
      if (all[at] != other.all[at]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(all);
}
