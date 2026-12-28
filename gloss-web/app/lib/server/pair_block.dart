import 'package:arcane_ui/arcane_ui.dart';

import '../l10n/hui_localizations.dart';
import '../services/server/scope_words.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import 'server_parts.dart';

/// How a server is paired, on the start page and in a dialog: the command to
/// run there and the field for the link that it prints.
class PairBlock extends StatelessWidget {
  const PairBlock({
    this.command,
    this.autofocus = false,
    this.onCode,
    super.key,
  });

  /// What to run, where a server is paired again.
  final String? command;
  final bool autofocus;

  /// Takes the link where the page of the link is shown already.
  final ValueChanged<String>? onCode;

  static const String linkId = 'pair-link';

  /// Where the editor runs with a page of its own, which a server needs.
  static const String site = 'https://gloss.volmitsoftware.com';

  static const BoxStyle _box = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    rowGap: Length.px(8),
    minWidth: Length.zero,
  );
  static const BoxStyle _step = BoxStyle(
    display: BoxDisplay.flex,
    wrap: true,
    align: BoxAlign.center,
    columnGap: Length.px(8),
    minWidth: Length.zero,
  );

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    if (session.host.page.fromDisk) {
      return StyledBox(
        styles: const <BoxStyle>[_box],
        children: <Widget>[
          StyledBox.text(huiText('Pairing needs the hosted editor.')),
          Row(
            children: <Widget>[
              Button.outline(
                label: huiText('Open {name}', <String, Object?>{
                  'name': Uri.parse(site).host,
                }),
                size: ButtonSize.sm,
                href: site,
              ),
            ],
          ),
        ],
      );
    }
    return StyledBox(
      styles: const <BoxStyle>[_box],
      children: <Widget>[
        StyledBox(
          styles: const <BoxStyle>[_step],
          children: <Widget>[
            StyledBox.text(huiText('Run on the server')),
            CommandLine(command ?? pairCommand()),
          ],
        ),
        PairLinkField(
          id: linkId,
          autofocus: autofocus,
          onCode:
              onCode ??
              (String code) {
                session.ui.closeAll();
                session.go('#/pair/$code');
              },
        ),
      ],
    );
  }
}
