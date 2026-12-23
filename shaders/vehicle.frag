#version 460 core

// A generic SUV rendered by raymarching signed distance fields, painted in the
// traveller's own color. The body is a real SUV side profile (hood, raked
// windshield, long roof, upright tailgate) extruded with rounded edges and a
// narrower greenhouse; wheel arches, cladding, five-spoke rims, grille, lights,
// roof rails and mirrors are carved or picked from it. Lighting is a studio
// setup: key light, sky fill, clear-coat reflections of two softboxes, and a
// contact shadow on a transparent floor so the car sits on the page.
//
// Axes: x runs along the car (front is +x), y is up, z is the width.

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uYaw;
uniform float uPitch;
uniform vec4 uPaint;
uniform vec4 uGlass;
uniform vec4 uTrim;
uniform vec4 uShadow;
// Side profile: 12 points, counter-clockwise from the rear bottom, two per vec4.
uniform vec4 uP0;
uniform vec4 uP1;
uniform vec4 uP2;
uniform vec4 uP3;
uniform vec4 uP4;
uniform vec4 uP5;
uniform vec4 uDims;    // half width, axle x, wheel radius, track
uniform vec4 uGlass1;  // belt y, glass top y, front glass x, B-pillar x
uniform vec4 uGlass2;  // rear glass x, rail front x, rail rear x, rails (0/1)
uniform vec4 uLamps;   // headlight y0, y1, tail-light y0, y1
uniform vec4 uExtent;  // front x, rear x, height, greenhouse taper

out vec4 fragColor;

#define HALF_WIDTH uDims.x
#define WHEEL_X uDims.y
#define WHEEL_R uDims.z
#define TRACK uDims.w

// ---------------------------------------------------------------- primitives

float sdRoundBox(vec3 p, vec3 b, float r) {
  vec3 q = abs(p) - b + r;
  return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r;
}

float sdCylinderZ(vec3 p, float r, float halfWidth) {
  vec2 d = abs(vec2(length(p.xy), p.z)) - vec2(r, halfWidth);
  return min(max(d.x, d.y), 0.0) + length(max(d, 0.0));
}

// One edge (from b to a) of the polygon distance: keeps the nearest squared
// distance in d and flips the inside sign s on each crossing.
void profileEdge(vec2 p, vec2 a, vec2 b, inout float d, inout float s) {
  vec2 e = b - a;
  vec2 w = p - a;
  vec2 q = w - e * clamp(dot(w, e) / dot(e, e), 0.0, 1.0);
  d = min(d, dot(q, q));
  bvec3 c = bvec3(p.y >= a.y, p.y < b.y, e.x * w.y > e.y * w.x);
  if (all(c) || all(not(c))) s = -s;
}

// Side profile of the body, from the uniforms. Written edge by edge: SkSL,
// which Android falls back to without Impeller, has no array initializers.
float sdProfile(vec2 p) {
  float d = dot(p - uP0.xy, p - uP0.xy);
  float s = 1.0;
  profileEdge(p, uP0.xy, uP5.zw, d, s);
  profileEdge(p, uP0.zw, uP0.xy, d, s);
  profileEdge(p, uP1.xy, uP0.zw, d, s);
  profileEdge(p, uP1.zw, uP1.xy, d, s);
  profileEdge(p, uP2.xy, uP1.zw, d, s);
  profileEdge(p, uP2.zw, uP2.xy, d, s);
  profileEdge(p, uP3.xy, uP2.zw, d, s);
  profileEdge(p, uP3.zw, uP3.xy, d, s);
  profileEdge(p, uP4.xy, uP3.zw, d, s);
  profileEdge(p, uP4.zw, uP4.xy, d, s);
  profileEdge(p, uP5.xy, uP4.zw, d, s);
  profileEdge(p, uP5.zw, uP5.xy, d, s);
  return s * sqrt(d);
}

// ---------------------------------------------------------------- the car

// Half width of the body at height y: the greenhouse tucks in above the belt.
float halfWidthAt(float y) {
  return HALF_WIDTH - smoothstep(uGlass1.x - 0.03, uExtent.z, y) * uExtent.w;
}

float bodyShape(vec3 p) {
  const float r = 0.13;
  float d2 = sdProfile(p.xy);
  vec2 w = vec2(d2 + r, abs(p.z) - (halfWidthAt(p.y) - r));
  float d = min(max(w.x, w.y), 0.0) + length(max(w, 0.0)) - r;

  // Wheel arches.
  vec3 q = p;
  q.x = abs(q.x) - WHEEL_X;
  float arch = sdCylinderZ(q - vec3(0.0, WHEEL_R + 0.02, 0.0), WHEEL_R + 0.13, 1.4);
  return max(d, -arch);
}

float roofRails(vec3 p) {
  if (uGlass2.w < 0.5) return 1e3;
  vec3 q = p;
  q.z = abs(q.z) - (HALF_WIDTH - uExtent.w - 0.12);
  float center = 0.5 * (uGlass2.y + uGlass2.z);
  float halfLength = 0.5 * (uGlass2.y - uGlass2.z);
  return sdRoundBox(q - vec3(center, uExtent.z + 0.02, 0.0), vec3(halfLength, 0.03, 0.03), 0.025);
}

