#version 460 core

// A road sign standing on its post, rendered by raymarching: a thick plate
// with a raised aluminium rim, bolted through two rails to a steel post on a
// round base. The face is printed with 2D distance fields, one per
// RoadSignKind, following Colombian signing: yellow diamonds for warnings,
// orange for works, pink for incidents, red for prohibitions. The back is bare
// metal. The background is transparent but for a soft contact shadow.
//
// World axes: x right, y up, z towards the viewer, origin at the foot of the
// post. The scene is marched in the sign's own frame, where the face looks
// along +z, so turning the sign only turns the camera and the lights.

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;     // picture size, px
uniform float uAngle;   // radians, clockwise seen from above; 0 faces the viewer
uniform float uKind;    // RoadSignKind.index
uniform float uDark;    // 1 at night: dim metal, retroreflective face
uniform vec4 uDigits;   // speed limit digits, left to right, and their count
uniform float uFoot;    // foot of the post above the bottom edge, 0..1 of height

out vec4 fragColor;

const float VIEW_HEIGHT = 3.78;  // world units over the picture's height
const float EYE_DISTANCE = 13.0;
const float PITCH = 0.21;        // camera looking slightly down
const float CENTER_Y = 2.2;      // middle of the plate
const float PLATE_Z = 0.19;      // middle of the plate, ahead of the post
const float PLATE_HALF = 0.075;
const float RIM = 0.055;

// Same order as RoadSignKind.
#define IS(k) (abs(uKind - k) < 0.5)
#define SPEED_CAMERA 0.0
#define POLICE 1.0
#define POTHOLE 2.0
#define LANDSLIDE 3.0
#define STOP_AND_GO 4.0
#define ACCIDENT 5.0
#define ROADWORKS 6.0
#define CLOSURE 7.0

// ---------------------------------------------------------------- 2D shapes

