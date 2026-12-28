import 'package:arcane_ui/arcane_ui.dart';

import '../frame/dialog_box.dart';
import '../l10n/hui_localizations.dart';
import '../server/pair_block.dart';

/// The pairing block of the start page, over the open workspace.
class PairDialog extends StatelessWidget {
  const PairDialog({super.key});

  @override
  Widget build(BuildContext context) => DialogBox(
    title: huiText('Pair a server'),
    child: const PairBlock(autofocus: true),
  );
}
