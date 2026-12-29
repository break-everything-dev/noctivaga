shader_type canvas_item;
// The view through the Great Spy-Glass: a round picture in a brass throat, a little soft at the
// edge until something is in the middle, and round it a ring of marks for the whole horizon.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float aspect = 1.777;
uniform float focus = 0.0;
uniform float heading = 0.0;
uniform int mark_count = 0;
/// x bearing in radians, y 1 when found.
uniform vec2 marks[12];
/// Towards the nearest thing not yet found, y down; its length is how plainly this is shown.
uniform vec2 waiting = vec2(0.0);
uniform vec3 brass : source_color = vec3(0.62, 0.46, 0.25);

const float RADIUS = 0.455;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	float r = length(p);
	float edge = r / RADIUS;
	// Old glass: it bends towards the rim, and is only sharp when it has settled.
	vec2 bent = 0.5 + (p * (1.0 - 0.05 * edge * edge)) / vec2(aspect, 1.0);
	float blur = mix(1.6, 0.0, focus) * smoothstep(0.25, 1.0, edge) + mix(0.5, 0.0, focus);
	vec2 split = (p / vec2(aspect, 1.0)) * 0.006 * edge * edge;
	vec3 view = vec3(
		textureLod(screen, bent + split, blur).r,
		textureLod(screen, bent, blur).g,
		textureLod(screen, bent - split, blur).b
	);
	view *= 1.0 - 0.62 * smoothstep(0.55, 1.0, edge);
	view += (hash(UV * 900.0 + fract(TIME)) - 0.5) * 0.018;

	// A little lamp light on the edge of the lens, on the side where something waits.
	float strength = length(waiting);
	if (strength > 0.01) {
		float side = max(dot(p / max(r, 1e-4), waiting / strength), 0.0);
		float pulse = 0.65 + 0.35 * sin(TIME * 2.2);
		view += vec3(1.0, 0.66, 0.32) * pow(side, 26.0) * smoothstep(0.78, 1.0, edge) * strength * pulse * 0.55;
	}

	// The throat of the instrument: dark metal, one thin line of lamp light on the lip.
	float angle = atan(p.x, -p.y);
	float lip = smoothstep(0.004, 0.0, abs(r - RADIUS - 0.004));
	float groove = 0.5 + 0.5 * sin((r - RADIUS) * 700.0);
	float shine = pow(max(cos(angle - 2.3), 0.0), 3.0);
	vec3 metal = brass * (0.012 + 0.05 * shine * groove) * smoothstep(0.62, 0.0, r - RADIUS);
	metal += brass * lip * (0.12 + 0.55 * shine);

	// Marks: the horizon laid round the rim, north where the eye looks.
	float ring = smoothstep(0.0035, 0.001, abs(r - RADIUS - 0.028));
	metal += brass * ring * 0.05;
	for (int i = 0; i < mark_count; i++) {
		float at = marks[i].x - heading;
		vec2 spot = vec2(sin(at), -cos(at)) * (RADIUS + 0.028);
		float d = length(p - spot);
		metal += mix(brass * 0.35, vec3(1.0, 0.80, 0.46), marks[i].y) * smoothstep(0.0075, 0.0045, d);
		metal += vec3(1.0, 0.7, 0.35) * marks[i].y * 0.35 * smoothstep(0.03, 0.0, d);
	}
	// Where the eye points, on that ring.
	float here = smoothstep(0.012, 0.0, abs(angle)) * smoothstep(0.010, 0.006, abs(r - RADIUS - 0.028));
	metal += vec3(0.55, 0.5, 0.42) * here;

	COLOR = vec4(mix(view, metal, smoothstep(RADIUS - 0.0015, RADIUS + 0.0015, r)), 1.0);
}
