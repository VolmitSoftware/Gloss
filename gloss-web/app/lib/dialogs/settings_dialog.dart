import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../frame/dialog_box.dart';
import '../l10n/hui_localizations.dart';
import '../server/server_settings.dart';
import 'dialog_parts.dart';
import 'settings_page.dart';
import 'storage_settings.dart';

/// What belongs to this browser and not to a document.
class SettingsDialog extends StatefulWidget {
  const SettingsDialog({
    this.page = SettingsPage.servers,
    this.server,
    super.key,
  });

  final SettingsPage page;

  /// The server whose group is open.
  final String? server;

  @override
  State<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<SettingsDialog> {
  static const String _tabs = 'settings-pages';

  late SettingsPage _page = widget.page;

  static String _name(SettingsPage page) => switch (page) {
    SettingsPage.servers => huiText('Servers'),
    SettingsPage.storage => huiText('Storage'),
  };

  @override
  Widget build(BuildContext context) => DialogBox(
    title: huiText('Settings'),
    width: 680,
    child: DialogRoom(
      height: 480,
      taken: 80,
      child: DialogPages<SettingsPage>(
        id: _tabs,
        label: huiText('Settings'),
        selected: _page,
        onSelected: (SettingsPage page) => setState(() => _page = page),
        pages: <SettingsPage, String>{
          for (final SettingsPage page in SettingsPage.values)
            page: _name(page),
        },
        child: WorkScroll(
          id: 'settings-scroll-${_page.name}',
          padding: 0,
          child: switch (_page) {
            SettingsPage.servers => ServerSettings(server: widget.server),
            SettingsPage.storage => const StorageSettings(),
          },
        ),
      ),
    ),
  );
}
