import 'common.dart';
import 'displays.dart';
import 'drops.dart';
import 'lists.dart';
import 'looks.dart';
import 'menus.dart';
import 'screens.dart';

export 'common.dart' show CoverageDocument;
export 'menus.dart' show panel, panelDocument;

final List<CoverageDocument> coverageDocuments = <CoverageDocument>[
  ...displays,
  ...drops,
  ...screens,
  ...menus,
  ...lists,
  ...lookDocuments,
];
