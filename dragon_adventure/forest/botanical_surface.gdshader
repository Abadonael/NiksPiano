shader_type canvas_item;
render_mode unshaded;
#include "res://dragon_adventure/sun/palette.gdshaderinc"
#include "res://dragon_adventure/moon/release.gdshaderinc"

// Atlas tiles: far, body, near, far foliage, near foliage.
uniform sampler2D uv_atlas : filter_nearest, repeat_disable;
uniform sampler2D shade_atlas : filter_nearest, repeat_disable;
uniform sampler2D base_atlas : filter_linear, repeat_disable;
uniform sampler2D body_1 : filter_linear, repeat_disable;
uniform sampler2D body_2 : filter_linear, repeat_disable;
uniform sampler2D body_3 : filter_linear, repeat_disable;
uniform sampler2D wing_1 : filter_linear, repeat_disable;
uniform sampler2D wing_2 : filter_linear, repeat_disable;
uniform sampler2D wing_3 : filter_linear, repeat_disable;
uniform sampler2D sprigs : filter_linear, repeat_disable;
uniform sampler2D expression_skin : filter_linear, repeat_disable;
uniform sampler2D underside_atlas : filter_linear, repeat_disable;
uniform float magic = 0.0;

// The original natural membrane already has broad painted veins and soft
// lighting. Its muted ventral pigment retains that volume and opaque outline.
vec3 ventral(vec3 natural, float phase) {
	float lightness = dot(natural, vec3(0.2126, 0.7152, 0.0722));
	vec3 leaf = mix(natural, vec3(lightness), 0.46);
	vec3 tone = mix(vec3(0.57, 0.60, 0.46), vec3(0.60, 0.62, 0.50), phase/3.0);
	return clamp(leaf*0.91 + tone*0.09, vec3(0.0), vec3(1.0));
}
uniform bool reacting = false;
uniform vec2 reaction_delta = vec2(0.0);
uniform float reaction_angle = 0.0;

