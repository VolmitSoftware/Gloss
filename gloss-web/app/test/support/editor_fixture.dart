import 'dart:io';

import 'package:gloss_editor/state/workspace.dart';

import 'memory_host.dart';

/// The file in `test/demo/fixtures` for each kind. A flow map belongs to the
/// editor alone, so it has none.
const Map<WorkspaceDocKind, String> fixtureFiles = <WorkspaceDocKind, String>{
  WorkspaceDocKind.menu: 'menu',
  WorkspaceDocKind.containerPreview: 'container-preview',
  WorkspaceDocKind.hologram: 'hologram',
  WorkspaceDocKind.animation: 'animation',
  WorkspaceDocKind.scoreboard: 'scoreboard',
  WorkspaceDocKind.surface: 'surface',
  WorkspaceDocKind.motd: 'motd',
  WorkspaceDocKind.connections: 'connections',
  WorkspaceDocKind.channel: 'channel',
  WorkspaceDocKind.emoji: 'emoji',
  WorkspaceDocKind.bubbleStyle: 'bubble-style',
  WorkspaceDocKind.damageIndicators: 'damage-indicators',
  WorkspaceDocKind.entityOverlays: 'entity-overlays',
  WorkspaceDocKind.tablist: 'tablist',
  WorkspaceDocKind.realDrops: 'real-drops',
  WorkspaceDocKind.inventory: 'inventory',
  WorkspaceDocKind.nameplate: 'nameplate',
  WorkspaceDocKind.nametag: 'nametag',
  WorkspaceDocKind.marker: 'marker',
  WorkspaceDocKind.names: 'names',
  WorkspaceDocKind.strings: 'strings',
  WorkspaceDocKind.waypoint: 'waypoint',
  WorkspaceDocKind.glyph: 'glyph',
  WorkspaceDocKind.behavior: 'behavior',
  WorkspaceDocKind.presets: 'presets',
  WorkspaceDocKind.leaderboard: 'leaderboard',
};

String fixtureText(WorkspaceDocKind kind) => switch (fixtureFiles[kind]) {
  final String file => File('test/demo/fixtures/$file.json').readAsStringSync(),
  null => '{"nodes":[],"edges":[]}',
};

/// A host whose workspace has one document of each of [kinds], or of every
/// kind. The title of a document is the name of its kind, such as
/// `scoreboard`, and the first one is open.
Future<MemoryHost> fixtureHost({
  List<WorkspaceDocKind> kinds = WorkspaceDocKind.values,
  MemoryHost? host,
}) async {
  final MemoryHost page = host ?? MemoryHost();
  final Workspace workspace = await Workspace.open(
    repository: page.openWorkspaces(),
  );
  for (final WorkspaceDocKind kind in kinds.reversed) {
    workspace.create(title: kind.name, json: fixtureText(kind), kind: kind);
  }
  await workspace.writesSettled;
  workspace.dispose();
  return page;
}

/// The id of the document that [fixtureHost] made for [kind].
String fixtureId(Workspace workspace, WorkspaceDocKind kind) => workspace.docs
    .firstWhere((WorkspaceDoc document) => document.title == kind.name)
    .id;
