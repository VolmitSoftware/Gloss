import '../l10n/hui_localizations.dart';
import '../services/catalogs.dart';
import '../services/storage_service.dart';
import '../session/editor_session.dart';

/// The custom items that `/gloss item export` writes: only a help while
/// typing and for the preview, so nothing here can harm a document.

/// How many items [catalog] has and from which plugins.
String customItemsLine(HuiCustomItemCatalog catalog) => <String>[
  huiPlural(
    'settings.custom_items.count',
    catalog.items.length,
    oneEnglish: '{count} item',
    otherEnglish: '{count} items',
  ),
  ...catalog.providers,
].join(', ');

/// Uses the catalog in [text], which [parsed] was read from. Returns why it
/// will not last, or null.
String? useCustomItems(
  EditorSession session,
  HuiCustomItemCatalog parsed,
  String text,
) {
  session.setCatalogs(session.catalogs.withCustomItems(parsed));
  if (HuiCustomItemCatalog.store(text)) return null;
  return huiPlural(
    'custom_items.storage_failure',
    parsed.items.length,
    oneEnglish: 'Loaded {count} item, but this browser refused to save it, so it will be gone after a reload.',
    otherEnglish: 'Loaded {count} items, but this browser refused to save them, so they will be gone after a reload.',
  );
}

/// Forgets the catalog, with Undo.
void forgetCustomItems(EditorSession session) {
  final HuiCustomItemCatalog catalog = session.catalogs.customItems;
  final String? text = StorageService.read(HuiCustomItemCatalog.storageKey);
  restoreCustomItems(session, HuiCustomItemCatalog.empty(), null);
  session.messages.undoWhile(
    huiText('Custom item catalog forgotten'),
    () => restoreCustomItems(session, catalog, text),
    on: session,
    holds: () => session.catalogs.customItems.isEmpty,
  );
}

/// Goes back to [catalog], which was read from [text].
void restoreCustomItems(
  EditorSession session,
  HuiCustomItemCatalog catalog,
  String? text,
) {
  if (text == null) {
    HuiCustomItemCatalog.forgetStored();
  } else {
    HuiCustomItemCatalog.store(text);
  }
  session.setCatalogs(session.catalogs.withCustomItems(catalog));
}
