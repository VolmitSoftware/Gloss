import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../l10n/hui_localizations.dart';
import '../logic/gloss_particle_preview.dart';
import '../logic/gloss_particle_text.dart';
import '../logic/gloss_text.dart';
import '../logic/mc_text.dart';
import '../logic/world/config_defaults.dart';
import '../model/hui_icons.dart';
import '../model/particle_layer.dart';
import '../model/vec3.dart';
import '../property/json_path.dart';
import 'particle_handles.dart';
import 'stage_situation.dart';
import 'world_text.dart' show argbOf;

/// What the plugin measures for the particles of a text: its letters with the
/// codes that change their width. Tags have become codes by then
/// (`ParticleText.renderLegacy`).
GlossParticleTextRendered particleTextOf(Iterable<GlossLineRender> lines) {
  final StringBuffer text = StringBuffer();
  final List<GlossParticleTextSpan> spans = <GlossParticleTextSpan>[];
  bool first = true;
  for (final GlossLineRender line in lines) {
    if (!first) text.write('\n');
    first = false;
    // Where each letter starts, and where the last one ends.
    final List<int> starts = <int>[];
    for (final GlossTextPiece piece in line.pieces) {
      final McSpan span = switch (piece) {
        GlossTextRun(:final McSpan span) => span,
        GlossPlaceholderChip(:final String token, :final McSpan style) ||
        GlossMetricChip(
          :final String token,
          :final McSpan style,
        ) => style.withText(token),
      };
      text.write(span.bold ? '§l' : '§r');
      for (int at = 0; at < span.text.length; at++) {
        starts.add(text.length + at);
      }
      text.write(span.text);
    }
    starts.add(text.length);
    int placeOf(int inLine) {
      final int letters = glossMarkupSpans(
        line.renderedText.substring(0, inLine),
      ).fold(0, (int sum, McSpan span) => sum + span.text.length);
      return starts[math.min(letters, starts.length - 1)];
    }

    for (final GlossParticleTextSpan span in line.particleSpans) {
      spans.add(
        GlossParticleTextSpan(
          name: span.name,
          start: placeOf(span.start),
          end: placeOf(span.end),
        ),
      );
    }
  }
  return GlossParticleTextRendered(text: '$text', spans: spans);
}

/// What a display gives its particles to follow: its text, and how large that
/// is drawn.
final class ParticleText {
  ParticleText(this.text, this.style, {this.scale = 1, this.stands = true});

  final GlossParticleTextRendered text;
  final HuiIconStyle style;

  /// On top of the scale of [style].
  final double scale;

  /// Whether the rectangles stand on the place of the text, as its letters
  /// do. The label of a drop has them around that place.
  final bool stands;

  late final ParticleTextStyle _flow = ParticleTextStyle.of(
    lineWidth: style.lineWidth,
    alignment: style.textAlignment,
  );
  late final double _middle = stands
      ? glossParticleTextBounds(text.text, 1, style: _flow).height / 2
      : 0;

  /// The rectangles of [layer], from the lower middle of the text
  /// (`PersistentHologram.particleTargets`).
  List<GlossParticleRect> targets(GlossParticleLayer layer) {
    final double x = style.scaleX * scale;
    final double y = style.scaleY * scale;
    final double z = style.scaleZ * scale;
    return <GlossParticleRect>[
      for (final GlossParticleRect target in _written(layer))
        GlossParticleRect(
          x: target.x * x,
          y: (target.y + _middle) * y,
          z: target.z * z,
          width: math.min(256, target.width * x),
          height: math.min(256, target.height * y),
          depth: math.min(256, target.depth * z),
        ),
    ];
  }

  List<GlossParticleRect> _written(GlossParticleLayer layer) {
    switch (layer.target.scope) {
      case 'projection' || 'text':
        return <GlossParticleRect>[
          glossParticleTextBounds(text.text, 1, style: _flow),
        ];
      case 'line':
        final List<GlossParticleRect> lines = glossParticleLineBounds(
          text.text,
          1,
          style: _flow,
        );
        final int at = (layer.target.line ?? 0) - 1;
        return at < 0 || at >= lines.length
            ? const <GlossParticleRect>[]
            : <GlossParticleRect>[lines[at]];
      case 'span':
        return glossParticleSpanBounds(
          text,
          layer.target.name ?? '',
          1,
          perLetter: _perLetter.contains(layer.geometry.type),
          style: _flow,
        );
    }
    return const <GlossParticleRect>[];
  }

