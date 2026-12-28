import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../stage/world_text.dart' show clientViewRange;

/// How long a sound shows where it comes from.
const double soundMarkTicks = 12;

/// Three arcs that run away from [at] and the name of the sound over them, for
/// a stage that nobody can hear. Nothing before and after its time.
List<StageThing> soundMark(
  String key,
  String sound,
  Vector3 at, {
  required double age,
  required Eye eye,
}) {
  if (age < 0 || age >= soundMarkTicks) return const <StageThing>[];
  final double part = age / soundMarkTicks;
  final Vector3 right = eye.right, up = eye.up;
  final double size = (at - eye.place).length * .02;
  final int ink = (255 * (1 - part * part)).round();
  final List<Vector3> ends = <Vector3>[];
  for (int wave = 0; wave < 3; wave++) {
    final double radius = size * (1.4 + wave + part * 1.5);
    Vector3 on(int step) {
      final double turn = (step / 8 - .5) * math.pi / 2;
      return at +
          right * (size * 1.5 + math.cos(turn) * radius) +
          up * (math.sin(turn) * radius);
    }

    for (int step = 0; step < 8; step++) {
      ends
        ..add(on(step))
        ..add(on(step + 1));
    }
  }
  return <StageThing>[
    StageLines(
      '$key/waves',
      ends: StageLines.endsOf(ends),
      colour: ink << 24 | 0xFFFFFF,
      width: 1.5,
      seeThrough: true,
    ),
    WorldText(
      '$key/name',
      place: at + right * (size * 2.5) + up * (size * 5),
      rows: <List<TextRun>>[
        <TextRun>[TextRun(sound)],
      ],
      billboard: Billboard.center,
      transform: Matrix4.scale(size * 6.4, size * 6.4, size * 6.4),
      lineWidth: double.infinity,
      plate: 0x60000000,
      seeThrough: true,
      opacity: ink / 255,
      range: clientViewRange,
      pressable: false,
    ),
  ];
}
