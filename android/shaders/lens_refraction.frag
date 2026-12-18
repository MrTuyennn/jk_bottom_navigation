#version 460 core
// The page behind the Android tab bar, seen through the held lens: bent and split into a
// spectrum near the rim, nearly straight and a little soft in the middle.
// Same optics as the Metal shader in ios/.../LensRefraction.swift.
#include <flutter/runtime_effect.glsl>

uniform vec2 u_size;    // Set by the engine: size of the backdrop, in pixels.
uniform vec4 u_lens;    // Lens left, top, width, height, in pixels of the backdrop.
uniform vec4 u_params;  // Hold 0..1, device pixel ratio, band width (dp), spread (dp).
uniform sampler2D u_input;

out vec4 frag_color;

// The input is the frosted page, which only exists inside the lens (the filter's clip), so reads
// are kept inside it: outside they would be transparent black.
vec3 page(vec2 p) {
  p = clamp(p, u_lens.xy + 1.0, u_lens.xy + u_lens.zw - 1.0);
  return texture(u_input, clamp(p / u_size, vec2(0.0), vec2(1.0))).rgb;
}

// Weight of each channel at position w of the spectrum (0 red ... 1 violet).
vec3 spectrum(float w) {
  vec3 c = clamp(1.0 - abs(vec3(w) - vec3(0.08, 0.5, 0.9)) * 2.4, 0.0, 1.0);
  c.r += 0.35 * clamp(1.0 - abs(w - 1.0) * 5.0, 0.0, 1.0);
  return c;
}

void main() {
  float dpr = u_params.y;
  float band = u_params.z * dpr;
  float spread = u_params.w * dpr;

  vec2 p = FlutterFragCoord().xy;
  vec2 half_size = u_lens.zw * 0.5;
  vec2 centre = u_lens.xy + half_size;
  vec2 q = p - centre;
  float r = half_size.y;
  vec2 v = vec2(max(abs(q.x) - (half_size.x - r), 0.0), abs(q.y));
  float len = length(v);
  float depth = r - len;
  if (depth <= 0.0) {
    frag_color = vec4(0.0);
    return;
  }

  vec2 sgn = vec2(q.x < 0.0 ? -1.0 : 1.0, q.y < 0.0 ? -1.0 : 1.0);
  vec2 n = len > 0.0001 ? sgn * v / len : vec2(0.0, sgn.y);
  vec2 tangent = vec2(-n.y, n.x);

  vec2 straight = centre + q / 1.06;
  vec3 middle = vec3(0.0);
  for (int i = 0; i < 16; i++) {
    float angle = float(i) * 2.39996;
    vec2 offset = vec2(cos(angle), sin(angle)) * 3.0 * dpr * sqrt((float(i) + 0.5) / 16.0);
    middle += page(straight + offset);
  }
  middle /= 16.0;

  float t = clamp(depth / band, 0.0, 1.0);
  vec3 colour = middle;
  if (t < 1.0) {
    vec3 sum = vec3(0.0);
    vec3 weight = vec3(0.0);
    for (int i = 0; i < 12; i++) {
      float w = float(i) / 11.0;
      float from = -spread * (0.3 + w);
      float t2 = t * t;
      float t3 = t2 * t;
      float source_depth = (2.0 * t3 - 3.0 * t2 + 1.0) * from + (t3 - 2.0 * t2 + t) * 0.12 * band
          + (-2.0 * t3 + 3.0 * t2) * band + (t3 - t2) * band;
      vec2 at = p + n * (depth - source_depth) + tangent * (w - 0.5) * 3.0 * dpr * (1.0 - t);
      vec3 k = spectrum(w);
      sum += page(at) * k;
      weight += k;
    }
    colour = mix(sum / weight, middle, smoothstep(0.7, 1.0, t));
  }

  float alpha = smoothstep(0.0, 0.8 * dpr, depth) * u_params.x;
  frag_color = vec4(colour * alpha, alpha);
}
