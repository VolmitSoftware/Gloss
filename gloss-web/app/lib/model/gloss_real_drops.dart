library;

import 'dart:convert';

import 'gloss_doc.dart';
import 'gloss_display_refresh.dart';
import 'gloss_hologram_box.dart';
import 'hui_icons.dart';
import 'gloss_real_drop_animation.dart';
import 'json_codec.dart';
import 'particle_layer.dart';

part 'drops/motion.dart';

const int glossRealDropsCurrentSchemaVersion = 4;

/// Whether [json] is a real-drops settings document.
///
bool looksLikeRealDropSettingsDoc(Object? json) {
  if (json is! Map || json['schemaVersion'] is! num) return false;
  return json.containsKey('presentation') &&
      json.containsKey('variants') &&
      json.containsKey('audience');
}

GlossRealDropSettingsDoc decodeGlossRealDropSettingsDoc(String json) {
  final Object? raw;
  try {
    raw = jsonDecode(json);
  } on FormatException catch (e) {
    throw HuiFormatException('Invalid JSON: {error}', r'$', <String, Object?>{
      'error': e.message,
    });
  }
  return GlossRealDropSettingsDoc.fromJson(raw);
}

String encodeGlossRealDropSettingsDoc(GlossRealDropSettingsDoc doc) =>
    huiWriteJson(doc.toJson());

const Set<String> _docKnown = <String>{
  'show',
  'schemaVersion',
  'revision',
  'presentation',
  'variants',
  'audience',
};
const Set<String> _presentationKnown = <String>{
  'limits',
  'scale',
  'motion',
  'landing',
  'labels',
  'filters',
  'physics',
  'script',
  'animation',
  'particleLayers',
};
const Set<String> _variantKnown = <String>{
  'id',
  'priority',
  'when',
  'presentation',
};
const Set<String> _audienceKnown = <String>{'when'};

final class GlossRealDropLimits {
  GlossRealDropLimits({
    this.updateIntervalTicks = 2,
    this.settledPollIntervalTicks = 20,
    this.maxVisualsPerStack = 3,
    this.maxVisualsPerChunk = 128,
    this.viewRange = 32,
    this.spread = 0.18,
    Map<String, dynamic>? extras,
  }) : extras = extras ?? <String, dynamic>{};

  int updateIntervalTicks;
  int settledPollIntervalTicks;
  int maxVisualsPerStack;
  int maxVisualsPerChunk;
  double viewRange;
  double spread;
  Map<String, dynamic> extras;

  static GlossRealDropLimits fromJson(Object? raw) {
    if (raw == null) return GlossRealDropLimits();
    final Map<String, dynamic> map = huiReadObject(raw, r'$.limits');
    return GlossRealDropLimits(
      updateIntervalTicks: huiReadInt(map, 'updateIntervalTicks', fallback: 2),
      settledPollIntervalTicks: huiReadInt(
        map,
        'settledPollIntervalTicks',
        fallback: 20,
      ),
      maxVisualsPerStack: huiReadInt(map, 'maxVisualsPerStack', fallback: 3),
      maxVisualsPerChunk: huiReadInt(map, 'maxVisualsPerChunk', fallback: 128),
      viewRange: huiReadDouble(map, 'viewRange', fallback: 32),
      spread: huiReadDouble(map, 'spread', fallback: 0.18),
      extras: huiCollectExtras(map, const <String>{
        'updateIntervalTicks',
        'settledPollIntervalTicks',
        'maxVisualsPerStack',
        'maxVisualsPerChunk',
        'viewRange',
        'spread',
      }),
    );
  }

  Map<String, dynamic> toJson() => huiMergeExtras(<String, dynamic>{
    'updateIntervalTicks': updateIntervalTicks,
    'settledPollIntervalTicks': settledPollIntervalTicks,
    'maxVisualsPerStack': maxVisualsPerStack,
    'maxVisualsPerChunk': maxVisualsPerChunk,
    'viewRange': viewRange,
    'spread': spread,
  }, extras);

  GlossRealDropLimits copy() => GlossRealDropLimits.fromJson(toJson());
}