vec2 tile_uv(vec2 uv, float slot, float count) {
	vec2 safe = clamp(uv,vec2(0.5/300.0),vec2(299.5/300.0));
	return vec2((slot+safe.x)/count,safe.y);
}
vec2 source_point(vec2 uv, float slot) {
	vec4 d = round(texture(uv_atlas,tile_uv(uv,slot,5.0))*255.0);
	return vec2(d.r*256.0+d.g,d.b*256.0+d.a)/32.0-512.0;
}
vec4 over(vec4 dst, vec4 src, float strength) {
	float sa = src.a * strength;
	float a = sa + dst.a*(1.0-sa);
	return vec4((src.rgb*sa+dst.rgb*dst.a*(1.0-sa))/max(a,0.00001),a);
}
float flower(vec2 p, vec3 anchor, float amount) {
	float d = distance(p,anchor.xy)/anchor.z;
	float zone = 1.0-smoothstep(0.82,1.12,d);
	float grown = (1.0-smoothstep(amount*1.25-0.09,amount*1.25+0.09,d))*smoothstep(0.0,0.12,amount);
	return mix(amount,grown,zone);
}
float in_art(vec2 p) {
	return step(0.0,p.x)*step(0.0,p.y)*step(p.x,659.0)*step(p.y,479.0);
}
vec2 rotate_point(vec2 p, float angle) {
	return vec2(cos(angle)*p.x-sin(angle)*p.y,sin(angle)*p.x+cos(angle)*p.y);
}
vec4 body(vec2 uv) {
	vec4 base = texture(base_atlas,tile_uv(uv,1.0,4.0));
	vec2 p = source_point(uv,1.0);
	vec4 shade = texture(shade_atlas,tile_uv(uv,1.0,5.0));
	if (shade.a <= 0.0) { if (sun) base.rgb = natural_sun_palette(base.rgb); if (moon) base.rgb = moon_palette(base.rgb); return base; }
	if (reacting) {
		float weight=smoothstep(315.0,370.0,p.x)*(1.0-smoothstep(213.0,334.0,p.y));
		vec2 pivot=vec2(518.0,230.0);
		p=mix(p,pivot+rotate_point(p-pivot-reaction_delta,-reaction_angle),weight);
		vec4 head=texture(expression_skin,clamp((p+0.5)/vec2(660.0,480.0),vec2(0.0),vec2(1.0)));
		head.a *= in_art(p);
		base = mix(base,head,weight);
	}
	float a=smoothstep(0.0,1.0,magic);
	float b=smoothstep(1.0,2.0,magic);
	float c=smoothstep(2.0,3.0,magic);
	vec3 ba[4]=vec3[4](vec3(101,305,34),vec3(175,422,21),vec3(325,351,26),vec3(445,290,46));
	vec3 ca[4]=vec3[4](vec3(81,305,36),vec3(200,421,48),vec3(325,351,28),vec3(450,291,54));
	float br=b, cr=c;
	for (int i=0;i<4;i++) {
		if (distance(p,ba[i].xy)<ba[i].z*1.12) br=flower(p,ba[i],b);
		if (distance(p,ca[i].xy)<ca[i].z*1.12) cr=flower(p,ca[i],c);
	}
	vec2 s=clamp((p+0.5)/vec2(660.0,480.0),vec2(0.0),vec2(1.0));
	float valid=in_art(p)*shade.a;
	if (sun || moon) {
		vec3 flank = vec3(345,350,196);
		vec3 flower = vec3(493,107,42);
		vec3 raw = base.rgb;
		vec4 skin_patch = texture(expression_skin,clamp((p+vec2(0,flank.z*0.19)+0.5)/vec2(660,480),vec2(0.0),vec2(1.0)));
		float ink=release_ink_mask(expression_skin,s,vec2(660,480),p,flank);
		vec3 clean = release_cleanup(raw,skin_patch,ink,magic);
		clean = release_crest(expression_skin,vec2(660,480),p,flower,clean,magic);
		if (moon) {
			base.rgb = moon_body_style(raw,clean,p,flank,vec3(568,125,43),magic);
			base.a *= 1.0-moon_leaf_coverage(p,vec4(100,297,138,135));
			return base;
		}
		vec3 honey = natural_sun_palette(clean);
		vec4 first = texture(body_1,s);
		base.rgb = mix(honey,sun_body_ink(clean,first,p,flank,magic),valid);
		base.rgb = mix(base.rgb,sun_body_markings(base.rgb,p,flank,vec3(568,125,43),magic),valid);
		return base;
	}
	base=over(base,texture(body_1,s),a*valid);
	base=over(base,texture(body_2,s),br*valid);
	return over(base,texture(body_3,s),cr*valid);
}
vec4 wing(vec2 uv, float slot, bool matte) {
	vec4 base=texture(base_atlas,tile_uv(uv,slot,4.0));
	if (base.a <= 0.0) return base;
	vec2 p=source_point(uv,slot);
	vec4 shade=texture(shade_atlas,tile_uv(uv,slot,5.0));
	vec2 s=clamp((p+0.5)/vec2(660.0,480.0),vec2(0.0),vec2(1.0));
	vec3 natural = base.rgb;
	vec4 one=texture(wing_1,s), two=texture(wing_2,s), three=texture(wing_3,s);
	float c=smoothstep(2.0,3.0,magic), cr=c;
	vec3 anchors[3]=vec3[3](vec3(320,185,26),vec3(355,209,34),vec3(405,232,31));
	for (int i=0;i<3;i++) {
		if (distance(p,anchors[i].xy)<anchors[i].z*1.12) cr=flower(p,anchors[i],c);
	}
	vec3 light=shade.rgb*1.1;
	float valid=shade.a*in_art(p);
	if (moon) {
		float inner=texture(underside_atlas,tile_uv(uv,slot*0.5,2.0)).r;
		base.rgb=moon_wing_style(natural,one.rgb,p,vec4(300,185,225,147),magic,valid,inner);
		return base;
	}
	if (sun) {
		float a = smoothstep(0.0,1.0,magic);
		float b = smoothstep(1.0,2.0,magic);
		vec3 honey = natural_sun_palette(natural);
		base.rgb = sun_golden_veins(honey,one.rgb,one.a*valid*(0.62*a+0.38*b));
		base.rgb = sun_copper_accent(base.rgb,c*0.88);
		// The fan fits the interior of the existing outer membrane and shares its lighting.
		vec4 fan = sun_stamp(sun_wing,p,vec2(312,188),vec2(196,120),-0.32);
		base.rgb = sun_paint_stamp(base.rgb,fan,c*valid*0.95);
		base.rgb = mix(base.rgb,base.rgb+(1.0-base.rgb)*vec3(0.11,0.12,0.09),c*0.30);
		float underside = texture(underside_atlas,tile_uv(uv,slot*0.5,2.0)).r;
		float luminance = dot(honey,vec3(0.2126,0.7152,0.0722));
		float calm = 0.26*b+0.74*c;
		vec3 quiet = mix(honey,vec3(luminance+0.07,luminance,luminance-0.07),0.23*calm);
		quiet = mix(quiet,vec3(0.82,0.65,0.43),0.09*calm);
		if (matte) base.rgb = mix(base.rgb,quiet,underside);
		return base;
	}
	base.rgb=mix(base.rgb,one.rgb*light,one.a*smoothstep(0.0,1.0,magic)*valid);
	base.rgb=mix(base.rgb,two.rgb*light,two.a*smoothstep(1.0,2.0,magic)*valid);
	base.rgb=mix(base.rgb,three.rgb*light,three.a*cr*valid);
	if (matte) base.rgb = mix(base.rgb, ventral(natural, magic), texture(underside_atlas, tile_uv(uv, slot*0.5, 2.0)).r);
	return base;
}
vec4 foliage(vec2 uv, float slot, bool matte) {
	if (sun || moon) return vec4(0.0);
	vec4 shade=texture(shade_atlas,tile_uv(uv,slot,5.0));
	vec2 p=source_point(uv,slot);
	vec4 paint=texture(sprigs,clamp((p+0.5)/vec2(660.0,480.0),vec2(0.0),vec2(1.0)));
	paint.a *= shade.a*in_art(p)*smoothstep(2.0,3.0,magic);
	paint.rgb *= shade.rgb*1.1;
	if (matte) paint.a *= 1.0-texture(underside_atlas, tile_uv(uv, slot-3.0, 2.0)).g;
	return paint;
}
vec4 composite(vec2 uv, bool matte) {
	vec4 result=wing(uv,0.0,matte);
	result=over(result,foliage(uv,3.0,matte),1.0);
	result=over(result,body(uv),1.0);
	result=over(result,wing(uv,2.0,matte),1.0);
	return over(result,foliage(uv,4.0,matte),1.0);
}

void fragment() {
	vec4 result=composite(UV,true);
	if (sun || moon) {
		// These identities have registered pigment/crest cleanup, including at power zero.
		COLOR = result;
	} else if (!reacting && magic < 0.08) {
		vec4 natural=texture(base_atlas,tile_uv(UV,3.0,4.0));
		vec4 unchanged=composite(UV,false);
		natural.rgb=clamp(natural.rgb+result.rgb-unchanged.rgb,vec3(0.0),vec3(1.0));
		COLOR=mix(natural,result,smoothstep(0.0,0.08,magic));
	} else {
		COLOR=result;
	}
}
