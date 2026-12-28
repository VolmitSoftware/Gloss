import 'package:gloss_editor/session/editor_mode.dart';
import 'package:test/test.dart';

void main() {
  group('mode', () {
    test('should read only a stored simple or advanced', () {
      expect(parseMode('simple'), EditorMode.simple);
      expect(parseMode('advanced'), EditorMode.advanced);
      expect(parseMode('Advanced'), isNull);
      expect(parseMode('expert'), isNull);
      expect(parseMode(null), isNull);
      expect(modeStorageKey, 'gloss.mode');
    });

    test('should start a browser with a workspace in Advanced', () {
      expect(initialMode(hasWorkspace: true), EditorMode.advanced);
      expect(initialMode(hasWorkspace: false), EditorMode.simple);
    });

    test('should keep a stored mode whatever the workspace holds', () {
      expect(
        initialMode(stored: 'simple', hasWorkspace: true),
        EditorMode.simple,
      );
      expect(
        initialMode(stored: 'advanced', hasWorkspace: false),
        EditorMode.advanced,
      );
      expect(
        initialMode(stored: 'garbage', hasWorkspace: false),
        EditorMode.simple,
      );
    });

    test('should label the modes', () {
      expect(EditorMode.values.map((EditorMode mode) => mode.label), <String>[
        'Simple',
        'Advanced',
      ]);
    });
  });
}
