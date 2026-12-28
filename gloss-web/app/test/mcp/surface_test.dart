import 'dart:convert';
import 'dart:io';

import 'package:gloss_editor/mcp/surface.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:mcp_link/mcp_link.dart';
import 'package:test/test.dart';

import '../../../mcp_link/tool/build.dart';

void main() {
  test('should have the version of the package', () {
    final String version = RegExp(
      r'^version: (\S+)$',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync())![1]!;
    expect(glossSurface.version, version);
  });

  test('should put exactly these tools into the program', () {
    final String program = programOf(glossSurface);
    const String start = 'const SURFACE = ';
    final int from = program.indexOf(start) + start.length;
    final Object? held = jsonDecode(
      program.substring(from, program.indexOf('\n};', from) + 2),
    );
    expect(held, jsonDecode(jsonEncode(glossSurface)));
  });

  test('should know every kind of document', () {
    expect(
      kindNames,
      unorderedEquals(<String>[
        for (final WorkspaceDocKind each in WorkspaceDocKind.values) each.name,
      ]),
    );
  });

  test('should ask for the editing only where something changes', () {
    expect(
      <String>[
        for (final McpTool tool in glossSurface.tools)
          if (tool.edits) tool.name,
      ],
      <String>['open', 'edit', 'create', 'rename', 'delete', 'undo', 'redo'],
    );
  });
}
