#version 460 core

// The live sky behind the home header: a gradient that follows the sun, the
// sun or the moon in its real phase, twinkling stars, drifting clouds, rain,
// snow, fog, lightning and frost, all mixed by amounts in 0..1 so changes in
// the weather cross-fade. The lower part melts into the app background so the
// content on top stays readable in light and dark themes.
//
// Coordinates: p is in units of the header height (y grows downwards), so
// features keep their shape on any width.

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;        // header size, logical px
uniform float uTime;       // seconds, drives every animation
uniform float uDaylight;   // 0 night .. 1 full day
uniform float uCloud;      // cloud cover
uniform float uRain;
uniform float uSnow;
uniform float uFog;
uniform float uStorm;      // dark clouds and lightning
uniform float uCold;       // icy tint and frost on the edges
uniform float uMoonAge;    // 0 new, 0.5 full
uniform float uSouthern;   // 1 mirrors the moon's lit side
uniform float uStars;      // star visibility (night through open sky)
uniform float uOrbVis;     // open sky letting the sun / moon through
uniform vec4 uBase;        // app background the sky fades into
uniform vec2 uFade;        // y (px) where the fade starts and where it ends
uniform vec3 uOrb;         // sun / moon center (px) and radius (px)

out vec4 fragColor;

const float TAU = 6.2831853;
const vec3 LUMA = vec3(0.299, 0.587, 0.114);

// ------------------------------------------------------------------ noise

float hash12(vec2 p) {
  vec3 p3 = fract(vec3(p.xyx) * 0.1031);
  p3 += dot(p3, p3.yzx + 33.33);
  return fract((p3.x + p3.y) * p3.z);
}

vec2 hash22(vec2 p) {
  vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
  p3 += dot(p3, p3.yzx + 33.33);
  return fract((p3.xx + p3.yz) * p3.zy);
}

float noise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  vec2 u = f * f * (3.0 - 2.0 * f);
  float a = hash12(i);
  float b = hash12(i + vec2(1.0, 0.0));
  float c = hash12(i + vec2(0.0, 1.0));
  float d = hash12(i + vec2(1.0, 1.0));
  return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// Four octaves: enough for soft clouds, cheap on a phone.
float fbm(vec2 p) {
  float value = 0.0;
  float amplitude = 0.5;
  for (int i = 0; i < 4; i++) {
    value += amplitude * noise(p);
    p = p * 2.03 + vec2(17.1, 9.2);
    amplitude *= 0.5;
  }
  return value;
}

// ------------------------------------------------------------------ layers

float stars(vec2 p) {
  vec2 q = p * 22.0;
  vec2 id = floor(q);
  vec2 f = fract(q);
  vec2 h = hash22(id);
  float present = step(0.74, hash12(id * 1.7 + 3.1));
  float size = mix(0.05, 0.13, hash12(id + 11.0));
  float d = length(f - (0.2 + 0.6 * h));
  float twinkle = 0.55 + 0.45 * sin(uTime * (1.2 + 2.6 * h.x) + h.y * TAU);
  float core = smoothstep(size, 0.0, d);
  float glow = smoothstep(size * 3.5, 0.0, d) * 0.25;
  return present * (core + glow) * twinkle;
}

// Slanted streaks falling at [speed]; [scale] sets their spacing.
float rainLayer(vec2 p, float scale, float speed, float seed) {
  vec2 q = vec2((p.x + p.y * 0.22) * scale, p.y * scale * 0.11 - uTime * speed);
  float column = floor(q.x);
  float present = step(hash12(vec2(column, seed)), uRain * 0.85);
  float along = fract(q.y + hash12(vec2(column, seed + 4.0)) * 7.0);
  float streak = smoothstep(0.0, 0.03, along) * smoothstep(0.26, 0.04, along);
  float across = smoothstep(0.22, 0.0, abs(fract(q.x) - 0.5));
  return present * streak * across;
}

