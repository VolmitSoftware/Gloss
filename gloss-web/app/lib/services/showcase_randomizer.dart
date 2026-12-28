/// "Randomize" for every runtime document kind.
///
/// Each builder writes a complete, valid, teaching document rather than
/// jittering the numbers already in the file: pressing the button twice gives
/// two different servers, not the same server nudged. The words, colours and
/// sample stacks come from `config/showcase_flavor.dart`; the motion comes
/// from `showcase_effects.dart`.
///
/// Everything a builder emits has to survive its kind's validation;
/// `showcase_randomizer_test` replays several hundred seeds across them.
library;

import 'dart:math' as math;

import '../config/gloss_templates.dart';
import '../config/defaults.dart';
import '../config/showcase_flavor.dart';
import '../doctype/doctype.dart';
import '../logic/canvas_scene.dart'
    show
        CanvasItem,
        CanvasScene,
        McTextCache,
        buildCanvasScene,
        spriteExtentFor,
        huiIsBlockLikeMaterial;
import '../logic/hui_geometry.dart' show HuiRect;
import '../logic/real_drop_labels.dart';
import '../logic/real_drop_model.dart';
import '../model/model.dart';
import '../model/runtime_panel_definition.dart';
import '../state/editor_store.dart';
import '../state/workspace.dart' show WorkspaceDoc;
import '../state/workspace_panel.dart';
import 'catalogs.dart';
import 'showcase_effects.dart';
import 'showcase_features.dart';

part 'showcase/menus.dart';
part 'showcase/furnace.dart';
part 'showcase/storage.dart';
part 'showcase/stations.dart';
part 'showcase/screens.dart';
part 'showcase/tablist.dart';
part 'showcase/drops.dart';
part 'showcase/indicators.dart';
part 'showcase/drop_animation.dart';
part 'showcase/actions_and_icons.dart';

bool canRandomizeShowcase(
  DocumentTypeAdapter type, {
  bool linkedPanel = false,
}) => type is PanelDocumentType ? linkedPanel : type.hasRuntimePreview;

bool randomizeShowcaseDocument(
  EditorStore store,
  String documentId, {
  math.Random? random,
}) {
  if (store.workspace.byId(documentId) == null) return false;
  if (!store.openDocument(documentId)) return false;
  if (!canRandomizeShowcase(
    store.docType,
    linkedPanel: store.activePanel?.data.runtimeBoard != null,
  )) {
    return false;
  }
  final math.Random source = random ?? math.Random();
  switch (store.docType) {
    case MenuDocumentType():
      store.replaceMenu(
        'randomize menu',
        buildRandomMenuShowcase(store, source),
      );
    case ContainerPreviewDocumentType():
      store.replacePreviewDoc(
        'randomize container preview',
        buildRandomPreviewShowcase(source),
      );
    case HologramDocumentType():
      store.replaceGlossDoc(
        'randomize hologram',
        buildRandomHologramShowcase(store.hologramDoc!, source),
      );
    case AnimationDocumentType():
      store.replaceGlossDoc(
        'randomize animation',
        buildRandomAnimationShowcase(store.animationDoc!, source),
      );
    case ScoreboardDocumentType():
      store.replaceGlossDoc(
        'randomize scoreboard',
        buildRandomScoreboardShowcase(store.scoreboardDoc!, source),
      );
    case MotdDocumentType():
      store.replaceGlossDoc(
        'randomize MOTD',
        buildRandomMotdShowcase(store.motdDoc!, source),
      );
    case ChannelDocumentType():
      final GlossChannelDoc doc = GlossChannelDoc.fromJson(
        store.glossDoc!.toJson(),
      );
      final List<String> colors = <String>[
        'yellow',
        'green',
        'aqua',
        'light_purple',
        'gold',
      ];
      final String color = colors[source.nextInt(colors.length)];
      doc.mentions.enabled = true;
      doc.mentions.render = '<$color><bold>@{{ mention.name }}</bold></$color>';
      doc.mentions.messageFormat =
          '<$color>[Mention] {{ sender.name }}: {{ message }}</$color>';
      doc.mentions.sound = <String>[
        'minecraft:block.note_block.bell',
        'minecraft:entity.experience_orb.pickup',
        'minecraft:block.note_block.chime',
      ][source.nextInt(3)];
      store.replaceGlossDoc('randomize chat channel', doc);
    case ConnectionsDocumentType():
      store.replaceGlossDoc(
        'randomize connection messages',
        buildRandomConnectionsShowcase(store.connectionsDoc!, source),
      );
    case SurfaceDocumentType():
      store.replaceGlossDoc(
        'randomize surface',
        buildRandomSurfaceShowcase(store.surfaceDoc!, source),
      );
    case EmojiDocumentType():
      store.replaceGlossDoc(
        'randomize emoji',
        buildRandomEmojiShowcase(store.emojiDoc!, source),
      );
    case BubbleStyleDocumentType():
      store.replaceGlossDoc(
        'randomize bubble style',
        buildRandomBubbleShowcase(store.bubbleStyleDoc!, source),
      );
    case TablistDocumentType():
      store.replaceGlossDoc(
        'randomize tablist',
        buildRandomTablistShowcase(store.tablistDoc!, source),
      );
    case RealDropDocumentType():
      store.replaceGlossDoc(
        'randomize real drops',
        buildRandomRealDropShowcase(store.realDropSettingsDoc!, source),
      );
    case DamageIndicatorsDocumentType():
      store.replaceGlossDoc(
        'randomize damage indicators',
        buildRandomDamageIndicatorsShowcase(store.damageIndicatorsDoc!, source),
      );
    case EntityOverlaysDocumentType():
      store.replaceGlossDoc(
        'randomize entity overlays',
        buildRandomEntityOverlayShowcase(store.entityOverlaysDoc!, source),
      );
    case InventoryDocumentType():
      store.replaceGlossDoc(
        'randomize inventory',
        buildRandomInventoryShowcase(store.inventoryDoc!, source),
      );
    case NameplateDocumentType():
      store.replaceGlossDoc(
        'randomize nameplate',
        buildRandomNameplateShowcase(store.nameplateDoc!, source),
      );
    case NametagDocumentType():
      store.replaceGlossDoc(
        'randomize nametag',
        buildRandomNametagShowcase(store.nametagDoc!, source),
      );
    case MarkerDocumentType():
      store.replaceGlossDoc(
        'randomize marker',
        buildRandomMarkerShowcase(store.markerDoc!, source),
      );
    case PanelDocumentType():
      final WorkspacePanelData? panel = store.activePanel?.data;
      final Map<String, dynamic>? board = panel?.runtimeBoard;
      if (panel == null || board == null) return false;
      return store.updatePanel(
        panel.copyWith(
          runtimeBoard: buildRandomRuntimePanelShowcase(
            RuntimePanelDefinition.fromJson(board),
            source,
          ).toJson(),
        ),
        coalesce: false,
      );
  }
  store.requestCanvasFit();
  return true;
}

