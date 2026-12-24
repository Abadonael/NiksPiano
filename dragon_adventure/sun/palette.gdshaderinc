// The approved Natural Sun palette, shared with the Animation Lab proof.
vec3 natural_sun_palette(vec3 rgb) {
	float green = smoothstep(-0.15, -0.025, rgb.g - rgb.r);
	float pigment = smoothstep(0.055, 0.22, rgb.g - rgb.b) * green;
	float red = min((1.0 - rgb.r) * 0.85, (rgb.g - rgb.b) * 0.83);
	vec3 honey = rgb + vec3(max(red, 0.0), -0.065, -0.045) * pigment;
	return clamp(honey, vec3(0.0), vec3(1.0));
}

uniform bool sun = false;
uniform sampler2D sun_flank : filter_linear, repeat_disable;
uniform sampler2D sun_forehead : filter_linear, repeat_disable;
uniform sampler2D sun_wing : filter_linear, repeat_disable;

// Brighten the registered botanical ink into warm gold only around the flank.
// This keeps the natural skin, eyes, horns, crown and cream belly at their approved colors.
vec3 sun_body_ink(vec3 natural, vec4 registered, vec2 p, vec3 flank, float magic) {
	vec3 honey = natural_sun_palette(natural);
	float a = smoothstep(0.0,1.0,magic);
	float b = smoothstep(1.0,2.0,magic);
	float luma = dot(natural,vec3(0.2126,0.7152,0.0722));
	float ink = smoothstep(-0.02,0.055,natural.g-natural.r);
	ink *= smoothstep(0.075,0.19,natural.g-natural.b)*(1.0-smoothstep(0.47,0.70,luma));
	float painted = smoothstep(0.045,0.18,dot(registered.rgb,vec3(0.2126,0.7152,0.0722))-luma)*registered.a;
	vec2 local = (p-flank.xy)/max(vec2(flank.z*0.85,flank.z*0.51),vec2(1.0));
	float zone = 1.0-smoothstep(0.64,1.0,length(local));
	vec3 gold = honey + (1.0-honey)*vec3(0.33,0.48,0.29);
	gold = mix(gold,vec3(1.0,0.88,0.60),b*0.38);
	return mix(honey,gold,max(ink*0.88,painted)*zone*(0.50*a+0.48*b));
}

// A warm wash deepens only the stronger membrane folds, leaving the bright honey pigment intact.
vec3 sun_copper_accent(vec3 color, float amount) {
	float chroma = smoothstep(0.13,0.43,color.r-color.b);
	float shadow = 1.0-smoothstep(0.48,0.78,dot(color,vec3(0.2126,0.7152,0.0722)));
	return mix(color,color*vec3(1.0,0.86,0.80),chroma*shadow*amount);
}

vec3 sun_golden_veins(vec3 base, vec3 painted, float amount) {
	float vein = smoothstep(0.52,0.78,dot(painted,vec3(0.2126,0.7152,0.0722)));
	vein *= smoothstep(-0.02,0.055,painted.r-painted.g);
	vec3 gold = mix(base,vec3(1.0,0.90,0.65),0.60);
	gold = mix(gold,natural_sun_palette(painted),0.20);
	return mix(base,gold,vein*amount);
}

// All stamp coordinates remain in the registered artist space.
vec2 sun_stamp_uv(vec2 point, vec2 center, vec2 extent, float angle) {
	vec2 delta = point-center;
	vec2 rotated = vec2(cos(angle)*delta.x+sin(angle)*delta.y,-sin(angle)*delta.x+cos(angle)*delta.y);
	return rotated/max(extent,vec2(1.0))+0.5;
}

vec4 sun_stamp(sampler2D stamp, vec2 point, vec2 center, vec2 extent, float angle) {
	vec2 uv = sun_stamp_uv(point,center,extent,angle);
	vec4 paint = texture(stamp,clamp(uv,vec2(0.0),vec2(1.0)));
	paint.a *= step(0.0,uv.x)*step(uv.x,1.0)*step(0.0,uv.y)*step(uv.y,1.0);
	return paint;
}

vec3 sun_paint_stamp(vec3 base, vec4 paint, float amount) {
	// Translucent gold pigment retains the original brush grain and shaded volume.
	float light = mix(0.74,1.03,smoothstep(0.18,0.85,dot(base,vec3(0.2126,0.7152,0.0722))));
	vec3 gold = mix(base+(1.0-base)*vec3(0.62,0.65,0.40),paint.rgb*light,0.40);
	return mix(base,gold,paint.a*amount*0.85);
}

vec3 sun_body_markings(vec3 base, vec2 p, vec3 flank, vec3 forehead, float magic) {
	float awakening = smoothstep(0.0,1.0,magic);
	float radiant = smoothstep(1.0,2.0,magic);
	float full = smoothstep(2.0,3.0,magic);
	// Sample only the painted scroll ends from the existing flank ornament, so
	// the central disc and radial rays cannot appear in the intermediate forms.
	vec2 uv = sun_stamp_uv(p,flank.xy+vec2(-0.08,-0.04)*flank.z,vec2(0.67,0.28)*flank.z,-0.10);
	vec4 curl = texture(sun_flank,vec2(0.035,0.34)+clamp(uv,vec2(0.0),vec2(1.0))*vec2(0.305,0.32));
	curl.a *= step(0.0,uv.x)*step(uv.x,1.0)*step(0.0,uv.y)*step(uv.y,1.0);
	float curls = (0.24*awakening+0.76*radiant)*(1.0-full);
	base = sun_paint_stamp(base,curl,curls);
	uv = sun_stamp_uv(p,flank.xy+vec2(0.30,-0.12)*flank.z,vec2(0.38,0.20)*flank.z,-0.10);
	curl = texture(sun_flank,vec2(0.67,0.35)+clamp(uv,vec2(0.0),vec2(1.0))*vec2(0.295,0.30));
	curl.a *= step(0.0,uv.x)*step(uv.x,1.0)*step(0.0,uv.y)*step(uv.y,1.0);
	base = sun_paint_stamp(base,curl,curls*0.72);
	vec2 flank_size = vec2(flank.z,flank.z*0.714);
	vec4 mark = sun_stamp(sun_flank,p,flank.xy,flank_size,-0.10);
	base = sun_paint_stamp(base,mark,full*1.06);
	mark = sun_stamp(sun_forehead,p,forehead.xy,vec2(forehead.z),0.0);
	return sun_paint_stamp(base,mark,full*1.06);
}

vec3 sun_grounded(vec3 natural, vec4 awakening, vec2 p, vec3 flank, vec3 forehead, vec4 wing, float magic) {
	if (magic <= 0.0) return natural_sun_palette(natural);
	float a = smoothstep(0.0,1.0,magic);
	float b = smoothstep(1.0,2.0,magic);
	float full = smoothstep(2.0,3.0,magic);
	vec3 base = sun_body_ink(natural,awakening,p,flank,magic);
	vec2 local = (p-wing.xy)/max(wing.zw*0.63,vec2(1.0));
	float membrane = 1.0-smoothstep(0.72,1.0,length(local));
	base = sun_golden_veins(base,natural,membrane*(0.52*a+0.28*b));
	base = sun_copper_accent(base,membrane*full*0.65);
	base = sun_body_markings(base,p,flank,forehead,magic);
	vec4 fan = sun_stamp(sun_wing,p,wing.xy,wing.zw,0.0);
	return sun_paint_stamp(base,fan,full*0.95);
}
