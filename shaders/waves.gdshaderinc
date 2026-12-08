// Must match Sea.WAVES in scripts/sea.gd. Wave vectors are whole cycles per 4096 m.
uniform float wtime;
uniform float sea_scale = 1.0;
uniform vec2 world_offset;

void wave(vec2 p, vec2 n, float amp, float fade_len, float dist, inout vec3 disp, inout vec3 nrm, inout float crest) {
	float k = length(n) * 6.28318530718 / 4096.0;
	vec2 d = normalize(n);
	float a = amp * sea_scale * (1.0 - smoothstep(fade_len * 14.0, fade_len * 40.0, dist));
	float ph = dot(n * 6.28318530718 / 4096.0, p) - sqrt(9.81 * k) * wtime;
	float s = sin(ph);
	float c = cos(ph);
	disp += vec3(-d.x * a * 0.8 * c, a * s, -d.y * a * 0.8 * c);
	nrm += vec3(-d.x * k * a * c, -k * a * 0.8 * s, -d.y * k * a * c);
	crest += a * s;
}

void ocean(vec2 p, float dist, out vec3 disp, out vec3 nrm, out float crest) {
	disp = vec3(0.0);
	nrm = vec3(0.0);
	crest = 0.0;
	wave(p, vec2(22.0, 16.0), 0.55, 150.0, dist, disp, nrm, crest);
	wave(p, vec2(-14.0, 43.0), 0.34, 90.0, dist, disp, nrm, crest);
	wave(p, vec2(60.0, 45.0), 0.22, 55.0, dist, disp, nrm, crest);
	wave(p, vec2(40.0, -125.0), 0.13, 31.0, dist, disp, nrm, crest);
	wave(p, vec2(230.0, 70.0), 0.07, 17.0, dist, disp, nrm, crest);
	wave(p, vec2(-300.0, 340.0), 0.035, 9.0, dist, disp, nrm, crest);
	nrm = normalize(vec3(nrm.x, 1.0 + nrm.y, nrm.z));
}
