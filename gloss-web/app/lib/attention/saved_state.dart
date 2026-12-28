import 'package:arcane_ui/workbench.dart' show WorkTone;

import '../l10n/hui_localizations.dart';

enum SavedKind { saved, saving, notSaved, readOnly, notApplied }

/// What the footer says about the work in this browser.
final class SavedState {
  const SavedState(this.kind, {this.at});

  /// [failed] wins over everything: until it is solved nothing is kept.
  factory SavedState.of({
    required bool failed,
    required bool readOnly,
    required bool saving,
    bool notApplied = false,
    DateTime? savedAt,
  }) => SavedState(
    failed
        ? SavedKind.notSaved
        : readOnly
        ? SavedKind.readOnly
        : notApplied
        ? SavedKind.notApplied
        : saving
        ? SavedKind.saving
        : SavedKind.saved,
    at: savedAt,
  );

  final SavedKind kind;
  final DateTime? at;

  String get text => switch (kind) {
    SavedKind.saved =>
      at == null
          ? huiText('Saved')
          : huiText('Saved {time}', <String, Object?>{'time': clockTime(at!)}),
    SavedKind.saving => huiText('Saving'),
    SavedKind.notSaved => huiText('Not saved'),
    SavedKind.readOnly => huiText('Read only'),
    SavedKind.notApplied => huiText('Text not applied'),
  };

  WorkTone get tone => switch (kind) {
    SavedKind.notSaved => WorkTone.problem,
    SavedKind.notApplied => WorkTone.accent,
    _ => WorkTone.neutral,
  };

  @override
  bool operator ==(Object other) =>
      other is SavedState && other.kind == kind && other.text == text;

  @override
  int get hashCode => Object.hash(kind, at?.hour, at?.minute);
}

/// Hours and minutes on the clock of the person.
String clockTime(DateTime time) =>
    '${'${time.hour}'.padLeft(2, '0')}:${'${time.minute}'.padLeft(2, '0')}';