bool randomizeMenuComponent(
  EditorStore store,
  String componentId, {
  math.Random? random,
}) {
  if (!store.isMenuDoc) return false;
  final HuiComponent? component = store.lookComponents
      .where((HuiComponent component) => component.id == componentId)
      .firstOrNull;
  if (component == null) return false;
  final math.Random source = random ?? math.Random();
  store.editComponent(componentId, 'randomize component', (HuiComponent item) {
    item.data = switch (item.data) {
      HuiRuntimeComponentData() => item.data,
      HuiButtonData() => _randomButtonData(
        store,
        source,
        componentOffset: item.offset,
      ),
      HuiDecorationData() => HuiDecorationData(_randomIcon(store, source)),
      HuiToggleData() => _randomToggleData(store, source),
    };
  });
  return true;
}

bool randomizePreviewElement(
  EditorStore store,
  int index, {
  math.Random? random,
}) {
  final HuiPreviewDoc? document = store.previewDoc;
  if (document == null || index < 0 || index >= document.elements.length) {
    return false;
  }
  final math.Random source = random ?? math.Random.secure();
  final String type = document.elements[index].type;
  final HuiPreviewElement replacement = _randomPreviewElement(type, source);
  store.mutatePreview('randomize $type', (HuiPreviewDoc edited) {
    if (index < edited.elements.length && edited.elements[index].type == type) {
      edited.elements[index] = replacement;
    }
  });
  return true;
}

