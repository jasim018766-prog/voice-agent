shader_type spatial;

varying vec3 lp;
varying vec3 ln;
varying vec3 tint;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	tint = COLOR.rgb;
}

void fragment() {
	vec3 a = abs(ln);
	float along = a.x > 0.5 ? lp.z : lp.x;
	float rib = 0.0;
	if (a.y < 0.5) {
		rib = smoothstep(-0.5, 0.5, sin(along * 19.0));
	} else {
		rib = smoothstep(-0.5, 0.5, sin(lp.z * 11.0));
	}
	vec3 h = vec3(1.19, 1.27, 6.05);
	vec3 e = h - abs(lp);
	float edge = 0.0;
	if (a.x > 0.5) edge = min(e.y, e.z);
	else if (a.y > 0.5) edge = min(e.x, e.z);
	else edge = min(e.x, e.y);
	float frame = 1.0 - step(0.11, edge);
	float doors = (a.z > 0.5) ? (1.0 - step(0.035, abs(abs(lp.x) - 0.45))) : 0.0;
	float grime = fract(sin(dot(floor(vec2(along * 1.7, lp.y * 3.0)), vec2(12.9, 78.2))) * 4375.5);
	vec3 c = pow(tint, vec3(2.2)) * (0.8 + 0.2 * rib) * (0.93 + 0.07 * grime);
	ALBEDO = mix(c, c * 0.45, max(frame, doors));
	ROUGHNESS = 0.55;
	METALLIC = 0.15;
}
