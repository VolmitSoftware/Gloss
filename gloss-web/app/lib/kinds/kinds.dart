import '../property/specs.dart';
import '../state/workspace.dart' show WorkspaceDocKind;
import 'animation/animation_spec.dart';
import 'behavior/behavior_spec.dart';
import 'bubble_style/bubble_style_spec.dart';
import 'channel/channel_spec.dart';
import 'connections/connections_spec.dart';
import 'container_preview/container_preview_spec.dart';
import 'damage_indicators/damage_indicators_spec.dart';
import 'emoji/emoji_spec.dart';
import 'entity_overlays/entity_overlays_spec.dart';
import 'flow_map/flow_map_spec.dart';
import 'glyph/glyph_spec.dart';
import 'hologram/hologram_spec.dart';
import 'inventory/inventory_spec.dart';
import 'leaderboard/leaderboard_spec.dart';
import 'marker/marker_spec.dart';
import 'menu/menu_spec.dart';
import 'motd/motd_spec.dart';
import 'nameplate/nameplate_spec.dart';
import 'names/names_spec.dart';
import 'nametag/nametag_spec.dart';
import 'presets/presets_spec.dart';
import 'real_drops/real_drops_spec.dart';
import 'scoreboard/scoreboard_spec.dart';
import 'strings/strings_spec.dart';
import 'surface/surface_spec.dart';
import 'tablist/tablist_spec.dart';
import 'waypoint/waypoint_spec.dart';

/// The description of every kind of document.
KindSpec specOf(WorkspaceDocKind kind) => switch (kind) {
  WorkspaceDocKind.menu => const MenuSpec(),
  WorkspaceDocKind.containerPreview => const ContainerPreviewSpec(),
  WorkspaceDocKind.panel => const FlowMapSpec(),
  WorkspaceDocKind.hologram => const HologramSpec(),
  WorkspaceDocKind.animation => const AnimationSpec(),
  WorkspaceDocKind.scoreboard => const ScoreboardSpec(),
  WorkspaceDocKind.surface => const SurfaceSpec(),
  WorkspaceDocKind.motd => const MotdSpec(),
  WorkspaceDocKind.connections => const ConnectionsSpec(),
  WorkspaceDocKind.channel => const ChannelSpec(),
  WorkspaceDocKind.emoji => const EmojiSpec(),
  WorkspaceDocKind.bubbleStyle => const BubbleStyleSpec(),
  WorkspaceDocKind.damageIndicators => const DamageIndicatorsSpec(),
  WorkspaceDocKind.entityOverlays => const EntityOverlaysSpec(),
  WorkspaceDocKind.tablist => const TablistSpec(),
  WorkspaceDocKind.realDrops => const RealDropsSpec(),
  WorkspaceDocKind.inventory => const InventorySpec(),
  WorkspaceDocKind.nameplate => const NameplateSpec(),
  WorkspaceDocKind.nametag => const NametagSpec(),
  WorkspaceDocKind.marker => const MarkerSpec(),
  WorkspaceDocKind.names => const NamesSpec(),
  WorkspaceDocKind.strings => const StringsSpec(),
  WorkspaceDocKind.waypoint => const WaypointSpec(),
  WorkspaceDocKind.glyph => const GlyphSpec(),
  WorkspaceDocKind.behavior => const BehaviorSpec(),
  WorkspaceDocKind.presets => const PresetsSpec(),
  WorkspaceDocKind.leaderboard => const LeaderboardSpec(),
};
