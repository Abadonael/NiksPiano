uniform bool moon = false;
uniform vec3 release_flower_rect;
uniform vec4 moon_tail_rect;

// The original face and belly stay creamy. Green watercolor pigment becomes lavender-blue.
vec3 moon_palette(vec3 color) {
	float mask = smoothstep(-0.15,-0.025,color.g-color.r)*smoothstep(0.055,0.22,color.g-color.b);
	float l = dot(color,vec3(0.2126,0.7152,0.0722));
	vec3 lavender = vec3(l*0.88+0.08,l*0.85+0.065,l*1.04+0.16);
	return clamp(mix(color,lavender,mask),vec3(0.0),vec3(1.0));
}

float release_ink(vec3 color, vec2 p, vec3 flank) {
	float l = dot(color,vec3(0.2126,0.7152,0.0722));
	float green = smoothstep(-0.04,0.035,color.g-color.r)*smoothstep(0.045,0.15,color.g-color.b);
	vec2 local = (p-flank.xy)/max(vec2(flank.z*1.30,flank.z*0.57),vec2(1.0));
	float region = 1.0-smoothstep(0.65,1.08,length(local));
	vec2 tail = (p-flank.xy-vec2(-0.88,0.44)*flank.z)/max(vec2(0.80,0.39)*flank.z,vec2(1.0));
	region = max(region,1.0-smoothstep(0.64,1.07,length(tail)));
	return green*region*(1.0-smoothstep(0.52,0.69,l));
}

float release_ink_sample(vec4 paint,vec2 p,vec3 flank) {
	return release_ink(paint.rgb,p,flank)*smoothstep(0.20,0.85,paint.a);
}

// Expand the small local ink mask over the painted leaf outlines. This samples the
// original registered artist texture, so it remains aligned in every pose.
float release_ink_mask(sampler2D art, vec2 uv, vec2 artist_size, vec2 p, vec3 flank) {
	vec2 d=vec2(flank.z*0.031)/artist_size;
	float mask=release_ink_sample(texture(art,uv),p,flank);
	mask=max(mask,release_ink_sample(texture(art,clamp(uv+vec2(d.x,0.0),vec2(0.0),vec2(1.0))),p,flank));
	mask=max(mask,release_ink_sample(texture(art,clamp(uv-vec2(d.x,0.0),vec2(0.0),vec2(1.0))),p,flank));
	mask=max(mask,release_ink_sample(texture(art,clamp(uv+vec2(0.0,d.y),vec2(0.0),vec2(1.0))),p,flank));
	return max(mask,release_ink_sample(texture(art,clamp(uv-vec2(0.0,d.y),vec2(0.0),vec2(1.0))),p,flank));
}

float crest_donor_weight(vec4 pigment) {
	float green = smoothstep(-0.09,0.015,pigment.g-pigment.r);
	return smoothstep(0.35,0.94,pigment.a)*(0.06+green*smoothstep(0.05,0.17,pigment.g-pigment.b));
}

// Clone watercolor grain from the adjacent crest leaves in registered artist space.
vec3 release_crest(sampler2D art, vec2 artist_size, vec2 p, vec3 flower, vec3 original, float magic) {
	float hide_flower = moon ? 1.0 : 1.0-smoothstep(1.0,2.0,magic);
	vec2 local = (p-flower.xy)/max(flower.z,1.0);
	if (hide_flower <= 0.0 || length(local) > 1.25) return original;
	vec2 center = flower.xy+0.5;
	vec4 lower = texture(art,clamp((center+flower.z*(vec2(-1.22,0.89)+local*0.49))/artist_size,vec2(0.0),vec2(1.0)));
	vec4 left = texture(art,clamp((center+flower.z*(vec2(-1.59,0.24)+local*0.48))/artist_size,vec2(0.0),vec2(1.0)));
	vec4 stem = texture(art,clamp((center+flower.z*(vec2(-0.50,1.44)+local*0.48))/artist_size,vec2(0.0),vec2(1.0)));
	float lower_weight = crest_donor_weight(lower);
	float left_weight = crest_donor_weight(left)*(0.40+0.62*(1.0-smoothstep(-0.75,0.55,local.y)));
	float stem_weight = crest_donor_weight(stem)*(0.36+0.65*smoothstep(-0.60,0.65,local.x));
	float coverage = lower_weight+left_weight+stem_weight;
	vec3 crest = (lower.rgb*lower_weight+left.rgb*left_weight+stem.rgb*stem_weight)/max(coverage,0.0001);
	// Let the existing leaf contours through at the perimeter and follow the petal pigment there.
	float petal = smoothstep(-0.025,0.065,original.r-original.g)*smoothstep(0.46,0.70,original.g);
	float feather = 1.0-smoothstep(0.63+0.25*petal,1.09+0.15*petal,length(local*vec2(0.99,1.04)));
	return mix(original,crest,feather*hide_flower*smoothstep(0.0,0.12,coverage));
}

