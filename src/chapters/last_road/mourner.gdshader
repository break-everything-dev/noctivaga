shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, cull_disabled;
// Somebody in the first row: a robe of one colour, or a real face, lit from below by the small light
// that is held before the breast. The same light as in multitude.gdshader, so that the first row
// and the thousands behind it are one crowd.

uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic;
uniform bool is_cloth = true;
uniform vec3 light : source_color = vec3(1.0, 0.80, 0.50);

instance uniform vec3 dye : source_color = vec3(0.30, 0.31, 0.36);
instance uniform float complexion = 1.0;
instance uniform float burning = 1.0;
instance uniform float phase = 0.0;
// How far this piece stands above the ground: heads are drawn from the neck up.
instance uniform float stands_at = 0.0;

varying vec3 body_pos;
varying vec3 body_normal;

const vec3 HEART = vec3(0.0, 1.24, 0.34);

void vertex() {
	body_pos = VERTEX + vec3(0.0, stands_at, 0.0);
	body_normal = NORMAL;
}

void fragment() {
	vec3 colour = is_cloth ? dye * mix(0.35, 1.0, COLOR.r) : texture(skin, UV).rgb * complexion;
	vec3 to_lamp = HEART - body_pos;
	float reach = dot(to_lamp, to_lamp);
	float falls = max(dot(normalize(body_normal), normalize(to_lamp)) * 0.7 + 0.3, 0.0) / (reach * 9.0 + 0.45);
	float quiver = 0.88 + 0.12 * sin(TIME * (5.0 + phase * 3.0) + phase * 40.0);
	ALBEDO = colour;
	EMISSION = colour * light * falls * burning * quiver * 1.25;
	ROUGHNESS = 1.0;
	BACKLIGHT = is_cloth ? vec3(0.0) : vec3(0.10, 0.03, 0.02);
}
