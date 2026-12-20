shader_type canvas_item;
render_mode unshaded;

uniform sampler2D veins : filter_linear;
uniform float magic;
uniform bool rear;
uniform float harmony;

void fragment() {
	vec2 point = UV * vec2(330.0, 254.0);
	float edge = 62.0 + pow(max(0.0, point.x - 100.0) / 15.0, 2.0) * 1.4;
	float far_wing = 1.0 - smoothstep(edge - 1.0, edge + 1.0, point.y);
	float root = smoothstep(179.0, 204.0, point.x);
	float debris = 1.0 - smoothstep(147.0, 161.0, point.x)
		* (1.0 - smoothstep(36.0, 53.0, point.y));
	vec4 pigment = texture(TEXTURE, UV);
	vec4 light = texture(veins, UV);
	// A wider, readable botanical stroke, using the approved original vein layer.
	vec2 px = 1.0 / vec2(330.0, 254.0);
	float stroke = light.a;
	stroke = max(stroke, texture(veins, UV + vec2(px.x, 0.0)).a * 0.86);
	stroke = max(stroke, texture(veins, UV - vec2(px.x, 0.0)).a * 0.86);
	stroke = max(stroke, texture(veins, UV + vec2(0.0, px.y)).a * 0.86);
	stroke = max(stroke, texture(veins, UV - vec2(0.0, px.y)).a * 0.86);
	float ink = smoothstep(0.045, 0.44, stroke) * magic;
	vec3 cream = mix(vec3(0.98, 0.91, 0.65), vec3(1.0, 0.95, 0.77), harmony);
	pigment.rgb = mix(pigment.rgb, cream, ink * 0.94);
	if (rear) {
		pigment.rgb *= vec3(0.95, 0.96, 0.90);
	}
	float wing = rear ? max(far_wing, root * 0.75) : max(1.0 - far_wing, root);
	// Detached sliver near the upper wing root in the existing cutout (not a new texture).
	float root_boundary = 168.0 + max(point.y - 49.0, 0.0) * 1.13;
	float stray = smoothstep(root_boundary, root_boundary + 1.5, point.x)
		* (1.0 - smoothstep(62.5, 65.0, point.y));
	pigment.a *= wing * debris * (1.0 - stray);
	COLOR = pigment;
}
