/// Reads a texture with hard texels close up and calm ones far away.
///
/// The taps along the longer side of a pixel stay inside the tile, which the
/// filter of the graphics card would not do.
const String readTexels = '''
uniform sampler2D uImage;
uniform float uLevels;
uniform float uInside;
uniform float uSmooth;

vec4 texelsAt(vec2 at, vec2 dx, vec2 dy, vec4 rect, vec2 size) {
  float a = dot(dx, dx), b = dot(dy, dy);
  float major = sqrt(max(a, b));
  float minor = abs(dx.x * dy.y - dx.y * dy.x) / max(major, 1e-6);
  float taps = clamp(ceil(major / max(minor, 1.0) - 0.05), 1.0, 8.0);
  float level = clamp(log2(max(max(major / taps, minor), 1e-4)), 0.0, uLevels);
  if (uSmooth < 0.5) {
    vec2 wide = clamp(sqrt(dx * dx + dy * dy), 1e-5, 1.0);
    vec2 edge = floor(at + 0.5);
    at = edge + clamp((at - edge) / wide, -0.5, 0.5);
  }
  vec2 low = rect.xy * size, high = rect.zw * size;
  vec2 inset = min(vec2(0.5 * exp2(ceil(level))), (high - low) * 0.5);
  low += inset;
  high -= inset;
  vec2 axis = a > b ? dx : dy;
  vec4 sum = vec4(0.0);
  for (float i = 0.5; i < taps; i += 1.0) {
    vec2 p = at + axis * (i / taps - 0.5);
    if (uInside > 0.5) p = clamp(p, low, high);
    sum += textureLod(uImage, p / size, level);
  }
  return sum / taps;
}

vec4 texels(vec2 uv, vec4 rect) {
  vec2 size = vec2(textureSize(uImage, 0));
  vec2 at = uv * size;
  return texelsAt(at, dFdx(at), dFdy(at), rect, size);
}
''';

/// The sky in a direction, and the fog that fades into it.
const String skyAndFog = '''
uniform vec4 uZenith;
uniform vec4 uFog;
uniform vec4 uBand;
uniform vec4 uAir;

vec3 skyAt(vec3 d) {
  float dome = clamp(16.0 / max(d.y, 1e-4) / uAir.z, 0.0, 1.0);
  vec3 c = mix(uZenith.rgb, uFog.rgb, dome);
  float strong = uBand.a;
  if (strong > 0.001) {
    vec2 flat2 = vec2(d.y / (40.0 * strong), d.z / 120.0);
    float k = length(flat2);
    float s = 100.0 / (d.x * uAir.w - 3.0 * d.y / strong + 100.0 * k);
    float out1 = s * k;
    if (s > 0.0 && out1 < 1.0) c = mix(c, uBand.rgb, strong * (1.0 - out1));
  }
  return mix(uFog.rgb, c, smoothstep(-0.14, -0.02, d.y));
}

vec3 inFog(vec3 colour, float alpha, vec3 way) {
  if (uFog.a < 0.5) return colour;
  float far = length(way);
  float air = clamp(far / uZenith.a, 0.0, 1.0);
  float land = clamp(
      (max(length(way.xz), abs(way.y)) - uAir.x) / (uAir.y - uAir.x), 0.0, 1.0);
  float thick = max(air, land);
  if (thick <= 0.0) return colour;
  vec3 behind = mix(uFog.rgb, skyAt(way / max(far, 1e-4)),
      max(smoothstep(0.9, 1.0, air), land));
  return mix(colour, behind * alpha, thick);
}
''';
