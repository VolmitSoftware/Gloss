import 'package:arcane_ui/workbench.dart' show WorkTone;

import '../l10n/hui_localizations.dart';
import '../logic/validation.dart';

/// How many errors, warnings and notes something has.
final class ProblemCount {
  const ProblemCount({this.errors = 0, this.warnings = 0, this.notes = 0});

  factory ProblemCount.of(Iterable<HuiIssue> issues) {
    int errors = 0, warnings = 0, notes = 0;
    for (final HuiIssue issue in issues) {
      if (issue.severity == HuiSeverity.error) errors++;
      if (issue.severity == HuiSeverity.warning) warnings++;
      if (issue.severity == HuiSeverity.info) notes++;
    }
    return ProblemCount(errors: errors, warnings: warnings, notes: notes);
  }

  static const ProblemCount none = ProblemCount();

  final int errors;
  final int warnings;
  final int notes;

  /// Nothing to mark: notes stand only in the words and in the list.
  bool get isEmpty => errors == 0 && warnings == 0;
  bool get isNotEmpty => !isEmpty;

  /// The number that a mark shows: the errors, or the warnings when there is
  /// no error.
  int get shown => errors > 0 ? errors : warnings;

  WorkTone get tone => errors > 0
      ? WorkTone.problem
      : warnings > 0
      ? WorkTone.warning
      : WorkTone.neutral;

  ProblemCount operator +(ProblemCount other) => ProblemCount(
    errors: errors + other.errors,
    warnings: warnings + other.warnings,
    notes: notes + other.notes,
  );

  /// "2 errors, 1 warning", or "No problems".
  String get text {
    final List<String> parts = <String>[
      if (errors > 0)
        huiPlural(
          'problems.errors',
          errors,
          oneEnglish: '{count} error',
          otherEnglish: '{count} errors',
        ),
      if (warnings > 0)
        huiPlural(
          'problems.warnings',
          warnings,
          oneEnglish: '{count} warning',
          otherEnglish: '{count} warnings',
        ),
      if (notes > 0)
        huiPlural(
          'problems.notes',
          notes,
          oneEnglish: '{count} note',
          otherEnglish: '{count} notes',
        ),
    ];
    return parts.isEmpty ? huiText('No problems') : parts.join(', ');
  }

  @override
  bool operator ==(Object other) =>
      other is ProblemCount &&
      other.errors == errors &&
      other.warnings == warnings &&
      other.notes == notes;

  @override
  int get hashCode => Object.hash(errors, warnings, notes);
}
