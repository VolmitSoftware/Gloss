import 'package:arcane_ui/workbench.dart' show WorkFrame;

/// The ids of the boxes that keys, the tour and the checks look for.
abstract final class Places {
  static const String toolbar = 'toolbar';
  static const String side = WorkFrame.sideId;
  static const String middle = 'middle';
  static const String dock = WorkFrame.dockId;
  static const String problems = 'problems';
  static const String stage = 'stage';

  /// The search field of the Library.
  static const String librarySearch = 'library-search';

  /// The settings of the open part, which scroll.
  static const String settings = 'settings';

  /// The filter field of Properties.
  static const String settingsSearch = 'settings-search';

  /// The text of Code.
  static const String code = 'code-text';
}