final class GlossRealDropScale {
  GlossRealDropScale({
    this.defaultScale = 0.4,
    this.flatItems = 0.65,
    this.thinBlocks = 0.45,
    Map<String, dynamic>? extras,
  }) : extras = extras ?? <String, dynamic>{};

  double defaultScale;
  double flatItems;
  double thinBlocks;
  Map<String, dynamic> extras;

  static GlossRealDropScale fromJson(Object? raw) {
    if (raw == null) return GlossRealDropScale();
    final Map<String, dynamic> map = huiReadObject(raw, r'$.scale');
    return GlossRealDropScale(
      defaultScale: huiReadDouble(map, 'defaultScale', fallback: 0.4),
      flatItems: huiReadDouble(map, 'flatItems', fallback: 0.65),
      thinBlocks: huiReadDouble(map, 'thinBlocks', fallback: 0.45),
      extras: huiCollectExtras(map, const <String>{
        'defaultScale',
        'flatItems',
        'thinBlocks',
      }),
    );
  }

  Map<String, dynamic> toJson() => huiMergeExtras(<String, dynamic>{
    'defaultScale': defaultScale,
    'flatItems': flatItems,
    'thinBlocks': thinBlocks,
  }, extras);

  GlossRealDropScale copy() => GlossRealDropScale.fromJson(toJson());
}

final class GlossRealDropMotion {
  GlossRealDropMotion({
    this.tumble = true,
    this.speedMultiplier = 1.35,
    this.degreesPerSecondX = 160,
    this.degreesPerSecondY = 120,
    this.degreesPerSecondZ = 100,
    this.variance = 0.2,
    this.changeOnBounce = true,
    this.velocityInfluence = 0.35,
    this.submergedSpinMultiplier = 0.35,
    this.groundRollMultiplier = 1,
    Map<String, dynamic>? extras,
  }) : extras = extras ?? <String, dynamic>{};

  bool tumble;
  double speedMultiplier;
  double degreesPerSecondX;
  double degreesPerSecondY;
  double degreesPerSecondZ;
  double variance;
  bool changeOnBounce;
  double velocityInfluence;
  double submergedSpinMultiplier;
  double groundRollMultiplier;
  Map<String, dynamic> extras;

  static GlossRealDropMotion fromJson(Object? raw) {
    if (raw == null) return GlossRealDropMotion();
    final Map<String, dynamic> map = huiReadObject(raw, r'$.motion');
    return GlossRealDropMotion(
      tumble: map['tumble'] == null ? true : huiReadBool(map, 'tumble'),
      speedMultiplier: huiReadDouble(map, 'speedMultiplier', fallback: 1.35),
      degreesPerSecondX: huiReadDouble(map, 'degreesPerSecondX', fallback: 160),
      degreesPerSecondY: huiReadDouble(map, 'degreesPerSecondY', fallback: 120),
      degreesPerSecondZ: huiReadDouble(map, 'degreesPerSecondZ', fallback: 100),
      variance: huiReadDouble(map, 'variance', fallback: 0.2),
      changeOnBounce: map['changeOnBounce'] == null
          ? true
          : huiReadBool(map, 'changeOnBounce'),
      velocityInfluence: huiReadDouble(
        map,
        'velocityInfluence',
        fallback: 0.35,
      ),
      submergedSpinMultiplier: huiReadDouble(
        map,
        'submergedSpinMultiplier',
        fallback: 0.35,
      ),
      groundRollMultiplier: huiReadDouble(
        map,
        'groundRollMultiplier',
        fallback: 1,
      ),
      extras: huiCollectExtras(map, const <String>{
        'tumble',
        'speedMultiplier',
        'degreesPerSecondX',
        'degreesPerSecondY',
        'degreesPerSecondZ',
        'variance',
        'changeOnBounce',
        'velocityInfluence',
        'submergedSpinMultiplier',
        'groundRollMultiplier',
      }),
    );
  }

