shader_type canvas_item;
render_mode unshaded;
#include "res://dragon_adventure/sun/palette.gdshaderinc"
#include "res://dragon_adventure/moon/release.gdshaderinc"
uniform vec3 sun_flank_rect;
uniform vec3 sun_forehead_rect;
uniform vec4 sun_wing_rect;

// Body/wing pigments and ornament patches share one registered local coordinate.
uniform sampler2D skin_texture : filter_linear;
uniform vec4 tint = vec4(1.0);
uniform sampler2D awakening : filter_linear;
uniform sampler2D bloom : filter_linear;
uniform sampler2D full_bloom : filter_linear;
uniform float magic = 0.0;
uniform vec3 bloom_flowers[4];
uniform vec3 final_flowers[4];
uniform vec2 artist_size = vec2(660.0,480.0);
uniform bool anatomical = false;
uniform bool authored_face = false;
uniform sampler2D face_blink : filter_linear;
uniform vec2 neck = vec2(518.0,230.0);
uniform vec2 eye = vec2(545.0,176.0);
uniform vec2 eye_radius = vec2(25.0,22.0);
uniform vec2 far_eye = vec2(618.0,157.0);
uniform vec2 far_radius = vec2(10.0,17.0);
uniform vec2 tail_root = vec2(247.0,395.0);
uniform float head_angle = 0.0;
uniform float tail_angle = 0.0;
uniform float breath = 0.0;
uniform float blink = 0.0;
uniform float annoyed = 0.0;
uniform sampler2D face_anticipation : filter_linear;
uniform sampler2D face_perform : filter_linear;
uniform float anticipation = 0.0;
uniform float head_pull = 0.0;
uniform float leg_extension = 0.0;
uniform float leg_direction = 1.0;
uniform bool articulated_body = false;

// Only the two wing meshes enable this branch. The UV coordinates (including
// every approved magic ornament) are carried by the jointed membrane.
uniform bool spatial_wing = false;
uniform vec4 wing_pose = vec4(0.86,0.44,0.30,0.48);
uniform float wing_side = 1.0;

vec3 axis_rotate(vec3 p, vec3 axis, float angle) {
	return p*cos(angle)+cross(axis,p)*sin(angle)+axis*dot(axis,p)*(1.0-cos(angle));
}

vec3 span_axis(float elevation, float sweep) {
	return axis_rotate(vec3(-sin(sweep),0.0,wing_side*cos(sweep)),vec3(1.0,0.0,0.0),wing_side*elevation);
}

vec3 chord_axis(float elevation, float sweep) {
	return axis_rotate(vec3(-cos(sweep),0.0,-wing_side*sin(sweep)),vec3(1.0,0.0,0.0),wing_side*elevation);
}

void vertex() {
	if (spatial_wing) {
		vec2 local = VERTEX;
		float s = dot(local,vec2(-0.96,-0.28));
		float c = dot(local,vec2(0.28,-0.96));
		vec3 inner = span_axis(wing_pose.x,wing_pose.y);
		vec3 outer = span_axis(wing_pose.x+wing_pose.w*0.68,wing_pose.y+wing_pose.w*0.48);
		vec3 c0 = axis_rotate(chord_axis(wing_pose.x,wing_pose.y),inner,wing_side*wing_pose.z);
		vec3 c1 = axis_rotate(chord_axis(wing_pose.x+wing_pose.w*0.68,wing_pose.y+wing_pose.w*0.48),outer,wing_side*(wing_pose.z+wing_pose.w*0.25));
		// Rigid inner/outer span lengths. A locally blended chord direction near
		// the elbow gives the membrane a continuous surface at the bend.
		vec3 membrane = inner*min(s,145.0)+outer*max(s-145.0,0.0);
		membrane += normalize(mix(c0,c1,smoothstep(105.0,200.0,s)))*c;
		float depth = 0.44*membrane.x+0.88*membrane.z-0.22*membrane.y;
		float perspective = clamp(1450.0/(1450.0-depth),0.78,1.24);
		VERTEX = vec2(0.88*membrane.x-0.48*membrane.z,0.14*membrane.x+0.90*membrane.y+0.32*membrane.z)*perspective;
	} else if (articulated_body && leg_extension > 0.0) {
		// The same painted paw pixels move as rigid distal regions on one mesh.
		// A small blended joint region bends the original limb; this cannot create
		// hidden anatomy or replace the missing loaded-leg intermediate artwork.
		vec2 p = VERTEX+vec2(455.0,276.0);
		float front = smoothstep(400.0,419.0,p.x)*(1.0-smoothstep(526.0,544.0,p.x))*smoothstep(355.0,390.0,p.y);
		float rear = smoothstep(265.0,285.0,p.x)*(1.0-smoothstep(400.0,410.0,p.x))*smoothstep(379.0,408.0,p.y);
		vec2 f = p-vec2(462.0,362.0);
		float fa = -0.29*leg_extension*front;
		p = vec2(462.0,362.0)+vec2(cos(fa)*f.x-sin(fa)*f.y,sin(fa)*f.x+cos(fa)*f.y);
		vec2 r = p-vec2(339.0,388.0);
		float ra = 0.25*leg_direction*leg_extension*rear;
		p = vec2(339.0,388.0)+vec2(cos(ra)*r.x-sin(ra)*r.y,sin(ra)*r.x+cos(ra)*r.y);
		VERTEX = p-vec2(455.0,276.0);
	}
}

vec2 joint(vec2 p, vec2 pivot, float angle) {
	vec2 q = p - pivot;
	float c = cos(angle), s = sin(angle);
	return pivot + vec2(c*q.x - s*q.y, s*q.x + c*q.y);
}

