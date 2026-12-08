shader_type sky;
// Daytime uses photographed HDR skies. Dusk and night are computed (sunset colours,
// stars, moon), which also covers builds without the photographs.

uniform float photo = 0.0;      // share of the photograph
uniform sampler2D pano_a : filter_linear, repeat_enable;
uniform sampler2D pano_b : filter_linear, repeat_enable;
uniform float blend = 0.0;
uniform float turn_a = 0.0;
uniform float turn_b = 0.0;
uniform float gain_a = 1.0;
uniform float gain_b = 1.0;
uniform vec3 sun_dir = vec3(0.4, 0.5, 0.3);
uniform float cover = 0.45;
uniform float drift = 0.0;
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;

float stars(vec3 d) {
	vec3 c = floor(d * 260.0);
	float h = fract(sin(dot(c, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	return step(0.9972, h) * fract(h * 913.0);
}

vec3 computed(vec3 d) {
	vec3 s = normalize(sun_dir);
	float day = smoothstep(-0.12, 0.18, s.y);
	float dusk = (1.0 - smoothstep(0.0, 0.38, abs(s.y))) * smoothstep(-0.2, 0.0, s.y);
	float up = clamp(d.y, 0.0, 1.0);
	vec3 zenith = mix(vec3(0.003, 0.006, 0.016), vec3(0.08, 0.2, 0.45), day);
	vec3 horizon = mix(vec3(0.012, 0.02, 0.038), vec3(0.5, 0.6, 0.72), day);
	float toward = pow(max(dot(normalize(vec3(d.x, 0.0, d.z)), normalize(vec3(s.x, 0.0, s.z))), 0.0), 3.0);
	horizon = mix(horizon, vec3(0.9, 0.36, 0.1), dusk * (0.35 + 0.65 * toward));
	vec3 col = mix(horizon, zenith, pow(up, 0.45));
	float storm = smoothstep(0.55, 0.95, cover);
	col = mix(col, vec3(0.2, 0.23, 0.27) * (0.1 + day), storm * 0.8);
	float clear = 1.0 - storm * 0.92;
	float sd = max(dot(d, s), 0.0);
	vec3 sun_col = vec3(1.0, 0.5, 0.18);
	col += sun_col * (pow(sd, 900.0) * 3.0 + pow(sd, 40.0) * 0.3 + pow(sd, 6.0) * 0.1) * clear * smoothstep(-0.08, 0.02, s.y);
	col += sun_col * step(0.99985, sd) * 12.0 * clear * smoothstep(-0.02, 0.02, s.y);
	float night = 1.0 - day;
	col += vec3(stars(d)) * night * (1.0 - cover) * smoothstep(0.03, 0.2, d.y);
	float md = dot(d, normalize(vec3(-s.x, abs(s.y) * 0.7 + 0.25, -s.z)));
	col += vec3(0.75, 0.8, 0.9) * (smoothstep(0.99988, 0.99993, md) + pow(max(md, 0.0), 200.0) * 0.05) * night * clear;
	if (d.y > 0.0) {
		vec2 uv = d.xz / (d.y + 0.12);
		float a = texture(clouds, uv * 0.11 + vec2(drift)).r;
		float n = a * 0.72 + texture(clouds, uv * 0.37 - vec2(drift * 1.7, 0.0)).r * 0.38;
		float density = smoothstep(1.0 - cover * 0.85, 1.22 - cover * 0.6, n);
		vec3 cloud = mix(vec3(0.016, 0.022, 0.036), vec3(0.78, 0.8, 0.84), day);
		cloud = mix(cloud, vec3(0.95, 0.4, 0.18), dusk * (0.4 + 0.6 * toward));
		cloud *= 0.55 + 0.6 * clamp(1.3 - a * 1.2, 0.0, 1.0);
		col = mix(col, cloud, density * smoothstep(0.0, 0.12, d.y));
	} else {
		col = mix(horizon * 0.7, vec3(0.01, 0.035, 0.05) * (0.2 + day), clamp(-d.y * 6.0, 0.0, 1.0));
	}
	return col;
}

void sky() {
	vec3 d = EYEDIR;
	vec3 col = vec3(0.0);
	if (photo < 0.999) {
		col = computed(d);
	}
	if (photo > 0.001) {
		float u = atan(d.x, -d.z) / 6.28318530718 + 0.5;
		float v = min(acos(clamp(d.y, 0.0, 1.0)) / 3.14159265359, 0.497);
		vec3 a = textureLod(pano_a, vec2(u + turn_a, v), 0.0).rgb * gain_a;
		vec3 b = textureLod(pano_b, vec2(u + turn_b, v), 0.0).rgb * gain_b;
		vec3 p = mix(a, b, blend) * mix(1.0, 0.45, clamp(-d.y * 5.0, 0.0, 1.0));
		col = mix(col, p, photo);
	}
	COLOR = col;
}
