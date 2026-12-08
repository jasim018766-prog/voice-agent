shader_type spatial;
// Coast: photographed grass, sand and rock, mixed by vertex data (COLOR.a = sand share).

uniform sampler2D grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock : source_color, filter_linear_mipmap, repeat_enable;
uniform bool photo = false;
uniform sampler2D grime_noise : filter_linear_mipmap, repeat_enable;

varying vec3 op;
varying vec3 on;
varying vec4 data;

void vertex() {
	op = VERTEX;
	on = NORMAL;
	data = COLOR;
}

void fragment() {
	vec2 p = op.xz;
	float big = texture(grime_noise, p / 2300.0).r;
	float mid = texture(grime_noise, p / 340.0 + 0.3).r;
	float tiny = texture(grime_noise, p / 41.0).r;
	vec3 base = pow(data.rgb, vec3(2.2));
	vec3 col = base;
	if (photo) {
		vec3 g = texture(grass, p / 19.0).rgb * texture(grass, p / 143.0).rgb * 3.2;
		vec3 s = texture(sand, p / 15.0).rgb;
		vec3 r = texture(rock, p / 47.0).rgb;
		col = mix(g * mix(vec3(0.75, 0.9, 0.6), vec3(1.05, 1.0, 0.8), mid), s, data.a);
		col = mix(col, r, smoothstep(55.0, 120.0, op.y + mid * 60.0));
	}
	// Field and forest patches visible from far away.
	col *= 0.62 + 0.55 * mid + 0.3 * (big - 0.5) + 0.25 * (tiny - 0.5);
	ALBEDO = col;
	ROUGHNESS = 0.95;
}
