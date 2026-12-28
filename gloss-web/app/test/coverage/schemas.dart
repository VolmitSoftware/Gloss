import 'package:gloss_editor/state/workspace.dart';

/// The kind that a schema of the plugin belongs to.
const Map<String, WorkspaceDocKind> schemas = <String, WorkspaceDocKind>{
  'gloss.schema.json': WorkspaceDocKind.menu,
  'gloss-animations.schema.json': WorkspaceDocKind.animation,
  'gloss-behaviors.schema.json': WorkspaceDocKind.behavior,
  'gloss-bubbles.schema.json': WorkspaceDocKind.bubbleStyle,
  'gloss-channels.schema.json': WorkspaceDocKind.channel,
  'gloss-connections.schema.json': WorkspaceDocKind.connections,
  'gloss-damage-indicators.schema.json': WorkspaceDocKind.damageIndicators,
  'gloss-emoji.schema.json': WorkspaceDocKind.emoji,
  'gloss-entity-overlays.schema.json': WorkspaceDocKind.entityOverlays,
  'gloss-glyphs.schema.json': WorkspaceDocKind.glyph,
  'gloss-holograms.schema.json': WorkspaceDocKind.hologram,
  'gloss-inventories.schema.json': WorkspaceDocKind.inventory,
  'gloss-leaderboards.schema.json': WorkspaceDocKind.leaderboard,
  'gloss-markers.schema.json': WorkspaceDocKind.marker,
  'gloss-motd.schema.json': WorkspaceDocKind.motd,
  'gloss-nameplates.schema.json': WorkspaceDocKind.nameplate,
  'gloss-names.schema.json': WorkspaceDocKind.names,
  'gloss-nametags.schema.json': WorkspaceDocKind.nametag,
  'gloss-panels.schema.json': WorkspaceDocKind.panel,
  'gloss-presets.schema.json': WorkspaceDocKind.presets,
  'gloss-preview.schema.json': WorkspaceDocKind.containerPreview,
  'gloss-real-drops.schema.json': WorkspaceDocKind.realDrops,
  'gloss-scoreboards.schema.json': WorkspaceDocKind.scoreboard,
  'gloss-strings.schema.json': WorkspaceDocKind.strings,
  'gloss-surfaces.schema.json': WorkspaceDocKind.surface,
  'gloss-tablist.schema.json': WorkspaceDocKind.tablist,
  'gloss-waypoints.schema.json': WorkspaceDocKind.waypoint,
};

/// Where the file of the plugin stands in a document that has more than it.
const Map<WorkspaceDocKind, String> inside = <WorkspaceDocKind, String>{
  WorkspaceDocKind.panel: 'runtimeBoard',
};
