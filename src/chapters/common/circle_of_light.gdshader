shader_type spatial;
// The Circle about the Redoubt: a glass tube two inches thick, and the tremble in the air above it.
// UV.x runs along the Circle in metres; UV.y is 0 at the ground and 1 at the top of the tremble.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;

const float TUBE_RADIUS = 0.028;

uniform vec3 colour : source_color = vec3(0.62, 0.86, 1.0);
/// 0 out, 1 as it always was, more when it is fed.
uniform float power = 1.0;
/// Where it was last crossed, in metres along it, and the seconds since then.
uniform float touched_at = 0.0;
uniform float touched_for = 100.0;
/// 1 for the tube, 0 for the tremble.
uniform float is_tube = 0.0;

const float TUBE_RADIUS = 0.028;

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

float noise(float x) {
	float i = floor(x);
	return mix(hash(i), hash(i + 1.0), smoothstep(0.0, 1.0, fract(x)));
}

// Thinner than a pixel, the tube would break into dashes. Far away it is drawn wider and fainter
// instead, so that it stays one line that fades.
varying float thinness;

void vertex() {
	thinness = 1.0;
	if (is_tube > 0.5) {
		vec3 eye = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		vec3 here = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float pixel = distance(eye, here) * 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
		float wanted = max(TUBE_RADIUS, abs(pixel) * 0.9);
		VERTEX += NORMAL * (wanted - TUBE_RADIUS);
		thinness = pow(TUBE_RADIUS / wanted, 0.75);
	}
}

varying float faint;

void vertex() {
	vec3 view = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float away = length(view);
	faint = exp(-max(away - 20.0, 0.0) / 95.0);
	if (is_tube > 0.5) {
		// Two inches of glass are less than a pixel at thirty paces. Keep it one pixel wide and
		// take the difference from its light, so that it fades instead of breaking into dashes.
		vec3 heart = VERTEX - NORMAL * TUBE_RADIUS;
		float pixel = away * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
		float thick = max(TUBE_RADIUS, pixel * 0.8);
		faint *= pow(TUBE_RADIUS / thick, 0.7);
		view = (MODELVIEW_MATRIX * vec4(heart + NORMAL * thick, 1.0)).xyz;
	}
	// A shade nearer than it is, on the same spot of the screen: small swells of the ground,
	// which are coarser far away, must not cut it up.
	POSITION = PROJECTION_MATRIX * vec4(view * 0.985, 1.0);
}

void fragment() {
	float ring = touched_for * 9.0;
	float ripple = exp(-pow((abs(UV.x - touched_at) - ring) * 0.55, 2.0)) * exp(-touched_for * 1.1);
	// It breathes: slowly along its length, with a finer unrest in it.
	float hum = 0.74 + 0.26 * noise(UV.x * 0.05 + TIME * 0.28) + 0.08 * noise(UV.x * 0.4 + TIME * 3.0);
	float light = (power * hum + ripple * 1.6 * min(power, 1.0)) * faint;
	if (is_tube > 0.5) {
		float edge = 0.45 + 0.55 * abs(dot(normalize(NORMAL + vec3(1e-5)), normalize(VIEW)));
		ALBEDO = mix(colour, vec3(1.0), 0.18) * light * edge * thinness * 2.6;
	} else {
		// Threads that climb and lose themselves, like heat over a road.
		float thread = noise(UV.x * 1.7 + TIME * 0.35) * noise(UV.x * 4.3 - TIME * 0.6);
		// Interpolation can overshoot the edge, and a root of less than nothing burns a hole in the picture.
		float climb = pow(max(1.0 - UV.y, 0.0), 3.2);
		ALBEDO = colour * light * climb * (0.05 + 0.22 * thread + ripple * 0.5);
	}
}