  Map<String, dynamic> toJson() => huiMergeExtras(<String, dynamic>{
    'tumble': tumble,
    'speedMultiplier': speedMultiplier,
    'degreesPerSecondX': degreesPerSecondX,
    'degreesPerSecondY': degreesPerSecondY,
    'degreesPerSecondZ': degreesPerSecondZ,
    'variance': variance,
    'changeOnBounce': changeOnBounce,
    'velocityInfluence': velocityInfluence,
    'submergedSpinMultiplier': submergedSpinMultiplier,
    'groundRollMultiplier': groundRollMultiplier,
  }, extras);

  GlossRealDropMotion copy() => GlossRealDropMotion.fromJson(toJson());
}

final class GlossRealDropLanding {
  GlossRealDropLanding({
    this.mode = 'NATURAL',
    this.tiltDegrees = 10,
    this.randomYaw = true,
    this.transitionTicks = 4,
    this.faceAttraction = 0.55,
    this.movingFaceAttraction = 0.15,
    this.alignmentDegrees = 0.5,
    this.settleDelayTicks = 4,
    Map<String, dynamic>? extras,
  }) : extras = extras ?? <String, dynamic>{};

  String mode;
  double tiltDegrees;
  bool randomYaw;
  int transitionTicks;
  double faceAttraction;
  double movingFaceAttraction;
  double alignmentDegrees;
  int settleDelayTicks;
  Map<String, dynamic> extras;

  static GlossRealDropLanding fromJson(Object? raw) {
    if (raw == null) return GlossRealDropLanding();
    final Map<String, dynamic> map = huiReadObject(raw, r'$.landing');
    return GlossRealDropLanding(
      mode: huiReadString(map, 'mode', fallback: 'NATURAL').toUpperCase(),
      tiltDegrees: huiReadDouble(map, 'tiltDegrees', fallback: 10),
      randomYaw: map['randomYaw'] == null
          ? true
          : huiReadBool(map, 'randomYaw'),
      transitionTicks: huiReadInt(map, 'transitionTicks', fallback: 4),
      faceAttraction: huiReadDouble(map, 'faceAttraction', fallback: 0.55),
      movingFaceAttraction: huiReadDouble(
        map,
        'movingFaceAttraction',
        fallback: 0.15,
      ),
      alignmentDegrees: huiReadDouble(map, 'alignmentDegrees', fallback: 0.5),
      settleDelayTicks: huiReadInt(map, 'settleDelayTicks', fallback: 4),
      extras: huiCollectExtras(map, const <String>{
        'mode',
        'tiltDegrees',
        'randomYaw',
        'transitionTicks',
        'faceAttraction',
        'movingFaceAttraction',
        'alignmentDegrees',
        'settleDelayTicks',
      }),
    );
  }

  Map<String, dynamic> toJson() => huiMergeExtras(<String, dynamic>{
    'mode': mode,
    'tiltDegrees': tiltDegrees,
    'randomYaw': randomYaw,
    'transitionTicks': transitionTicks,
    'faceAttraction': faceAttraction,
    'movingFaceAttraction': movingFaceAttraction,
    'alignmentDegrees': alignmentDegrees,
    'settleDelayTicks': settleDelayTicks,
  }, extras);

  GlossRealDropLanding copy() => GlossRealDropLanding.fromJson(toJson());
}

HuiIconStyle defaultRealDropLabelStyle() => HuiIconStyle(
  billboard: 'center',
  shadow: true,
  seeThrough: true,
  backgroundArgb: '#50000000',
  viewRange: 0.5,
  scaleX: 0.85,
  scaleY: 0.85,
  scaleZ: 0.85,
);

const String glossRealDropLabelFormatDefault = '&7{count}x {type}';
const String glossRealDropBundleFormatDefault =
    '&7Bundle &8(&7{total} items&8): &7{contents}';
const String glossRealDropBundleHeaderFormatDefault =
    '&eBundle &8(&e{total} items&8)';
const String glossRealDropBundleEntryFormatDefault = '&7- &f{count}x {type}';
const String glossRealDropBundleMoreFormatDefault = '&8+{remaining} more';