vec3 release_cleanup(vec3 natural, vec4 skin_patch, float ink, float magic) {
	float plain = moon ? 1.0 : 1.0-smoothstep(0.0,1.0,magic);
	float skin_alpha = smoothstep(0.55,0.95,skin_patch.a);
	float l = mix(0.65,dot(skin_patch.rgb,vec3(0.2126,0.7152,0.0722)),skin_alpha);
	float skin_pigment = smoothstep(-0.10,-0.025,skin_patch.g-skin_patch.r)*smoothstep(0.08,0.18,skin_patch.g-skin_patch.b)*smoothstep(0.50,0.66,l);
	vec3 skin = mix(vec3(0.72,0.695,0.405)+vec3(l-0.65)*0.12,skin_patch.rgb,skin_pigment*0.70*skin_alpha);
	return mix(natural,skin,smoothstep(0.035,0.55,ink)*plain);
}

float moon_leaf_coverage(vec2 p, vec4 leaf) {
	vec2 q=(p-leaf.xy)/max(leaf.zw,vec2(1.0));
	return (1.0-smoothstep(0.51,0.65,abs(q.x)))*(1.0-smoothstep(0.39,0.53,q.y))*step(-0.75,q.y);
}

// Moon's five supplied ornaments share a single texture atlas bound in the existing flank slot.
vec4 moon_stamp(float slot, vec2 p, vec2 center, vec2 extent, float angle) {
	vec2 uv = sun_stamp_uv(p,center,extent,angle);
	vec2 cell = vec2(mod(slot,3.0),floor(slot/3.0));
	vec4 paint = texture(sun_flank,(cell+clamp(uv,vec2(0.001),vec2(0.999)))/vec2(3.0,2.0));
	paint.a *= step(0.0,uv.x)*step(uv.x,1.0)*step(0.0,uv.y)*step(uv.y,1.0);
	return paint;
}

vec3 moon_glaze(vec3 base, vec4 paint, float power) {
	float lighting = mix(0.80,1.04,smoothstep(0.18,0.80,dot(base,vec3(0.2126,0.7152,0.0722))));
	return mix(base,paint.rgb*lighting,paint.a*power*0.90);
}

vec3 moon_body_style(vec3 raw, vec3 clean,vec2 p,vec3 flank,vec3 forehead,float magic) {
	float a = smoothstep(0.0,1.0,magic);
	float b = smoothstep(1.0,2.0,magic);
	float c = smoothstep(2.0,3.0,magic);
	vec3 color = moon_palette(clean);
	// The existing body vine becomes a delicate silver pattern in the upper two forms.
	color = mix(color,vec3(0.89,0.84,0.79),release_ink(raw,p,flank)*b*(0.44+0.29*c));
	vec2 extent = vec2(flank.z*0.59,flank.z*0.49);
	vec4 crescent = moon_stamp(0.0,p,flank.xy,extent,0.0);
	vec4 constellation = moon_stamp(2.0,p,flank.xy,extent*mix(1.0,1.30,c),0.0);
	color = moon_glaze(color,crescent,a*(1.0-b*0.75));
	color = moon_glaze(color,constellation,b*(0.82+0.18*c));
	vec4 spark = moon_stamp(1.0,p,flank.xy+vec2(0.42,-0.16)*flank.z,vec2(flank.z*0.18),0.0);
	color = moon_glaze(color,spark,c*0.90);
	vec4 diadem = moon_stamp(4.0,p,forehead.xy+vec2(0,-forehead.z*0.08),vec2(forehead.z*2.35,forehead.z*1.04),-0.08);
	return moon_glaze(color,diadem,b*(0.65+0.35*c));
}

vec3 moon_wing_style(vec3 natural, vec3 vein,vec2 p,vec4 wing,float magic,float valid,float inner) {
	float a = smoothstep(0.0,1.0,magic);
	float b = smoothstep(1.0,2.0,magic);
	float c = smoothstep(2.0,3.0,magic);
	vec3 base = moon_palette(natural);
	vec3 outer = mix(base,base*vec3(0.72,0.75,0.94),b*(0.65+0.35*c));
	float light_vein = smoothstep(0.55,0.78,dot(vein,vec3(0.2126,0.7152,0.0722)))*smoothstep(-0.02,0.055,vein.r-vein.g);
	outer = mix(outer,vec3(0.91,0.85,0.81),light_vein*b*(0.40+0.30*c)*valid);
	vec2 star_center = wing.xy+vec2(-0.04,-0.05)*wing.zw;
	float star_size = wing.z*0.36;
	vec4 star = moon_stamp(1.0,p,star_center,vec2(star_size),0.0);
	outer = moon_glaze(outer,star,a*valid*(0.82+0.18*c));
	vec4 chart = moon_stamp(3.0,p,wing.xy,wing.zw,0.05);
	outer = moon_glaze(outer,chart,b*valid*(0.75+0.25*c));
	vec4 crescent = moon_stamp(0.0,p,wing.xy+vec2(-0.19,-0.12)*wing.zw,vec2(wing.z*0.34,wing.z*0.28),-0.10);
	outer = moon_glaze(outer,crescent,b*valid*(0.73+0.27*c));
	vec4 spark = moon_stamp(1.0,p,wing.xy+vec2(0.22,0.20)*wing.zw,vec2(wing.z*0.20),0.0);
	outer = moon_glaze(outer,spark,c*valid*0.94);
	float l = dot(base,vec3(0.2126,0.7152,0.0722));
	vec3 quiet = mix(base,vec3(l*0.98,l*0.97,l+0.09),b*0.28+c*0.10);
	return mix(outer,quiet,inner);
}
