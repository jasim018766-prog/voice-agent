shader_type sky;

uniform vec3 sun_dir = vec3(0.4, 0.5, 0.3);
uniform float cover = 0.45;
uniform float drift = 0.0;
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;

float stars(vec3 d) {
	vec3 c = floor(d * 260.0);
	float h = fract(sin(dot(c, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	return step(0.9972, h) * fract(h * 913.0);
}

void sky() {
	vec3 d = EYEDIR;
	vec3 s = normalize(sun_dir);
	float day = smoothstep(-0.12, 0.18, s.y);
	float dusk = (1.0 - smoothstep(0.0, 0.38, abs(s.y))) * smoothstep(-0.2, 0.0, s.y);
	float up = clamp(d.y, 0.0, 1.0);
	vec3 zenith = mix(vec3(0.004, 0.007, 0.018), vec3(0.09, 0.24, 0.55), day);
	vec3 horizon = mix(vec3(0.018, 0.028, 0.05), vec3(0.55, 0.68, 0.8), day);
	float toward = pow(max(dot(normalize(vec3(d.x, 0.0, d.z)), normalize(vec3(s.x, 0.0, s.z))), 0.0), 3.0);
	horizon = mix(horizon, vec3(0.98, 0.45, 0.16), dusk * (0.3 + 0.7 * toward));
	vec3 col = mix(horizon, zenith, pow(up, 0.5));
	float storm = smoothstep(0.55, 0.95, cover);
	col = mix(col, vec3(0.22, 0.25, 0.29) * (0.1 + day), storm * 0.8);

	float sd = max(dot(d, s), 0.0);
	vec3 sun_col = mix(vec3(1.0, 0.5, 0.18), vec3(1.0, 0.94, 0.82), smoothstep(0.0, 0.35, s.y));
	float clear = 1.0 - storm * 0.92;
	col += sun_col * (pow(sd, 900.0) * 3.0 + pow(sd, 40.0) * 0.25 + pow(sd, 6.0) * 0.08) * clear * smoothstep(-0.05, 0.02, s.y);
	col += sun_col * step(0.99985, sd) * 14.0 * clear;

	float night = 1.0 - day;
	col += vec3(stars(d)) * night * (1.0 - cover) * smoothstep(0.03, 0.2, d.y);
	float md = dot(d, normalize(vec3(-s.x, abs(s.y) * 0.7 + 0.25, -s.z)));
	col += vec3(0.75, 0.8, 0.9) * smoothstep(0.99988, 0.99993, md) * night * clear;

	if (d.y > 0.0) {
		vec2 uv = d.xz / (d.y + 0.12);
		float a = texture(clouds, uv * 0.11 + vec2(drift, drift * 0.4)).r;
		float b = texture(clouds, uv * 0.37 - vec2(drift * 1.7, 0.0)).r;
		float shape = a * 0.72 + b * 0.38;
		float density = smoothstep(1.0 - cover * 0.85, 1.22 - cover * 0.6, shape);
		float lit = texture(clouds, uv * 0.11 + vec2(drift, drift * 0.4) + s.xz * 0.012).r;
		float shade = clamp(0.65 + (a - lit) * 3.0, 0.25, 1.0);
		vec3 base = mix(vec3(0.02, 0.028, 0.045), vec3(0.36, 0.42, 0.52), day);
		vec3 top = mix(vec3(0.07, 0.09, 0.13), vec3(1.0, 0.98, 0.95), day);
		top = mix(top, vec3(1.0, 0.55, 0.3), dusk);
		vec3 cloud = mix(base, top, shade);
		cloud = mix(cloud, vec3(0.2, 0.22, 0.26) * (0.15 + day), storm * 0.75);
		col = mix(col, cloud, density * smoothstep(0.0, 0.12, d.y));
	} else {
		col = mix(horizon * 0.75, vec3(0.01, 0.04, 0.06) * (0.2 + day), clamp(-d.y * 6.0, 0.0, 1.0));
	}
	COLOR = col;
}
