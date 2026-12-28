import 'package:gloss_editor/kinds/menu/easing_curve.dart';
import 'package:test/test.dart';

void main() {
  late int now;
  late void Function()? onFrame;
  late CurveRun run;

  setUp(() {
    now = 1000;
    onFrame = null;
    run = CurveRun(clock: () => now)
      ..frames = (void Function() frame) {
        onFrame = frame;
        return () => onFrame = null;
      };
  });

  void at(int ms) {
    now = 1000 + ms;
    onFrame?.call();
  }

  test('goes from tick to tick and stops at the end', () {
    run.start(4);
    expect(run.tick, 0);
    at(300);
    expect(run.tick, 1);
    at(410);
    expect(run.tick, 3);
    at(460);
    expect(run.tick, 4);
    expect(run.runs, isTrue);
    at(1200);
    expect(run.runs, isFalse);
    expect(run.tick, 4);
  });

  test('runs again and again while somebody points at it', () {
    run.point(4);
    at(1200);
    expect(run.runs, isTrue);
    expect(run.tick, 0);
    run.leave();
    at(2500);
    expect(run.runs, isFalse);
  });

  test('stands at the end where the page draws nothing', () {
    run
      ..frames = null
      ..start(4);
    expect(run.tick, 4);
    expect(run.runs, isFalse);
  });

  test('lets the frames go when it is closed', () {
    run
      ..start(4)
      ..dispose();
    expect(onFrame, isNull);
  });
}
