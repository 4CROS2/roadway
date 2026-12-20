#version 460 core

// Procedural relief for the trip map: fbm terrain shaded by height, a light
// hillshade and contour lines (every fifth one heavier), all on the GPU so the
// map costs one draw call instead of thousands of path segments.

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform vec2 uOffset;   // terrain offset, so each trip gets its own landscape
uniform float uScale;   // terrain units per logical height
uniform vec4 uPaper;
uniform vec4 uInk;
uniform vec4 uLow;
uniform vec4 uHigh;

out vec4 fragColor;

float hash(vec2 p) {
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

float noise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  vec2 u = f * f * (3.0 - 2.0 * f);
  return mix(
    mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
    mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x),
    u.y
  );
}

float fbm(vec2 p) {
  float value = 0.0;
  float amplitude = 0.5;
  for (int i = 0; i < 5; i++) {
    value += amplitude * noise(p);
    p = p * 2.03 + vec2(1.7, 9.2);
    amplitude *= 0.5;
  }
  return value;
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  float unitsPerPixel = uScale / uSize.y;
  vec2 p = frag * unitsPerPixel + uOffset;

  float h = fbm(p);
  float e = unitsPerPixel * 1.5;
  float dx = fbm(p + vec2(e, 0.0)) - h;
  float dy = fbm(p + vec2(0.0, e)) - h;
  float slope = max(length(vec2(dx, dy)) / e, 1e-4);

  // Contours: distance to the nearest level, converted to pixels through the
  // local slope so lines keep a constant width on steep and flat ground.
  const float levels = 16.0;
  float v = h * levels;
  float f = fract(v);
  float levelDistance = min(f, 1.0 - f);
  float px = levelDistance / (slope * levels) / unitsPerPixel;
  bool major = mod(floor(v + 0.5), 5.0) < 0.5;
  float width = major ? 0.9 : 0.45;
  float line = 1.0 - smoothstep(width, width + 0.9, px);

  // Terrain tint and a northwest hillshade.
  vec3 ground = mix(uLow.rgb, uHigh.rgb, smoothstep(0.32, 0.78, h));
  float shade = clamp(0.5 + (dy - dx) / e * 0.06, 0.0, 1.0);
  ground *= mix(0.94, 1.03, shade);

  vec3 color = mix(uPaper.rgb, ground, 0.92);
  color = mix(color, uInk.rgb, line * (major ? 0.30 : 0.16));
  fragColor = vec4(color, 1.0);
}
