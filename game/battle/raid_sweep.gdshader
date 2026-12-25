shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
#include "res://core/screen_color.gdshaderinc"

// 용의 숨이 쓸고 갈 마당 반쪽. 등고선을 따라 안전한 쪽으로 화살이 흐르고, 판정 뒤 불길이 부채꼴로 번진다.
// 경계는 판정과 같은 world x = ±gap 을 쓴다 (RaidTimeline sweep_gap).
uniform float side = -1.0;
uniform float gap = -0.6;
#include "res://game/battle/raid_fire.gdshaderinc"
#include "res://game/battle/raid_sigil.gdshaderinc"
uniform float warn = 0.0;
uniform float charge = 0.0;
uniform float burn = 0.0;
uniform float clock = 0.0;
uniform vec2 source = vec2(0.0, -7.0);
uniform vec2 strike;
uniform vec4 sweep_wake;
uniform vec2 terrain_extent;
uniform vec2 wave_delay;
varying vec2 world;

void vertex() {
	VERTEX.x = max(VERTEX.x * side, gap - 0.6) * side;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

vec4 half_sweep() {
	float x = world.x * side - gap;
	if (x < -0.14 || (warn <= 0.0 && burn <= 0.0)) {
		return vec4(0.0);
	}
	float inside = smoothstep(-0.035, 0.025, x);
	float rim = 1.0 - smoothstep(0.05, 0.105, abs(x));
	float band = 1.0 - smoothstep(0.16, 0.46, x);
	float tooth = abs(fract(world.y * 0.6) - 0.5);
	float marker = abs(x - 0.36 - tooth * 1.23 - 0.1 * sin(clock * 6.0));
	float arrows = (1.0 - smoothstep(0.048, 0.096, marker)) * (1.0 - smoothstep(0.28, 0.38, tooth));
	vec2 ray = world - source;
	float away = length(ray);
	float ripple = fract(away * 0.34 - clock * 0.79);
	float wave = smoothstep(0.59, 0.93, ripple) * (1.0 - smoothstep(0.93, 0.99, ripple));
	float line = max(rim, arrows);
	float alpha = warn * max(line, inside * (0.25 + 0.13 * charge + 0.06 * wave + 0.22 * band));
	vec3 tint = mix(vec3(0.20,0.001,0.007), vec3(0.56,0.007,0.009), wave);
	tint = mix(tint, vec3(1.86,0.53,0.21), line);
	vec2 q = (world-strike)/4.02;
	if (warn > 0.0 && dot(q,q) < 1.0) {
		vec4 mark = impact_sigil(q,clock,charge,side);
		tint = mix(tint, mark.rgb, mark.a);
		alpha = max(alpha,warn*mark.a*inside);
	}
	if (burn > 0.0 && inside > 0.0) {
		float age = 1.0-burn;
		vec2 travel = sweep_wake.xy-strike;
		vec2 recent = sweep_wake.xy-sweep_wake.zw;
		float along = clamp(dot(world-strike,travel)/max(dot(travel,travel),0.001),0.0,1.0);
		float fresh = clamp(dot(world-sweep_wake.zw,recent)/max(dot(recent,recent),0.001),0.0,1.0);
		vec2 bed_offset = world-(strike+travel*along);
		bed_offset.y -= 4.6 * along * (1.0-along) * pow(abs(travel.x)/5.4,2.0);
		vec2 hot_offset = world-(sweep_wake.zw+recent*fresh);
		float bed_d2 = dot(bed_offset,bed_offset);
		float hot_d2 = dot(hot_offset,hot_offset);
		vec2 border = terrain_extent-abs(world);
		float margin = min(x,min(border.x,border.y));
		float terrain_mask = smoothstep(0.0,0.87,margin);
		// 1차 압력파를 뒤따라 불이 바닥을 타고 달린다. 바깥쪽은 늦게 붙고 늦게 식는다.
		vec2 delta = world-strike;
		float radial = length(delta);
		float arrival = radial*(wave_delay.x+wave_delay.y*radial);
		float local = age-arrival;
		if (local > -0.08 && margin > 0.0) {
			vec2 axis = delta/max(radial,2.8);
			vec2 across = vec2(-axis.y,axis.x);
			vec2 drift = vec2(side*1.9,2.7)*age;
			vec4 gust = turbulence(vec3(world*0.74-drift*0.51,clock*1.11));
			vec2 flow = delta*(1.68-0.68*age)-drift-axis*gust.w*0.91+across*gust.x*0.62;
			vec3 fire = eddies(vec3(flow,clock*1.62),clock);
			float plume = fire.x+0.47*fire.z+0.72*gust.y;
			float trail = local+0.045*plume+0.061*gust.x;
			float wave_on = smoothstep(-0.033,0.035,trail)*smoothstep(0.0,0.045,age)*smoothstep(-0.08,-0.025,local);
			float rolling = 1.0-smoothstep(0.045,0.24,trail);
			float fray = smoothstep(0.01,1.88,margin+min(1.0,margin)*(0.89*plume+0.58*gust.z));
			float fuel = smoothstep(-0.48,0.52,plume*0.75+fire.y*0.51+0.20*rolling);
			float hot = (1.0-smoothstep(0.21,0.72,trail-0.18*plume))*(1.0-smoothstep(0.64,0.95,age));
			float bed = fuel*hot;
			float crest = (0.54+0.46*fuel)*rolling;
			float heat = 0.12+hot*(0.16+0.41*plume)+0.28*bed+0.34*crest+0.22*fire.y;
			float coal = (0.36+0.52*fuel)*(1.0-smoothstep(0.61,1.0,age));
			vec3 light = radiance(heat)*vec3(1.32,0.72,0.39);
			vec3 ash = mix(vec3(0.046,0.003,0.008),vec3(0.78,0.033,0.003),coal*coal);
			float cover = wave_on*fray*max(0.60*coal,0.36*hot+0.55*bed+0.31*crest);
			float burning = clamp(hot*0.71+0.68*bed+crest,0.0,1.0);
			vec3 field = mix(ash,light,burning);
			tint = mix(tint,field,clamp(cover/max(alpha,0.02),0.0,1.0));
			alpha = max(alpha,cover);
		}
		if (bed_d2 < 8.0 || hot_d2 < 8.0) {
			vec3 flow = vec3(world*1.53 - bed_offset*0.37,clock*1.75);
			vec4 curl = turbulence(flow);
			float grain = dot(curl.xy,vec2(0.74,0.26));
			float contact = exp2(-max(0.0,hot_d2 + grain*0.55)*0.62);
			float wake = exp2(-max(0.0,bed_d2 + grain*0.74)*0.42);
			float ignition = smoothstep(0.0,0.095,age);
			float cool = 1.0-smoothstep(0.63,0.96,age);
			float flame = contact*ignition*cool*(1.0-smoothstep(5.5,8.0,hot_d2));
			float coal = wake*burn*(0.44+0.56*smoothstep(0.04,0.36,grain+0.12))*(1.0-smoothstep(5.5,8.0,bed_d2));
			float heat = flame*(0.79+0.53*max(grain,0.0))+coal*0.24;
			vec3 coals = mix(vec3(0.12,0.008,0.007),vec3(0.64,0.08,0.013),coal);
			vec3 plume = mix(coals,radiance(heat)*vec3(1.18,0.93,0.76),smoothstep(0.12,0.76,flame));
			float intensity = terrain_mask*max(0.38*coal,0.89*flame);
			tint = mix(tint,plume,intensity);
			alpha = max(alpha,intensity);
		}
		float afterglow = band * inside * (1.0-smoothstep(0.02,0.25,age))*0.28;
		tint = mix(tint,vec3(1.25,0.22,0.052),afterglow);
		alpha = max(alpha,afterglow);
	}
	return vec4(tint, min(alpha, 0.97));
}

void fragment() {
	vec4 result = half_sweep();
	ALBEDO = result.rgb;
	ALPHA = result.a;
	ALBEDO = TO_SCREEN(ALBEDO);
}
