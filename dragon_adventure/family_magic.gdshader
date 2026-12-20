shader_type canvas_item;
render_mode unshaded;

uniform vec2 wing_tip;
uniform vec2 wing_root;
uniform vec2 body_flower;
uniform float veins;
uniform float flowers;
uniform float pearl;

float stem(vec2 p, vec2 a, vec2 b, vec2 c) {
	float distance_to_stem = 1.0;
	vec2 from = a;
	for (int i = 1; i <= 8; i++) {
		float t = float(i) / 8.0;
		vec2 path = mix(mix(a, b, t), mix(b, c, t), t);
		vec2 segment = path - from;
		float on_segment = clamp(dot(p - from, segment) / dot(segment, segment), 0.0, 1.0);
		distance_to_stem = min(distance_to_stem, length(p - from - on_segment * segment));
		from = path;
	}
	return 1.0 - smoothstep(0.001, 0.009, distance_to_stem);
}

float petals(vec2 point) {
	vec2 p = point * vec2(1.0, 0.86);
	float edge = 0.0105 + 0.0040 * cos(5.0 * atan(p.y, p.x));
	return 1.0 - smoothstep(edge - 0.003, edge + 0.002, length(p));
}

void fragment() {
	vec4 pigment = texture(TEXTURE, UV);
	if (veins > 0.0 && pigment.a > 0.0) {
		vec2 branch = mix(wing_tip, wing_root, 0.48) - vec2(0.0, 0.032);
		float pattern = stem(UV, wing_tip, branch - vec2(0.02, 0.02), wing_root);
		pattern = max(pattern, stem(UV, wing_tip + vec2(0.025, 0.10), branch + vec2(0.04, 0.035), wing_root));
		pattern = max(pattern, stem(UV, branch + vec2(0.015, -0.035), branch + vec2(0.06, 0.005), wing_root) * 0.58);
		pigment.rgb = mix(pigment.rgb, vec3(0.99, 0.93, 0.72), pattern * veins * 0.53);
		if (flowers > 0.0) {
			float bloom = max(petals(UV - body_flower), petals((UV - body_flower + vec2(0.056, -0.035)) * 1.25));
			pigment.rgb = mix(pigment.rgb, vec3(1.0, 0.91, 0.78), bloom * flowers * 0.78);
		}
		if (pearl > 0.0) {
			float satin = 1.0 - smoothstep(0.03, 0.56, length(UV - vec2(0.53, 0.34)));
			pigment.rgb = mix(pigment.rgb, vec3(1.0, 0.94, 0.86), satin * pearl * 0.18);
		}
	}
	COLOR = pigment;
}
