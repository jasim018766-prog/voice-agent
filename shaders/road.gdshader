shader_type spatial;
render_mode cull_disabled;
// UV.x = distance from the road centre in metres (signed), UV.y = distance along the road in metres.
uniform float half_w = 5.0;
uniform int mode = 2;   // 0 plain, 1 edge lines, 2 + dashed centre line, 3 + double yellow centre
varying vec3 wp;

float hs(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hs(i), hs(i + vec2(1.0, 0.0)), f.x), mix(hs(i + vec2(0.0, 1.0)), hs(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float lat = UV.x;
	float along = UV.y;
	float edge = half_w - abs(lat);
	float n = vn(wp.xz * 0.5) * 0.45 + vn(wp.xz * 2.7) * 0.3 + hs(floor(wp.xz * 18.0)) * 0.25;
	vec3 col = vec3(0.17, 0.175, 0.18) * (0.75 + 0.5 * n);
	// patches and tyre-polished tracks
	col *= 0.92 + 0.12 * smoothstep(0.55, 0.75, vn(wp.xz * 0.13));
	float track = abs(fract((lat + half_w) / 3.3 + 0.5) - 0.5);
	col *= 1.0 - 0.10 * smoothstep(0.30, 0.0, abs(track - 0.25));
	if (mode >= 1) {
		if (edge > 0.30 && edge < 0.43) col = mix(col, vec3(0.82), 0.75);
	}
	if (mode == 2) {
		if (abs(lat) < 0.08 && fract(along / 7.0) < 0.45) col = mix(col, vec3(0.88), 0.85);
	}
	if (mode >= 3) {
		if (abs(abs(lat) - 0.14) < 0.055) col = mix(col, vec3(0.9, 0.74, 0.18), 0.9);
	}
	if (edge < 0.28) col = mix(col, vec3(0.50, 0.49, 0.47) * (0.8 + 0.3 * n), 0.9);  // kerb
	ALBEDO = col;
	ROUGHNESS = 0.9;
	SPECULAR = 0.25;
}
