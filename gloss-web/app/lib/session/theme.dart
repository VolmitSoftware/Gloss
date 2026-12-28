import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../l10n/hui_localizations.dart';
import '../services/storage_service.dart';

/// `light` or `dark`. A browser without the key follows its system; `boot.js`
/// reads the same key before the first paint.
const String themeStorageKey = 'gloss.theme';

enum ThemeChoice {
  system,
  light,
  dark;

  static ThemeChoice stored() => switch (StorageService.read(themeStorageKey)) {
    'light' => light,
    'dark' => dark,
    _ => system,
  };

  /// False when the browser refused it.
  bool save() => this == system
      ? StorageService.remove(themeStorageKey)
      : StorageService.write(themeStorageKey, name);

  bool isDark({required bool systemIsDark}) => switch (this) {
    system => systemIsDark,
    light => false,
    dark => true,
  };

  String get label => switch (this) {
    system => huiText('Match system'),
    light => huiText('Light'),
    dark => huiText('Dark'),
  };

  IconData get icon => switch (this) {
    system => ArcaneIcon.monitor,
    light => ArcaneIcon.sun,
    dark => ArcaneIcon.moon,
  };
}

final ArcaneTheme _gloss = workbenchTheme('Gloss', WorkAccent.purple);

/// Two objects for the life of the page: the looks of every control are kept
/// by the theme object.
final ArcaneTheme lightTheme = _gloss.preferences();
final ArcaneTheme darkTheme = _gloss.preferences(dark: true);
