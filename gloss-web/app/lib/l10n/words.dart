import 'hui_localizations.dart';

/// An English sentence of the interface. The catalogs are collected from the
/// literals in these calls.
extension type const Words(String english) {
  /// A word that translates by its meaning: the pitch of a head is another
  /// word than the pitch of a sound.
  const Words.of(String id, String english) : this('$id$_cut$english');

  static const String _cut = '\u0000';

  String get text {
    final int cut = english.indexOf(_cut);
    return cut < 0
        ? huiText(english)
        : huiLocalizations.contextualText(
            english.substring(0, cut),
            english.substring(cut + 1),
          );
  }
}
