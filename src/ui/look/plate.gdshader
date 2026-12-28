shader_type canvas_item;
// The ground of the menus. On Night it is a plate of brushed grey metal, on Vellum a page; both
// carry one great engraved dial that turns a little as the player moves about.

uniform vec4 ground : source_color = vec4(0.09, 0.1, 0.11, 1.0);
uniform vec4 ground_deep : source_color = vec4(0.04, 0.05, 0.05, 1.0);
uniform vec4 line : source_color = vec4(0.3, 0.33, 0.35, 1.0);
uniform vec4 lip : source_color = vec4(0.0, 0.0, 0.0, 1.0);
// Size of the control and centre and radius of the dial, all in its own pixels.
uniform vec2 extent = vec2(1920.0, 1080.0);
uniform vec2 centre = vec2(1900.0, 540.0);
uniform float radius = 760.0;
uniform float turn = 0.0;
// 1 is metal, 0 is a page.
uniform float metal = 1.0;
uniform float engraving = 1.0;

float hash(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 at = fract(p);
	at = at * at * (3.0 - 2.0 * at);
	float top = mix(hash(cell), hash(cell + vec2(1.0, 0.0)), at.x);
	float bottom = mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), at.x);
	return mix(top, bottom, at.y);
}

// A line of the given width at distance d, smooth over one screen pixel.
float stroke(float d, float width, float pixel) {
	return 1.0 - smoothstep(width * 0.5 - pixel * 0.5, width * 0.5 + pixel * 0.5, abs(d));
}

// How much of a cut there is at p, relative to the centre of the dial.
float cuts(vec2 p, float pixel) {
	float r = length(p);
	float degree = degrees(atan(p.x, -p.y)) - turn;
	float cut = 0.0;
	cut = max(cut, stroke(r - radius, 2.0, pixel));
	cut = max(cut, stroke(r - radius * 0.985, 1.0, pixel) * 0.7);
	cut = max(cut, stroke(r - radius * 0.865, 1.2, pixel) * 0.8);
	cut = max(cut, stroke(r - radius * 0.62, 1.2, pixel) * 0.7);
	cut = max(cut, stroke(r - radius * 0.605, 1.0, pixel) * 0.5);
	cut = max(cut, stroke(r - radius * 0.23, 1.2, pixel) * 0.7);
	// Graduations: every degree, every fifth, every thirtieth.
	float share = r / radius;
	float arc = radians(1.0) * r;
	float one = (fract(degree + 0.5) - 0.5) * arc;
	float five = (fract(degree / 5.0 + 0.5) - 0.5) * 5.0 * arc;
	float thirty = (fract(degree / 30.0 + 0.5) - 0.5) * 30.0 * arc;
	cut = max(cut, stroke(one, 1.0, pixel) * step(0.955, share) * step(share, 0.985) * 0.55);
	cut = max(cut, stroke(five, 1.3, pixel) * step(0.93, share) * step(share, 0.985) * 0.8);
	cut = max(cut, stroke(thirty, 2.0, pixel) * step(0.865, share) * step(share, 0.985));
	cut = max(cut, stroke(thirty, 1.0, pixel) * step(0.23, share) * step(share, 0.605) * 0.3);
	// The Word: heavy, wait, heavy, light, heavy.
	for (int index = 0; index < 4; index++) {
		float at = index == 0 ? 0.0 : (index == 1 ? 90.0 : (index == 2 ? 135.0 : 180.0));
		float away = mod(degree - at + 180.0, 360.0) - 180.0;
		bool light = index == 2;
		float width = light ? 6.0 : 20.0;
		float from = light ? 0.72 : 0.67;
		float to = light ? 0.78 : 0.82;
		cut = max(cut, stroke(away * arc, width, pixel) * step(from, share) * step(share, to) * 0.75);
	}
	return cut;
}

void fragment() {
	vec2 at = UV * extent;
	float pixel = max(fwidth(at.x), 0.001);
	vec2 p = at - centre;
	float r = length(p);
	// Light falls from the upper left and never reaches the lower right corner.
	float fall = clamp(length((UV - vec2(0.22, 0.12)) * vec2(0.9, 1.05)), 0.0, 1.2);
	vec3 color = mix(ground.rgb, ground_deep.rgb, smoothstep(0.1, 1.15, fall));
	// Metal is brushed in one direction; inside the dial it is turned on a lathe.
	float along = noise(vec2(at.x * 0.012, at.y * 1.1)) + noise(vec2(at.x * 0.05, at.y * 2.3)) * 0.5;
	float lathe = noise(vec2(r * 1.1, atan(p.y, p.x) * 3.0)) + noise(vec2(r * 2.3, 7.0)) * 0.5;
	float grain = mix(along, lathe, step(r, radius)) - 0.75;
	float sheen = pow(abs(cos(atan(p.y, p.x) * 1.0 + 0.7)), 24.0) * step(r, radius);
	color *= 1.0 + metal * (grain * 0.10 + sheen * 0.16);
	// A page has fibres and clouds instead.
	float clouds = noise(at * 0.006) * 0.6 + noise(at * 0.021) * 0.3 + noise(at * 0.35) * 0.1 - 0.5;
	color *= 1.0 + (1.0 - metal) * clouds * 0.07;
	// A cut, and beside it the lip that the light catches.
	float cut = cuts(p, pixel) * engraving;
	float edge = cuts(p + vec2(1.2, 1.2), pixel) * engraving;
	color = mix(color, lip.rgb, clamp(edge - cut, 0.0, 1.0) * 0.55);
	color = mix(color, line.rgb, cut * mix(0.8, 0.62, metal));
	COLOR = vec4(color, 1.0);
}
