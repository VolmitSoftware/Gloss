import 'dart:typed_data';

import 'package:block_stage/block_stage.dart';

typedef MeshCorner = ({Vector3 place, double u, double v, int colour});

/// The quads of [mesh] with their texture places and colours (0xAARRGGBB).
List<List<MeshCorner>> quadsOf(Mesh mesh) {
  final ByteData data = ByteData.sublistView(mesh.vertices);
  return <List<MeshCorner>>[
    for (int quad = 0; quad < mesh.quadCount; quad++)
      <MeshCorner>[for (int i = 0; i < 4; i++) _corner(mesh, data, quad, i)],
  ];
}

MeshCorner _corner(Mesh mesh, ByteData data, int quad, int i) {
  final int at = (quad * 4 + i) * Mesh.stride;
  return (
    place: mesh.corner(quad, i),
    u: data.getFloat32(at + 12, Endian.host),
    v: data.getFloat32(at + 16, Endian.host),
    colour:
        data.getUint8(at + 35) << 24 |
        data.getUint8(at + 32) << 16 |
        data.getUint8(at + 33) << 8 |
        data.getUint8(at + 34),
  );
}