/// `RealDropSettingsDoc.LabelBundle`: the label text of a dropped bundle that
/// carries stacks. The editor stores what the author typed; the server swaps
/// a blank format for its default and clamps [entryLimit] to 1..10.
final class GlossRealDropLabelBundle {
  GlossRealDropLabelBundle({
    this.format = glossRealDropBundleFormatDefault,
    this.entryLimit = 3,
    this.vertical = true,
    this.headerFormat = glossRealDropBundleHeaderFormatDefault,
    this.entryFormat = glossRealDropBundleEntryFormatDefault,
    this.moreFormat = glossRealDropBundleMoreFormatDefault,
    Map<String, Object?>? extras,
  }) : extras = extras ?? <String, Object?>{};

  String format;
  int entryLimit;
  bool vertical;
  String headerFormat;
  String entryFormat;
  String moreFormat;
  Map<String, Object?> extras;

  static GlossRealDropLabelBundle fromJson(Object? raw) {
    if (raw == null) return GlossRealDropLabelBundle();
    final Map<String, Object?> map = huiReadObject(raw, r'$.labels.bundle');
    return GlossRealDropLabelBundle(
      format: huiReadString(
        map,
        'format',
        fallback: glossRealDropBundleFormatDefault,
      ),
      entryLimit: huiReadInt(map, 'entryLimit', fallback: 3),
      vertical: map['vertical'] == null ? true : huiReadBool(map, 'vertical'),
      headerFormat: huiReadString(
        map,
        'headerFormat',
        fallback: glossRealDropBundleHeaderFormatDefault,
      ),
      entryFormat: huiReadString(
        map,
        'entryFormat',
        fallback: glossRealDropBundleEntryFormatDefault,
      ),
      moreFormat: huiReadString(
        map,
        'moreFormat',
        fallback: glossRealDropBundleMoreFormatDefault,
      ),
      extras: huiCollectExtras(map, const <String>{
        'format',
        'entryLimit',
        'vertical',
        'headerFormat',
        'entryFormat',
        'moreFormat',
      }),
    );
  }

  Map<String, Object?> toJson() => huiMergeExtras(<String, Object?>{
    'format': format,
    'entryLimit': entryLimit,
    'vertical': vertical,
    'headerFormat': headerFormat,
    'entryFormat': entryFormat,
    'moreFormat': moreFormat,
  }, extras);

  GlossRealDropLabelBundle copy() =>
      GlossRealDropLabelBundle.fromJson(toJson());
}

final class GlossRealDropLabels {
  GlossRealDropLabels({
    this.enabled = true,
    this.yOffset = 0.55,
    this.format = glossRealDropLabelFormatDefault,
    this.useItemDisplayNames = true,
    this.preserveCustomNames = true,
    GlossDisplayRefresh? refresh,
    this.show = true,
    Map<String, String>? names,
    GlossRealDropLabelBundle? bundle,
    HuiIconStyle? style,
    GlossHologramBox? box,
    Map<String, Object?>? extras,
  }) : refresh = refresh ?? GlossDisplayRefresh(),
       names = names ?? <String, String>{},
       bundle = bundle ?? GlossRealDropLabelBundle(),
       style = style ?? defaultRealDropLabelStyle(),
       box = box ?? GlossHologramBox(),
       extras = extras ?? <String, Object?>{};

  bool enabled;
  double yOffset;
  String format;
  bool useItemDisplayNames;
  bool preserveCustomNames;
  GlossDisplayRefresh refresh;
  Object? show;

  /// Material to `{type}` name, in file order. Kept as typed; the server trims
  /// and upper-cases each key and drops entries with a blank name.
  Map<String, String> names;
  GlossRealDropLabelBundle bundle;
  HuiIconStyle style;
  GlossHologramBox box;
  Map<String, Object?> extras;

