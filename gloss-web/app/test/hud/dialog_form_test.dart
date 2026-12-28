import 'package:gloss_editor/logic/dialog_form.dart';
import 'package:test/test.dart';

DialogForm _form(Map<String, Object?> action) => DialogForm.of(action);

DialogNumber _number(Map<String, Object?> range) =>
    _form(<String, Object?>{
          'inputs': <Object?>[
            <String, Object?>{'key': 'n', 'type': 'number_range', ...range},
          ],
        }).inputs.single
        as DialogNumber;

void main() {
  test('what is not written is what the plugin takes', () {
    final DialogForm form = _form(<String, Object?>{'type': 'dialog'});
    expect(form.kind, DialogKind.notice);
    expect(form.escape, isTrue);
    expect(form.columns, 2);
    expect(form.timeoutTicks, 1200);
    expect(form.buttons.single.label, 'OK');
    expect(form.buttons.single.width, 150);
  });

  test('Escape stands for the button that says no', () {
    Map<String, Object?> button(String label) => <String, Object?>{
      'label': label,
    };
    final List<Object?> two = <Object?>[button('Yes'), button('No')];
    expect(_form(<String, Object?>{}).cancel?.label, 'OK');
    expect(
      _form(<String, Object?>{'kind': 'confirmation', 'buttons': two})
          .cancel
          ?.label,
      'No',
    );
    expect(
      _form(<String, Object?>{'kind': 'multi_action', 'buttons': two}).cancel,
      isNull,
    );
    expect(
      _form(<String, Object?>{
        'kind': 'multi_action',
        'buttons': two,
        'exitButton': button('Leave'),
      }).cancel?.label,
      'Leave',
    );
  });

  test('a text is as high as its lines, up to 512', () {
    DialogTyped text(Map<String, Object?> more) =>
        _form(<String, Object?>{
              'inputs': <Object?>[
                <String, Object?>{'key': 'reason', ...more},
              ],
            }).inputs.single
            as DialogTyped;
    expect(text(<String, Object?>{}).height, isNull);
    expect(text(<String, Object?>{'maxLines': 3}).height, 35);
    expect(text(<String, Object?>{'maxLines': 100}).height, 512);
    expect(text(<String, Object?>{'height': 60}).height, 60);
    expect(text(<String, Object?>{}).label, 'reason');
    expect(text(<String, Object?>{'maxLines': 2}).fits('a\nb\nc'), isFalse);
    expect(text(<String, Object?>{'maxLength': 3}).fits('abcd'), isFalse);
    expect(text(<String, Object?>{}).fits('a\nb'), isFalse);
  });

  group('a range', () {
    test('starts in its middle, or at its initial number', () {
      expect(_number(<String, Object?>{'start': 0, 'end': 10}).first, .5);
      expect(
        _number(<String, Object?>{'start': 0, 'end': 10, 'initial': 2}).first,
        closeTo(.2, 1e-6),
      );
    });

    test('goes in steps from where it starts', () {
      final DialogNumber number = _number(<String, Object?>{
        'start': 1,
        'end': 10,
        'initial': 2,
        'step': 3,
      });
      expect(number.at(0), 2);
      expect(number.at(.45), 5);
      expect(number.at(1), 8);
    });

    test('says whole numbers without a point', () {
      final DialogNumber number = _number(<String, Object?>{
        'start': 0,
        'end': 1,
        'step': .1,
        'initial': 0,
      });
      expect(number.textAt(0), '0');
      expect(number.textAt(.31), '0.3');
      expect(number.textAt(1), '1');
    });

    test('puts its name and number into the format', () {
      String said(String? format) => _number(<String, Object?>{
        'start': 0,
        'end': 64,
        'label': 'Amount',
        'labelFormat': ?format,
      }).labelAt(.5);
      expect(said(null), 'Amount: 32');
      expect(said(r'%2$s x %1$s'), '32 x Amount');
      expect(said('%s = %s%%'), 'Amount = 32%');
    });
  });
}
