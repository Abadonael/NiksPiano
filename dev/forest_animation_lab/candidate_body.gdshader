shader_type canvas_item;
render_mode unshaded;

uniform sampler2D face : filter_linear;
uniform sampler2D flowers : filter_linear;
uniform float tail_angle;
uniform float head_angle;
uniform float paw_angle;
uniform float grounding;
uniform float blink;
uniform float bloom;
uniform float annoyed;
uniform float harmony;

vec2 joint(vec2 point, vec2 pivot, float angle) {
	float c = cos(angle);
	float s = sin(angle);
	vec2 local = point - pivot;
	return pivot + vec2(local.x * c - local.y * s, local.x * s + local.y * c);
}

vec4 over(vec4 background, vec4 foreground) {
	float alpha = foreground.a + background.a * (1.0 - foreground.a);
	return vec4(mix(background.rgb * background.a, foreground.rgb, foreground.a)
		/ max(alpha, 0.0001), alpha);
}

void fragment() {
	vec2 point = UV * vec2(390.0, 314.0) - 30.0;
	float tail = 1.0 - smoothstep(86.0, 157.0, point.x);
	float head = (1.0 - smoothstep(78.0, 111.0, point.y)) * smoothstep(169.0, 187.0, point.x);
	float rear_paw = smoothstep(184.0, 223.0, point.y) * smoothstep(131.0, 152.0, point.x)
		* (1.0 - smoothstep(181.0, 220.0, point.x));
	float front_paw = smoothstep(136.0, 173.0, point.y) * smoothstep(215.0, 238.0, point.x);
	point = joint(point, vec2(150.0, 185.0), tail * tail_angle);
	point = joint(point, vec2(246.0, 102.0), head * head_angle);
	point = joint(point, vec2(173.0, 188.0), rear_paw * paw_angle);
	point = joint(point, vec2(246.0, 143.0), front_paw * paw_angle);
	point.y -= front_paw * grounding * 12.0;
	vec2 uv = point / vec2(330.0, 254.0);
	vec4 base = texture(TEXTURE, clamp(uv, 0.0, 1.0));
	float neck_edge = smoothstep(195.0, 208.0, point.x);
	float neck_band = smoothstep(75.0, 90.0, point.y) * (1.0 - smoothstep(119.0, 136.0, point.y));
	base.a *= mix(1.0, neck_edge, neck_band);
	vec4 decoration = texture(flowers, clamp(uv, 0.0, 1.0));
	// Strengthen the existing painted flower/vine motif rather than adding glitter.
	vec2 px = 1.0 / vec2(330.0, 254.0);
	vec4 neighbor = texture(flowers, clamp(uv + vec2(px.x, 0.0), 0.0, 1.0));
	if (neighbor.a > decoration.a) { decoration = neighbor * vec4(1.0, 1.0, 1.0, 0.9); }
	neighbor = texture(flowers, clamp(uv - vec2(px.x, 0.0), 0.0, 1.0));
	if (neighbor.a > decoration.a) { decoration = neighbor * vec4(1.0, 1.0, 1.0, 0.9); }
	neighbor = texture(flowers, clamp(uv + vec2(0.0, px.y), 0.0, 1.0));
	if (neighbor.a > decoration.a) { decoration = neighbor * vec4(1.0, 1.0, 1.0, 0.9); }
	neighbor = texture(flowers, clamp(uv - vec2(0.0, px.y), 0.0, 1.0));
	if (neighbor.a > decoration.a) { decoration = neighbor * vec4(1.0, 1.0, 1.0, 0.9); }
	decoration.a = smoothstep(0.03, 0.54, decoration.a) * bloom * base.a;
	decoration.rgb = mix(decoration.rgb, vec3(0.98, 0.91, 0.72), harmony * 0.18);
	vec4 lids = texture(face, clamp(uv, 0.0, 1.0));
	lids.a *= max(blink, annoyed * 0.93);
	vec4 result = over(over(base, decoration), lids);
	result.a *= step(0.0, uv.x) * step(0.0, uv.y) * step(uv.x, 1.0) * step(uv.y, 1.0);
	COLOR = result;
}