  static GlossRealDropLabels fromJson(Object? raw) {
    if (raw == null) return GlossRealDropLabels();
    final Map<String, Object?> map = huiReadObject(raw, r'$.labels');
    return GlossRealDropLabels(
      enabled: map['enabled'] == null ? true : huiReadBool(map, 'enabled'),
      yOffset: huiReadDouble(map, 'yOffset', fallback: 0.55),
      format: huiReadString(
        map,
        'format',
        fallback: glossRealDropLabelFormatDefault,
      ),
      useItemDisplayNames:
          map['useItemDisplayNames'] == null ||
          huiReadBool(map, 'useItemDisplayNames'),
      preserveCustomNames:
          map['preserveCustomNames'] == null ||
          huiReadBool(map, 'preserveCustomNames'),
      refresh: GlossDisplayRefresh.fromJson(map['refresh']),
      show: huiDeepCopy(map['show'] ?? true),
      names: _readNames(map['names']),
      bundle: GlossRealDropLabelBundle.fromJson(map['bundle']),
      style: HuiIconStyle.fromJsonOrNull(map['style'], path: r'$.labels.style'),
      box: GlossHologramBox.fromJson(map['box']),
      extras: huiCollectExtras(map, const <String>{
        'enabled',
        'yOffset',
        'format',
        'useItemDisplayNames',
        'preserveCustomNames',
        'show',
        'refresh',
        'names',
        'bundle',
        'style',
        'box',
      }),
    );
  }

  static Map<String, String> _readNames(Object? raw) {
    if (raw == null) return <String, String>{};
    final Map<String, Object?> map = huiReadObject(raw, r'$.labels.names');
    return <String, String>{
      for (final MapEntry<String, Object?> entry in map.entries)
        entry.key: huiReadString(map, entry.key),
    };
  }

  Map<String, Object?> toJson() => huiMergeExtras(<String, Object?>{
    'enabled': enabled,
    'yOffset': yOffset,
    'format': format,
    'useItemDisplayNames': useItemDisplayNames,
    if (!preserveCustomNames) 'preserveCustomNames': preserveCustomNames,
    if (!refresh.isEmpty) 'refresh': refresh.toJson(),
    if (show != true) 'show': huiDeepCopy(show),
    'names': Map<String, String>.of(names),
    'bundle': bundle.toJson(),
    'style': style.toJson(),
    'box': box.toJson(),
  }, extras);

  GlossRealDropLabels copy() => GlossRealDropLabels.fromJson(toJson());
}

final class GlossRealDropFilters {
  GlossRealDropFilters({
    List<String>? disabledWorlds,
    List<String>? materialBlacklist,
    this.onlyPlayerDrops = false,
    Map<String, dynamic>? extras,
  }) : disabledWorlds = disabledWorlds ?? <String>[],
       materialBlacklist = materialBlacklist ?? <String>['BEDROCK', 'BARRIER'],
       extras = extras ?? <String, dynamic>{};

  List<String> disabledWorlds;
  List<String> materialBlacklist;
  bool onlyPlayerDrops;
  Map<String, dynamic> extras;

  static GlossRealDropFilters fromJson(Object? raw) {
    if (raw == null) return GlossRealDropFilters();
    final Map<String, dynamic> map = huiReadObject(raw, r'$.filters');
    return GlossRealDropFilters(
      disabledWorlds: huiReadStringList(map['disabledWorlds']),
      materialBlacklist: map['materialBlacklist'] == null
          ? <String>['BEDROCK', 'BARRIER']
          : huiReadStringList(map['materialBlacklist']),
      onlyPlayerDrops: huiReadBool(map, 'onlyPlayerDrops'),
      extras: huiCollectExtras(map, const <String>{
        'disabledWorlds',
        'materialBlacklist',
        'onlyPlayerDrops',
      }),
    );
  }

  Map<String, dynamic> toJson() => huiMergeExtras(<String, dynamic>{
    'disabledWorlds': List<String>.of(disabledWorlds),
    'materialBlacklist': List<String>.of(materialBlacklist),
    'onlyPlayerDrops': onlyPlayerDrops,
  }, extras);

  GlossRealDropFilters copy() => GlossRealDropFilters.fromJson(toJson());
}

