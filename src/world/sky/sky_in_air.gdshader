shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, ambient_light_disabled;
// The same sky for closed places full of lit air, such as the gorge: the light that hangs in
// the volumetric fog lies in front of it, exactly as it lies in front of the walls.

#include "res://src/world/sky/sky_dome.gdshaderinc"