float snowLayer(vec2 p, float scale, float speed, float seed) {
  vec2 q = p * scale;
  q.y -= uTime * speed;
  q.x += sin(q.y * 0.4 + uTime * 0.7 + seed) * 0.35;
  vec2 id = floor(q);
  vec2 h = hash22(id + seed);
  float present = step(hash12(id + seed + 7.3), uSnow * 0.7);
  float radius = mix(0.07, 0.15, h.x);
  float d = length(fract(q) - 0.5 - (h - 0.5) * 0.5);
  return present * smoothstep(radius, radius * 0.25, d);
}

// How low and grey the sky is: 1 under rain, drizzle, snow, a storm or a
// full overcast. The cloud deck then closes into one dull layer.
float gloom() {
  float precipitation = max(uRain, max(uSnow, uStorm));
  return clamp(max(smoothstep(0.55, 0.95, uCloud), smoothstep(0.0, 0.2, precipitation)), 0.0, 1.0);
}

// The cloud field at p: x density (what it hides), y thickness (how dark).
// The same field is sampled at the sun or moon, so clouds cover them for
// real and drift across them.
vec2 clouds(vec2 p, float g) {
  if (uCloud < 0.02 && g < 0.01) return vec2(0.0);
  vec2 cq = vec2(p.x * 1.3 - uTime * 0.018, p.y * 3.0 + 1.7);
  float n = fbm(cq + vec2(0.0, uTime * 0.004));
  float threshold = mix(0.74, 0.24, uCloud);
  float density = smoothstep(threshold, threshold + 0.22, n);
  float thickness = smoothstep(threshold, threshold + 0.5, n);
  // A low grey deck: closed, even, with only soft variation.
  density = mix(density, 0.93 + 0.07 * smoothstep(0.3, 0.7, n), g);
  thickness = mix(thickness, 0.55 + 0.3 * smoothstep(0.3, 0.7, n), g);
  return vec2(density, thickness);
}

// Occasional double flashes, more often in a stronger storm.
float lightning() {
  if (uStorm < 0.01) return 0.0;
  const float period = 4.3;
  float k = floor(uTime / period);
  float local = uTime - k * period;
  float h = hash12(vec2(k, 3.7));
  float strikes = step(h, 0.2 + 0.45 * uStorm);
  float x = local - (0.3 + 3.0 * hash12(vec2(k, 8.1)));
  float flash = step(0.0, x) * exp(-max(x, 0.0) * 14.0)
      + 0.7 * step(0.16, x) * exp(-max(x - 0.16, 0.0) * 18.0);
  return strikes * uStorm * min(flash, 1.0);
}

