shader_type canvas_item;
render_mode unshaded;
void fragment() {
	float grey = dot(COLOR.rgb,vec3(0.2126,0.7152,0.0722));
	COLOR.rgb = vec3(grey*0.86+0.07);
}