vec4 over(vec4 dst, vec4 src, float strength) {
	float sa = src.a * strength;
	float a = sa + dst.a * (1.0-sa);
	return vec4((src.rgb*sa + dst.rgb*dst.a*(1.0-sa))/max(a,0.00001),a);
}

// Each eye has a tiny painted-skin sample and a short curved eyelid stroke.
// This affects only the eye region and uses texture-local coordinates.
vec4 eyelid(vec4 current, vec2 p, vec2 center, vec2 radius) {
	vec2 q = (p-center)/radius;
	float region = 1.0-smoothstep(0.90,1.10,length(q));
	float close = clamp(blink,0.0,1.0);
	float squint = (1.0-smoothstep(-0.15,0.03,q.y+q.x*0.24))*annoyed*0.82;
	float amount = max(close,squint)*region;
	vec2 skin_at = center + vec2(q.x*radius.x*0.70,-radius.y*1.35+q.y*2.0);
	vec3 skin = texture(skin_texture,clamp(skin_at/artist_size,vec2(0.0),vec2(1.0))).rgb;
	float lid_curve = 0.02 + 0.22*q.x*q.x - q.x*0.18*annoyed;
	float line = (1.0-smoothstep(0.05,0.13,abs(q.y-lid_curve))) * (1.0-smoothstep(0.74,0.96,abs(q.x)));
	skin = mix(skin,vec3(0.29,0.27,0.13),line*max(close,annoyed*0.7));
	current.rgb = mix(current.rgb,skin,amount);
	return current;
}

float flower_reveal(vec2 p, vec3 flower, float amount) {
	if (flower.z <= 0.1) return amount;
	float d = length(p-flower.xy)/flower.z;
	float zone = 1.0-smoothstep(0.82,1.12,d);
	float grown = (1.0-smoothstep(amount*1.25-0.09,amount*1.25+0.09,d))*smoothstep(0.0,0.12,amount);
	return mix(amount,grown,zone);
}

void fragment() {
	vec2 p = UV*artist_size;
	if (anatomical) {
		float head = smoothstep(neck.x-artist_size.x*0.15,neck.x-artist_size.x*0.07,p.x) * (1.0-smoothstep(neck.y-artist_size.y*0.04,neck.y+artist_size.y*0.08,p.y));
		float tail = 1.0-smoothstep(tail_root.x-artist_size.x*0.15,tail_root.x,p.x);
		p = joint(p,neck,head*head_angle);
		p.x += head_pull*head;
		p = joint(p,tail_root,tail*tail_angle);
		float middle = exp(-pow((p.x-tail_root.x-artist_size.x*0.17)/(artist_size.x*0.15),2.0)-pow((p.y-neck.y-artist_size.y*0.18)/(artist_size.y*0.13),2.0));
		p.y += breath*middle;
	}
	vec2 uv = clamp(p/artist_size,vec2(0.0),vec2(1.0));
	vec4 result = texture(TEXTURE,uv);
	vec4 natural = result;
	// Independent surface layers, with eased adjacent-phase pigment and opacity.
	result = over(result,texture(awakening,uv),smoothstep(0.0,1.0,magic));
	float bloom_amount = smoothstep(1.0,2.0,magic);
	float final_amount = smoothstep(2.0,3.0,magic);
	float bloom_coverage = bloom_amount;
	float final_coverage = final_amount;
	for (int i=0; i<4; i++) {
		if (bloom_flowers[i].z > 0.1 && distance(p,bloom_flowers[i].xy) < bloom_flowers[i].z*1.12) bloom_coverage = flower_reveal(p,bloom_flowers[i],bloom_amount);
		if (final_flowers[i].z > 0.1 && distance(p,final_flowers[i].xy) < final_flowers[i].z*1.12) final_coverage = flower_reveal(p,final_flowers[i],final_amount);
	}
	result = over(result,texture(bloom,uv),bloom_coverage);
	result = over(result,texture(full_bloom,uv),final_coverage);
	if (authored_face) {
		result = over(result,texture(face_anticipation,uv),anticipation);
		result = over(result,texture(face_perform,uv),annoyed);
		result = over(result,texture(face_blink,uv),blink);
	} else if (anatomical && (blink > 0.0 || annoyed > 0.0)) {
		result = eyelid(result,p,eye,eye_radius);
		result = eyelid(result,p,far_eye,far_radius);
	}
	if (sun || moon) {
		vec3 raw=natural.rgb;
		vec4 skin_patch=texture(TEXTURE,clamp(uv+vec2(0,sun_flank_rect.z*0.19)/artist_size,vec2(0.0),vec2(1.0)));
		float ink=release_ink_mask(skin_texture,uv,artist_size,p,sun_flank_rect);
		vec3 clean=release_cleanup(raw,skin_patch,ink,magic);
		clean=release_crest(skin_texture,artist_size,p,release_flower_rect,clean,magic);
		if (moon) {
			vec3 color=moon_body_style(raw,clean,p,sun_flank_rect,sun_forehead_rect,magic);
			vec2 q=(p-sun_wing_rect.xy)/max(sun_wing_rect.zw*0.72,vec2(1.0));
			float membrane=1.0-smoothstep(0.64,1.0,length(q));
			color=mix(color,moon_wing_style(raw,raw,p,sun_wing_rect,magic,1.0,0.0),membrane);
			result=vec4(color,natural.a*(1.0-moon_leaf_coverage(p,moon_tail_rect)));
		} else {
			result=vec4(sun_grounded(clean,texture(awakening,uv),p,sun_flank_rect,sun_forehead_rect,sun_wing_rect,magic),natural.a);
		}
	}
	float inside = step(0.0,p.x)*step(0.0,p.y)*step(p.x,artist_size.x)*step(p.y,artist_size.y);
	result.a *= inside;
	COLOR = result*tint;
}
