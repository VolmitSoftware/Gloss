import 'common.dart';

/// A sprite for each instance, turned to the eye.
const String particleVertex = '''
layout(location = 0) in vec4 aPlace;
layout(location = 1) in vec4 aRect;
layout(location = 2) in vec4 aColour;
layout(location = 3) in float aRoll;
layout(location = 4) in vec2 aLight;
uniform mat4 uView;
uniform vec3 uEye;
uniform vec3 uRight;
uniform vec3 uUp;
uniform sampler2D uLamps;
out vec2 vUv;
flat out vec4 vRect;
out vec4 vColour;
out vec3 vWay;
void main() {
  vec2 p = vec2(gl_VertexID >> 1, gl_VertexID & 1);
  vec2 q = p * 2.0 - 1.0;
  float s = sin(aRoll), c = cos(aRoll);
  q = vec2(q.x * c - q.y * s, q.x * s + q.y * c) * aPlace.w;
  vWay = aPlace.xyz - uEye + uRight * q.x + uUp * q.y;
  gl_Position = uView * vec4(vWay, 1.0);
  vUv = mix(aRect.xw, aRect.zy, p);
  vRect = aRect;
  vColour = aColour;
  vColour.rgb *= textureLod(uLamps, (aLight.yx / 16.0 + 0.5) / 16.0, 0.0).rgb;
}
''';

const String particleFragment =
    '''
in vec2 vUv;
flat in vec4 vRect;
in vec4 vColour;
in vec3 vWay;
uniform float uBlends;
out vec4 colour;
$readTexels
$skyAndFog
void main() {
  vec4 c = texels(vUv, vRect);
  if (uBlends < 0.5) {
    float a = clamp((c.a - 0.5) / max(fwidth(c.a), 1e-4) + 0.5, 0.0, 1.0);
    if (a < 0.02) discard;
    colour = vec4(inFog(c.rgb / max(c.a, 1e-3) * vColour.rgb, 1.0, vWay), a);
    return;
  }
  c *= vec4(vColour.rgb * vColour.a, vColour.a);
  if (c.a < 0.004) discard;
  colour = vec4(inFog(c.rgb, c.a, vWay), c.a);
}
''';

/// Lines as strips that keep their width in pixels.
const String lineVertex = '''
layout(location = 0) in vec3 aFrom;
layout(location = 1) in vec3 aTo;
uniform mat4 uView;
uniform vec3 uEye;
uniform vec3 uCanvas;
out vec3 vWay;
void main() {
  vec4 a = uView * vec4(aFrom - uEye, 1.0), b = uView * vec4(aTo - uEye, 1.0);
  const float near = 0.02;
  if (a.w < near && b.w > near) a = mix(a, b, (near - a.w) / (b.w - a.w));
  if (b.w < near && a.w > near) b = mix(b, a, (near - b.w) / (a.w - b.w));
  vec2 along = (b.xy / b.w - a.xy / a.w) * uCanvas.xy;
  along = length(along) < 1e-4 ? vec2(1.0, 0.0) : normalize(along);
  bool end = (gl_VertexID & 1) == 1;
  vec4 p = end ? b : a;
  float side = (gl_VertexID & 2) == 2 ? 1.0 : -1.0;
  vec2 off = vec2(-along.y, along.x) * side + along * (end ? 1.0 : -1.0);
  p.xy += off * uCanvas.z / uCanvas.xy * p.w;
  p.z -= 2e-5 * p.w;
  gl_Position = p;
  vWay = (end ? aTo : aFrom) - uEye;
}
''';

const String lineFragment =
    '''
in vec3 vWay;
uniform vec4 uTint;
uniform float uFogged;
out vec4 colour;
$skyAndFog
void main() {
  vec3 c = uTint.rgb * uTint.a;
  colour = vec4(uFogged > 0.5 ? inFog(c, uTint.a, vWay) : c, uTint.a);
}
''';

const String fullVertex = '''
out vec2 vUv;
void main() {
  vec2 p = vec2(gl_VertexID == 1 ? 2.0 : 0.0, gl_VertexID == 2 ? 2.0 : 0.0);
  vUv = p;
  gl_Position = vec4(p * 2.0 - 1.0, 0.0, 1.0);
}
''';

/// The rim of the silhouettes.
const String rimFragment = '''
in vec2 vUv;
uniform sampler2D uImage;
out vec4 colour;
void main() {
  vec2 px = 1.0 / vec2(textureSize(uImage, 0));
  vec4 c = texture(uImage, vUv);
  vec4 l = texture(uImage, vUv - vec2(px.x, 0.0));
  vec4 r = texture(uImage, vUv + vec2(px.x, 0.0));
  vec4 u = texture(uImage, vUv - vec2(0.0, px.y));
  vec4 d = texture(uImage, vUv + vec2(0.0, px.y));
  float a = clamp(abs(c.a - l.a) + abs(c.a - r.a) + abs(c.a - u.a) + abs(c.a - d.a), 0.0, 1.0);
  vec3 rgb = (c.rgb + l.rgb + r.rgb + u.rgb + d.rgb) * 0.2;
  colour = vec4(rgb, a);
}
''';

/// The blur of the client, once across and once down.
const String blurFragment = '''
in vec2 vUv;
uniform sampler2D uImage;
uniform vec2 uStep;
out vec4 colour;
void main() {
  vec2 px = uStep / vec2(textureSize(uImage, 0));
  vec4 sum = texture(uImage, vUv - px * 1.5) + texture(uImage, vUv + px * 0.5);
  sum += texture(uImage, vUv + px * 2.0) * 0.5;
  colour = vec4(sum.rgb / 2.5, sum.a);
}
''';

/// Lays the rim over the picture.
const String layFragment = '''
in vec2 vUv;
uniform sampler2D uImage;
out vec4 colour;
void main() {
  vec4 c = texture(uImage, vUv);
  float a = clamp(c.a, 0.0, 1.0);
  colour = vec4(c.rgb * a, a);
}
''';
