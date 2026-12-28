import 'package:gloss_editor/logic/motd_preview.dart';
import 'package:gloss_editor/model/model.dart';
import 'package:test/test.dart';

void main() {
  group('the mock row reports the ping an entry authors', () {
    GlossMotdEntry entry({
      List<String>? sample,
      String? online,
      String? max,
      String? version,
    }) => GlossMotdEntry(
      lines: <String>['&dA glossy server'],
      sample: sample,
      online: online,
      max: max,
      version: version,
    );

    test('an unset count falls back to the sampled figure', () {
      expect(glossMotdPlayerCount(entry()), '17/100');
      expect(glossMotdPlayerCount(null), '17/100');
      expect(glossMotdPlayerCount(entry(online: '   ')), '17/100');
    });

    test('an authored count replaces the sampled one on its own side', () {
      expect(glossMotdPlayerCount(entry(online: '42')), '42/100');
      expect(glossMotdPlayerCount(entry(max: '500')), '17/500');
      expect(glossMotdPlayerCount(entry(online: '8', max: '9')), '8/9');
    });

    test('a fractional count truncates, the way MotdService.number does', () {
      expect(glossMotdPlayerCount(entry(online: '7.9')), '7/100');
    });

    test('a count that does not render to a number keeps the sample', () {
      expect(glossMotdPlayerCount(entry(online: 'lots')), '17/100');
      expect(glossMotdPlayerCount(entry(max: '&a100')), '17/100');
    });

    test('the hover sample renders and stops at twelve lines', () {
      expect(glossMotdSampleLines(entry()), isEmpty);
      expect(glossMotdSampleLines(null), isEmpty);
      expect(
        glossMotdSampleLines(entry(sample: <String>['&7Now playing', '&fSky'])),
        <String>['&7Now playing', '&fSky'],
      );
      expect(
        glossMotdSampleLines(
          entry(
            sample: <String>[
              for (int index = 0; index < 20; index++) 'line $index',
            ],
          ),
        ),
        hasLength(glossMotdMaxSampleLines),
      );
    });
  });
}
