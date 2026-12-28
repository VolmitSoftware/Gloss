import 'dart:async';

import 'package:gloss_editor/services/server/transport.dart';
import 'package:test/test.dart';

void main() {
  late DateTime now;
  late int asked;
  late FailureReason reason;
  ApiResponse? hello;
  bool other = false;

  setUp(() {
    now = DateTime(2026, 12, 27, 12);
    asked = 0;
    hello = null;
    other = false;
    reason = FailureReason(now: () => now);
  });

  Future<String> ask() => reason.ask(
    hello: () async {
      asked++;
      return hello;
    },
    answersWithoutCors: () async {
      asked++;
      return other;
    },
  );

  test('should ask a stopped server once in five seconds', () async {
    for (int step = 0; step < 20; step++) {
      expect(await ask(), 'unreachable');
      now = now.add(const Duration(milliseconds: 250));
    }
    expect(asked, 2);
    expect(await ask(), 'unreachable');
    expect(asked, 4);
  });

  test('should ask once for requests that fail together', () async {
    final List<String> codes = await Future.wait(<Future<String>>[
      ask(),
      ask(),
      ask(),
    ]);
    expect(codes, everyElement('unreachable'));
    expect(asked, 2);
  });

  test('should ask again after the server answered', () async {
    await ask();
    reason.answered();
    hello = const ApiResponse(200, null);
    expect(await ask(), 'dropped');
    expect(asked, 3);
  });

  test(
    'should not keep a refusal, because its cause can be repaired',
    () async {
      other = true;
      expect(await ask(), 'origin-not-allowed');
      hello = const ApiResponse(200, null);
      expect(await ask(), 'dropped');
    },
  );
}
