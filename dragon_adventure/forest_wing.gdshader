shader_type canvas_item;
render_mode unshaded;

uniform sampler2D veins : filter_linear;
uniform float magic;
uniform bool rear;

void fragment() {
	vec2 point = UV * vec2(330.0, 254.0);
	float edge = 62.0 + pow(max(0.0, point.x - 100.0) / 15.0, 2.0) * 1.4;
	float far_wing = 1.0 - smoothstep(edge - 1.0, edge + 1.0, point.y);
	float root = smoothstep(179.0, 204.0, point.x);
	float debris = 1.0 - smoothstep(147.0, 161.0, point.x)
		* (1.0 - smoothstep(36.0, 53.0, point.y));
	vec4 pigment = texture(TEXTURE, UV);
	vec4 light = texture(veins, UV);
	pigment.rgb = mix(pigment.rgb, light.rgb, light.a * magic);
	if (rear) {
		pigment.rgb *= vec3(0.95, 0.96, 0.90);
	}
	float wing = rear ? max(far_wing, root * 0.75) : max(1.0 - far_wing, root);
	pigment.a *= wing * debris;
	COLOR = pigment;
}