final class GlossRealDropPresentation {
  GlossRealDropPresentation({
    GlossRealDropLimits? limits,
    GlossRealDropScale? scale,
    GlossRealDropMotion? motion,
    GlossRealDropLanding? landing,
    GlossRealDropLabels? labels,
    GlossRealDropFilters? filters,
    this.physics,
    this.script,
    this.animation,
    List<GlossParticleLayer>? particleLayers,
    Map<String, dynamic>? extras,
  }) : limits = limits ?? GlossRealDropLimits(),
       scale = scale ?? GlossRealDropScale(),
       motion = motion ?? GlossRealDropMotion(),
       landing = landing ?? GlossRealDropLanding(),
       labels = labels ?? GlossRealDropLabels(),
       filters = filters ?? GlossRealDropFilters(),
       particleLayers = particleLayers ?? <GlossParticleLayer>[],
       extras = extras ?? <String, dynamic>{};

  GlossRealDropLimits limits;
  GlossRealDropScale scale;
  GlossRealDropMotion motion;
  GlossRealDropLanding landing;
  GlossRealDropLabels labels;
  GlossRealDropFilters filters;

  /// Null while this presentation omits the optional `physics` block. The
  /// inspector creates the block the first time a control changes it.
  GlossRealDropPhysics? physics;

  /// Null while this presentation omits the optional `script` block.
  GlossRealDropScript? script;

  GlossRealDropAnimation? animation;
  List<GlossParticleLayer> particleLayers;
  bool particleLayersPresent = false;

  Map<String, dynamic> extras;

  static GlossRealDropPresentation fromJson(Object? raw, String path) {
    final Map<String, dynamic> map = huiReadObject(raw, path);
    final GlossRealDropPresentation presentation = GlossRealDropPresentation(
      limits: GlossRealDropLimits.fromJson(map['limits']),
      scale: GlossRealDropScale.fromJson(map['scale']),
      motion: GlossRealDropMotion.fromJson(map['motion']),
      landing: GlossRealDropLanding.fromJson(map['landing']),
      labels: GlossRealDropLabels.fromJson(map['labels']),
      filters: GlossRealDropFilters.fromJson(map['filters']),
      physics: map['physics'] == null
          ? null
          : GlossRealDropPhysics.fromJson(map['physics']),
      script: map['script'] == null
          ? null
          : GlossRealDropScript.fromJson(map['script']),
      animation: map['animation'] == null
          ? null
          : GlossRealDropAnimation.fromJson(map['animation']),
      particleLayers: glossReadParticleLayers(map['particleLayers']),
      extras: huiCollectExtras(map, _presentationKnown),
    );
    presentation.particleLayersPresent = map.containsKey('particleLayers');
    return presentation;
  }

  Map<String, dynamic> toJson() => huiMergeExtras(<String, dynamic>{
    'limits': limits.toJson(),
    'scale': scale.toJson(),
    'motion': motion.toJson(),
    'landing': landing.toJson(),
    'labels': labels.toJson(),
    'filters': filters.toJson(),
    if (physics != null) 'physics': physics!.toJson(),
    if (script != null) 'script': script!.toJson(),
    if (animation != null) 'animation': animation!.toJson(),
    if (particleLayersPresent || particleLayers.isNotEmpty)
      'particleLayers': glossWriteParticleLayers(particleLayers),
  }, extras);

  GlossRealDropPresentation copy() =>
      GlossRealDropPresentation.fromJson(toJson(), r'$.presentation');
}

final class GlossRealDropVariant {
  GlossRealDropVariant({
    this.id = '',
    this.priority = 0,
    this.when = 'false',
    GlossRealDropPresentation? presentation,
    Map<String, dynamic>? extras,
  }) : presentation = presentation ?? GlossRealDropPresentation(),
       extras = extras ?? <String, dynamic>{};

  String id;
  int priority;
  String when;
  GlossRealDropPresentation presentation;
  Map<String, dynamic> extras;

  static GlossRealDropVariant fromJson(Object? raw, int index) {
    final String path =
        r'$.variants['
        '$index]';
    final Map<String, dynamic> map = huiReadObject(raw, path);
    return GlossRealDropVariant(
      id: huiReadString(map, 'id'),
      priority: huiReadInt(map, 'priority'),
      when: huiReadString(map, 'when'),
      presentation: GlossRealDropPresentation.fromJson(
        map['presentation'],
        '$path.presentation',
      ),
      extras: huiCollectExtras(map, _variantKnown),
    );
  }

