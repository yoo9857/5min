shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
#include "res://core/screen_color.gdshaderinc"

uniform sampler2D glyph : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 tone : source_color;
uniform float radius;
uniform float blast;
uniform float extent;
uniform bool twin;
uniform vec2 other;
#include "res://game/battle/raid_fire.gdshaderinc"
#include "res://game/battle/raid_sigil.gdshaderinc"
uniform float clock;
uniform bool moon;
uniform float charge;
uniform float focus;
uniform float danger;
uniform float impact;
varying vec2 runes;

void vertex() {
	float t = clock * 0.32 * (moon ? 1.0 : -1.0);
	vec2 q = (UV - 0.5) * extent / radius;
	runes = 0.5 + mat2(vec2(cos(t), sin(t)), vec2(-sin(t), cos(t))) * q * 0.91;
}

float ring(float d, float target, float w) {
	return 1.0 - smoothstep(w, w + 0.021, abs(d - target));
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * extent;
	float r = length(p);
	float d = r / radius;
	float seam = dot(p-0.5*other,(other/max(length(other),0.001)));
	bool linked = twin && (danger > 0.0 || impact > 0.0);
	if (r > max(1.67*radius,blast+0.14) || (linked && (seam > 0.0 || (seam >= 0.0 && !moon)))) {
		discard;
	}
	float a = atan(p.y, p.x + 0.00001);
	float beat = 0.5 + 0.5 * sin(clock * 5.0);
	float dial = fract((a + PI * 0.5) / TAU);
	vec3 light = LINEAR4(tone).rgb;
	float spoke = abs(fract(a * 8.0 / TAU + 0.5) - 0.5);
	float rim = ring(d, 0.95, 0.017) + ring(d, 0.6, 0.004) * 0.65;
	float rays = 1.0 - smoothstep(0.95, 1.12, spoke * 5.7 + abs(d - 0.43) * 8.0);
	float icon = 1.0 - smoothstep(0.29, 0.32, d);
	if (moon) {
		icon = (1.0-smoothstep(0.42, 0.45, d)) * smoothstep(0.36, 0.39, length(p/radius - vec2(0.16,-0.12)));
		vec2 star = abs(p / radius - vec2(0.22, -0.17));
		icon += 1.0 - smoothstep(0.115, 0.15, star.x * 1.4 + star.y);
	} else {
		icon += rays;
	}
	// 종판 가장자리의 금속 띠와 여덟 개의 보석. 공명하면 띠 바깥으로 잔광이 번진다.
	float etch = LINEAR4(texture(glyph, runes)).a * smoothstep(0.55, 0.68, d);
	float facet = 1.0 - smoothstep(0.91, 1.08, spoke * 7.0 + abs(d - 1.0) * 7.5);
	float glint = 0.5 + 0.5 * cos(a * 3.0 + 1.1);
	vec3 bronze = mix(vec3(0.16,0.046,0.017), vec3(1.0,0.63,0.20), glint);
	vec3 metal = vec3(0.008,0.014,0.028) + light * (0.02 + 0.09 * (1.0 - smoothstep(0.0, 0.63, d)));
	metal = mix(metal, bronze, max(ring(d, 1.0, 0.037), facet));
	float jewel = smoothstep(0.74, 0.9, facet);
	vec3 col = metal + light * (rim + icon + etch * 0.84 + jewel) * (0.59 + focus * (0.81 + beat * 0.52));
	float opacity = max(facet, 1.0 - smoothstep(1.055, 1.11, d));
	float halo = (1.0 - smoothstep(1.0, 1.51, d)) * smoothstep(1.03, 1.1, d);
	float wave = fract(clock * 0.87);
	float crest = ring(d, 1.06 + wave * 0.53, 0.019) * (1.0 - wave);
	float edge = ring(d, 1.13, 0.013) * smoothstep(-0.2, 0.2, cos(4.0 * a + clock * 2.5));
	col += light * (halo * 0.8 + edge + crest) * focus;
	opacity = max(opacity, (0.48*halo + edge + crest) * focus);
	float arc = ring(d, 0.93, 0.055) * step(dial, charge) * step(0.001, charge);
	col += vec3(2.4) * arc;
	if (danger > 0.0) {
		// 겹친 원의 안쪽 테두리를 걷어 내고 맞닿은 부분을 한 번만 그린다.
		float zone = r / blast;
		float inside = 1.0 - smoothstep(blast-0.052,blast+0.027,r);
		float boundary = ring(r, blast, 0.039);
		vec4 mark = impact_sigil(p/blast,clock,danger, moon ? -1.0 : 1.0);
		float ignition = smoothstep(0.62,1.0,danger);
		if (ignition > 0.0 && r < blast) {
			vec3 drift = turbulence(vec3(1.62*p.x,1.62*p.y,clock*1.36)).xyz;
			float coals = smoothstep(0.12,0.56,drift.x+0.26*drift.z+0.18*zone);
			float iris = smoothstep(0.29,0.53,zone);
			mark.rgb += ignition*(vec3(0.27,0.041,0.009)*coals*iris + vec3(0.39,0.034,0.005)*exp2(-25.0*zone*zone));
		}
		col = mark.rgb + vec3(0.76,0.012,0.008)*boundary;
		opacity = max(inside*mark.a, boundary);
	} else if (impact > 0.0) {
		float age = 1.0 - impact;
		float zone = r/blast;
		float blast_front = 1.0-pow(max(0.0,1.0-age*2.22),2.0);
		vec2 ray = p / max(r,2.2);
		vec2 sweep = p * 1.78 - ray * blast_front*1.66;
		vec3 hot = eddies(vec3(sweep,clock*1.45), age);
		float edge_in = 1.0-smoothstep(clamp(0.84+hot.z*0.15,0.62,0.95),1.0,zone);
		float tail = blast_front - zone + hot.x*0.20 + hot.z*0.12;
		vec4 residual = vec4(0.0);
		float rune = (1.0-smoothstep(-0.14,0.05,tail))*(1.0-smoothstep(0.14,0.53,age));
		if (rune > 0.001 && zone < 1.0) {
			residual = impact_sigil(p/blast,clock,1.0,moon ? -1.0 : 1.0);
		}
		float edge_hot = smoothstep(-0.19,0.015,tail)*(1.0-smoothstep(0.01,0.49,tail));
		float cooling = 1.0-smoothstep(0.36,0.86,age-0.12*hot.y);
		float heat = edge_hot*(0.57+hot.y*0.92)+smoothstep(-0.08,0.12,tail)*(0.51+0.58*hot.x);
		float pulse = 1.0-smoothstep(0.0,0.14,age);
		vec3 firelight = radiance(heat+0.55*pulse);
		float chars = smoothstep(-0.22,0.29,hot.z+0.06)*(1.0-smoothstep(0.31,0.96,age));
		vec3 burnt = mix(vec3(0.016,0.004,0.008),vec3(0.68,0.06,0.002),chars*chars);
		float scorch = edge_in * smoothstep(-0.25,0.07,tail) * (1.0-smoothstep(0.27,1.0,age));
		float flash = ring(r,blast,0.041)*pulse;
		float lit = smoothstep(-0.20,0.04,tail);
		float glow = edge_in * clamp(cooling*((0.48+0.26*hot.z)*lit+0.54*edge_hot)+pulse*(0.10+0.46*lit),0.0,1.0);
		float back = smoothstep(0.22,0.65,age);
		float return_wave = ring(d,1.86-1.72*back,0.061)*sin(PI*back);
		col = mix(mix(col,residual.rgb,rune),burnt,scorch*0.52);
		opacity = max(opacity,residual.a*rune);
		col = mix(col,firelight*vec3(1.74,1.04,0.62),glow);
		col += light*(2.7*return_wave + back*impact*3.5*(icon+etch)) + vec3(1.5,0.88,0.2)*flash;
		opacity = max(opacity,max(max(glow+0.18*scorch,0.52*scorch),max(return_wave,flash)));
	}
	ALBEDO = col;
	ALPHA = min(opacity, 1.0);
	ALBEDO = TO_SCREEN(ALBEDO);
}
