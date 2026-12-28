import 'common.dart';

/// One triangle over the whole canvas, as far away as can be.
const String skyVertex = '''
uniform vec3 uAhead;
uniform vec3 uAcross;
uniform vec3 uUp;
out vec3 vWay;
void main() {
  vec2 p = vec2(gl_VertexID == 1 ? 3.0 : -1.0, gl_VertexID == 2 ? 3.0 : -1.0);
  gl_Position = vec4(p, 1.0, 1.0);
  vWay = uAhead + uAcross * p.x + uUp * p.y;
}
''';

const String skyFragment =
    '''
in vec3 vWay;
out vec4 colour;
$skyAndFog
void main() {
  colour = vec4(skyAt(normalize(vWay)), 1.0);
}
''';

/// Sun, moon and stars.
const String discVertex = '''
layout(location = 0) in vec3 aPlace;
layout(location = 1) in vec2 aUv;
uniform mat4 uView;
uniform mat4 uTurn;
out vec2 vUv;
void main() {
  vUv = aUv;
  gl_Position = uView * uTurn * vec4(aPlace, 1.0);
  gl_Position.z = gl_Position.w;
}
''';

const String discFragment = '''
in vec2 vUv;
uniform sampler2D uImage;
uniform vec4 uTint;
uniform float uPlain;
out vec4 colour;
void main() {
  colour = uTint;
  if (uPlain > 0.5) return;
  vec2 size = vec2(textureSize(uImage, 0));
  vec2 at = vUv * size;
  vec2 edge = floor(at + 0.5);
  vec2 wide = clamp(fwidth(at), 1e-5, 1.0);
  at = edge + clamp((at - edge) / wide, -0.5, 0.5);
  colour *= textureLod(uImage, at / size, 0.0);
}
''';

/// Boxes of 12 by 4 by 12 blocks.
const String cloudVertex = '''
layout(location = 0) in vec4 aPlace;
uniform mat4 uView;
uniform vec3 uFrom;
uniform vec4 uTint;
out vec4 vColour;
void main() {
  vec3 way = uFrom + aPlace.xyz * vec3(12.0, 4.0, 12.0);
  gl_Position = uView * vec4(way, 1.0);
  int face = int(aPlace.w + 0.5);
  float shade = face == 0 ? 0.7 : face == 1 ? 1.0 : face < 4 ? 0.8 : 0.9;
  float far = length(way);
  vColour = vec4(uTint.rgb * shade, 0.8 * clamp(1.0 - far / 2048.0, 0.0, 1.0));
}
''';

const String cloudFragment = '''
in vec4 vColour;
out vec4 colour;
void main() {
  if (vColour.a <= 0.0) discard;
  colour = vec4(vColour.rgb * vColour.a, vColour.a);
}
''';

/// Land from the box to the fog, one tile a block.
const String plainVertex = '''
layout(location = 0) in vec3 aPlace;
uniform mat4 uView;
uniform vec3 uFrom;
out vec3 vWay;
out vec2 vLand;
void main() {
  vWay = aPlace;
  vLand = aPlace.xz + uFrom.xz;
  gl_Position = uView * vec4(vWay, 1.0);
}
''';

const String plainFragment =
    '''
in vec3 vWay;
in vec2 vLand;
uniform vec4 uTile;
uniform vec4 uTint;
uniform float uTurned;
uniform float uEarth;
out vec4 colour;
$readTexels
$skyAndFog

void main() {
  if (uEarth > 0.5) {
    vec3 mean = textureLod(uImage, (uTile.xy + uTile.zw) * 0.5, uLevels).rgb;
    colour = vec4(mean * uTint.rgb, 1.0);
    return;
  }
  vec2 cell = floor(vLand);
  vec2 p = vLand - cell;
  vec2 dx = dFdx(vLand), dy = dFdy(vLand);
  if (uTurned > 0.5) {
    uvec2 q = uvec2(ivec2(cell) + 32768);
    uint h = (q.x * 0x8da6b343u) ^ (q.y * 0xd8163841u);
    h = (h ^ (h >> 13)) * 0x5bd1e995u;
    int turns = int((h >> 17) & 3u);
    for (int i = 0; i < turns; i++) {
      p = vec2(1.0 - p.y, p.x);
      dx = vec2(-dx.y, dx.x);
      dy = vec2(-dy.y, dy.x);
    }
  }
  vec2 size = vec2(textureSize(uImage, 0));
  vec2 tile = (uTile.zw - uTile.xy) * size;
  vec4 c = texelsAt(uTile.xy * size + p * tile, dx * tile, dy * tile, uTile, size);
  colour = vec4(inFog(c.rgb * uTint.rgb, 1.0, vWay), 1.0);
}
''';
