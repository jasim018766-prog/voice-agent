shader_type spatial;
render_mode cull_disabled;
// Painted ship steel. Object-space metres, so merged meshes weather consistently.

uniform vec3 paint : source_color = vec3(0.8);
uniform bool vertex_paint = false;
uniform float roughness_paint = 0.5;
uniform float wear = 0.5;
uniform float plates = 1.0;
uniform bool has_rust = false;
uniform sampler2D rust_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grime_noise : filter_linear_mipmap, repeat_enable;

varying vec3 op;
varying vec3 on;
varying vec3 tint;

void vertex() {
	op = VERTEX;
	on = NORMAL;
	tint = COLOR.rgb;
}

void fragment() {
	vec3 base = vertex_paint ? pow(tint, vec3(2.2)) : paint;
	vec3 w = abs(on);
	float upright = 1.0 - smoothstep(0.6, 0.9, w.y);
	float along = w.x > w.z ? op.z : op.x;
	vec2 uv = upright > 0.5 ? vec2(along, op.y) : op.xz;
	float broad = texture(grime_noise, uv / 23.0).r;
	float fine = texture(grime_noise, uv / 4.3 + 0.37).r;
	float run = texture(grime_noise, vec2(along / 5.0, op.y / 90.0)).r;
	float drip = texture(grime_noise, vec2(along / 1.3, op.y / 28.0) + 0.5).r;
	float patches = smoothstep(1.28 - wear * 0.3, 1.5 - wear * 0.2, broad + fine * 0.85);
	float streaks = upright * smoothstep(0.56, 0.78, run) * smoothstep(0.45, 0.8, drip) * wear;
	float rust = clamp(patches + streaks * 0.85, 0.0, 1.0);
	vec3 rust_col = vec3(0.17, 0.055, 0.018) * (0.6 + fine);
	if (has_rust) {
		rust_col = texture(rust_map, uv / 3.5).rgb * vec3(0.9, 0.75, 0.65);
	}
	vec3 col = base * (0.82 + 0.3 * broad) * (0.92 + 0.16 * fine);
	col = mix(col, rust_col, rust * 0.9);
	// Welded plate seams.
	float seam = 0.0;
	if (upright > 0.5 && plates > 0.5) {
		float y = fract(op.y / 2.4);
		float x = fract(along / 8.0 + floor(op.y / 2.4) * 0.5);
		seam = max(1.0 - step(0.018, y), 1.0 - step(0.005, x));
	}
	col *= 1.0 - seam * 0.28;
	ALBEDO = col;
	ROUGHNESS = clamp(mix(roughness_paint + (fine - 0.5) * 0.2, 0.9, rust), 0.1, 1.0);
	METALLIC = 0.12 * (1.0 - rust);
}
