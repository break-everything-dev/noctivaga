// Shared by every world shader: hashes, noise, the one ash colour, wind.

const vec3 ASH_TINT = vec3(0.108, 0.106, 0.104);

float nv_hash12(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float nv_hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

vec2 nv_hash22(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

float nv_noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(nv_hash12(i), nv_hash12(i + vec2(1.0, 0.0)), f.x),
		mix(nv_hash12(i + vec2(0.0, 1.0)), nv_hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}

float nv_noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(nv_hash13(i), nv_hash13(i + vec3(1.0, 0.0, 0.0)), f.x),
			mix(nv_hash13(i + vec3(0.0, 1.0, 0.0)), nv_hash13(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(nv_hash13(i + vec3(0.0, 0.0, 1.0)), nv_hash13(i + vec3(1.0, 0.0, 1.0)), f.x),
			mix(nv_hash13(i + vec3(0.0, 1.0, 1.0)), nv_hash13(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}

float nv_fbm2(vec2 p) {
	float total = 0.0;
	float weight = 0.5;
	for (int i = 0; i < 4; i++) {
		total += nv_noise2(p) * weight;
		p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p + 17.3;
		weight *= 0.5;
	}
	return total;
}

float nv_fbm3(vec3 p) {
	float total = 0.0;
	float weight = 0.5;
	for (int i = 0; i < 4; i++) {
		total += nv_noise3(p) * weight;
		p = p * 2.03 + 11.7;
		weight *= 0.5;
	}
	return total;
}

// Black-body-like ramp from dead coal to near white, for every fire in the game.
vec3 nv_fire(float heat) {
	heat = clamp(heat, 0.0, 1.0);
	return vec3(1.0, 0.26, 0.05) * smoothstep(0.0, 0.45, heat)
		+ vec3(0.35, 0.42, 0.10) * smoothstep(0.35, 0.85, heat)
		+ vec3(0.0, 0.18, 0.40) * smoothstep(0.8, 1.0, heat);
}
