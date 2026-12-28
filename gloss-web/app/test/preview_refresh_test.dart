import 'package:gloss_editor/logic/preview_doc_validation.dart';
import 'package:gloss_editor/logic/validation.dart' show HuiIssue;
import 'package:gloss_editor/model/preview_doc.dart';
import 'package:test/test.dart';

const Map<String, Object?> _chest = <String, Object?>{
  'blocks': <String>['CHEST'],
};

void main() {
  test('preview cadence edits preserve the other document fields', () {
    final HuiPreviewDoc source = HuiPreviewDoc.fromJson(<String, Object?>{
      'match': _chest,
      'elements': <Object?>[],
      'contentRefreshTicks': 6,
      'accessCheckTicks': 7,
      'custom': <String, Object?>{'retained': true},
    });
    final HuiPreviewDoc edited = source.copy()..contentRefreshTicks = 12;
    expect(edited.toJson()['contentRefreshTicks'], 12);
    expect(edited.toJson()['accessCheckTicks'], 7);
    expect(edited.toJson()['custom'], <String, Object?>{'retained': true});
    expect(source.contentRefreshTicks, 6);
    expect(validatePreviewDoc(edited), isEmpty);
  });

  test('preview cadence defaults remain omitted and bounds are validated', () {
    final HuiPreviewDoc source = HuiPreviewDoc.fromJson(<String, Object?>{
      'match': _chest,
    });
    expect(source.toJson().containsKey('contentRefreshTicks'), isFalse);
    expect(source.toJson().containsKey('accessCheckTicks'), isFalse);
    expect(validatePreviewDoc(source), isEmpty);
    source.contentRefreshTicks = 0;
    source.accessCheckTicks = 1201;
    source.scale = 5;
    source.viewDistance = 0;
    expect(validatePreviewDoc(source).map((HuiIssue issue) => issue.path), <String>[
      r'$.scale',
      r'$.viewDistance',
      r'$.contentRefreshTicks',
      r'$.accessCheckTicks',
    ]);
    for (final Object invalid in <Object>[1.5, '4', true, <Object>[]]) {
      expect(
        () => HuiPreviewDoc.fromJson(<String, Object?>{
          'contentRefreshTicks': invalid,
        }),
        throwsFormatException,
      );
    }
  });
}
