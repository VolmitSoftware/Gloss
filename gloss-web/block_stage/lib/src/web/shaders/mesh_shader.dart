import '../../stage/draws.dart';
import 'common.dart';

const String meshVertex =
    '''
layout(location = 0) in vec3 aPlace;
layout(location = 1) in vec2 aUv;
layout(location = 2) in vec4 aRect;
layout(location = 3) in vec3 aNormal;
layout(location = 4) in float aShade;
layout(location = 5) in vec4 aColour;
layout(location = 6) in vec4 aLight;

uniform mat4 uView;
uniform mat4 uModel[${MeshDraw.most}];
uniform sampler2D uLamps;
uniform vec4 uLight;
uniform vec4 uTint;
uniform vec4 uTurn;
uniform vec3 uSunA;
uniform vec3 uSunB;
uniform float uSides;

out vec2 vUv;
flat out vec4 vRect;
out vec4 vColour;
out vec3 vLamp;
out vec2 vShade;
out vec3 vWay;

float lit(vec3 n) {
  return min(1.0, (max(0.0, dot(n, uSunA)) + max(0.0, dot(n, uSunB))) * 0.6 + 0.4);
}

void main() {
  mat4 model = uModel[int(aLight.w + 0.5)];
  vec4 way = model * vec4(aPlace, 1.0);
  vWay = way.xyz;
  gl_Position = uView * way;
  gl_Position.z -= aLight.z * 2e-6 * gl_Position.w;
  vUv = vec2(aUv.x, aUv.y * uTurn.x + uTurn.y);
  vRect = aRect;
  float ink = aLight.z < 0.5 ? uTurn.w : uTurn.z;
  vColour = aColour * uTint * vec4(1.0, 1.0, 1.0, ink);
  vec2 level = uLight.z > 0.5 ? uLight.xy : aLight.xy / 16.0;
  vLamp = textureLod(uLamps, (level.yx + 0.5) / 16.0, 0.0).rgb;
  vShade = vec2(aShade);
  if (uSides > 0.5) {
    vec3 x = model[0].xyz, y = model[1].xyz, z = model[2].xyz;
    vec3 yz = cross(y, z);
    vec3 n = normalize(yz * aNormal.x + cross(z, x) * aNormal.y + cross(x, y) * aNormal.z);
    vec2 both = vec2(lit(n), lit(-n));
    vShade *= dot(x, yz) < 0.0 ? both.yx : both;
  }
}
''';

/// With CUT a texel is there or not, without it mixes with what is behind.
const String meshFragment =
    '''
in vec2 vUv;
flat in vec4 vRect;
in vec4 vColour;
in vec3 vLamp;
in vec2 vShade;
in vec3 vWay;

uniform float uHurt;
uniform float uClear;
uniform float uHard;
uniform vec4 uGlint;
uniform mat4 uGlintTurn;
uniform sampler2D uGlintImage;

out vec4 colour;

$readTexels
$skyAndFog

void main() {
  vec4 c = texels(vUv, vRect);
#ifdef CUT
  float a = clamp((c.a - 0.5) / max(fwidth(c.a), 1e-4) + 0.5, 0.0, 1.0);
  if (a < (uHard > 0.5 ? 0.5 : 0.02)) discard;
  if (uHard > 0.5) a = 1.0;
  c = vec4(c.rgb / max(c.a, 1e-3), 1.0) * vec4(vColour.rgb, 1.0);
#else
  c *= vec4(vColour.rgb * vColour.a, vColour.a);
  if (c.a < 0.004) discard;
  float a = c.a;
#endif
  c.rgb *= gl_FrontFacing ? vShade.x : vShade.y;
  c.rgb = mix(c.rgb, vec3(c.a, 0.0, 0.0), uHurt * 0.302);
  c.rgb *= vLamp;
  if (uGlint.w > 0.5) {
    vec2 g = vUv * uGlint.xy;
    vec3 shine = texture(uGlintImage, (uGlintTurn * vec4(g, 0.0, 1.0)).xy).rgb * uGlint.z;
    c.rgb += shine * shine * c.a;
  }
  colour = vec4(inFog(c.rgb, c.a, vWay), a);
#ifdef CUT
  if (uClear > 0.5) colour.rgb *= a;
#endif
}
''';

/// Only where the figure is, for its outline.
const String maskFragment =
    '''
in vec2 vUv;
flat in vec4 vRect;
in vec4 vColour;
uniform vec4 uGlow;
out vec4 colour;
$readTexels
void main() {
  if (texels(vUv, vRect).a * vColour.a < 0.1) discard;
  colour = vec4(uGlow.rgb, 1.0);
}
''';
