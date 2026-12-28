library;

import '../host/editor_host.dart' show HostPage;
import '../services/storage_service.dart';
import 'hui_localizations.dart';

String resolveInitialHuiLocale({
  String? storedLocale,
  Iterable<String> browserLanguages = const <String>[],
}) {
  if (storedLocale != null) {
    try {
      return canonicalHuiLocale(storedLocale);
    } on ArgumentError {
      StorageService.remove(huiLocaleStorageKey);
    }
  }
  return matchHuiLocale(browserLanguages) ?? huiEnglishLocale;
}

String loadInitialHuiLocale(Iterable<String> browserLanguages) =>
    resolveInitialHuiLocale(
      storedLocale: StorageService.read(huiLocaleStorageKey),
      browserLanguages: browserLanguages,
    );

bool persistHuiLocale(String locale) =>
    StorageService.write(huiLocaleStorageKey, canonicalHuiLocale(locale));

String huiLocaleManifestPath(String locale) =>
    'manifests/${canonicalHuiLocale(locale)}.webmanifest';

void stampHuiLocaleDocument(
  HostPage page,
  String locale, {
  required bool dark,
}) {
  final HuiLocale metadata = huiLocale(locale);
  page.stamp(
    locale: metadata,
    title: huiText(huiDocumentTitleSource),
    description: huiText(huiDocumentDescriptionSource),
    manifestPath: huiLocaleManifestPath(metadata.code),
    dark: dark,
  );
}
