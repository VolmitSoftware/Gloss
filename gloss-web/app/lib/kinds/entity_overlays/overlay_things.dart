import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../../logic/entity_overlay_preview.dart';
import '../../logic/gloss_text.dart';
import '../../logic/presentation_variants.dart';
import '../../model/gloss_entity_overlays.dart';
import '../../model/gloss_presentation_variant.dart';
import '../../property/json_path.dart';
import '../../stage/stage_situation.dart';
import '../../stage/world_creature.dart';
import '../../stage/world_handles.dart';
import '../../stage/world_particles.dart';
import '../../stage/world_text.dart';
import '../../state/editor_store.dart';
import '../scoreboard/game_text.dart';

/// An overlay for one creature.
final class OverlayPicture {
  OverlayPicture._(
    this.now,
    this.target,
    this.doc,
    this.look,
    this.preview,
    this.feet,
    this.key, {
    required this.isEdited,
  });

  /// [open] is the look that is open in Properties. Without one the conditions
  /// decide.
  factory OverlayPicture.of(
    GlossEntityOverlaysDoc written,
    StageSituation now,
    EntityOverlaySample target, {
    required Vector3 feet,
    String? open,
    String key = 'overlay',
    bool isEdited = false,
  }) {
    final EditorStore store = now.part.workspace.store;
    // The server reads its texts anew only so often.
    final int ms =
        now.ms - now.ms % (math.max(1, written.updateIntervalTicks) * 50);
    final GlossPresentationVariant? look = open == null
        ? resolvePresentationVariant(
            written.variants,
            scope: GlossTextExpressionScope(
              ms,
              entityOverlayExpressionSamples(
                written,
                target,
                names: store.workspaceNames,
              ),
            ),
            nowMs: ms,
          )
        : _named(written.variants, open);
    final GlossEntityOverlaysDoc doc = _with(written, look);
    return OverlayPicture._(
      now,
      target,
      doc,
      look,
      resolveEntityOverlayPreview(
        doc,
        target,
        names: store.workspaceNames,
        animations: store.workspaceAnimations,
        emoji: store.workspaceEmoji,
        nowMs: ms,
      ),
      feet,
      key,
      isEdited: isEdited,
    );
  }

  final StageSituation now;
  final EntityOverlaySample target;

  /// With the values of [look].
  final GlossEntityOverlaysDoc doc;
  final GlossPresentationVariant? look;
  final EntityOverlayPreview preview;
  final Vector3 feet;
  final String key;

  /// Whether the lines take presses and have handles.
  final bool isEdited;

  double get _height => creatureHeight(target.entityType);

  /// The middle of the lower edge.
  Vector3 get anchor =>
      feet + Vector3(0, _height + entityOverlayPaneOffset(doc, target), 0);

  late final List<StageThing> things = <StageThing>[
    if (target.health > 0) ?_name,
    if (preview.visible) ...<StageThing>[
      ...textDisplay(
        key,
        place: anchor,
        rows: rowsOf(preview.rows),
        style: doc.style,
        box: doc.box,
        range: math.min(clientViewRange, doc.range.toDouble()),
        pressable: isEdited,
      ),
      ...particlesOf(
        key,
        now: now,
        layers: doc.particleLayers,
        frame: displayFrame(
          anchor,
          billboard: billboardOf(doc.style.billboard),
          eye: now.eye,
        ),
        targets: ParticleText(particleTextOf(preview.rows), doc.style).targets,
      ),
    ],
  ];

  late final WorldHandles handles = _handles();

  WorldHandles _handles() {
    final WorldHandles handles = WorldHandles.ofLook(
      now,
      key,
      look?.id,
      defaults: JsonPath.document,
    );
    if (!isEdited) return handles;
    if (preview.visible) {
      final double height = doc.verticalOffset.clamp(-2, 8).toDouble();
      handles.lift(
        path: const JsonPath('verticalOffset'),
        from: anchor - Vector3(0, height, 0),
        value: height,
        min: -2,
        max: 8,
        width: sizeOfRows(
          rowsOf(preview.rows),
          now.models.font,
          doc.style,
        ).width,
      );
    }
    // The ring stays when it hides the text, or nobody could pull it back.
    if (handles.isOpen('visibility') || handles.touches('$key/range')) {
      handles.ring(
        'range',
        path: const JsonPath('range'),
        middle: feet,
        radius: doc.range.toDouble(),
        min: 1,
        max: 64,
      );
    }
    return handles;
  }

  /// Where the text of a row stands in the document.
  JsonPath rowAt(int? row) {
    const JsonPath lines = JsonPath('lines');
    return handles.placeOf(
      row == null || row >= preview.from.length
          ? lines
          : lines.at(preview.from[row]).key('text'),
    );
  }

  /// The name that the game itself draws, unless the document takes it away.
  WorldText? get _name =>
      target.name.trim().isEmpty || !target.player && doc.overrideNametag
      ? null
      : WorldText.nameTag(
          '$key/name',
          place: feet + Vector3(0, _height + .5, 0),
          rows: <List<TextRun>>[
            <TextRun>[TextRun(target.name)],
          ],
          pressable: false,
        );

  /// The creature with everything over it, for the camera.
  Bounds3 get bounds {
    final ({double width, double height}) text = preview.visible
        ? sizeOfRows(rowsOf(preview.rows), now.models.font, doc.style)
        : (width: .5, height: .5);
    final double half =
        math.max(text.width, creatureWidth(target.entityType)) / 2;
    return Bounds3(
      feet + Vector3(-half, 0, -.3),
      Vector3(
        feet.x + half,
        math.max(anchor.y + text.height, _height + .6),
        feet.z + .3,
      ),
    );
  }

  static GlossPresentationVariant? _named(
    List<GlossPresentationVariant> looks,
    String key,
  ) {
    final int at = DrawnLook.indexOf(<String>[
      for (final GlossPresentationVariant look in looks) look.id,
    ], key);
    return at < 0 ? null : looks[at];
  }

  static GlossEntityOverlaysDoc _with(
    GlossEntityOverlaysDoc doc,
    GlossPresentationVariant? look,
  ) => doc.variants.isEmpty
      ? doc
      : GlossEntityOverlaysDoc.fromJson(<String, Object?>{
          ...doc.toJson(),
          ...?look?.presentation,
          'variants': <Object?>[],
        });
}
