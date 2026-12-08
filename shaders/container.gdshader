shader_type spatial;

uniform sampler2D logos : filter_linear_mipmap_anisotropic;
uniform bool has_logos = false;
uniform bool has_rust = false;
uniform sampler2D rust_map : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grime_noise : filter_linear_mipmap, repeat_enable;

varying vec3 lp;
varying vec3 ln;
varying vec3 tint;
varying flat int id;
varying vec3 rib_dir;   // direction across the ribs, in view space

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	tint = COLOR.rgb;
	id = INSTANCE_ID;
	vec3 across = abs(NORMAL.z) > 0.5 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 0.0, 1.0);
	rib_dir = (MODELVIEW_MATRIX * vec4(across, 0.0)).xyz;
}

void fragment() {
	vec3 a = abs(ln);
	float along = a.x > 0.5 ? lp.z : lp.x;
	float h1 = fract(sin(float(id) * 91.7) * 4375.5);
	float h2 = fract(sin(float(id) * 17.3 + 4.0) * 9137.1);
	// Corrugated walls: bend the normal along the ribs.
	float freq = a.y > 0.5 ? 11.0 : 22.0;
	float coord = a.y > 0.5 ? lp.z : along;
	float slope = clamp(cos(coord * freq) * 2.2, -1.0, 1.0);
	float fade = 1.0 - smoothstep(0.35, 1.1, fwidth(coord * freq));
	NORMAL = normalize(NORMAL + rib_dir * slope * 0.55 * fade);

	vec3 e = vec3(1.19, 1.27, 6.05) - abs(lp);
	float edge = a.x > 0.5 ? min(e.y, e.z) : (a.y > 0.5 ? min(e.x, e.z) : min(e.x, e.y));
	float frame = 1.0 - step(0.13, edge);
	float rods = (a.z > 0.5) ? (1.0 - step(0.03, abs(abs(lp.x) - 0.35))) + (1.0 - step(0.03, abs(abs(lp.x) - 0.8))) : 0.0;

	vec2 uv = vec2(along + h1 * 40.0, lp.y + h2 * 40.0);
	float broad = texture(grime_noise, uv / 9.0).r;
	float drip = texture(grime_noise, vec2(uv.x / 1.1, lp.y / 14.0 + h1)).r;
	vec3 c = pow(tint, vec3(2.2)) * mix(0.5, 0.95, h1) * (0.8 + 0.35 * broad);
	c = mix(c, vec3(dot(c, vec3(0.33))), h2 * 0.35);   // sun-faded paint

	if (has_logos && a.x > 0.5 && h2 > 0.25) {
		float row = float(int(h1 * 8.0));
		vec2 t = vec2(0.5 - lp.z * sign(ln.x) / 9.0, 0.5 - lp.y / 1.5);
		if (t.x > 0.0 && t.x < 1.0 && t.y > 0.0 && t.y < 1.0) {
			float ink = texture(logos, vec2(t.x, (row + t.y) / 8.0)).a;
			c = mix(c, vec3(0.55) * (0.7 + broad * 0.5), ink * 0.9);
		}
	}
	float rust = smoothstep(1.2, 1.45, broad + texture(grime_noise, uv / 1.7).r * 0.8);
	rust = clamp(rust + smoothstep(0.62, 0.82, drip) * smoothstep(0.2, 1.2, lp.y) * h2, 0.0, 1.0);
	vec3 rc = has_rust ? texture(rust_map, uv / 2.5).rgb : vec3(0.16, 0.05, 0.015);
	c = mix(c, rc, rust * 0.8);
	c *= 1.0 - frame * 0.45 - min(rods, 1.0) * 0.35;
	ALBEDO = c;
	ROUGHNESS = mix(0.58, 0.9, rust);
	METALLIC = 0.2 * (1.0 - rust);
}