float box2(vec2 p, vec2 b, float r) {
  vec2 q = abs(p) - b + r;
  return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float seg(vec2 p, vec2 a, vec2 b) {
  vec2 e = b - a;
  vec2 w = p - a;
  return length(w - e * clamp(dot(w, e) / dot(e, e), 0.0, 1.0));
}

vec2 turn(vec2 p, float a) {
  float c = cos(a);
  float s = sin(a);
  return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

// Arc of radius r centred on angle mid, reaching halfAperture to each side.
float arc(vec2 p, float r, float mid, float halfAperture) {
  vec2 q = turn(p, 1.5707963 - mid);
  q.x = abs(q.x);
  vec2 sc = vec2(sin(halfAperture), cos(halfAperture));
  return sc.y * q.x > sc.x * q.y ? length(q - sc * r) : abs(length(q) - r);
}

float octagon(vec2 p, float r) {
  vec2 q = abs(p);
  return max(max(q.x, q.y), (q.x + q.y) * 0.70710678) - r;
}

float diamond(vec2 p, float halfSide, float r) {
  return box2(vec2(p.x + p.y, p.y - p.x) * 0.70710678, vec2(halfSide), r);
}

float smin(float a, float b, float k) {
  float h = max(k - abs(a - b), 0.0) / k;
  return min(a, b) - h * h * k * 0.25;
}

float shield(vec2 p) {
  vec2 q = vec2(abs(p.x), p.y);
  float side = q.y < 0.3 ? length(q - vec2(-0.72, 0.3)) - 1.66 : q.x - 0.94;
  float top = (q.y - 0.98 + 0.2 * smoothstep(0.0, 0.94, q.x)) * 0.97;
  return max(side, top);
}

float star5(vec2 p, float r, float inner) {
  const vec2 k1 = vec2(0.80901699, -0.58778525);
  const vec2 k2 = vec2(-0.80901699, -0.58778525);
  p.x = abs(p.x);
  p -= 2.0 * max(dot(k1, p), 0.0) * k1;
  p -= 2.0 * max(dot(k2, p), 0.0) * k2;
  p.x = abs(p.x);
  p.y -= r;
  vec2 ba = inner * vec2(-k1.y, k1.x) - vec2(0.0, 1.0);
  float h = clamp(dot(p, ba) / dot(ba, ba), 0.0, r);
  return length(p - ba * h) * sign(p.y * ba.x - p.x * ba.y);
}

// ----------------------------------------------------------- letters, digits

// Glyphs stand in y -1..1, about 1.1 wide. They return the distance to the
// pen's path; the caller subtracts the stroke's half width.

float digit(vec2 p, float n) {
  if (n < 0.5) return abs(length(vec2(p.x, max(abs(p.y) - 0.48, 0.0))) - 0.52);
  if (n < 1.5) {
    return min(seg(p, vec2(0.12, 1.0), vec2(0.12, -1.0)), seg(p, vec2(0.12, 1.0), vec2(-0.32, 0.62)));
  }
  if (n < 2.5) {
    float d = arc(p - vec2(0.0, 0.48), 0.52, 1.134, 1.833);
    d = min(d, seg(p, vec2(0.398, 0.146), vec2(-0.52, -1.0)));
    return min(d, seg(p, vec2(-0.52, -1.0), vec2(0.54, -1.0)));
  }
  if (n < 3.5) {
    return min(arc(p - vec2(-0.02, 0.5), 0.5, 0.524, 2.094), arc(p - vec2(-0.02, -0.48), 0.52, -0.524, 2.094));
  }
  if (n < 4.5) {
    float d = seg(p, vec2(0.24, 1.0), vec2(-0.58, -0.45));
    d = min(d, seg(p, vec2(-0.58, -0.45), vec2(0.6, -0.45)));
    return min(d, seg(p, vec2(0.24, 1.0), vec2(0.24, -1.0)));
  }
  if (n < 5.5) {
    float d = seg(p, vec2(0.45, 1.0), vec2(-0.36, 1.0));
    d = min(d, seg(p, vec2(-0.36, 1.0), vec2(-0.42, 0.06)));
    return min(d, arc(p - vec2(-0.04, -0.4), 0.6, -0.17, 2.44));
  }
  if (n < 6.5 || n > 8.5) {
    vec2 q = n > 8.5 ? -p : p;
    float d = abs(length(q - vec2(0.0, -0.46)) - 0.54);
    return min(d, seg(q, vec2(-0.468, -0.19), vec2(0.26, 1.0)));
  }
  if (n < 7.5) {
    return min(seg(p, vec2(-0.5, 1.0), vec2(0.52, 1.0)), seg(p, vec2(0.52, 1.0), vec2(-0.16, -1.0)));
  }
  return min(abs(length(p - vec2(0.0, 0.53)) - 0.47), abs(length(p - vec2(0.0, -0.47)) - 0.53));
}

float letterA(vec2 p) {
  p.x = abs(p.x);
  return min(seg(p, vec2(0.0, 1.0), vec2(0.58, -1.0)), seg(p, vec2(0.0, -0.4), vec2(0.38, -0.4)));
}

float letterP(vec2 p) {
  float d = seg(p, vec2(-0.48, -1.0), vec2(-0.48, 1.0));
  d = min(d, seg(p, vec2(-0.48, 1.0), vec2(0.0, 1.0)));
  d = min(d, seg(p, vec2(-0.48, 0.0), vec2(0.0, 0.0)));
  return min(d, arc(p - vec2(0.0, 0.5), 0.5, 0.0, 1.5708));
}

float letterE(vec2 p) {
  float d = seg(p, vec2(-0.45, -1.0), vec2(-0.45, 1.0));
  d = min(d, seg(vec2(p.x, abs(p.y)), vec2(-0.45, 1.0), vec2(0.48, 1.0)));
  return min(d, seg(p, vec2(-0.45, 0.0), vec2(0.34, 0.0)));
}

float letterG(vec2 p) {
  float d = arc(p - vec2(0.0, 0.44), 0.56, 1.75, 1.4);
  d = min(d, arc(p - vec2(0.0, -0.44), 0.56, -1.5708, 1.5708));
  d = min(d, seg(p, vec2(-0.56, 0.44), vec2(-0.56, -0.44)));
  d = min(d, seg(p, vec2(0.56, -0.44), vec2(0.56, -0.08)));
  return min(d, seg(p, vec2(0.56, -0.08), vec2(0.08, -0.08)));
}

// The upper bowl of an S down to its middle.
float halfS(vec2 p) {
  vec2 q = p - vec2(0.0, 0.5);
  return min(arc(q, 0.5, 1.95, 1.6), arc(q, 0.5, 3.93, 0.8));
}

float letterS(vec2 p) {
  return min(halfS(p), halfS(-p));
}

// Four letters centred on the origin: PARE or SIGA.
float word(vec2 p, bool go) {
  float cell = clamp(floor(p.x / 1.56 + 2.0), 0.0, 3.0);
  vec2 q = vec2(p.x - (cell - 1.5) * 1.56, p.y);
  if (go) {
    // The I is narrow, so this word sets its own spacing.
    if (p.x < -1.0) return letterS(p + vec2(1.9, 0.0));
    if (p.x < -0.5) return seg(p, vec2(-0.76, 1.0), vec2(-0.76, -1.0));
    if (p.x < 1.14) return letterG(p - vec2(0.36, 0.0));
    return letterA(p - vec2(1.94, 0.0));
  }
  if (cell < 0.5) return letterP(q);
  if (cell < 1.5) return letterA(q);
  if (cell < 2.5) return min(letterP(q), seg(q, vec2(0.0, 0.0), vec2(0.5, -1.0)));
  return letterE(q);
}

float number(vec2 p) {
  float count = uDigits.w;
  float cell = clamp(floor(p.x / 1.62 + 0.5 * count), 0.0, count - 1.0);
  float n = cell < 0.5 ? uDigits.x : (cell < 1.5 ? uDigits.y : uDigits.z);
  return digit(vec2(p.x - (cell - 0.5 * (count - 1.0)) * 1.62, p.y), n);
}

// ---------------------------------------------------------------- the plate

bool hasLimit() {
  return IS(SPEED_CAMERA) && uDigits.w > 0.5;
}

const vec2 LIMIT_CENTER = vec2(0.0, -0.27);
const vec2 TAG_CENTER = vec2(0.0, 0.83);

// The plate's outline, centred on the origin.
float outline(vec2 p) {
  if (IS(SPEED_CAMERA)) {
    if (hasLimit()) {
      float tag = box2(p - TAG_CENTER, vec2(0.5, 0.33), 0.1);
      return smin(length(p - LIMIT_CENTER) - 0.96, tag, 0.08);
    }
    return box2(p, vec2(0.98, 0.9), 0.17);
  }
  if (IS(POLICE)) return shield(p);
  if (IS(STOP_AND_GO)) return octagon(p, 1.0);
  if (IS(CLOSURE)) return length(p) - 1.03;
  return diamond(p, 0.83, 0.13);
}

// ---------------------------------------------------------------- the face

float ink(float d, float w) {
  return 1.0 - smoothstep(-w, w, d);
}

float cameraIcon(vec2 p) {
  float d = box2(p - vec2(0.0, -0.06), vec2(0.62, 0.4), 0.1);
  d = min(d, box2(p - vec2(-0.02, 0.36), vec2(0.27, 0.13), 0.06));
  d = max(d, -(abs(length(p - vec2(0.0, -0.06)) - 0.24) - 0.05));
  return max(d, -(length(p - vec2(0.45, 0.18)) - 0.06));
}

// A car seen from its side, nose towards -x, about 0.8 long, with its wheels
// resting on y = -0.22.
float car(vec2 p) {
  float d = box2(p, vec2(0.4, 0.125), 0.07);
  vec2 q = p - vec2(0.07, 0.17);
  float slope = dot(q - vec2(-0.16, 0.0), vec2(-0.87, 0.5));
  d = min(d, max(box2(q, vec2(0.25, 0.15), 0.05), slope));
  d = max(d, -max(box2(q - vec2(0.0, 0.01), vec2(0.18, 0.075), 0.02), slope + 0.07));
  vec2 w = vec2(abs(p.x) - 0.23, p.y + 0.12);
  d = max(d, -(length(w) - 0.135));
  return min(d, length(w) - 0.1);
}

// A car nosing into a hole of a broken road.
float potholeSymbol(vec2 p) {
  vec2 q = p - vec2(-0.13, -0.08);
  float hole = max(abs(q.x) * 0.9 + 0.35 * abs(q.y) - 0.225, abs(q.y) - 0.3);
  hole = min(hole, box2(turn(q - vec2(0.2, -0.02), 0.5), vec2(0.09, 0.07), 0.0));
  hole = min(hole, box2(turn(q + vec2(0.21, 0.04), 0.9), vec2(0.08, 0.07), 0.0));
  float road = max(p.y + 0.08, -hole);
  return min(road, car(turn(p - vec2(0.1, 0.09), -0.27) / 1.05) * 1.05);
}

float rock(vec2 p, float r, float a) {
  vec2 q = turn(p, a);
  vec2 k = turn(p, a + 0.95);
  return max(box2(q, vec2(r, r * 0.82), 0.02), box2(k, vec2(r * 0.92, r * 1.02), 0.02));
}

// A broken cliff shedding rocks over the road.
float landslideSymbol(vec2 p) {
  float cliff = dot(p - vec2(-0.3, 0.34), vec2(0.88, 0.475));
  cliff += 0.055 * (abs(fract(p.y * 3.1 + 0.2) - 0.5) * 4.0 - 1.0);
  float d = min(cliff * 0.85, p.y + 0.46);
  d = min(d, rock(p - vec2(-0.02, 0.5), 0.13, 0.3));
  d = min(d, rock(p - vec2(0.27, 0.2), 0.16, 1.0));
  d = min(d, rock(p - vec2(0.42, -0.22), 0.19, 0.55));
  return d;
}

// An eight-pointed burst with straight edges.
float burst(vec2 p, float r) {
  float a = (fract(atan(p.x, p.y) * 1.2732395 + 0.5) - 0.5) * 0.78539816;
  vec2 q = length(p) * vec2(cos(a), abs(sin(a)));
  const vec2 valley = 0.56 * vec2(0.92387953, 0.38268343);
  vec2 e = normalize(valley - vec2(1.0, 0.0));
  return dot(q - vec2(r, 0.0), vec2(e.y, -e.x));
}

// Two cars crumpled nose to nose under a burst.
float accidentSymbol(vec2 p) {
  float d = car(turn(vec2(abs(p.x), p.y) - vec2(0.37, -0.1), 0.2) / 0.82) * 0.82;
  d = max(d, 0.02 - abs(p.x));
  return min(d, burst(p - vec2(0.0, 0.42), 0.32));
}

// A worker shovelling a heap.
float worksSymbol(vec2 p) {
  p = (p - vec2(0.03, 0.03)) / 0.88;
  float d = length(p - vec2(-0.06, 0.53)) - 0.125;
  d = min(d, seg(p, vec2(-0.14, 0.27), vec2(-0.27, -0.03)) - 0.115);
  d = min(d, seg(p, vec2(-0.25, -0.05), vec2(-0.08, -0.24)) - 0.08);
  d = min(d, seg(p, vec2(-0.08, -0.24), vec2(-0.12, -0.5)) - 0.07);
  d = min(d, seg(p, vec2(-0.29, -0.05), vec2(-0.36, -0.28)) - 0.08);
  d = min(d, seg(p, vec2(-0.36, -0.28), vec2(-0.46, -0.46)) - 0.07);
  d = min(d, seg(p, vec2(-0.09, 0.28), vec2(0.03, 0.05)) - 0.055);
  d = min(d, seg(p, vec2(0.03, 0.05), vec2(0.2, 0.07)) - 0.05);
  d = min(d, seg(p, vec2(-0.08, 0.2), vec2(0.36, -0.16)) - 0.03);
  d = min(d, seg(p, vec2(0.35, -0.14), vec2(0.42, -0.21)) - 0.08);
  float heap = max(length((p - vec2(0.32, -0.56)) * vec2(0.8, 1.0)) - 0.26, -0.56 - p.y);
  return min(d, heap) * 0.88;
}

float hazardSymbol(vec2 p) {
  float t = clamp((p.y + 0.12) / 0.7, 0.0, 1.0);
  float bar = seg(p, vec2(0.0, 0.52), vec2(0.0, -0.08)) - mix(0.085, 0.15, t);
  return min(bar * 0.97, length(p - vec2(0.0, -0.46)) - 0.135);
}

// Printed color at p, with d the distance to the plate's outline and w the
// blur that antialiases the print.
vec3 face(vec2 p, float d, float w) {
  const vec3 white = vec3(0.96, 0.97, 0.97);
  const vec3 black = vec3(0.055, 0.06, 0.07);
  const vec3 red = vec3(0.83, 0.07, 0.09);

  if (IS(SPEED_CAMERA)) {
    if (hasLimit()) {
      vec3 c = mix(white, black, ink(cameraIcon((p - TAG_CENTER) * 1.75) / 1.75, w));
      float r = length(p - LIMIT_CENTER);
      c = mix(c, red, ink(abs(r - 0.78) - 0.115, w));
      float size = uDigits.w > 2.5 ? 0.235 : 0.34;
      float stroke = uDigits.w > 2.5 ? 0.2 : 0.21;
      return mix(c, black, ink((number((p - LIMIT_CENTER) / size) - stroke) * size, w));
    }
    vec3 c = mix(white, black, ink(abs(d + 0.13) - 0.03, w));
    c = mix(c, black, ink(cameraIcon((p + vec2(0.0, 0.1)) * 1.05) / 1.05, w));
    return mix(c, red, ink(length(p - vec2(0.0, -0.157)) - 0.11, w));
  }
  if (IS(POLICE)) {
    vec3 c = mix(vec3(0.05, 0.2, 0.62), white, ink(abs(d + 0.13) - 0.035, w));
    return mix(c, white, ink(star5(p - vec2(0.0, 0.06), 0.62, 0.45), w));
  }
  if (IS(STOP_AND_GO)) {
    vec3 c = mix(vec3(0.02, 0.5, 0.24), red, ink(-p.y, w));
    c = mix(c, white, ink(min(-d - 0.13, abs(p.y) - 0.035), w));
    float size = 0.19;
    float text = p.y > 0.0 ? word((p - vec2(0.0, 0.4)) / size, false) : word((p + vec2(0.0, 0.4)) / size, true);
    return mix(c, white, ink((text - 0.21) * size, w));
  }
  if (IS(CLOSURE)) {
    vec3 c = mix(red, white, ink(-d - 0.11, w));
    return mix(c, white, ink(box2(p, vec2(0.66, 0.17), 0.03), w));
  }

  vec3 ground = vec3(1.0, 0.78, 0.03);
  float symbol;
  if (IS(POTHOLE)) {
    symbol = max(potholeSymbol(p), d + 0.24);
  } else if (IS(LANDSLIDE)) {
    symbol = max(landslideSymbol(p), d + 0.24);
  } else if (IS(ACCIDENT)) {
    ground = vec3(1.0, 0.42, 0.55);
    symbol = accidentSymbol(p);
  } else if (IS(ROADWORKS)) {
    ground = vec3(1.0, 0.47, 0.04);
    symbol = worksSymbol(p);
  } else {
    symbol = hazardSymbol(p);
  }
  return mix(ground, black, ink(min(symbol, abs(d + 0.14) - 0.03), w));
}

// ---------------------------------------------------------------- the solid

float cylinderY(vec3 p, float r, float halfHeight) {
  vec2 d = vec2(length(p.xz) - r, abs(p.y) - halfHeight);
  return min(max(d.x, d.y), 0.0) + length(max(d, 0.0));
}

float box3(vec3 p, vec3 b, float r) {
  vec3 q = abs(p) - b + r;
  return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r;
}

float plate(vec3 p) {
  const float bevel = 0.03;
  float d2 = outline(p.xy - vec2(0.0, CENTER_Y));
  // The rim stands proud of the printed face.
  float z = p.z - PLATE_Z;
  float recess = z > 0.0 ? 0.03 * smoothstep(-RIM + 0.015, -RIM - 0.015, d2) : 0.0;
  vec2 q = vec2(d2, abs(z) - PLATE_HALF + recess) + bevel;
  return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - bevel;
}

// Post, base and the two rails that hold the plate.
float steel(vec3 p) {
  float top = CENTER_Y + 0.62;
  float d = cylinderY(p - vec3(0.0, 0.5 * top, 0.0), 0.075, 0.5 * top - 0.02) - 0.015;
  d = min(d, cylinderY(p - vec3(0.0, 0.035, 0.0), 0.23, 0.02) - 0.015);
  d = min(d, cylinderY(p - vec3(0.0, 0.11, 0.0), 0.12, 0.05) - 0.015);
  vec3 q = vec3(p.x, abs(p.y - CENTER_Y) - 0.4, p.z - 0.075);
  return min(d, box3(q, vec3(0.44, 0.05, 0.05), 0.012));
}

// x: distance, y: material (1 plate, 2 steel).
vec2 map(vec3 p) {
  float a = plate(p);
  float b = steel(p);
  return a < b ? vec2(a, 1.0) : vec2(b, 2.0);
}

vec3 normalAt(vec3 p) {
  const vec2 k = vec2(1.0, -1.0);
  const float e = 0.004;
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
  for (int i = 1; i <= 3; i++) {
    float h = 0.07 * float(i);
    o += (h - map(p + n * h).x) * weight;
    weight *= 0.6;
  }
  return clamp(1.0 - 2.4 * o, 0.0, 1.0);
}

// ---------------------------------------------------------------- lighting

// From the sign's frame to the world's, and back.
vec3 toWorld(vec3 v) {
  float c = cos(uAngle);
  float s = sin(uAngle);
  return vec3(c * v.x - s * v.z, v.y, s * v.x + c * v.z);
}

vec3 toSign(vec3 v) {
  float c = cos(uAngle);
  float s = sin(uAngle);
  return vec3(c * v.x + s * v.z, v.y, -s * v.x + c * v.z);
}

// What bare metal mirrors: a pale sky with a bright band, a darker road.
float surroundings(vec3 r) {
  float sky = mix(0.34, 0.86, smoothstep(-0.35, 0.3, r.y));
  sky += 0.5 * smoothstep(0.35, 0.0, abs(r.y - 0.45)) * smoothstep(0.5, -0.6, r.x);
  return sky;
}

vec3 metal(vec3 p, vec3 n, vec3 rd, vec3 light, vec3 tint) {
  float diffuse = clamp(dot(n, light), 0.0, 1.0);
  float glint = pow(clamp(dot(n, normalize(light - rd)), 0.0, 1.0), 40.0);
  vec3 day = tint * (0.18 + 0.42 * diffuse + 0.55 * surroundings(reflect(rd, n))) + 0.45 * glint;
  vec3 night = tint * vec3(0.86, 0.94, 1.1) * (0.24 + 0.34 * diffuse + 0.18 * surroundings(reflect(rd, n))) + 0.3 * glint;
  return mix(day, night, uDark);
}

// One ray, premultiplied.
vec4 trace(vec2 frag, float unit, vec3 eye, vec3 forward, vec3 up) {
  vec2 uv = vec2(frag.x - 0.5 * uSize.x, uSize.y * (1.0 - uFoot) - frag.y) * unit;
  vec3 worldRay = normalize(forward * EYE_DISTANCE + vec3(uv.x, 0.0, 0.0) + up * uv.y);
  vec3 ro = toSign(eye);
  vec3 rd = toSign(worldRay);

  // Only the box around the sign is marched.
  vec3 inv = 1.0 / (rd + vec3(1e-6));
  vec3 a = (vec3(-1.2, 0.0, -0.3) - ro) * inv;
  vec3 b = (vec3(1.2, CENTER_Y + 1.22, 0.32) - ro) * inv;
  vec3 lo = min(a, b);
  vec3 hi = max(a, b);
  float t = max(max(lo.x, lo.y), lo.z);
  float end = min(min(hi.x, hi.y), hi.z);

  float material = 0.0;
  if (t < end) {
    for (int i = 0; i < 72; i++) {
      vec2 h = map(ro + rd * t);
      if (h.x < 0.0015) {
        material = h.y;
        break;
      }
      t += h.x * 0.9;
      if (t > end) break;
    }
  }

  if (material < 0.5) {
    if (worldRay.y > -1e-4) return vec4(0.0);
    vec3 g = eye - worldRay * (eye.y / worldRay.y);
    float r = length(g.xz);
    float alpha = 0.5 * (1.0 - smoothstep(0.12, 0.5, r));
    return vec4(0.0, 0.0, 0.0, alpha);
  }

  vec3 p = ro + rd * t;
  vec3 n = normalAt(p);
  vec3 wn = toWorld(n);
  vec3 light = normalize(vec3(-0.4, 0.7, 0.95));
  float ao = occlusion(p, n);
  vec3 color;

  vec2 q = p.xy - vec2(0.0, CENTER_Y);
  float d = outline(q);
  if (material < 1.5 && p.z > PLATE_Z && d < -RIM) {
    float facing = clamp(-dot(n, rd), 0.0, 1.0);
    vec3 print = face(q, d, 0.75 * unit / max(abs(rd.z), 0.35));
    float diffuse = clamp(dot(wn, light), 0.0, 1.0);
    // Sheen of the film, sliding over the plate as it turns.
    float gloss = pow(clamp(dot(toWorld(reflect(rd, n)), normalize(vec3(-0.35, 0.5, 0.8))), 0.0, 1.0), 6.0);
    vec3 day = print * (0.56 + 0.56 * diffuse) + 0.07 * gloss;
    // At night the film sends the headlights straight back.
    vec3 night = print * (0.42 + 0.66 * smoothstep(0.0, 0.8, facing)) + 0.03 * gloss;
    night *= 1.0 - 0.12 * dot(q, q);
    color = mix(day, night, uDark) * mix(0.8, 1.0, ao);
  } else if (material < 1.5) {
    // Brushed aluminium, a touch darker towards the ground.
    float brushed = 0.025 * sin(q.y * 95.0 + 3.0 * sin(q.y * 31.0));
    color = metal(p, wn, worldRay, light, vec3(0.8, 0.82, 0.85) * (0.96 + brushed + 0.1 * q.y));
    color *= mix(0.35, 1.0, ao);
  } else {
    color = metal(p, wn, worldRay, light, vec3(0.62, 0.65, 0.69));
    color *= mix(0.3, 1.0, ao);
    // The plate shades the top of the post.
    color *= 1.0 - 0.38 * smoothstep(0.5, 1.15, p.y) * smoothstep(-0.06, 0.06, p.z);
  }
  return vec4(clamp(color, 0.0, 1.0), 1.0);
}

void main() {
  float unit = VIEW_HEIGHT / uSize.y;
  vec3 eye = EYE_DISTANCE * vec3(0.0, sin(PITCH), cos(PITCH));
  vec3 forward = -eye / EYE_DISTANCE;
  vec3 up = vec3(0.0, cos(PITCH), -sin(PITCH));

  // Four samples on a rotated grid.
  vec2 frag = FlutterFragCoord().xy;
  vec4 sum = trace(frag + vec2(-0.125, -0.375), unit, eye, forward, up);
  sum += trace(frag + vec2(0.375, -0.125), unit, eye, forward, up);
  sum += trace(frag + vec2(0.125, 0.375), unit, eye, forward, up);
  sum += trace(frag + vec2(-0.375, 0.125), unit, eye, forward, up);
  fragColor = sum * 0.25;
}
