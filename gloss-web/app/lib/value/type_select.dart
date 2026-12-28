import 'package:arcane_ui/arcane_ui.dart';

import '../l10n/hui_localizations.dart';
import '../l10n/words.dart';

/// A menu for what kind of thing a value is, such as the type of an action.
class TypeSelect<T extends Object> extends StatelessWidget {
  const TypeSelect({
    required this.id,
    required this.label,
    required this.value,
    required this.options,
    required this.onChosen,
    this.unknown,
    this.locked = false,
    super.key,
  });

  final String id, label;

  /// Null while the file has one that is not in [options].
  final T? value;

  /// What the file has then.
  final String? unknown;
  final List<(T, Words)> options;
  final ValueChanged<T> onChosen;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final int now = options.indexWhere(((T, Words) one) => one.$1 == value);
    return ArcaneSelect(
      id: id,
      ariaLabel: label,
      disabled: locked,
      value: now >= 0 ? '$now' : (unknown == null ? null : 'unknown'),
      options: <ArcaneSelectOption>[
        for (final (int index, (T, Words) one) in options.indexed)
          ArcaneSelectOption(label: one.$2.text, value: '$index'),
        if (now < 0 && unknown != null)
          ArcaneSelectOption(
            label: huiText('{current} (unknown)', <String, Object?>{
              'current': unknown,
            }),
            value: 'unknown',
          ),
      ],
      onChanged: (String index) {
        final int? at = int.tryParse(index);
        if (at != null && at != now) onChosen(options[at].$1);
      },
    );
  }
}
