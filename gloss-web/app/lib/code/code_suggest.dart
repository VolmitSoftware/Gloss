import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../logic/json_schema.dart';
import 'code_completion.dart';
import 'json_caret.dart';

/// What Code offers at a caret.
final class CodeOffer {
  CodeOffer._(this._now, this._slot, this._found);

  /// Without being [asked] it stays away where it would only be in the way:
  /// before a word has begun, after one is finished, and where every value
  /// is allowed.
  factory CodeOffer.at(
    GlossJsonObject model,
    CaretText now, {
    bool asked = false,
  }) {
    if (now.hasSelection) return none;
    final JsonCaretContext slot = jsonCaretContext(now.text, now.caret);
    final List<HuiCompletion> found = huiCodeCompletions(
      root: model,
      caret: slot,
    );
    if (found.isEmpty || !asked && !_helps(now, slot, found)) return none;
    return CodeOffer._(now, slot, found);
  }

  static final CodeOffer none = CodeOffer._(
    null,
    null,
    const <HuiCompletion>[],
  );

  final CaretText? _now;
  final JsonCaretContext? _slot;
  final List<HuiCompletion> _found;

  static bool _helps(
    CaretText now,
    JsonCaretContext slot,
    List<HuiCompletion> found,
  ) {
    if (slot.prefix.isEmpty && !slot.quoted) return false;
    final String word = now.text.substring(slot.replaceStart, slot.replaceEnd);
    final bool ended =
        slot.quoted &&
        now.caret == slot.replaceEnd &&
        word.length > 1 &&
        word.endsWith('"');
    if (ended || found.length == 1 && found.single.insert == word) return false;
    return found.any((HuiCompletion item) => !item.isDefault) ||
        found.first.kind == HuiCompletionKind.key;
  }

  bool get isOpen => _found.isNotEmpty;

  /// The word that it is for, with the place of it.
  String get word => switch (_slot) {
    final JsonCaretContext slot => '${slot.replaceStart} ${slot.prefix}',
    null => '',
  };

  /// Whether nothing is offered, or it is offered at the place of [now].
  bool isFor(CaretText now) => _now == null || _now == now;

  late final List<WorkMatch<HuiCompletion>> matches =
      <WorkMatch<HuiCompletion>>[
        for (final HuiCompletion item in _found)
          WorkMatch<HuiCompletion>(
            item,
            item.label.isEmpty ? '""' : item.label,
            note: item.description.isEmpty || item.description == item.label
                ? null
                : item.description,
            detail: item.detail,
            // A key goes on with its values.
            keepsOpen: true,
          ),
      ];

  /// The text with [item] put in. A setting before another one ends with the
  /// comma that it needs then.
  CaretText taken(HuiCompletion item) {
    final CaretText now = _now!;
    final JsonCaretContext slot = _slot!;
    final HuiCompletionEdit edit = huiApplyCompletion(now.text, slot, item);
    final int end = edit.text.length - (now.text.length - slot.replaceEnd);
    final bool goesOn =
        slot.needsColon && edit.text.substring(end).trimLeft().startsWith('"');
    return CaretText(
      goesOn ? edit.text.replaceRange(end, end, ',') : edit.text,
      caret: edit.caret,
    );
  }
}
