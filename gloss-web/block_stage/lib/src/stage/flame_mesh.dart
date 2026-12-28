import '../mesh/mesh.dart';
import 'things.dart';

/// Fire in sheets behind each other, each one higher and narrower. The texture
/// `fire` holds both flames side by side.
Mesh flameMesh(Flames flames) {
  final MeshBuilder builder = MeshBuilder(quads: 6);
  final double size = flames.width * 1.4;
  double left = flames.height / size, half = 0.5, y = 0;
  double z = 0.3 - left.floor() * 0.02;
  for (int i = 0; left > 0; i++) {
    double u0 = i.isEven ? 0 : 0.5, u1 = u0 + 0.5;
    if ((i ~/ 2).isEven) (u0, u1) = (u1, u0);
    final double x = half * size, top = (y + 1.4) * size, foot = y * size;
    final double deep = z * size;
    builder.quad(
      <double>[-x, top, deep, x, top, deep, x, foot, deep, -x, foot, deep],
      <double>[u1, 0, u0, 0, u0, 1, u1, 1],
    );
    left -= 0.45;
    y += 0.45;
    half *= 0.9;
    z -= 0.03;
  }
  return builder.build();
}