  static const Set<String> _perLetter = <String>{
    'letterBounds',
    'glyphOutline',
    'glyphFill',
  };
}

/// The directions of a display at [anchor] for its particles
/// (`TextDisplayStyle.particleFrame`).
ParticleFrame displayFrame(
  Vector3 anchor, {
  required Billboard billboard,
  required Eye eye,
  double yaw = 0,
  double pitch = 0,
  Matrix4? turn,
}) {
  final Matrix4 facing =
      Matrix4.rotationY(switch (billboard) {
        Billboard.fixed || Billboard.horizontal => -yaw,
        _ => 180 - eye.yaw,
      }) *
      Matrix4.rotationX(switch (billboard) {
        Billboard.fixed || Billboard.vertical => pitch,
        _ => -eye.pitch,
      });
  final Matrix4 all = turn == null ? facing : facing * turn;
  return ParticleFrame(
    origin: _vec(anchor),
    right: _vec(all.axisX),
    up: _vec(all.axisY),
    back: _vec(-all.axisZ),
  );
}

Vec3 _vec(Vector3 v) => Vec3(v.x, v.y, v.z);
Vector3 _vector(Vec3 v) => Vector3(v.x, v.y, v.z);

/// The particles of one display. The layers share what a tick lets through,
/// those with a higher priority before the others.
///
/// While the clock runs a new [frame] only counts for what starts from then
/// on, as in the game. A clock that stands gets the picture for the new one.
List<StageThing> particlesOf(
  String key, {
  required StageSituation now,
  required List<GlossParticleLayer> layers,
  required ParticleFrame frame,
  required List<GlossParticleRect> Function(GlossParticleLayer layer) targets,
}) {
  if (now.tier != DistanceTier.full || layers.isEmpty) {
    return const <StageThing>[];
  }
  final List<_Layer> shown = <_Layer>[
    for (final (int at, GlossParticleLayer layer) in layers.indexed)
      if (now.distance <= layer.viewDistance && now.text.shows(layer.show))
        ?_layer('$key/layer-$at', at, layer, targets(layer), now.memory),
  ];
  if (shown.isEmpty) return const <StageThing>[];
  final Object? standing = now.plays ? null : _rounded(frame);
  final _Emitter emitter = now.memory.keep(
    '$key/particles',
    _Known(<Object?>[now.seed, standing, ...shown]),
    () => _Emitter(key, shown, now.seed),
  )..frame = frame;
  return <StageThing>[
    ...emitter.sources,
    if (now.openLayer case (:final JsonPath root, :final String id))
      for (final _Layer layer in shown)
        if (layer.written.id == id) ...<StageThing>[
          _rings(key, layer, frame),
          if (!now.plays)
            ...particleHandles(
              key,
              now,
              layer.written,
              root,
              frame: frame,
              points: layer.points,
              targets: targets(layer.written),
            ),
        ],
  ];
}

/// What the bar says when a tick has more to send than the server lets
/// through.
String? particleNote(
  List<GlossParticleLayer> layers,
  List<GlossParticleRect> Function(GlossParticleLayer layer) targets,
) {
  int wanted = 0;
  for (final GlossParticleLayer layer in layers) {
    final int points = glossSampleParticleGeometry(
      layer.geometry,
      targets(layer),
    ).length;
    wanted +=
        layer.particle.count *
        switch (layer.emission.pattern) {
          'chase' || 'scan' => math.min(1, points),
          'corners' => math.min(4, points),
          'twinkle' => points == 0 ? 0 : math.max(1, points ~/ 8),
          _ => points,
        };
  }
  return wanted <= ConfigDefaults.particlesPerTick
      ? null
      : huiText('{shown} of {all} particles', <String, Object?>{
          'shown': ConfigDefaults.particlesPerTick,
          'all': wanted,
        });
}

/// Sampled again only for another shape or other targets.
_Layer? _layer(
  String key,
  int place,
  GlossParticleLayer layer,
  List<GlossParticleRect> targets,
  StageMemory memory,
) {
  if (layer.target.scope != 'local' && targets.isEmpty) return null;
  final _Layer sampled = memory.keep(
    key,
    <Object?>[
      layer.toJson(),
      for (final GlossParticleRect target in targets)
        (
          target.x,
          target.y,
          target.z,
          target.width,
          target.height,
          target.depth,
        ),
    ].join(' '),
    () => _Layer(
      place,
      layer,
      glossSampleParticleGeometry(layer.geometry, targets),
    ),
  );
  return sampled.points.isEmpty ? null : sampled;
}

