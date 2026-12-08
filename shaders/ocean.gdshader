shader_type spatial;
render_mode cull_back, depth_draw_opaque;

#include "res://shaders/waves.gdshaderinc"

uniform sampler2D ripples : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D foam_noise : filter_linear_mipmap, repeat_enable;
uniform vec3 deep_color : source_color = vec3(0.02, 0.065, 0.082);
uniform vec3 shallow_color : source_color = vec3(0.045, 0.16, 0.16);
uniform float daylight = 1.0;
uniform vec2 ship_forward = vec2(0.0, -1.0);
uniform float ship_speed = 0.0;
uniform float half_length = 95.0;
uniform float half_beam = 15.0;
uniform vec4 trail[24]; // x, z, age 0..1, width
uniform int trail_count = 0;

varying vec2 wpos;
varying vec3 wnormal;
varying float crest_h;
varying float dist_cam;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wpos = w.xz;
	dist_cam = length(w - CAMERA_POSITION_WORLD);
	vec3 disp;
	vec3 n;
	float crest;
	ocean(w.xz + world_offset, length(w.xz), disp, n, crest);
	VERTEX += disp;
	wnormal = n;
	crest_h = crest;
}

float wake_foam(vec2 p) {
	float f = 0.0;
	for (int i = 0; i < trail_count - 1; i++) {
		vec2 a = trail[i].xy;
		vec2 ab = trail[i + 1].xy - a;
		float t = clamp(dot(p - a, ab) / max(dot(ab, ab), 0.01), 0.0, 1.0);
		float d = length(p - a - ab * t);
		float age = mix(trail[i].z, trail[i + 1].z, t);
		float width = mix(trail[i].w, trail[i + 1].w, t);
		float core = 1.0 - smoothstep(width * 0.35, width, d);
		float arm = 1.0 - smoothstep(0.0, 4.0 + age * 10.0, abs(d - width * 2.1));
		f = max(f, (core + arm * 0.45) * (1.0 - age));
	}
	return f;
}

void fragment() {
	vec2 p = wpos + world_offset;
	vec3 r1 = texture(ripples, p / 64.0 + wtime * vec2(0.018, 0.011)).xyz * 2.0 - 1.0;
	vec3 r2 = texture(ripples, p / 16.0 - wtime * vec2(0.031, 0.047)).xyz * 2.0 - 1.0;
	vec3 r3 = texture(ripples, p / 256.0 + wtime * vec2(-0.004, 0.006)).xyz * 2.0 - 1.0;
	float strength = 0.28 + 0.2 * sea_scale;
	float far = 1.0 - smoothstep(300.0, 2500.0, dist_cam);
	vec2 detail = (r1.xy * 0.8 + r2.xy * 0.55 * far + r3.xy * 0.7) * strength * (0.35 + 0.65 * far);
	vec3 n = normalize(wnormal + vec3(detail.x, 0.0, detail.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	vec2 side = vec2(-ship_forward.y, ship_forward.x);
	vec2 local = vec2(dot(wpos, side), dot(wpos, ship_forward));
	float hull = length(vec2(local.x / (half_beam + 2.0), local.y / (half_length + 3.0)));
	float moving = clamp(ship_speed / 8.0, 0.0, 1.0);
	float foam = (1.0 - smoothstep(0.95, 1.12 + 0.35 * moving, hull)) * (0.25 + 0.75 * moving);
	if (local.y < 0.0 && dot(wpos, wpos) < 640000.0) {
		foam = max(foam, wake_foam(wpos));
	}
	float breakup = texture(foam_noise, p / 32.0 + wtime * 0.012).r * texture(foam_noise, p / 8.0 - wtime * 0.02).r;
	// Whitecaps only in patches, so they do not repeat with the wave pattern.
	float patch = smoothstep(0.45, 0.75, texture(foam_noise, p / 512.0 + wtime * 0.002).r);
	float wobble = (texture(foam_noise, p / 128.0).r - 0.5) * 0.7;
	float caps = smoothstep(0.6, 1.0, crest_h / max(sea_scale, 0.3) + wobble) * smoothstep(1.2, 2.2, sea_scale) * patch;
	foam = clamp((foam + caps) * smoothstep(0.08, 0.42, breakup) * 1.6, 0.0, 1.0);

	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float lift = clamp(crest_h * 0.45 + 0.25, 0.0, 1.0);
	vec3 water = mix(deep_color, shallow_color, lift * facing);
	// Fine lace inside the foam so it does not read as flat white blobs.
	float lace = texture(foam_noise, p / 3.0 + wtime * 0.03).r;
	foam *= smoothstep(0.15, 0.75, lace + foam * 0.35);
	ALBEDO = mix(water, vec3(0.62, 0.68, 0.7), foam);
	ROUGHNESS = mix(mix(0.3, 0.09, far), 0.9, foam);
	METALLIC = 0.0;
	SPECULAR = 0.5;
	EMISSION = shallow_color * lift * lift * 0.12 * daylight;
}
