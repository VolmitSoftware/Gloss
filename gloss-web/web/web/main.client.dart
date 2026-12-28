import 'package:arcane_ui_jaspr/arcane_ui_jaspr.dart';
import 'package:gloss_editor/app.dart';
import 'package:gloss_editor_site/browser_host.dart';
import 'package:gloss_editor_site/slots.dart';
import 'package:jaspr/client.dart' show Jaspr, runApp;

void main() {
  Jaspr.initializeApp();
  final BrowserHost host = BrowserHost();
  host.pagePictures.page = runApp(
    ArcaneApp(slots: editorSlots(host), child: EditorApp(host)),
  );
}