HuiPreviewElement _randomPreviewElement(String type, math.Random random) {
  final int red = 72 + random.nextInt(160);
  final int green = 72 + random.nextInt(160);
  final int blue = 72 + random.nextInt(160);
  final String pulse = '(sin(time / ${3 + random.nextInt(7)}) + 1) / 2';
  final String color =
      'argb(220, round(lerp(32, $red, $pulse)), '
      'round(lerp(32, $green, $pulse)), '
      'round(lerp(32, $blue, $pulse)))';
  final String visible = random.nextBool()
      ? 'true'
      : 'mod(floor(time / ${8 + random.nextInt(9)}), 2) == 0';
  return switch (type) {
    'panel' => HuiPreviewElement(
      'panel',
      x: random.nextInt(25) - 12,
      y: random.nextInt(25) - 12,
      z: 1 + random.nextInt(3),
      width: 72 + random.nextInt(65),
      height: 48 + random.nextInt(57),
      color: color,
      visible: visible,
    ),
    'slot' => HuiPreviewElement(
      'slot',
      x: 'slot * ${20 + random.nextInt(9)} - ${20 + random.nextInt(13)}',
      y: random.nextInt(17) - 8,
      z: 5 + random.nextInt(3),
      size: 16 + random.nextInt(7),
      wellColor: color,
      index: 'slot',
      visible: visible,
      repeat: HuiPreviewRepeat(count: 2 + random.nextInt(3), varName: 'slot'),
    ),
    'label' => HuiPreviewElement(
      'label',
      x: random.nextInt(17) - 8,
      y: random.nextInt(41) - 20,
      z: 7 + random.nextInt(3),
      background: color,
      text: showcaseAlignmentExpression(
        random,
        "select(['&fLIVE', '&aREADY', '&bSYNC'], "
        'mod(floor(time / ${6 + random.nextInt(7)}), 3))',
        10 + random.nextInt(9),
      ),
      visible: visible,
    ),
    _ => HuiPreviewElement(
      'cell',
      x: 'cell * ${12 + random.nextInt(9)} - ${12 + random.nextInt(13)}',
      y: random.nextInt(17) - 8,
      z: 3 + random.nextInt(3),
      size: '6 + round(4 * $pulse)',
      color: color,
      visible: visible,
      repeat: HuiPreviewRepeat(count: 2 + random.nextInt(4), varName: 'cell'),
    ),
  };
}

enum MenuShowcaseArchetype { networkHub, wayfinder, playerTools, menuNavigator }

GlossHologramDoc buildRandomHologramShowcase(
  GlossHologramDoc current,
  math.Random random,
) {
  final ShowcaseMood mood = showcasePick(random, showcaseMoods);
  final String server = showcasePick(random, showcaseServerNames);
  final ShowcaseEffect color = showcaseColorEffect(random, mood);
  final List<String> lines = <String>[
    '${color.text}&l$server',
    '&7Hello, &f{{ player.name }}&7!',
    "&7Health {{ player.health < 7 ? '&c' : '&a' }}"
        "{{ bar(player.health, 20, 10, '■', '□') }}",
    '&7TPS &a{{ fixed(server.tps, 1) }} &8• &7'
        '${showcasePick(random, showcaseEvents)}',
    '${mood.legacy}${showcasePick(random, mood.glyphs)} '
        '&7${showcasePick(random, showcaseHologramNotes)}',
    showcaseEasterEgg(random),
  ];
  switch (random.nextInt(4)) {
    case 0:
      lines.insert(
        2,
        '${showcaseScanline(random, mood).text} &f'
        '${showcasePick(random, showcaseHeadlines)}',
      );
    case 1:
      lines.insert(
        2,
        '&f${showcaseTypewriter(random, showcasePick(random, showcaseHeadlines)).text}',
      );
    case 2:
      lines.insert(
        2,
        showcaseWave(random, showcasePick(random, showcaseAnimationWords)).text,
      );
    case 3:
      lines.insert(
        2,
        '${mood.legacy}${showcaseAlignment(random, showcasePick(random, showcaseHeadlines)).text}',
      );
  }
  lines[0] = showcaseRichText(random, mood, lines[0]);
  final HuiIconStyle style = showcaseDisplayStyle(random, mood);
  final double yaw =
      style.billboard == 'fixed' || style.billboard == 'horizontal'
      ? _round2(-180 + random.nextDouble() * 360)
      : 0;
  final double pitch =
      style.billboard == 'fixed' || style.billboard == 'vertical'
      ? _round2(-45 + random.nextDouble() * 90)
      : 0;
  return GlossHologramDoc(
    schemaVersion: current.schemaVersion,
    revision: current.revision,
    anchor: GlossHologramAnchor(
      world: showcasePick(random, showcaseWorlds),
      positionRaw: <num>[
        random.nextInt(401) - 200,
        64 + random.nextInt(48),
        random.nextInt(401) - 200,
      ],
    ),
    lines: lines,
    style: style,
    box: showcaseBox(random, mood),
    yaw: yaw,
    pitch: pitch,
    particleLayers: showcaseParticleLayers(
      random,
      mood,
      scopes: <String>['projection', 'text', 'line', 'span', 'local'],
      lineCount: lines.length,
    ),
  )..extras['show'] = showcaseShow(random, viewerAware: true);
}

