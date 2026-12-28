import 'dart:math' as math;
import 'dart:typed_data';

import '../math/matrix4.dart';
import '../math/vector3.dart';
import '../sky/stage_sky.dart';
import '../stage/stage_frame.dart';
import 'gl.dart';
import 'textures.dart';

/// What all passes of one picture share. Places go to the shaders from the eye
/// on, so that they stay exact far from the middle of the world.
final class Shot {
  Shot(
    this.gl,
    this.textures,
    this.frame,
    this.pixelsWide,
    this.pixelsHigh, {
    this.bare = false,
  }) : view = narrow(
         frame.eye.projection(frame.width / frame.height) * frame.eye.turned,
       ),
       sky = frame.sky;

  final Gl gl;
  final StageTextures textures;
  final StageFrame frame;
  final int pixelsWide;
  final int pixelsHigh;

  /// Without clouds, sun, moon and stars.
  final bool bare;
  final Float32List view;
  final SkyPicture? sky;

  Vector3 get eye => frame.eye.place;
  double get time => frame.time;

  /// Pixels of the picture for one of the page.
  double get density => pixelsWide / frame.width;

  static Float32List narrow(Matrix4 matrix) =>
      Float32List.fromList(matrix.storage);

  void giveView(Program program) => program.matrices('uView', view);

  /// Without perspective the eye stands far back only to cut nothing off, so
  /// that way is no air. The sky itself always needs [whole] numbers.
  void giveAir(Program program, {bool clear = false, bool whole = false}) {
    final SkyPicture? sky = this.sky;
    if (sky == null || clear || (!whole && frame.eye.tall != null)) {
      program.four('uFog', 0, 0, 0, 0);
      return;
    }
    program
      ..four(
        'uZenith',
        ((sky.zenith >> 16) & 0xFF) / 255,
        ((sky.zenith >> 8) & 0xFF) / 255,
        (sky.zenith & 0xFF) / 255,
        sky.hazeEnd,
      )
      ..colour('uFog', sky.fog)
      ..colour('uBand', sky.band)
      ..four(
        'uAir',
        sky.fogStart,
        sky.fogEnd,
        math.min(sky.viewDistance, 512),
        sky.bandAtSunrise ? 1 : -1,
      );
  }

  /// The way through the middle of the canvas and to its edges.
  void giveWays(Program program) {
    final Vector3 right = frame.eye.right, up = frame.eye.up;
    final double high = math.tan(frame.eye.fieldOfView * degree / 2);
    final double wide = high * frame.width / frame.height;
    final Vector3 ahead =
        frame.eye.forward -
        right * (frame.eye.shiftX * wide) -
        up * (frame.eye.shiftY * high);
    program
      ..triple('uAhead', ahead.x, ahead.y, ahead.z)
      ..triple('uAcross', right.x * wide, right.y * wide, right.z * wide)
      ..triple('uUp', up.x * high, up.y * high, up.z * high);
  }
}
