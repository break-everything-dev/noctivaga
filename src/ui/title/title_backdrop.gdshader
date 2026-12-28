shader_type canvas_item;
// The great dark and the one light in it.
//
// Nothing else is drawn until a beat of the Word goes out from the light. Its ring runs down the
// Pyramid and over the Land, and for as long as it passes you can see what stands there. On Vellum
// the same drawing is laid down in ink.

uniform vec4 ground : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 ink : source_color = vec4(0.75, 0.82, 0.86, 1.0);
uniform vec4 ember : source_color = vec4(1.0, 0.6, 0.24, 1.0);
uniform vec4 ember_core : source_color = vec4(1.0, 0.89, 0.69, 1.0);
uniform vec2 extent = vec2(1920.0, 1080.0);
// The light in the Tower and the line of the horizon, in pixels.
uniform vec2 light = vec2(960.0, 124.0);
uniform float horizon = 800.0;
// Seconds since the last four beats (negative: none) and their weights.
uniform vec4 ages = vec4(-1.0);
uniform vec4 weights = vec4(0.0);
// 1 on black, 0 on a page.
uniform float glow = 1.0;
// Strength of everything the beats show; the comfort settings turn it down.
uniform float strength = 1.0;
// How far the light itself has come up.
uniform float lit = 1.0;

const float SPEED = 560.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(float x) {
	float cell = floor(x);
	float at = fract(x);
	at = at * at * (3.0 - 2.0 * at);
	return mix(hash(vec2(cell, 3.0)), hash(vec2(cell + 1.0, 3.0)), at);
}

// What a passing ring shows at distance r: bright at its front, then sinking away.
float shown(float r) {
	float sum = 0.0;
	for (int index = 0; index < 4; index++) {
		if (ages[index] < 0.0) {
			continue;
		}
		float behind = ages[index] * SPEED - r;
		float front = smoothstep(-26.0, 0.0, behind);
		float far = exp(-r / 1500.0);
		sum += front * exp(-max(behind, 0.0) / 420.0) * mix(0.28, 1.0, weights[index]) * far;
	}
	return min(sum, 1.4);
}

// The ring itself, a thin line: thicker for a heavy beat.
float rings(float r) {
	float sum = 0.0;
	for (int index = 0; index < 4; index++) {
		if (ages[index] < 0.0) {
			continue;
		}
		float width = mix(1.0, 3.2, weights[index]);
		float away = abs(r - ages[index] * SPEED);
		sum += (1.0 - smoothstep(width * 0.5, width * 0.5 + 1.6, away)) * exp(-r / 460.0);
	}
	return sum;
}

// A thing that crouches and looks at the light: a heavy head sunk before its shoulders, and behind
// them a back that goes on and on. x runs from its breast backwards, both in screen heights.
float watcher(float x) {
	// Forelimbs, laid out flat before it.
	float height = 0.030 * smoothstep(-0.060, -0.030, x) * smoothstep(0.10, 0.02, x);
	// The breast rises steeply behind them; the back falls away slowly.
	float body = smoothstep(0.000, 0.060, x) * (0.135 + 0.070 * smoothstep(0.05, 0.24, x));
	height = max(height, body * (1.0 - 0.75 * smoothstep(0.30, 0.90, x)));
	// The head: flat above, steep before, with a brow.
	float d = (x - 0.050) / 0.060;
	height = max(height, 0.184 * pow(max(1.0 - pow(abs(d), 2.8), 0.0), 0.38));
	float crags = (noise(x * 34.0 + 5.0) - 0.5) * 0.010 + (noise(x * 120.0) - 0.5) * 0.003;
	return height + crags * smoothstep(0.02, 0.10, height);
}

// Height of the land above the horizon line: low dunes, and two things that watch.
float land(float x, float unit) {
	float across = x / unit;
	float dunes = (noise(across * 5.0 + 11.0) - 0.4) * 0.03 + (noise(across * 17.0) - 0.5) * 0.009;
	float height = max(dunes, -0.012);
	height = max(height, watcher(across - 0.62) * 1.12);
	height = max(height, watcher(-across - 0.70) * 0.70);
	return height * unit;
}

