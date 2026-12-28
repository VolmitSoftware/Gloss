import 'package:arcane_ui/arcane_ui.dart';

import '../config/build_info.dart';
import '../config/links.dart';
import '../frame/code_letters.dart';
import '../frame/dialog_box.dart';
import '../l10n/hui_localizations.dart';
import 'dialog_parts.dart';

enum _HelpPage { start, text, server }

/// The first steps, how texts are formatted, how a server is reached, and
/// where to read more.
class HelpDialog extends StatefulWidget {
  const HelpDialog({super.key});

  @override
  State<HelpDialog> createState() => _HelpDialogState();
}

class _HelpDialogState extends State<HelpDialog> {
  static const String _tabs = 'help-pages';

  _HelpPage _page = _HelpPage.start;

  static String _name(_HelpPage page) => switch (page) {
    _HelpPage.start => huiText('Quick start'),
    _HelpPage.text => huiText('Text formatting'),
    _HelpPage.server => huiText('Server'),
  };

  /// What stands on a page: a sentence, or a code with what it does.
  static List<(String?, String)> _lines(_HelpPage page) => switch (page) {
    _HelpPage.start => <(String?, String)>[
      (null, huiText('Make a document with New document or the key N.')),
      (null, huiText('Drag on the stage, or type exact values in Properties.')),
      (
        null,
        huiText(
          'Simple mode hides expert kinds and fields. Advanced shows all.',
        ),
      ),
    ],
    _HelpPage.text => <(String?, String)>[
      ('&a &l &r', huiText('Legacy color and style codes')),
      ('<red> <b>', huiText('MiniMessage colors and styles')),
      ('%player_name%', huiText('Placeholders, filled in on the server')),
    ],
    _HelpPage.server => <(String?, String)>[
      (
        null,
        huiText(
          'Run /gloss editor pair on the server and open the link it gives.',
        ),
      ),
      (
        null,
        huiText(
          'Autosave stays in this browser. Publish sends your changes to the server.',
        ),
      ),
      (
        null,
        huiText(
          'No link? Export the file and copy it into {folder}.',
          <String, Object?>{'folder': huiPluginFolder},
        ),
      ),
    ],
  };

  static const BoxStyle _text = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    rowGap: Length.px(10),
    minHeight: Length.px(120),
    padding: Insets.symmetric(vertical: Length.px(12)),
    leading: 1.5,
  );
  static const BoxStyle _code = BoxStyle(width: Length.px(140), shrink: 0);

  @override
  Widget build(BuildContext context) {
    final String version = <String>[
      huiBuildVersion,
      huiBuildCommit,
    ].where((String part) => part.isNotEmpty).join(' ');
    return DialogBox(
      title: huiText('Help'),
      width: 560,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          DialogPages<_HelpPage>(
            id: _tabs,
            label: huiText('Help'),
            selected: _page,
            onSelected: (_HelpPage page) => setState(() => _page = page),
            pages: <_HelpPage, String>{
              for (final _HelpPage page in _HelpPage.values) page: _name(page),
            },
            child: StyledBox(
              styles: const <BoxStyle>[_text],
              children: <Widget>[
                for (final (String? code, String text) in _lines(_page))
                  if (code == null)
                    StyledBox.text(text)
                  else
                    DialogLine(
                      children: <Widget>[
                        StyledBox.text(
                          code,
                          reading: BoxReading.ofText,
                          styles: <BoxStyle>[_code, codeLetters(context)],
                        ),
                        Expanded(child: StyledBox.text(text)),
                      ],
                    ),
              ],
            ),
          ),
          DialogLine(
            wraps: true,
            children: <Widget>[
              for (final HuiLink link in huiLinks)
                Button.outline(
                  label: huiText(link.label),
                  size: ButtonSize.sm,
                  href: link.url,
                ),
              QuietText(version, reading: BoxReading.ofText),
            ],
          ),
        ],
      ),
    );
  }
}
