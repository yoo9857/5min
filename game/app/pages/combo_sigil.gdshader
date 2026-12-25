shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
// motif 의 자리는 원본(art/collection/raw, 1254px)에서 잰 것이다. 화면에는 늘 절반보다 작게 나와서 게임에는 628px 로 줄인 그림을 넣는다
const float DRAWN = 1254.;
uniform sampler2D illustration : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 motif;
uniform sampler2D plate : filter_linear, repeat_disable;
uniform vec4 aura : source_color;
uniform vec4 edge : source_color;
uniform int glyph;
uniform vec3 phase;

vec2 tile_uv(int idx, vec2 point) {
	vec2 tile = vec2(float(idx%4), float(idx/4));
	return (tile+0.5+clamp(point,-0.98,0.98)*0.5)*0.25;
}

vec2 rotate_point(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c*p.x-s*p.y,s*p.x+c*p.y);
}

void fragment() {
	float age = phase.x;
	float hit = phase.y;
	float open = smoothstep(-0.24,-0.025,age);
	float settle = max(age,0.);
	float strike = sin(32.*settle)*exp(-12.*settle);
	float scale = 0.79+0.21*open-0.061*strike+0.024*hit;
	vec2 local = (UV-0.5)*236.;
	vec2 p = local/scale;
	float radius = length(p);
	float time = 0.38*age - 0.21*exp(-5.*settle);
	float span = 0.88+0.12*open;
	vec2 z = p/span;
	float mask = 1.-smoothstep(86.,112.,radius);
	float glow = 1.-smoothstep(0.,0.34,abs(age-0.04));
	vec3 pigment = aura.rgb;
	vec3 light = edge.rgb;
	float bloom = 0.027+0.054*hit;
	float shade = (1.-smoothstep(63.,91.,radius))*0.97;
	float rim = exp(-abs(radius-66.)*0.128);
	float core = exp(-radius*radius/1830.);
	vec3 rgb = vec3(0.012,0.018,0.062)*shade;
	rgb += pigment*(0.092*rim+0.025+hit*0.039)*mask;
	rgb += light*bloom*core;
	float alpha = shade;
	if (radius>40.) {
		float travel = time+0.07*sin(2.7*age);
		vec2 orbit = rotate_point(z,travel);
		vec2 arc = rotate_point(z,-travel*1.34);
		vec2 line_uv = tile_uv(13,orbit/107.);
		vec2 plume_uv = tile_uv(14,arc/91.);
		vec2 cap_uv = tile_uv(15,p/114.);
		float lines = textureLod(atlas,line_uv,0.44).a;
		bool wild = glyph==0 || glyph==3 || glyph==5 || glyph==7 || glyph==11;
		float plume = textureLod(atlas,plume_uv,0.53).a;
		float cap = textureLod(atlas,cap_uv,0.37).a;
		float mist = textureLod(atlas,cap_uv,3.52).a+textureLod(atlas,plume_uv,3.63).a;
		float spark = pow(abs(arc.x/radius*span),19.);
		float twinkle = pow(abs(orbit.y/radius*span),31.);
		float weight = lines*(wild ? 0.028 : 0.55+0.15*twinkle) + plume*(wild ? 0.68+0.1*spark : 0.03) + cap*0.48;
		float show = smoothstep(-0.20,-0.026,age)*mask;
		rgb += (pigment*mist*(0.24+0.11*spark+0.09*hit)+light*weight*(0.78+0.13*hit)+vec3(0.88,0.91,1.)*(cap*0.29+plume*0.04+lines*0.04))*show;
		alpha = max(alpha,min(1.,weight*0.86)*show);
		float tip = length(vec2(abs(p.x)-82.,p.y)*vec2(0.64,1.26));
		float crown = length(vec2(p.x,abs(p.y)-84.)*vec2(1.4,0.63));
		float stars = exp(-min(tip,crown)*0.19);
		rgb += (light+vec3(0.18))*stars*(0.56+0.22*hit+0.21*sin(age*6.))*show;
	}
	if (radius<74.) {
		vec2 offset = p*motif.z/(61.+0.8*sin(age*4.2)+glow*2.4);
		float distance_px = max(abs(offset.x),abs(offset.y));
		vec2 cell = (motif.xy+clamp(offset,vec2(-152.),vec2(152.)))/DRAWN;
		vec3 art = textureLod(illustration,cell,0.04).rgb;
		vec3 haze = textureLod(illustration,cell,2.31).rgb;
		float coverage = (1.-smoothstep(148.,154.,distance_px))*(1.-smoothstep(64.,74.,radius));
		float reveal = 1.-smoothstep(-13.,12.,radius-open*86.);
		float reflection = exp(-abs(p.y+0.42*p.x+78.-168.*age)*0.065);
		float ink = smoothstep(0.01,0.23,max(max(art.r,art.g),art.b));
		vec3 paint = art*(1.04+0.07*hit)+reflection*(art*0.22+vec3(0.062)*ink);
		vec3 halo = haze*(0.28+0.2*hit);
		rgb += (paint+halo*(1.-ink)-rgb*ink)*coverage*reveal;
	}
	float dock = 1.;
	if (local.y>65.) {
		vec2 uv = (local+vec2(0.,-174.))/vec2(696.,210.)+0.5;
		dock -= texture(plate,uv).a;
	}
	COLOR = vec4(rgb,alpha)*(phase.z*open*dock*mask);
}
