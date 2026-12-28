shader_type canvas_item;
render_mode unshaded;
// The last thing between the Land and the eye. Works on the finished picture, under the HUD.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float listen : hint_range(0.0, 1.0) = 0.0;
uniform float dread : hint_range(0.0, 1.0) = 0.0;
uniform float hurt : hint_range(0.0, 1.0) = 0.0;
uniform float grain : hint_range(0.0, 1.0) = 0.35;
uniform float charcoal : hint_range(0.0, 1.0) = 0.35;
uniform float vignette : hint_range(0.0, 1.0) = 0.45;
uniform float brightness : hint_range(0.5, 2.0) = 1.0;
uniform float pixel = 1.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 size = 1.0 / SCREEN_PIXEL_SIZE;
	float aspect = size.x / size.y;
	vec2 middle = (uv - 0.5) * vec2(aspect, 1.0);
	float rim = length(middle);

	// Listening: the air stands like water. Dread: the edges lean in.
	vec2 push = vec2(noise(uv * vec2(9.0, 5.0) + TIME * 0.35), noise(uv * vec2(9.0, 5.0) + 40.0 - TIME * 0.3)) - 0.5;
	uv += push * 0.0035 * listen * smoothstep(0.1, 0.7, rim);
	uv -= middle / vec2(aspect, 1.0) * dread * 0.018 * rim * (1.0 + 0.25 * sin(TIME * 1.9));
	vec3 colour = texture(screen, uv).rgb;
	if (dread > 0.01) {
		vec2 split = middle / vec2(aspect, 1.0) * 0.006 * dread * rim;
		colour.r = texture(screen, uv + split).r;
		colour.b = texture(screen, uv - split).b;
	}
	float luma = dot(colour, vec3(0.2126, 0.7152, 0.0722));

	// Colour drains, but warm light keeps a little of its warmth, so that a fire is still a fire.
	float warmth = clamp((colour.r - colour.b) * 2.2, 0.0, 1.0);
	vec3 drained = vec3(luma) * mix(vec3(0.80, 0.94, 1.10), vec3(1.12, 0.98, 0.84), warmth * 0.6);
	colour = mix(colour, drained * 0.92, listen * 0.88);
	colour = mix(colour, vec3(luma) * vec3(0.82, 0.90, 1.04), dread * 0.55);

	// Paper and charcoal: a still tooth in the dark tones, and a grain that moves.
	vec2 dots = FRAGCOORD.xy / pixel;
	float shade = smoothstep(0.02, 0.16, luma) * (1.0 - smoothstep(0.30, 0.62, luma));
	float tooth = noise(dots * vec2(0.43, 0.61)) * 0.6 + noise(dots * vec2(0.19, 0.95) + 9.0) * 0.4 - 0.5;
	float stroke = sin((dots.x + dots.y * 0.86) * 0.92 + noise(dots * 0.04) * 6.0);
	colour *= 1.0 + shade * charcoal * (tooth * 0.34 + stroke * 0.035);
	float speck = hash(dots + fract(TIME * 7.13) * 311.0) - 0.5;
	colour += speck * grain * 0.030 * (0.35 + 0.65 * shade);

	float edge = smoothstep(0.42, 1.05, rim);
	colour *= 1.0 - edge * mix(vignette, 0.85, max(listen * 0.55, dread * 0.5));
	// Dread grows in from the rim like frost on a pane.
	if (dread > 0.01) {
		float angle = atan(middle.y, middle.x);
		float reach = noise(vec2(angle * 5.0, TIME * 0.12)) * 0.5 + noise(vec2(angle * 15.0, rim * 7.0 - TIME * 0.2)) * 0.5;
		float creep = smoothstep(0.98 - dread * 0.52, 1.22 - dread * 0.42, rim + reach * 0.42);
		colour = mix(colour, vec3(0.006, 0.008, 0.012), creep * min(dread * 1.4, 0.94));
	}
	// Hurt: the blood in one's own eye, at the edges, gone in a moment.
	float pulse = smoothstep(0.25, 1.0, rim + noise(uv * 7.0) * 0.18);
	colour = mix(colour, vec3(luma * 0.55 + 0.05, luma * 0.10, luma * 0.07), hurt * pulse * 0.85);
	colour *= 1.0 - hurt * 0.12;
	COLOR = vec4(pow(max(colour, 0.0), vec3(1.0 / brightness)), 1.0);
}
