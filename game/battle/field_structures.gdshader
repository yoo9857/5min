shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
#include "res://core/screen_color.gdshaderinc"

// UV2.x follows Finish in field_structures.gd. Shared vertex colours are linear.
// worn = 비바람과 싸움에 삭은 나무 (전쟁터), soil = 다리 어귀에 앉는 흙빛
uniform float worn = 0.0;
uniform vec3 soil = vec3(0.40, 0.27, 0.15);
varying vec3 local;
varying vec2 footprint;

void vertex() {
	local = VERTEX;
	footprint = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
	float phase = MODEL_MATRIX[3].x * 0.71 + MODEL_MATRIX[3].z;
	if (UV2.x == 5.0) {
		float wave = sin(TIME * 3.7 + UV.x * 6.0 + phase);
		VERTEX.z += wave * 0.17 * UV.y;
		VERTEX.y += wave * 0.062 * UV.y;
	} else if (UV2.x == 6.0) {
		float gust = sin(TIME * 9.0 + phase + VERTEX.x * 2.0);
		VERTEX.x += 0.059 * gust;
		VERTEX.y += 0.05 * sin(phase + TIME * 13.0 + VERTEX.x * 5.0);
	}
}

float knot_hash(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float mottling(vec2 p) {
	vec2 i = floor(p);
	vec2 u = fract(p);
	u = u*u*(3.0 - 2.0*u);
	return mix(mix(knot_hash(i),knot_hash(i+vec2(1.0,0.0)),u.x),
		mix(knot_hash(i+vec2(0.0,1.0)),knot_hash(i+vec2(1.0,1.0)),u.x),u.y);
}

// Five rings are carried by the two summit decks. The belfry has a rose window.
float pass_inlay(vec2 p, bool summit) {
	float d = length(p);
	float line = min(abs(d-0.77), abs(d-0.87));
	vec2 a = abs(p);
	if (summit) {
		a = abs(mat2(vec2(0.707,0.707),vec2(-0.707,0.707)) * p);
		line = min(line,abs(max(a.x,a.y)-0.79));
		line = min(line,abs(length(a-vec2(0.28))-0.23));
		line = min(line,abs(d-0.23));
	} else {
		vec2 oct = vec2(max(a.x,a.y),min(a.x,a.y));
		line = min(line,abs(length(oct-vec2(0.49,0.0))-0.206));
		line = min(line,abs(length(oct-vec2(0.35,0.35))-0.206));
		line = min(line,abs(d-0.19));
	}
	return 1.0-smoothstep(0.017,0.044,line);
}

void fragment() {
	vec3 paint = COLOR.rgb;
	float kind = UV2.x;
	ROUGHNESS = 0.86;
	if (kind < 0.5) {
		vec3 cell = floor(local * 9.0);
		float speckle = fract(dot(cell, vec3(0.62, 0.273, 0.767)));
		paint *= 0.89 + 0.2 * speckle;
		// 전쟁터의 돌: 밤에 가라앉고 그을음과 진흙이 묻었다
		float grime = 0.6 * mottling(footprint * 2.7) + 0.4 * mottling(footprint * 8.0 + local.y * 6.0);
		paint = mix(paint, mix(paint * vec3(0.40, 0.36, 0.42), soil, smoothstep(0.42, 0.72, grime) * 0.8), worn);
	} else if (kind < 2.5) {
		float bend = sin(local.x * 2.8 + 5.3 * local.z) + sin(local.x * 7.0 + local.y * 4.0);
		float grain = sin((local.z + local.y) * 33.0 + bend * 0.85);
		paint *= 0.92 + 0.12 * grain + 0.08 * sin(local.x * 3.0);
		if (kind > 1.5) {
			// One stable knot per selected board. Grain curves around the knot.
			float seed = fract(COLOR.r * 17.0 + COLOR.g * 67.0);
			vec2 delta = (UV - vec2(0.19 + seed * 0.62, 0.5 + 0.18 * sin(seed * 39.0))) * vec2(7.8, 1.0);
			float knot = length(delta);
			float rings = sin((13.0 + seed * 6.0) * UV.y + bend + seed * 19.0 + smoothstep(0.12, 0.8, knot) * 3.1);
			float wear = mottling(local.xz * vec2(1.3,9.1) + seed);
			paint *= 0.85 + 0.11 * rings + 0.09 * grain + 0.18 * wear;
			paint *= 1.0 - step(0.57, seed) * 0.64 * (1.0 - smoothstep(0.07, 0.19, knot));
			float edge = min(UV.x, 1.0 - UV.x);
			float seam = min(UV.y, 1.0 - UV.y);
			// Warm polished walking strip, damp irregular edges under the handrails.
			float track = smoothstep(0.17,0.38,edge + 0.082 * (wear - 0.5));
			paint = mix(paint,vec3(0.57,0.31,0.115),track * (0.10 + 0.16 * wear));
			paint *= mix(0.26, 1.0, smoothstep(0.025, 0.23, edge));
			paint *= mix(0.34, 1.0, smoothstep(0.0, 0.09, seam + 0.065 * (wear - 0.5)));
			float moss = 1.0 - smoothstep(0.032,0.131,edge + grain * 0.016 + 0.13 * (wear - 0.5) + 0.047 * sin(local.z * 2.5));
			paint = mix(paint, mix(vec3(0.036,0.067,0.018),vec3(0.19,0.244,0.045),wear),moss * 0.79);
			float crack = abs(UV.y - (0.28 + seed * 0.45) + (wear - 0.5) * 0.11 + 0.027 * bend);
			float split = (1.0 - smoothstep(0.008,0.068,crack)) * (1.0 - smoothstep(0.10,0.31,edge));
			paint *= 1.0 - split * 0.7 * step(0.38,seed);
			vec2 peg = vec2((edge - 0.119) * 8.0, UV.y - 0.5);
			vec3 nail = vec3(0.037, 0.016, 0.012) + vec3(0.25, 0.16, 0.09) * (1.0 - smoothstep(0.02, 0.12, length(peg + vec2(0.04, 0.055))));
			paint = mix(nail, paint, smoothstep(0.13, 0.21, length(peg)));
			ROUGHNESS = mix(0.85,0.59,track);
			// 삭은 널: 물 빠진 잿빛, 불에 그을린 자리
			float ash = dot(paint, vec3(0.3,0.59,0.11));
			float burnt = smoothstep(0.55, 0.78, mottling(footprint * 0.9 + 3.0) * 0.7 + 0.3 * wear);
			paint = mix(paint, mix(vec3(1.02,0.84,0.70) * ash, paint, 0.34) * (1.0 - 0.78 * burnt), worn);
			// 어귀 (UV2.y: 음수 = 상판 끝에 앉은 흙, 0 ~ 1 = 진입 널이 묻힌 정도, 2 를 더하면 다리에서 먼 쪽이 반대편).
			// 널은 온전한 모양을 지키고, 흙이 먼 쪽 모서리와 양 끝에서 완만한 선으로 차올라 한 장씩 덜 드러난다. 구멍이 숭숭 나면 얼룩으로 보인다
			float sunk = UV2.y > 1.5 ? UV2.y - 2.0 : max(UV2.y, 0.0);
			float drift = 0.62 * mottling(footprint * 2.3) + 0.38 * mottling(footprint * 7.1 + 5.0);
			float laden = max(sunk, -UV2.y);
			float dust = smoothstep(0.98 - 0.60 * laden, 1.34 - 0.55 * laden, drift + 0.42 * (1.0 - smoothstep(0.0, 0.30, seam))) * 0.80;
			if (sunk > 0.0) {
				float away = UV2.y > 1.5 ? UV.y : 1.0 - UV.y;
				float swell = mottling(footprint * 1.35 + 9.0) - 0.5;
				float bare = min(away * 0.38 - 0.35 * sunk - 0.16 * swell * smoothstep(0.0, 0.4, sunk),
						(edge * 4.8 - 0.02 - 1.15 * sunk * sunk - 0.9 * swell * sunk) * 0.42);
				if (bare < 0.0) {
					discard;
				}
				dust = max(dust, (1.0 - smoothstep(0.0, 0.085, bare)) * 0.92);
			}
			paint = mix(paint, soil * (0.78 + 0.5 * wear), dust);
		} else {
			// 진입 널의 옆면: 흙에 묻힌 쪽은 보이지 않는다
			if ((UV2.y > 0.08 && UV2.y < 1.5) || UV2.y > 2.45) {
				discard;
			}
			// Deck bevels use the wood finish too. Leave their edge much darker than the worn face.
			float bevel = smoothstep(0.086,0.19, COLOR.g);
			paint *= 1.0 - 0.38 * bevel;
			float damp = 1.0 - smoothstep(-0.38,-0.04,local.y);
			paint *= mix(vec3(1.0),vec3(0.39,0.51,0.48),damp);
			ROUGHNESS = mix(0.84,0.47,damp);
		}
	} else if (kind < 3.5) {
		float twist = 29.0 * (local.z + local.y + local.x);
		paint *= 0.72 + 0.24 * sin(twist) * (1.0 - smoothstep(1.35,3.0,fwidth(twist)));
	} else if (kind < 4.5) {
		METALLIC = 0.28;
		ROUGHNESS = 0.46;
	} else if (kind < 5.5) {
		vec2 offset = abs(UV - vec2(0.5, 0.49));
		float emblem = offset.x * 1.28 + offset.y;
		float gold = 1.0 - smoothstep(0.19, 0.22, emblem);
		gold = max(gold, smoothstep(0.4, 0.43, offset.x) + smoothstep(0.86, 0.9, UV.y));
		paint = mix(paint, vec3(1.0, 0.62, 0.12), min(1.0, gold));
		paint *= 0.96 + 0.24 * sin(UV.x * 11.0 + TIME * 3.7);
	} else if (kind > 12.5) {
		float slat = smoothstep(0.0,0.19,min(UV.x,1.0-UV.x));
		paint *= 0.20 + slat*0.8;
		EMISSION = paint * (1.53 + 0.32*sin(TIME*2.38+local.z*2.0) + 0.14*sin(TIME*6.2));
	} else if (kind > 11.5) {
		float facet = dot(NORMAL,normalize(vec3(-0.67,0.4,0.56)));
		paint = mix(paint*0.27,paint*1.6,smoothstep(-0.4,0.95,facet));
		float rim = 1.0-smoothstep(0.0,0.13,min(UV.x,1.0-UV.x));
		EMISSION = paint * (0.25+0.31*UV.y) + vec3(0.41,0.69,0.89)*rim*UV.y;
		ROUGHNESS = 0.27;
	} else if (kind > 10.5) {
		paint *= 0.76 + 0.44*mottling(footprint*6.0);
	} else if (kind > 6.5) {
		// The top face has no interior geometry seams. Measure weathering in
		// metres and lay out the bronze borders from the actual walking width.
		vec2 p = local.xz;
		float fine = mottling(p*12.0);
		float wear = mottling(p*vec2(3.2,1.4)+0.27*fine);
		float edge = min(UV.x,1.0-UV.x);
		float bank = min(UV.y,1.0-UV.y);
		float trim = 0.0;
		float bay = kind < 8.5 && kind > 7.5 ? 3.0 : 2.0;
		float post = abs(fract((UV.y-0.5)*bay*1.08-0.5*bay+0.5)-0.5);
		float reach = length(vec2((edge-0.046)*3.5,post*7.7/bay));
		float glow = 1.0-smoothstep(0.04,1.21,reach);
		if (kind < 7.5) {
			vec2 ice = vec2(dot(p,vec2(0.87,0.52)), dot(p,vec2(-0.47,1.07)));
			ice += 0.047*wear + 0.095*abs(fract(ice.yx*1.67)-0.5);
			float sliver = abs(fract(ice.x*0.57 + abs(fract(ice.y*0.62)-0.5)*0.75)-0.5);
			float split = (1.0-smoothstep(0.0,0.024,sliver))*smoothstep(0.23,0.62,wear);
			float facet = floor(8.0*mottling(ice*0.91))*0.125;
			float pane = abs(fract(UV.y*7.0+0.009*wear+0.5)-0.5);
			paint *= (0.53 + 0.64*facet + 0.19*wear) * (0.59+0.41*smoothstep(0.0,0.046,pane));
			paint += vec3(0.42,0.61,0.68)*(0.62*split+0.21*(1.0-smoothstep(0.0,0.020,pane)));
			EMISSION = vec3(0.015,0.24,0.33)*(split+glow*0.79+facet*0.16);
			ROUGHNESS = 0.32;
		} else if (kind < 8.5) {
			vec2 board = vec2(p.x,UV.y*17.0);
			float seed = knot_hash(vec2(floor(board.y),4.62));
			float grain = sin(board.y*26.0 + sin(p.x*3.2+seed*62.0) + 0.47*fine);
			float seam = abs(fract(board.y+0.5+0.03*wear)-0.5);
			paint *= (0.69+0.37*seed+0.14*grain+0.19*wear)*mix(0.26,1.0,smoothstep(0.01,0.12,seam));
			float pin = length(vec2((edge-0.176)*7.7,fract(board.y)-0.50));
			paint = mix(vec3(0.06,0.027,0.018),paint,smoothstep(0.064,0.119,pin));
			EMISSION = vec3(0.55,0.15,0.012)*glow*glow;
		} else {
			bool summit = kind > 9.5;
			vec2 tile = p * vec2(1.17,1.53) + 0.055*(fine-0.5);
			tile.x += 0.5*mod(floor(tile.y),2.0);
			vec2 rim = 0.5-abs(fract(tile)-0.5);
			float seam = min(rim.x,rim.y);
			float tone = knot_hash(floor(tile));
			paint *= (0.48+tone*0.43+0.36*wear+0.14*fine)*(0.47+0.53*smoothstep(0.0,0.089,seam));
			vec2 axis = vec2(p.x,(UV.y-0.5)*7.55);
			if (abs(axis.y) < 1.22) {
				float ring = pass_inlay(axis,summit);
				paint = mix(paint,vec3(0.029,0.052,0.12),0.67*(1.0-smoothstep(0.82,0.95,length(axis))));
				trim = ring*(0.71+0.29*wear);
			}
			EMISSION = (summit ? vec3(0.20,0.21,0.71) : vec3(0.75,0.39,0.085))*glow*glow*0.73;
		}
		float braid = abs(fract(UV.y*12.0)-0.5);
		float inset = abs(edge-0.158);
		float gold = 1.0-smoothstep(0.002,0.010,min(abs(inset-0.030),abs(inset+braid*0.069-0.022)));
		trim = max(trim,gold*smoothstep(0.1,0.57,fine+0.22));
		paint *= 0.38 + 0.62*smoothstep(0.087,0.22,edge);
		paint = mix(paint,vec3(0.91,0.46,0.084)*(0.59+0.69*wear),trim);
		METALLIC = trim*0.28;
		float rime = 1.0-smoothstep(0.02,0.13,min(bank*1.9,edge-0.042)+0.12*(wear-0.41));
		paint = mix(paint,vec3(0.54,0.71,0.88)*(0.73+0.42*fine),0.89*rime);
		paint *= 0.62+0.38*smoothstep(0.23,0.71,reach);
	} else {
		EMISSION = paint * (2.6 + 0.46 * sin(TIME * 14.0 + local.x));
	}
	if (kind < 4.5) {
		vec2 sun = vec2(dot(footprint,vec2(0.74,-0.67)),dot(footprint,vec2(0.47,0.51)));
		float breeze = sin(TIME * 0.84 + footprint.x * 0.57 + footprint.y * 0.31);
		float branches = mottling(sun * 0.42 + 0.12);
		vec2 leaves = sun + vec2(0.073,-0.023) * breeze;
		float gaps = 0.66 * branches + 0.34 * mottling(leaves * 1.57 + branches * 0.8);
		paint *= mix(vec3(0.63,0.71,0.84),vec3(1.02,1.01,0.96),smoothstep(0.31,0.65,gaps));
	}
	ALBEDO = paint;
	ALBEDO = TO_SCREEN(ALBEDO);
	EMISSION = TO_SCREEN(EMISSION);
}
