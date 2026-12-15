shader_type spatial;
render_mode cull_disabled;
// Walls: UV.x = metres along the wall, UV.y = metres above the ground. Roofs have UV.y < -0.5.
uniform float floor_h = 3.2;
uniform float bay_w = 3.1;
varying vec3 wp;

float hs(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 base = COLOR.rgb;
	if (UV.y < -0.5) {
		float g = hs(floor(wp.xz * 3.0));
		ALBEDO = vec3(0.42, 0.41, 0.39) * (0.8 + 0.4 * g) + base * 0.15;
		ROUGHNESS = 0.95;
	} else {
		vec2 cell = vec2(UV.x / bay_w, UV.y / floor_h);
		vec2 id = floor(cell);
		vec2 f = fract(cell);
		float rnd = hs(id + floor(wp.xz * 0.5));
		float grime = hs(floor(wp.xz * 2.0) + id) * 0.12 + 0.88 - clamp(UV.y * 0.004, 0.0, 0.08);
		vec3 wall = base * grime;
		float win = step(0.22, f.x) * step(f.x, 0.78) * step(0.28, f.y) * step(f.y, 0.82);
		float ground = step(UV.y, floor_h * 0.95);        // shop fronts on the ground floor
		float on = win * (1.0 - ground * 0.0);
		vec3 glass = mix(vec3(0.08, 0.11, 0.15), vec3(0.34, 0.42, 0.5), rnd);
		if (ground > 0.5) {
			// metal shutters / shop fronts
			vec3 shop = mix(vec3(0.35, 0.36, 0.38), vec3(0.62, 0.3, 0.2), step(0.7, rnd));
			wall = mix(wall, shop, step(0.12, f.x) * step(f.x, 0.88) * step(0.1, f.y) * step(f.y, 0.9));
			on = 0.0;
		}
		float sill = step(f.y, 0.28) * step(0.22, f.y + 0.06) * 0.0;
		ALBEDO = mix(wall, glass, on);
		ROUGHNESS = mix(0.9, 0.25, on);
		METALLIC = on * 0.2;
		SPECULAR = 0.35;
	}
}
