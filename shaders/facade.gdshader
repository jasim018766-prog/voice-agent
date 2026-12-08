shader_type spatial;
// City and office blocks: window grid with reflective glass, lit at night.

uniform vec3 wall : source_color = vec3(0.6);
uniform float night = 0.0;
uniform float glassy = 0.45;
uniform sampler2D grime_noise : filter_linear_mipmap, repeat_enable;

varying vec3 op;
varying vec3 on;

void vertex() {
	op = VERTEX;
	on = NORMAL;
}

void fragment() {
	float along = abs(on.x) > abs(on.z) ? op.z : op.x;
	float upright = step(abs(on.y), 0.5);
	vec2 cell = vec2(along / 3.2, op.y / 3.5);
	vec2 f = fract(cell);
	float pane = step(0.5 - glassy, f.x) * step(f.x, 0.5 + glassy) * step(0.3, f.y) * step(f.y, 0.86) * upright;
	// Far away the grid is finer than a pixel: use its average instead of shimmering.
	float blur = smoothstep(0.25, 0.7, max(fwidth(cell.x), fwidth(cell.y)));
	pane = mix(pane, glassy * 1.12 * upright, blur);
	float h = fract(sin(dot(floor(cell), vec2(127.1, 311.7))) * 43758.5453);
	float stain = texture(grime_noise, vec2(along, op.y * 0.25) / 19.0).r;
	vec3 c = wall * (0.7 + 0.5 * stain) * (1.0 - 0.18 * step(f.y, 0.07) * upright * (1.0 - blur));
	vec3 glass = vec3(0.015, 0.028, 0.04) * (0.6 + h);
	ALBEDO = mix(c, glass, pane);
	ROUGHNESS = mix(0.85, 0.06, pane);
	METALLIC = pane * 0.55;
	EMISSION = vec3(1.0, 0.72, 0.38) * pane * mix(step(0.62, h), 0.38, blur) * night * (0.7 + h);
}