float mirrors(vec3 p) {
  vec3 q = p;
  q.z = abs(q.z) - (HALF_WIDTH + 0.01);
  return sdRoundBox(q - vec3(uGlass1.z + 0.12, uGlass1.x + 0.08, 0.0), vec3(0.11, 0.07, 0.09), 0.04);
}

float wheels(vec3 p) {
  vec3 q = p;
  q.x = abs(q.x) - WHEEL_X;
  q.z = abs(q.z) - TRACK;
  q.y -= WHEEL_R;
  return sdCylinderZ(q, WHEEL_R - 0.06, 0.11) - 0.06;
}

// x: distance, y: material (1 body, 2 wheel, 3 trim).
vec2 map(vec3 p) {
  float body = bodyShape(p);
  float trim = min(roofRails(p), mirrors(p));
  float wheel = wheels(p);
  vec2 result = vec2(body, 1.0);
  if (trim < result.x) result = vec2(trim, 3.0);
  if (wheel < result.x) result = vec2(wheel, 2.0);
  return result;
}

vec3 normalAt(vec3 p) {
  const vec2 k = vec2(1.0, -1.0);
  const float e = 0.0015;
  return normalize(
    k.xyy * map(p + k.xyy * e).x +
    k.yyx * map(p + k.yyx * e).x +
    k.yxy * map(p + k.yxy * e).x +
    k.xxx * map(p + k.xxx * e).x
  );
}

float occlusion(vec3 p, vec3 n) {
  float o = 0.0;
  float weight = 1.0;
  for (int i = 1; i <= 4; i++) {
    float h = 0.06 * float(i);
    o += (h - map(p + n * h).x) * weight;
    weight *= 0.6;
  }
  return clamp(1.0 - 2.2 * o, 0.0, 1.0);
}

float softShadow(vec3 origin, vec3 direction) {
  float result = 1.0;
  float t = 0.04;
  for (int i = 0; i < 28; i++) {
    float h = map(origin + direction * t).x;
    result = min(result, 8.0 * h / t);
    t += clamp(h, 0.04, 0.35);
    if (result < 0.01 || t > 5.0) break;
  }
  return clamp(result, 0.0, 1.0);
}

// Studio environment seen in reflections: a bright overhead softbox, a strip
// light along the side, a neutral floor.
vec3 studio(vec3 r) {
  vec3 floorColor = vec3(0.52, 0.54, 0.57);
  vec3 sky = vec3(0.86, 0.88, 0.91);
  vec3 env = mix(floorColor, sky, smoothstep(-0.25, 0.25, r.y));
  env += vec3(1.25) * smoothstep(0.72, 0.9, r.y);
  env += vec3(0.9) * smoothstep(0.08, 0.0, abs(r.y - 0.28)) * smoothstep(0.2, 0.6, r.z);
  return env;
}

