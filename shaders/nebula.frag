#version 460 core
#include <flutter/runtime_effect.glsl>

precision highp float;

// The background behind every screen. Three passes:
//   uMode 0: dark theme nebula (opaque). Soft clouds with no hard edges, so
//            the app renders it into a small image and scales it up: cheap
//            enough to animate on 120 Hz phones.
//   uMode 1: dark theme starfield (transparent, crisp), baked once.
//   uMode 2: light theme sunrise haze (opaque), drawn like the nebula.
uniform vec2 uSize;
uniform float uTime;
uniform vec2 uOffset; // unused by the app (parallax is applied when drawing)
uniform float uIntensity; // 0..1 nebula brightness
uniform float uMode;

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
  return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
             mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
  float v = 0.0;
  float a = 0.5;
  mat2 m = mat2(1.6, 1.2, -1.2, 1.6);
  for (int i = 0; i < 5; i++) {
    v += a * noise(p);
    p = m * p;
    a *= 0.5;
  }
  return v;
}

// One layer of still stars: a few cells of a grid hold a star.
float starLayer(vec2 uv, float scale, float density, float sharp) {
  vec2 g = uv * scale;
  vec2 id = floor(g);
  vec2 f = fract(g) - 0.5;
  float h = hash(id);
  if (h < density) {
    return 0.0;
  }
  vec2 o = vec2(hash(id + 3.1), hash(id + 7.7)) - 0.5;
  float d = length(f - o * 0.7);
  float core = smoothstep(sharp, 0.0, d);
  float halo = smoothstep(0.32, 0.0, d) * 0.10;
  return (core + halo) * (0.35 + 0.65 * (h - density) / (1.0 - density));
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 p = frag / uSize;
  vec2 uv = frag / uSize.y;

  if (uMode > 0.5) {
    float s = starLayer(uv, 96.0, 0.950, 0.06) * 0.55
            + starLayer(uv + 7.0, 48.0, 0.968, 0.07) * 0.85
            + starLayer(uv + 19.0, 22.0, 0.986, 0.08) * 1.15;
    // Cool blue-white to warm pink, like real star colours.
    float hue = hash(floor(uv * 48.0) + 2.0);
    vec3 tint = mix(vec3(0.78, 0.86, 1.0), vec3(1.0, 0.84, 0.94), hue);
    float a = clamp(s * 0.85, 0.0, 1.0);
    fragColor = vec4(tint * a, a);
    return;
  }

  if (uMode > 1.5) {
    // Light theme: warm paper with a slow sunrise haze in the logo's
    // colours (peach, mustard, a little leaf green). Low contrast so the
    // shop stays easy to read.
    float tw = uTime * 0.025;
    vec3 paper = mix(vec3(0.984, 0.965, 0.937), vec3(0.957, 0.922, 0.867), p.y);
    vec2 qw = uv * 1.25;
    vec2 ww = vec2(fbm(qw + vec2(tw, -tw * 0.5)), fbm(qw + vec2(4.1, 2.3) - tw));
    float nw = fbm(qw + 2.2 * ww);
    vec3 peach = vec3(0.973, 0.812, 0.667);
    vec3 mustard = vec3(0.949, 0.800, 0.520);
    vec3 leaf = vec3(0.800, 0.851, 0.690);
    vec3 haze = mix(peach, mustard, smoothstep(0.35, 0.75, ww.x));
    haze = mix(haze, leaf, smoothstep(0.55, 0.90, ww.y * nw * 1.6) * 0.6);
    vec3 cw = mix(paper, haze, smoothstep(0.35, 0.85, nw) * 0.30 * uIntensity);
    // A soft sun glow at the top right, breathing slowly like the logo's sun.
    float asp = uSize.x / uSize.y;
    vec2 pw = vec2(p.x * asp, p.y);
    float breathe = 0.88 + 0.12 * sin(uTime * 0.4);
    cw = mix(cw, vec3(1.0, 0.862, 0.620),
             smoothstep(0.70, 0.0, length(pw - vec2(0.84 * asp, 0.06))) * 0.38 * breathe);
    // Cooler leaf-green light at the bottom left.
    cw = mix(cw, leaf, smoothstep(0.65, 0.0, length(pw - vec2(0.08 * asp, 0.98))) * 0.22);
    fragColor = vec4(cw, 1.0);
    return;
  }

  float t = uTime * 0.03;

  // Base: near-black with a trace of indigo towards the bottom.
  vec3 col = mix(vec3(0.016, 0.018, 0.034), vec3(0.040, 0.026, 0.080), p.y);

  // Clouds: two rounds of domain warping give slow, flowing filaments.
  vec2 q = uv * 1.4;
  vec2 w = vec2(fbm(q + vec2(t, -t * 0.6)), fbm(q + vec2(5.2, 1.3) - t));
  vec2 w2 = vec2(fbm(q + 3.0 * w + vec2(1.7, 9.2) + t * 0.4),
                 fbm(q + 3.0 * w + vec2(8.3, 2.8) - t * 0.3));
  float n = fbm(q + 2.6 * w2);

  vec3 indigo = vec3(0.20, 0.13, 0.70);
  vec3 violet = vec3(0.49, 0.23, 0.93);
  vec3 magenta = vec3(0.86, 0.28, 0.92);
  vec3 cyan = vec3(0.16, 0.72, 0.92);
  vec3 neb = mix(indigo, violet, smoothstep(0.30, 0.70, n));
  neb = mix(neb, magenta, smoothstep(0.55, 0.95, w2.x * n * 1.7));
  neb = mix(neb, cyan, smoothstep(0.60, 0.95, w2.y * n * 1.6) * 0.55);
  float mask = smoothstep(0.28, 0.80, n);

  // Dark dust lanes drifting through the clouds.
  float dust = smoothstep(0.45, 0.78, fbm(q * 2.3 - w * 1.5 + t * 0.2));
  col += neb * mask * 0.60 * uIntensity * (1.0 - 0.40 * dust);

  // A glowing heart where the clouds are densest.
  col += magenta * pow(max(n - 0.55, 0.0) * 2.2, 3.0) * 0.55 * uIntensity;

  // Soft orbiting glow orbs that breathe slowly.
  vec2 c1 = vec2(0.25 + 0.08 * sin(uTime * 0.21), 0.18 + 0.05 * cos(uTime * 0.17));
  vec2 c2 = vec2(0.85 + 0.06 * cos(uTime * 0.13), 0.72 + 0.07 * sin(uTime * 0.19));
  float aspect = uSize.x / uSize.y;
  vec2 pa = vec2(p.x * aspect, p.y);
  float breathe = 0.85 + 0.15 * sin(uTime * 0.35);
  col += violet * 0.16 * breathe *
         smoothstep(0.55, 0.0, length(pa - vec2(c1.x * aspect, c1.y)));
  col += magenta * 0.11 * (1.9 - breathe) *
         smoothstep(0.50, 0.0, length(pa - vec2(c2.x * aspect, c2.y)));

  // Vignette.
  float v = smoothstep(1.15, 0.25, length(p - vec2(0.5, 0.45)));
  col *= mix(0.55, 1.0, v);

  fragColor = vec4(col, 1.0);
}