// The moon as a lit sphere: rgb color, a coverage. Its lit side follows the
// age (waxing lit on the right in the north, mirrored in the south).
vec4 moon(vec2 frag) {
  float radius = uOrb.z;
  vec2 q = (frag - uOrb.xy) / radius;
  float r = length(q);
  float disc = smoothstep(1.0, 1.0 - 1.5 / radius, r);
  vec3 n = vec3(q, sqrt(max(0.0, 1.0 - r * r)));
  float phase = uMoonAge * TAU;
  vec3 sun = vec3(sin(phase) * mix(1.0, -1.0, uSouthern), 0.0, -cos(phase));
  float lit = smoothstep(-0.05, 0.07, dot(n, sun));
  float maria = noise(q * 2.3 + 4.0) * 0.6 + noise(q * 5.5 + 1.0) * 0.4;
  float albedo = mix(0.74, 1.0, smoothstep(0.32, 0.68, maria));
  float limb = 0.72 + 0.28 * n.z;
  float illumination = 0.5 - 0.5 * cos(phase);
  vec3 surface = vec3(0.98, 0.96, 0.89) * albedo * limb * lit;
  vec3 earthshine = vec3(0.10, 0.12, 0.17) * albedo * (1.0 - lit)
      * (0.4 + 0.6 * (1.0 - illumination));
  return vec4(surface + earthshine, disc);
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 p = frag / uSize.y;
  float day = uDaylight;
  float g = gloom();
  // Under a closed deck there is no warm sunset band, only dimmer grey.
  float twilight = pow(1.0 - abs(2.0 * day - 1.0), 1.5) * (1.0 - 0.8 * g);

  // ---- gradient: deep night, warm twilight near the horizon, blue day.
  float h = clamp(frag.y / max(uFade.y, 1.0), 0.0, 1.0);
  vec3 nightSky = mix(vec3(0.02, 0.04, 0.12), vec3(0.08, 0.11, 0.24), h);
  vec3 daySky = mix(vec3(0.20, 0.47, 0.88), vec3(0.58, 0.79, 0.97), h);
  vec3 dusk = mix(vec3(0.30, 0.27, 0.52), vec3(1.0, 0.60, 0.38), h * h);
  vec3 sky = mix(nightSky, daySky, day);
  sky = mix(sky, dusk, twilight * 0.75);
  // Overcast washes the color out; rain lowers and greys it; a storm darkens.
  float grey = dot(sky, LUMA);
  sky = mix(sky, vec3(grey) * mix(0.9, 1.08, day), max(uCloud * 0.6, g * 0.85));
  sky *= 1.0 - 0.45 * uStorm;
  // Dark theme: a calmer day sky so it sits with the rest of the screen.
  float darkTheme = 1.0 - smoothstep(0.25, 0.6, dot(uBase.rgb, LUMA));
  sky *= mix(1.0, 0.8, darkTheme * day);

  vec2 cloud = clouds(p, g);
  float clear = 1.0 - cloud.x;

  // ---- stars only through open sky.
  if (uStars > 0.01) {
    sky += vec3(0.92, 0.95, 1.0) * stars(p) * uStars * clear * (1.0 - h * 0.7);
  }

  // ---- the sun or moon, covered by the clouds in front of it.
  float orbDistance = length(frag - uOrb.xy) / uSize.y;
  float orbRadius = uOrb.z / uSize.y;
  float moonVisible = smoothstep(0.65, 0.2, day);
  float sunVisible = smoothstep(0.35, 0.7, day);
  // Behind thin cloud a soft glow survives; behind the grey deck, barely.
  float glow = 0.0;
  vec3 glowColor = vec3(0.0);
  if (orbDistance < 0.9 && (moonVisible > 0.0 || sunVisible > 0.0)) {
    vec2 atOrb = clouds(uOrb.xy / uSize.y, g);
    // Scattered clouds leave the disc whole (the cloud field covers it as
    // it drifts); a closed or wet sky hides it entirely.
    float open = smoothstep(0.0, 0.35, uOrbVis);
    float through = open * (1.0 - atOrb.x);
    float diffuse = exp(-orbDistance * 6.0) * (1.0 - atOrb.y) * (1.0 - 0.75 * g);

    if (moonVisible > 0.0) {
      vec4 m = moon(frag);
      float illumination = 0.5 - 0.5 * cos(uMoonAge * TAU);
      float halo = exp(-max(orbDistance - orbRadius, 0.0) * 22.0) * 0.22 * illumination;
      sky = mix(sky, m.rgb, m.a * moonVisible * open);
      sky += vec3(0.75, 0.80, 0.95) * halo * moonVisible * through * (1.0 - m.a);
      glow += diffuse * 0.10 * illumination * moonVisible;
      glowColor = vec3(0.70, 0.75, 0.90);
    }
    if (sunVisible > 0.0) {
      vec3 sunColor = mix(vec3(1.0, 0.97, 0.86), vec3(1.0, 0.70, 0.38), twilight);
      float disc = smoothstep(orbRadius, orbRadius - 1.5 / uSize.y, orbDistance);
      float halo = exp(-orbDistance * 7.0) * 0.30 + exp(-orbDistance * 24.0) * 0.45;
      sky = mix(sky, sunColor, disc * sunVisible * open);
      sky += sunColor * halo * sunVisible * through;
      glow += diffuse * 0.22 * sunVisible;
      glowColor = mix(glowColor, sunColor, sunVisible);
    }
  }

  // ---- clouds drift slowly to the right, over the sun, moon and stars.
  float flash = lightning();
  if (cloud.x > 0.0) {
    vec3 lit = mix(vec3(0.24, 0.26, 0.34), vec3(0.98, 0.98, 1.0), day);
    lit = mix(lit, vec3(1.0, 0.78, 0.64), twilight * 0.6);
    vec3 shade = mix(vec3(0.10, 0.11, 0.16), vec3(0.68, 0.72, 0.79), day);
    // The rain deck: low, flat grey, darker the heavier it rains.
    vec3 deck = mix(vec3(0.13, 0.14, 0.18), vec3(0.62, 0.65, 0.70), day)
        * (1.0 - 0.25 * max(uRain, uSnow * 0.5));
    lit = mix(lit, deck * 1.12, g);
    shade = mix(shade, deck * 0.82, g);
    vec3 color = mix(lit, shade, cloud.y * (0.35 + 0.55 * uStorm));
    color *= 1.0 - 0.45 * uStorm;
    color += glowColor * glow;
    color += vec3(0.85, 0.88, 1.0) * flash * 0.9 * (0.4 + 0.6 * cloud.y);
    sky = mix(sky, color, cloud.x);
  }
  sky += vec3(0.80, 0.84, 1.0) * flash * 0.22;

  // ---- precipitation.
  if (uRain > 0.01) {
    float drops = rainLayer(p, 46.0, 2.4, 1.0) * 0.40 + rainLayer(p, 82.0, 1.7, 9.0) * 0.22;
    sky = mix(sky, mix(vec3(0.62, 0.68, 0.80), vec3(0.88, 0.92, 1.0), day), drops);
  }
  if (uSnow > 0.01) {
    float flakes = snowLayer(p, 9.0, 0.55, 0.0) * 0.95 + snowLayer(p, 16.0, 0.35, 5.0) * 0.6;
    sky = mix(sky, vec3(0.97, 0.98, 1.0) * mix(0.75, 1.0, day), flakes);
  }

  // ---- fog: soft bands that thicken towards the bottom.
  if (uFog > 0.01) {
    float band = 0.7 + 0.3 * noise(vec2(p.x * 2.0 + uTime * 0.05, p.y * 7.0));
    float amount = uFog * (0.3 + 0.7 * smoothstep(0.0, 0.8, h)) * band;
    vec3 fogColor = mix(vec3(0.20, 0.22, 0.28), vec3(0.86, 0.88, 0.91), day);
    sky = mix(sky, fogColor, amount * 0.8);
  }

  // ---- cold: an icy tint and frost creeping in from the edges.
  if (uCold > 0.01) {
    sky = mix(sky, sky * vec3(0.86, 0.95, 1.1) + vec3(0.02, 0.04, 0.07), uCold * 0.6);
    float frost = smoothstep(0.35, 1.0, uCold);
    if (frost > 0.0) {
      float edge = min(min(frag.x, uSize.x - frag.x), frag.y) / uSize.y;
      float crystals = noise(p * 26.0) * 0.6 + noise(p * 61.0) * 0.4;
      float rim = smoothstep(0.16, 0.0, edge + (crystals - 0.5) * 0.09);
      sky = mix(sky, vec3(0.90, 0.95, 1.0), rim * frost * 0.45);
    }
  }

  // ---- melt into the app background.
  float fade = smoothstep(uFade.x, uFade.y, frag.y);
  vec3 color = mix(clamp(sky, 0.0, 1.0), uBase.rgb, fade);
  fragColor = vec4(color, 1.0);
}