void fragment() {
	vec2 at = UV * extent;
	vec2 p = at - light;
	float r = length(p);
	float pass = shown(r) * strength;
	float tall = horizon - light.y;
	float unit = extent.y;
	float amount = 0.0;

	// The Last Redoubt: eight miles high on a base of five and a half.
	float down = p.y / tall;
	float side = 0.34 * tall * down;
	float inside = step(0.0, down) * step(at.y, horizon) * smoothstep(0.8, -0.8, abs(p.x) - side);
	float face = mix(0.17, 0.075, step(0.0, p.x + side * 0.24));
	float body = inside * face;
	// Embrasures, floor above floor. Most are lit; a city does not sleep all at once.
	vec2 cell = vec2(5.0, 6.0) * unit / 1080.0;
	vec2 window = floor(p / cell);
	vec2 within = fract(p / cell);
	float pane = step(0.3, within.x) * step(within.x, 0.68) * step(0.34, within.y) * step(within.y, 0.72);
	float burning = step(0.42, hash(window)) * (0.35 + 0.65 * hash(window + 17.0));
	float edge_of_wall = smoothstep(0.0, -cell.x * 1.6, abs(p.x) - side);
	float panes = inside * pane * burning * edge_of_wall;
	// Every so often a deck runs round the whole of it.
	float deck = inside * step(fract(down * 9.0), 0.012);
	body *= 1.0 - deck * 0.7;

	// The Land, seen by its edge more than by its face.
	float height = horizon - land(at.x - light.x, unit) - at.y;
	float below = smoothstep(0.8, -0.8, height);
	float rim = below * exp(height / (unit * 0.012));
	float skin = below * exp(height / (unit * 0.10)) * (0.6 + 0.4 * hash(floor(at / 2.0)));
	float ground_line = at.y > horizon ? 0.0 : 1.0;
	float things = (rim * 0.5 + skin * 0.10) * ground_line * (1.0 - inside);
	// Below the horizon there is only the plain, with the light lying on it like a road.
	float plain = step(horizon, at.y) * exp(-(at.y - horizon) / (unit * 0.05));
	plain *= 0.10 + 0.14 * exp(-abs(p.x) / (unit * 0.16));

	amount = (body + things * 0.85 + plain) * pass;
	amount += rings(r) * 0.10 * strength * (1.0 - below * 0.5);

	vec3 color;
	if (glow > 0.5) {
		color = ground.rgb + ink.rgb * amount;
		color += mix(ember_core.rgb, ember.rgb, 0.45) * panes * pass * 0.62;
	} else {
		// On a page the drawing is always faintly there and the ring darkens it.
		float drawn = (body * 1.6 + panes * 0.35 + things * 0.9 + plain * 0.5) * (0.42 + 0.7 * pass);
		drawn += rings(r) * 0.16 * strength;
		color = mix(ground.rgb, ink.rgb, clamp(drawn, 0.0, 0.8));
	}

	// The light. It swells a little with every beat.
	float swell = 0.0;
	for (int index = 0; index < 4; index++) {
		if (ages[index] >= 0.0) {
			swell += exp(-ages[index] * 3.2) * mix(0.25, 1.0, weights[index]);
		}
	}
	float scale = unit / 1080.0;
	float size = (3.4 + 1.1 * swell * strength) * scale;
	float core = smoothstep(size + 1.0, size - 1.0, r) * lit;
	float halo = (0.62 * exp(-r / (7.0 * scale)) + 0.20 * exp(-r / (30.0 * scale)) + 0.045 * exp(-r / (140.0 * scale)));
	halo *= lit * (1.0 + 0.7 * swell * strength);
	color += ember.rgb * halo * glow;
	color = mix(color, ember_core.rgb, core);
	// Eight-bit black shows bands; a grain of one step hides them.
	color += (hash(at + fract(TIME)) - 0.5) / 255.0 * glow;
	COLOR = vec4(color, 1.0);
}
