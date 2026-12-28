import 'package:gloss_editor/logic/stage_fit.dart';
import 'package:gloss_editor/logic/viewport_math.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

EditorStore _store() {
  final Map<String, String> values = <String, String>{};
  return EditorStore(
    workspace: Workspace(
      read: (String key) => values[key],
      write: (String key, String value) {
        values[key] = value;
        return true;
      },
    ),
    autosaveDelay: Duration.zero,
  );
}

void main() {
  group('StageFitMemory', () {
    test('fits the first document it frames', () {
      final StageFitMemory<int> memory = StageFitMemory<int>();
      expect(memory.next(docId: 'a', fitRequest: 0), StageCamera.fit);
      expect(memory.next(docId: 'a', fitRequest: 0), StageCamera.keep);
    });

    test('fits every document it switches to until one is set by hand', () {
      final StageFitMemory<int> memory = StageFitMemory<int>();
      memory.next(docId: 'small', fitRequest: 0);
      expect(memory.next(docId: 'big', fitRequest: 0), StageCamera.fit);
      expect(memory.next(docId: 'small', fitRequest: 0), StageCamera.fit);
    });

    test('refits on a resize until the camera is set by hand', () {
      final StageFitMemory<int> memory = StageFitMemory<int>();
      memory.next(docId: 'a', fitRequest: 0);
      expect(
        memory.next(docId: 'a', fitRequest: 0, resized: true),
        StageCamera.fit,
      );
      memory.moved(250);
      expect(
        memory.next(docId: 'a', fitRequest: 0, resized: true),
        StageCamera.keep,
      );
    });

    test('keeps a hand-set camera per document and restores it', () {
      final StageFitMemory<int> memory = StageFitMemory<int>();
      memory.next(docId: 'a', fitRequest: 0);
      memory.moved(300);
      expect(memory.next(docId: 'b', fitRequest: 0), StageCamera.fit);
      expect(memory.handView, isNull);
      expect(memory.next(docId: 'a', fitRequest: 0), StageCamera.restore);
      expect(memory.handView, 300);
    });

    test('an import forgets the hand-set camera and fits', () {
      final StageFitMemory<int> memory = StageFitMemory<int>();
      memory.next(docId: 'a', fitRequest: 0);
      memory.moved(300);
      expect(memory.next(docId: 'a', fitRequest: 1), StageCamera.fit);
      expect(memory.handView, isNull);
      expect(
        memory.next(docId: 'a', fitRequest: 1, resized: true),
        StageCamera.fit,
      );
    });

    test('fit requests count per document', () {
      final StageFitMemory<int> memory = StageFitMemory<int>();
      memory.next(docId: 'a', fitRequest: 0);
      memory.moved(300);
      expect(memory.next(docId: 'b', fitRequest: 3), StageCamera.fit);
      expect(memory.next(docId: 'a', fitRequest: 0), StageCamera.restore);
      expect(memory.handView, 300);
    });

    test('Reset view forgets the hand-set camera', () {
      final StageFitMemory<int> memory = StageFitMemory<int>();
      memory.next(docId: 'a', fitRequest: 0);
      memory.moved(300);
      memory.reset();
      expect(memory.handSet, isFalse);
      expect(
        memory.next(docId: 'a', fitRequest: 0, resized: true),
        StageCamera.fit,
      );
    });

    test('hand views live in the shared map, so a new stage restores them', () {
      final Map<String, int> cameras = <String, int>{};
      final StageFitMemory<int> first = StageFitMemory<int>(cameras: cameras);
      first.next(docId: 'a', fitRequest: 0);
      first.moved(300);
      final StageFitMemory<int> second = StageFitMemory<int>(cameras: cameras);
      expect(second.next(docId: 'a', fitRequest: 0), StageCamera.restore);
      expect(second.handView, 300);
    });

    test('no document keeps the camera', () {
      final StageFitMemory<int> memory = StageFitMemory<int>();
      expect(memory.next(docId: null, fitRequest: 0), StageCamera.keep);
      memory.moved(5);
      expect(memory.handSet, isFalse);
    });
  });

  group('EditorStore fit requests', () {
    test('fit requests and cameras belong to one document', () {
      final EditorStore store = _store();
      store.newDocument(name: 'first');
      final String first = store.workspace.activeId!;
      store.canvasCameras[first] = const CanvasTransform(zoom: 2);
      store.newDocument(name: 'second');
      store.requestCanvasFit();
      expect(store.canvasFitRequest, 1);
      expect(store.canvasCameras[first]?.zoom, 2);
      store.openDocument(first);
      expect(store.canvasFitRequest, 0);
    });
  });
}