GlossAnimationDoc buildRandomAnimationShowcase(
  GlossAnimationDoc current,
  math.Random random,
) {
  final ShowcaseMood mood = showcasePick(random, showcaseMoods);
  final String word = showcasePick(random, showcaseAnimationWords);
  final ({String mode, int intervalMs, List<String> frames}) built =
      showcaseAnimationFrames(random, mood, word);
  return GlossAnimationDoc(
    schemaVersion: current.schemaVersion,
    revision: current.revision,
    mode: built.mode,
    frameIntervalMs: built.intervalMs,
    frames: built.frames,
  )..extras['show'] = showcaseShow(random, viewerAware: true);
}

double _argb(String color) {
  final String digits = color.startsWith('#') ? color.substring(1) : color;
  return (0xFF000000 | int.parse(digits, radix: 16)).toDouble();
}

double _band(math.Random random, (double, double) range, int decimals) {
  final double value = range.$1 + random.nextDouble() * (range.$2 - range.$1);
  if (decimals == 0) return value.roundToDouble();
  final double factor = math.pow(10, decimals).toDouble();
  return (value * factor).roundToDouble() / factor;
}

double _round2(double value) => (value * 100).roundToDouble() / 100;

/// Legacy format codes a decoration can carry on top of its colour.
const List<String> _formatCodes = <String>['&l', '&o', '&n', '&l&o', ''];

String showcaseEasterEgg(math.Random random) =>
    showcasePick(random, showcaseEasterEggs);

String showcaseBoardEasterEgg(math.Random random) =>
    showcasePick(random, showcaseBoardEasterEggs);

double _round(double value) => (value * 100).roundToDouble() / 100;

GlossInventoryDoc buildRandomInventoryShowcase(
  GlossInventoryDoc current,
  math.Random random,
) {
  final GlossInventoryDoc doc = cloneGlossInventoryDoc(
    buildShowcaseGlossInventory(),
  );
  doc.revision = current.revision;
  doc.title = '&8${showcasePick(random, showcaseServerNames)}';
  return doc;
}

GlossNameplateDoc buildRandomNameplateShowcase(
  GlossNameplateDoc current,
  math.Random random,
) {
  final GlossNameplateDoc doc = cloneGlossNameplateDoc(
    buildDefaultGlossNameplate(),
  );
  doc.revision = current.revision;
  final String color = showcasePick(random, <String>[
    '&a',
    '&b',
    '&6',
    '&d',
    '&e',
  ]);
  doc.presentation.lines = <GlossNameplateLine>[
    GlossNameplateLine(
      text: '$color${showcasePick(random, showcaseServerNames)}',
    ),
    GlossNameplateLine(text: '&f{{ subject.name }}'),
    GlossNameplateLine(
      text: "{{ bar(subject.health, subject.maxHealth, 10, '&c|', '&8|') }}",
      show: 'subject.health < subject.maxHealth',
    ),
  ];
  doc.presentation.offset = 0.2 + random.nextInt(6) * 0.1;
  doc.variants = <GlossNameplateVariant>[
    GlossNameplateVariant(
      id: 'staff',
      priority: 10,
      presentation: doc.presentation.copy()
        ..lines = <GlossNameplateLine>[
          GlossNameplateLine(text: '&c[Staff] &f{{ subject.name }}'),
          GlossNameplateLine(
            text: '&7${showcasePick(random, showcaseStatusWords)}',
          ),
        ],
    )..permission = 'gloss.nameplate.staff',
  ];
  return doc;
}

GlossNametagDoc buildRandomNametagShowcase(
  GlossNametagDoc current,
  math.Random random,
) {
  final GlossNametagDoc doc = cloneGlossNametagDoc(buildDefaultGlossNametag());
  doc.revision = current.revision;
  doc.presentation.color = showcasePick(random, <String>[
    'aqua',
    'gold',
    'green',
    'light_purple',
    'yellow',
  ]);
  doc.presentation.prefix =
      '${showcasePick(random, <String>['&a', '&b', '&6', '&d'])}[${showcasePick(random, showcaseStatusWords)}] ';
  doc.presentation.suffix = random.nextBool() ? ' &7| Builder' : '';
  doc.variants.first.presentation.prefix =
      '&c[${showcasePick(random, <String>['Staff', 'Guide', 'Mod'])}] ';
  return doc;
}

GlossMarkerDoc buildRandomMarkerShowcase(
  GlossMarkerDoc current,
  math.Random random,
) {
  final GlossMarkerDoc doc = cloneGlossMarkerDoc(buildDefaultGlossMarker());
  doc.revision = current.revision;
  doc.label = '&6${showcasePick(random, showcaseWorlds)}';
  doc.anchor.x = (random.nextInt(200) - 100).toDouble();
  doc.anchor.z = (random.nextInt(200) - 100).toDouble();
  doc.beam.enabled = random.nextBool();
  return doc;
}
