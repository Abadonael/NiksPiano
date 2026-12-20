shader_type canvas_item;

void fragment() {
	// Preserve the shared notation renderer and its feedback states on a paper surface.
	if (COLOR.r > 0.9 && COLOR.g > 0.9) {
		COLOR.rgb = vec3(0.25, 0.27, 0.23);
	} else if (COLOR.r > COLOR.g) {
		COLOR.rgb = vec3(0.72, 0.27, 0.28);
	} else {
		COLOR.rgb = vec3(0.24, 0.46, 0.29);
	}
}
