import 'dart:convert';

import 'package:arcane_ui/workbench.dart';

import '../attention/finding.dart';
import '../l10n/hui_localizations.dart';
import '../logic/validation.dart';
import '../model/json_codec.dart';
import '../property/document_editor.dart' show PlacedIssue;
import 'json_fault.dart';
import 'json_places.dart';

/// What is known about a text in Code: whether it is JSON, how it looks when
/// it is indented anew, and which of its places have a problem.
final class CodeReading {
  /// The [issues] are those of the document, whose text is [applied].
  factory CodeReading(
    String text,
    List<PlacedIssue> issues, {
    required String applied,
  }) {
    if (text.trim().isEmpty) return CodeReading._(text, isEmpty: true);
    final int? fault = jsonFault(text);
    if (fault != null) {
      final int line = lineAt(text, fault);
      return CodeReading._(
        text,
        fault: fault,
        faultLine: line,
        problems: <WorkProblem>[
          WorkProblem(
            huiText('Not valid JSON at line {line}', <String, Object?>{
              'line': line,
            }),
            start: fault,
            end: fault + 1,
          ),
        ],
      );
    }
    final JsonPlaces? places = issues.isEmpty ? null : JsonPlaces(text);
    final JsonPlaces? before = places == null || text == applied
        ? places
        : JsonPlaces(applied);
    final Object? json = jsonDecode(text);
    return CodeReading._(
      text,
      json: json,
      formatted: huiWriteJson(json),
      problems: <WorkProblem>[
        for (final PlacedIssue placed in issues)
          if (places?.near(placed.path) case final JsonPlace place
              when before?.near(placed.path)?.textIn(applied) ==
                  place.textIn(text))
            _mark(placed.issue, place, text),
      ],
    );
  }

  const CodeReading._(
    this.text, {
    this.isEmpty = false,
    this.json,
    this.fault,
    this.faultLine,
    this.formatted,
    this.problems = const <WorkProblem>[],
  });

  /// The text that was read. More may have been typed since.
  final String text;
  final bool isEmpty;

  /// Null while it is no JSON.
  final Object? json;

  /// Where it stops being JSON.
  final int? fault, faultLine;

  /// Null while it is no JSON.
  final String? formatted;
  final List<WorkProblem> problems;

  /// Marks a plain value itself, and an object or a list at its key.
  static WorkProblem _mark(HuiIssue issue, JsonPlace place, String text) {
    final bool holds = '{['.contains(text[place.valueStart]);
    final bool hasKey = place.start < place.valueStart;
    final (int start, int end) = switch (holds) {
      true when hasKey => (place.start, _keyEnd(text, place)),
      true => (place.valueStart, place.valueStart + 1),
      false => (place.valueStart, place.end),
    };
    return WorkProblem(
      issue.message,
      start: start,
      end: end,
      tone: issue.severity.tone,
    );
  }

  static int _keyEnd(String text, JsonPlace place) =>
      place.start +
      text
          .substring(place.start, place.valueStart)
          .trimRight()
          .replaceFirst(_colon, '')
          .length;

  static final RegExp _colon = RegExp(r'\s*:$');
}
