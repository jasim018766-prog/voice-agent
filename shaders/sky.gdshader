shader_type sky;
// Photographed HDR skies, cross-faded by time of day and weather.
// Falls back to a computed sky when the photographs are not present.

uniform bool photo = false;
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

void sky() {
	vec3 d = EYEDIR;
	if (photo) {
		float u = atan(d.x, -d.z) / 6.28318530718 + 0.5;
		float v = acos(clamp(d.y, -0.0, 1.0)) / 3.14159265359;
		v = min(v, 0.497);
		vec3 a = textureLod(pano_a, vec2(u + turn_a, v), 0.0).rgb * gain_a;
		vec3 b = textureLod(pano_b, vec2(u + turn_b, v), 0.0).rgb * gain_b;
		vec3 col = mix(a, b, blend);
		col *= mix(1.0, 0.45, clamp(-d.y * 5.0, 0.0, 1.0));
		COLOR = col;
	} else {
		vec3 s = normalize(sun_dir);
		float day = smoothstep(-0.12, 0.18, s.y);
		float up = clamp(d.y, 0.0, 1.0);
		vec3 zenith = mix(vec3(0.004, 0.007, 0.018), vec3(0.09, 0.22, 0.48), day);
		vec3 horizon = mix(vec3(0.018, 0.028, 0.05), vec3(0.52, 0.62, 0.72), day);
		vec3 col = mix(horizon, zenith, pow(up, 0.5));
		col += vec3(1.0, 0.9, 0.7) * (pow(max(dot(d, s), 0.0), 600.0) * 4.0 + pow(max(dot(d, s), 0.0), 12.0) * 0.12) * day;
		if (d.y > 0.0) {
			vec2 uv = d.xz / (d.y + 0.12);
			float n = texture(clouds, uv * 0.11 + vec2(drift)).r * 0.72 + texture(clouds, uv * 0.37).r * 0.38;
			float density = smoothstep(1.0 - cover * 0.85, 1.22 - cover * 0.6, n);
			col = mix(col, vec3(0.8, 0.82, 0.85) * (0.08 + day) * (1.0 - cover * 0.6), density * smoothstep(0.0, 0.12, d.y));
		}
		COLOR = col;
	}
}
