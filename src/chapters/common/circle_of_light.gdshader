shader_type spatial;
// The Circle about the Redoubt: a glass tube two inches thick, and the tremble in the air above it.
// UV.x runs along the Circle in metres; UV.y is 0 at the ground and 1 at the top of the tremble.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec3 colour : source_color = vec3(0.62, 0.86, 1.0);
/// 0 out, 1 as it always was, more when it is fed.
uniform float power = 1.0;
/// Where it was last crossed, in metres along it, and the seconds since then.
uniform float touched_at = 0.0;
uniform float touched_for = 100.0;
/// 1 for the tube, 0 for the tremble.
uniform float is_tube = 0.0;

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

float noise(float x) {
	float i = floor(x);
	return mix(hash(i), hash(i + 1.0), smoothstep(0.0, 1.0, fract(x)));
}

void fragment() {
	float ring = touched_for * 9.0;
	float ripple = exp(-pow((abs(UV.x - touched_at) - ring) * 0.55, 2.0)) * exp(-touched_for * 1.1);
	float hum = 0.9 + 0.1 * noise(UV.x * 0.4 + TIME * 3.0);
	float light = power * hum + ripple * 1.6 * min(power, 1.0);
	if (is_tube > 0.5) {
		float edge = 0.45 + 0.55 * abs(dot(normalize(NORMAL), normalize(VIEW)));
		ALBEDO = mix(colour, vec3(1.0), 0.45) * light * edge * 5.0;
	} else {
		// Threads that climb and lose themselves, like heat over a road.
		float thread = noise(UV.x * 1.7 + TIME * 0.35) * noise(UV.x * 4.3 - TIME * 0.6);
		float climb = pow(1.0 - UV.y, 3.2);
		ALBEDO = colour * light * climb * (0.05 + 0.22 * thread + ripple * 0.5);
	}
}