/// To whole degrees, so that a view that glides does not start the particles
/// again with every picture.
String _rounded(ParticleFrame frame) =>
    <Vec3>[frame.origin, frame.right, frame.up]
        .map(
          (Vec3 v) => <double>[
            v.x,
            v.y,
            v.z,
          ].map((double part) => (part * 57).round()).join(','),
        )
        .join(' ');

/// One layer with the points of its shape.
final class _Layer {
  _Layer(this.place, this.written, this.points);

  /// Where it stands in the file.
  final int place;
  final GlossParticleLayer written;
  final List<Vec3> points;

  /// `ParticleLayer.copyLayers`.
  bool isBefore(_Layer other) {
    final int more = written.priority - other.written.priority;
    return more == 0 ? place < other.place : more > 0;
  }

  List<Vec3> at(int tick) => tick % written.emission.intervalTicks != 0
      ? const <Vec3>[]
      : glossSelectParticlePattern(points, written.emission, tick);
}

final class _Known {
  const _Known(this.parts);

  final List<Object?> parts;

  @override
  bool operator ==(Object other) =>
      other is _Known &&
      other.parts.length == parts.length &&
      parts.indexed.every(
        ((int, Object?) part) => part.$2 == other.parts[part.$1],
      );

  @override
  int get hashCode => Object.hashAll(parts);
}

/// Says for every tick what starts in it, so that a clock can also go back.
final class _Emitter {
  _Emitter(String key, this.layers, this.seed) {
    for (final (int index, _Layer layer) in layers.indexed) {
      final GlossParticleSpec particle = layer.written.particle;
      final int? colour = argbOf(particle.color);
      sources.add(
        ParticleSource(
          '$key/particles-$index',
          type: particle.key,
          look: ParticleLook(
            colour: colour == null ? null : colour & 0xFFFFFF,
            scale: particle.size ?? 1,
            duration: particle.durationTicks ?? 20,
          ),
          births: (int tick) => _births(index, tick),
          seed: seed + index,
        ),
      );
    }
  }

  final List<_Layer> layers;
  final int seed;
  late ParticleFrame frame;
  final List<ParticleSource> sources = <ParticleSource>[];

  List<ParticleBirth> _births(int index, int tick) {
    final _Layer layer = layers[index];
    int left = ConfigDefaults.particlesPerTick;
    for (final _Layer other in layers) {
      if (!other.isBefore(layer)) continue;
      left -= math.min(
        left,
        other.at(tick).length * other.written.particle.count,
      );
    }
    final GlossParticleSpec particle = layer.written.particle;
    final Vector3? travel = particle.isTrail
        ? _vector(frame.direction(particle.travel ?? Vec3.zero()))
        : null;
    final List<ParticleBirth> births = <ParticleBirth>[];
    for (final (int at, Vec3 point) in layer.at(tick).indexed) {
      final int count = math.min(particle.count, left);
      if (count <= 0) break;
      left -= count;
      for (final ParticleBirth birth in ParticleBirth.burst(
        Seeded.of(seed + index, tick, at),
        _vector(frame.world(point, layer.written.placement)),
        count: count,
        spread: _vector(particle.spread),
        speed: particle.speed,
      )) {
        births.add(
          travel == null
              ? birth
              : ParticleBirth.to(birth.place, birth.place + travel),
        );
      }
    }
    return births;
  }
}

/// The points of a layer that is open in the dock: with some particles nobody
/// can see the shape.
StageLines _rings(String key, _Layer layer, ParticleFrame frame) {
  const double size = .015;
  final Vector3 right = _vector(frame.right) * size;
  final Vector3 up = _vector(frame.up) * size;
  final List<Vector3> ends = <Vector3>[];
  for (final Vec3 point in layer.points) {
    final Vector3 middle = _vector(frame.world(point, layer.written.placement));
    final List<Vector3> corners = <Vector3>[
      middle + right,
      middle + up,
      middle - right,
      middle - up,
    ];
    for (int side = 0; side < 4; side++) {
      ends
        ..add(corners[side])
        ..add(corners[(side + 1) % 4]);
    }
  }
  return StageLines(
    '$key/points',
    ends: StageLines.endsOf(ends),
    colour: 0xFF7FD4FF,
    width: 1,
    seeThrough: true,
  );
}
