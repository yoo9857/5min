shader_type canvas_item;
render_mode unshaded;
#include "res://game/battle/raid_heart.gdshaderinc"

void fragment() {
	COLOR = ward_heart(UV, TIME, vec3(0.1,0.78,1.0), 1.0,0.0);
}
