import 'package:gloss_editor/state/notifier.dart';
import 'package:test/test.dart';

void main() {
  test('should tell listeners in the order they came', () {
    final ChangeNotifier source = ChangeNotifier();
    final List<String> told = <String>[];
    source
      ..addListener(() => told.add('first'))
      ..addListener(() => told.add('second'))
      ..notifyListeners();
    expect(told, <String>['first', 'second']);
  });

  test('should not tell a listener that left during the round', () {
    final ChangeNotifier source = ChangeNotifier();
    int told = 0;
    void second() => told++;
    source
      ..addListener(() => source.removeListener(second))
      ..addListener(second)
      ..notifyListeners();
    expect(told, 0);
  });

  test('should let a new listener wait for the next round', () {
    final ChangeNotifier source = ChangeNotifier();
    int told = 0;
    void late() => told++;
    void first() {
      source.removeListener(first);
      source.addListener(late);
    }

    source
      ..addListener(first)
      ..notifyListeners();
    expect(told, 0);
    source.notifyListeners();
    expect(told, 1);
  });

  test('should take a listener away once for each time it was added', () {
    final ChangeNotifier source = ChangeNotifier();
    int told = 0;
    void listener() => told++;
    source
      ..addListener(listener)
      ..addListener(listener)
      ..removeListener(listener)
      ..notifyListeners();
    expect(told, 1);
    source
      ..removeListener(listener)
      ..notifyListeners();
    expect(told, 1);
  });

  test('should refuse to tell anything after dispose', () {
    final ChangeNotifier source = ChangeNotifier()..addListener(() {});
    source.dispose();
    expect(source.notifyListeners, throwsA(isA<AssertionError>()));
  });
}
