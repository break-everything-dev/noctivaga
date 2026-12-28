// One number ages the whole prologue: 0 the last gold of evening, 0.35 red, 0.7 ember, 1 night.

global uniform float nv_age;

// 0 to 1 as something withers; every blade, leaf and petal goes in its own time.
float nv_withered(float pick) {
	return smoothstep(0.22 + pick * 0.28, 0.52 + pick * 0.28, nv_age);
}

float nv_ashen(float pick) {
	return smoothstep(0.55 + pick * 0.22, 0.78 + pick * 0.22, nv_age);
}

// Living colour, through straw and rust, to ash.
vec3 nv_age_colour(vec3 living, vec3 dry, float pick) {
	vec3 colour = mix(living, dry, nv_withered(pick));
	return mix(colour, vec3(0.115, 0.112, 0.108) * mix(0.6, 1.3, pick), nv_ashen(pick));
}