  Map<String, dynamic> toJson() => huiMergeExtras(<String, dynamic>{
    'id': id,
    'priority': priority,
    'when': when,
    'presentation': presentation.toJson(),
  }, extras);

  GlossRealDropVariant copy() => GlossRealDropVariant(
    id: id,
    priority: priority,
    when: when,
    presentation: presentation.copy(),
    extras: huiDeepCopyMap(extras),
  );
}

final class GlossRealDropAudience {
  GlossRealDropAudience({this.when = 'true', Map<String, dynamic>? extras})
    : extras = extras ?? <String, dynamic>{};

  String when;
  Map<String, dynamic> extras;

  static GlossRealDropAudience fromJson(Object? raw) {
    if (raw == null) return GlossRealDropAudience();
    final Map<String, dynamic> map = huiReadObject(raw, r'$.audience');
    return GlossRealDropAudience(
      when: huiReadString(map, 'when', fallback: 'true'),
      extras: huiCollectExtras(map, _audienceKnown),
    );
  }

  Map<String, dynamic> toJson() =>
      huiMergeExtras(<String, dynamic>{'when': when}, extras);

  GlossRealDropAudience copy() =>
      GlossRealDropAudience(when: when, extras: huiDeepCopyMap(extras));
}

final class GlossRealDropSettingsDoc extends GlossDoc {
  GlossRealDropSettingsDoc({
    this.show,
    super.schemaVersion = glossRealDropsCurrentSchemaVersion,
    super.revision = glossInitialRevision,
    GlossRealDropPresentation? presentation,
    List<GlossRealDropVariant>? variants,
    GlossRealDropAudience? audience,
    Map<String, dynamic>? extras,
  }) : presentation = presentation ?? GlossRealDropPresentation(),
       variants = variants ?? <GlossRealDropVariant>[],
       audience = audience ?? GlossRealDropAudience(),
       extras = extras ?? <String, dynamic>{};

  Object? show;
  GlossRealDropPresentation presentation;
  List<GlossRealDropVariant> variants;
  GlossRealDropAudience audience;
  Map<String, dynamic> extras;

  static GlossRealDropSettingsDoc fromJson(Object? raw) {
    final Map<String, dynamic> map = huiReadObject(raw, r'$');
    glossReadSchemaVersion(
      map,
      'real-drop settings',
      expected: glossRealDropsCurrentSchemaVersion,
    );
    final List<Object?> rawVariants = huiReadList(map['variants']);
    return GlossRealDropSettingsDoc(
      show: huiDeepCopy(map['show']),
      revision: glossReadRevision(map),
      presentation: GlossRealDropPresentation.fromJson(
        map['presentation'],
        r'$.presentation',
      ),
      variants: <GlossRealDropVariant>[
        for (int index = 0; index < rawVariants.length; index++)
          GlossRealDropVariant.fromJson(rawVariants[index], index),
      ],
      audience: GlossRealDropAudience.fromJson(map['audience']),
      extras: huiCollectExtras(map, _docKnown),
    );
  }

  @override
  Map<String, dynamic> toJson() => huiMergeExtras(<String, dynamic>{
    if (show != null) 'show': show,
    'schemaVersion': schemaVersion,
    'revision': revision,
    'presentation': presentation.toJson(),
    'variants': <Map<String, dynamic>>[
      for (final GlossRealDropVariant variant in variants) variant.toJson(),
    ],
    'audience': audience.toJson(),
  }, extras);

  GlossRealDropSettingsDoc copy() => GlossRealDropSettingsDoc(
    show: huiDeepCopy(show),
    schemaVersion: schemaVersion,
    revision: revision,
    presentation: presentation.copy(),
    variants: <GlossRealDropVariant>[
      for (final GlossRealDropVariant variant in variants) variant.copy(),
    ],
    audience: audience.copy(),
    extras: huiDeepCopyMap(extras),
  );
}
