shader_type canvas_item;
render_mode unshaded;
#include "res://dragon_adventure/sun/palette.gdshaderinc"
#include "res://dragon_adventure/moon/release.gdshaderinc"
uniform vec3 sun_flank_rect;
uniform vec3 sun_forehead_rect;
uniform vec4 sun_wing_rect;
uniform sampler2D expression_skin : filter_linear,repeat_disable;
uniform sampler2D layer_1 : filter_linear,repeat_disable;
uniform sampler2D layer_2 : filter_linear,repeat_disable;
uniform sampler2D layer_3 : filter_linear,repeat_disable;
uniform float magic = 0.0;
uniform vec2 reaction_delta = vec2(0.0);
uniform float reaction_angle = 0.0;
vec4 over(vec4 dst, vec4 src,float strength) {
	float sa=src.a*strength;
	float a=sa+dst.a*(1.0-sa);
	return vec4((src.rgb*sa+dst.rgb*dst.a*(1.0-sa))/max(a,0.00001),a);
}
float flower(vec2 p,vec3 anchor,float amount) {
	float d=distance(p,anchor.xy)/anchor.z;
	float zone=1.0-smoothstep(0.82,1.12,d);
	float grown=(1.0-smoothstep(amount*1.25-0.09,amount*1.25+0.09,d))*smoothstep(0.0,0.12,amount);
	return mix(amount,grown,zone);
}
void fragment() {
	vec2 p=UV*vec2(484,375)-0.5;
	vec2 pivot=vec2(327,167);
	vec2 q=p-pivot-reaction_delta;
	float a=-reaction_angle;
	float weight=smoothstep(194.0,244.0,p.x)*(1.0-smoothstep(158.0,225.0,p.y));
	p=mix(p,pivot+vec2(cos(a)*q.x-sin(a)*q.y,sin(a)*q.x+cos(a)*q.y),weight);
	vec2 uv=clamp((p+0.5)/vec2(419,375),vec2(0),vec2(1));
	vec4 result=texture(expression_skin,uv);
	vec4 natural=result;
	result=over(result,texture(layer_1,uv),smoothstep(0.0,1.0,magic));
	float b=smoothstep(1.0,2.0,magic),c=smoothstep(2.0,3.0,magic),br=b,cr=c;
	vec3 anchors[4]=vec3[4](vec3(229,245,19),vec3(183,267,14),vec3(100,325,12),vec3(153,312,12));
	for(int i=0;i<4;i++){
		if(distance(p,anchors[i].xy)<anchors[i].z*1.12){
			if(i<2)br=flower(p,anchors[i],b);
			cr=flower(p,anchors[i],c);
		}
	}
	result=over(result,texture(layer_2,uv),br);
	result=over(result,texture(layer_3,uv),cr);
	if (sun || moon) {
		vec3 raw=natural.rgb;
		vec4 skin_patch=texture(expression_skin,clamp(uv+vec2(0,sun_flank_rect.z*0.19)/vec2(419,375),vec2(0.0),vec2(1.0)));
		float ink=release_ink_mask(expression_skin,uv,vec2(419,375),p,sun_flank_rect);
		vec3 clean=release_cleanup(raw,skin_patch,ink,magic);
		clean=release_crest(expression_skin,vec2(419,375),p,release_flower_rect,clean,magic);
		if (moon) {
			vec3 color=moon_body_style(raw,clean,p,sun_flank_rect,sun_forehead_rect,magic);
			vec2 q=(p-sun_wing_rect.xy)/max(sun_wing_rect.zw*0.72,vec2(1.0));
			float membrane=1.0-smoothstep(0.64,1.0,length(q));
			color=mix(color,moon_wing_style(raw,raw,p,sun_wing_rect,magic,1.0,0.0),membrane);
			result=vec4(color,natural.a*(1.0-moon_leaf_coverage(p,moon_tail_rect)));
		} else {
			result=vec4(sun_grounded(clean,texture(layer_1,uv),p,sun_flank_rect,sun_forehead_rect,sun_wing_rect,magic),natural.a);
		}
	}
	result.a*=step(0.0,p.x)*step(0.0,p.y)*step(p.x,418.0)*step(p.y,374.0);
	COLOR=result;
}
