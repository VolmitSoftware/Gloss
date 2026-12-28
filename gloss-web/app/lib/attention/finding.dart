import 'package:arcane_ui/workbench.dart' show WorkTone;

import '../logic/validation.dart';

/// How a severity looks wherever a finding is drawn.
extension SeverityTone on HuiSeverity {
  WorkTone get tone => switch (this) {
    HuiSeverity.error => WorkTone.problem,
    HuiSeverity.warning => WorkTone.warning,
    HuiSeverity.info => WorkTone.neutral,
  };
}

/// Which of the three lines of a property says a finding.
extension FindingLine on HuiIssue? {
  String? get asProblem => _at(HuiSeverity.error);
  String? get asWarning => _at(HuiSeverity.warning);
  String? get asNote => _at(HuiSeverity.info);

  String? _at(HuiSeverity severity) {
    final HuiIssue? issue = this;
    return issue?.severity == severity ? issue!.message : null;
  }
}