// Ray against the car's bounding box, so empty pixels skip the march.
vec2 boundsHit(vec3 ro, vec3 rd) {
  vec3 lo = vec3(uExtent.y - 0.2, 0.0, -HALF_WIDTH - 0.25);
  vec3 hi = vec3(uExtent.x + 0.2, uExtent.z + 0.15, HALF_WIDTH + 0.25);
  vec3 inv = 1.0 / rd;
  vec3 t0 = (lo - ro) * inv;
  vec3 t1 = (hi - ro) * inv;
  vec3 tmin = min(t0, t1);
  vec3 tmax = max(t0, t1);
  return vec2(max(max(tmin.x, tmin.y), tmin.z), min(min(tmax.x, tmax.y), tmax.z));
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 uv = (frag - 0.5 * uSize) / uSize.y;
  uv.y = -uv.y;

  vec3 target = vec3(0.5 * (uExtent.x + uExtent.y), uExtent.z * 0.5, 0.0);
  vec3 eye = target + 10.8 * vec3(cos(uPitch) * cos(uYaw), sin(uPitch), cos(uPitch) * sin(uYaw));
  vec3 forward = normalize(target - eye);
  vec3 right = normalize(cross(forward, vec3(0.0, 1.0, 0.0)));
  vec3 up = cross(right, forward);
  vec3 rd = normalize(forward * 3.0 + uv.x * right + uv.y * up);

  vec3 light = normalize(vec3(0.45, 1.0, 0.55));

  float material = -1.0;
  float t = 0.0;
  vec2 box = boundsHit(eye, rd);
  if (box.x < box.y && box.y > 0.0) {
    t = max(box.x, 0.0);
    for (int i = 0; i < 110; i++) {
      vec2 h = map(eye + rd * t);
      if (h.x < 0.0008 * t) {
        material = h.y;
        break;
      }
      t += h.x * 0.8;
      if (t > box.y) break;
    }
  }

  if (material > 0.0) {
    vec3 p = eye + rd * t;
    vec3 n = normalAt(p);
    vec3 r = reflect(rd, n);
    vec3 base = uPaint.rgb;
    float coat = 1.0;     // clear-coat reflection strength
    float gloss = 90.0;
    vec3 emissive = vec3(0.0);

    if (material < 1.5) {
      float side = abs(n.z);
      bool greenhouse = p.y > uGlass1.x && p.y < uGlass1.y;
      bool bPillar = abs(p.x - uGlass1.w) < 0.06;
      bool sideWindow = greenhouse && side > 0.55 && !bPillar
          && p.x < uGlass1.z && p.x > uGlass2.x;
      bool windshield = greenhouse && n.x > 0.35 && side < 0.6;
      bool rearGlass = p.y > uGlass1.x + 0.08 && n.x < -0.35 && side < 0.6
          && abs(p.z) < HALF_WIDTH - 0.3;
      bool cladding = p.y < 0.52;
      float archDistance = length(vec2(abs(p.x) - WHEEL_X, p.y - WHEEL_R - 0.02)) - (WHEEL_R + 0.13);
      cladding = cladding || archDistance < 0.08;

      if (sideWindow || windshield || rearGlass) {
        base = uGlass.rgb;
        coat = 1.3;
        gloss = 160.0;
      } else if (p.x > uExtent.x - 0.18 && p.y > uLamps.x && p.y < uLamps.y && abs(p.z) > 0.36) {
        base = vec3(0.12);
        emissive = vec3(0.95, 0.97, 1.0) * smoothstep(uLamps.y, mix(uLamps.x, uLamps.y, 0.4), p.y);
      } else if (p.x > uExtent.x - 0.15 && p.y > 0.42 && p.y < uLamps.x - 0.04 && abs(p.z) < 0.58) {
        base = uTrim.rgb * 0.6;
        coat = 0.4;
        base += 0.05 * step(0.5, fract(p.z * 9.0));
      } else if (p.x < uExtent.y + 0.14 && p.y > uLamps.z && p.y < uLamps.w && abs(p.z) > 0.30) {
        base = vec3(0.55, 0.04, 0.05);
        emissive = vec3(0.35, 0.02, 0.02);
      } else if (cladding) {
        base = uTrim.rgb;
        coat = 0.15;
        gloss = 20.0;
      }
    } else if (material < 2.5) {
      vec3 hub = p - vec3(sign(p.x) * WHEEL_X, WHEEL_R, sign(p.z) * TRACK);
      float radius = length(hub.xy);
      float outer = abs(p.z) - TRACK;
      bool face = outer > 0.1;
      if (face && radius < 0.27) {
        float angle = atan(hub.y, hub.x);
        float spoke = smoothstep(0.55, 0.75, abs(cos(angle * 2.5)));
        base = mix(vec3(0.18), vec3(0.72, 0.74, 0.77), max(spoke, step(radius, 0.07)));
        coat = 0.7;
        gloss = 60.0;
      } else {
        base = vec3(0.07);
        coat = 0.05;
        gloss = 8.0;
      }
    } else {
      base = uTrim.rgb;
      coat = 0.3;
    }

    float shadow = softShadow(p + n * 0.01, light);
    float diffuse = clamp(dot(n, light), 0.0, 1.0) * shadow;
    float ao = occlusion(p, n);
    float sky = 0.55 + 0.45 * n.y;
    float fresnel = 0.04 + 0.96 * pow(1.0 - clamp(dot(n, -rd), 0.0, 1.0), 5.0);
    vec3 halfway = normalize(light - rd);
    float highlight = pow(clamp(dot(n, halfway), 0.0, 1.0), gloss) * shadow;

    vec3 color = base * (0.32 * sky + 0.85 * diffuse) * ao;
    color += studio(r) * fresnel * coat * 0.7 * mix(0.6, 1.0, ao);
    color += vec3(highlight) * coat;
    color += emissive;
    // Gentle filmic shoulder so highlights roll off instead of clipping.
    color = color / (1.0 + color * 0.18);
    fragColor = vec4(clamp(color, 0.0, 1.0), 1.0);
    return;
  }

  // Contact shadow on the floor, transparent elsewhere.
  float alpha = 0.0;
  if (rd.y < 0.0) {
    vec3 g = eye + rd * (-eye.y / rd.y);
    float centerX = 0.5 * (uExtent.x + uExtent.y);
    vec2 footprint = abs(vec2(g.x - centerX, g.z)) - vec2(0.5 * (uExtent.x - uExtent.y) - 0.2, HALF_WIDTH - 0.12);
    float distanceToCar = length(max(footprint, 0.0)) + min(max(footprint.x, footprint.y), 0.0);
    float contact = 1.0 - smoothstep(-0.4, 0.7, distanceToCar);
    float tires = 0.0;
    vec2 wheelSpot = vec2(abs(g.x) - WHEEL_X, abs(g.z) - TRACK);
    tires = 1.0 - smoothstep(0.0, 0.35, length(wheelSpot));
    float castShadow = 1.0 - softShadow(g + vec3(0.0, 0.01, 0.0), light);
    alpha = clamp(max(max(contact * 0.5, tires * 0.75), castShadow * 0.4), 0.0, 1.0) * uShadow.a;
  }
  fragColor = vec4(uShadow.rgb * alpha, alpha);
}
