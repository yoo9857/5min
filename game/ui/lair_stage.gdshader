// 오로라 창의 무대: 어두운 용의 둥지. 용사의 불빛이 닿는 만큼만 바위와 문양이 드러난다 (lair_reach = 단계, 0 이면 어둠)
shader_type canvas_item;
render_mode unshaded;
#include "res://game/entities/aura_light.gdshaderinc"

uniform sampler2D lair : filter_linear, repeat_disable;
uniform vec4 crop = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec2 ratio = vec2(626.0, 520.0); // 무대의 크기 (px)
uniform vec2 lair_heart = vec2(313.0, 380.0); // 발밑 (px)
uniform float lair_reach = 0.0;
uniform float burst = 1.0; // 0 터진 순간 ~ 1 다 사라짐
uniform float hush = 0.0; // 날개를 달았다: 등 뒤의 빛이 가라앉는다
uniform float flash = 0.0;
uniform float shade = 120.0; // 메달이 놓이는 아래쪽 어둠 (px)

void fragment() {
	vec2 p = UV * ratio;
	vec3 rock = texture(lair, crop.xy + UV * crop.zw).rgb;
	float grey = dot(rock, vec3(0.30, 0.59, 0.11));
	vec3 scene = mix(vec3(grey), rock, 0.6) * vec3(0.17, 0.18, 0.30);
	// 갈라진 틈의 용암은 스스로 옅게 숨 쉰다
	float lava = smoothstep(0.22, 0.62, rock.r - rock.b);
	scene += rock * lava * (0.20 + 0.16 * aura_mist(p * 0.013 + vec2(0.0, clock * 0.35)));
	// 용사의 불빛: 땅에서는 납작하게, 위로는 둥글게 번진다
	vec2 off = p - lair_heart;
	float ring = length(vec2(off.x, off.y > 0.0 ? off.y * 1.9 : off.y * 0.92));
	float wide = 150.0 + 150.0 * lair_reach;
	float far = ring / (wide * (0.96 + 0.08 * aura_mist(p * 0.011 + vec2(clock * 0.45, -clock * 0.3))));
	float light = pow(max(0.0, 1.0 - far), 1.25) * aura_flicker() * min(1.0, lair_reach) * (1.0 + 0.7 * flare);
	vec3 warm = aura_heat(0.52);
	scene += rock * mix(warm, vec3(1.0, 0.93, 0.82), 0.35) * light * (1.25 + 0.28 * lair_reach);
	scene += warm * light * light * 0.16;
	vec2 nape = (p - lair_heart + vec2(0.0, 132.0)) / vec2(220.0, 140.0);
	scene *= 1.0 - hush * (0.10 + 0.42 * exp(-dot(nape, nape)));
	// 발밑의 그림자
	vec2 foot = off / vec2(58.0, 12.0);
	scene *= 1.0 - 0.5 * exp(-dot(foot, foot) * 1.4);
	// 터지는 고리: 바닥을 훑고 지나간다
	float edge = ring - (1.0 - pow(1.0 - burst, 2.6)) * 520.0;
	float band = 12.0 + burst * 60.0;
	scene += (aura_heat(0.74) * 0.62 + rock * vec3(1.0, 0.78, 0.50) * 0.9) * exp(-edge * edge / (band * band)) * (1.0 - burst) * step(burst, 0.999);
	// 둘레와 메달 자리의 어둠
	vec2 rim = abs(UV - 0.5) * 2.0;
	scene *= 1.0 - 0.62 * smoothstep(0.62, 1.05, max(rim.x, rim.y * 0.98));
	scene = mix(scene, vec3(0.028, 0.032, 0.075), 0.90 * smoothstep(ratio.y - shade * 1.35, ratio.y - shade * 0.35, p.y));
	scene += (rock * vec3(1.9, 1.5, 0.9) + vec3(0.20, 0.11, 0.03)) * flash * (1.0 - smoothstep(60.0, 420.0, ring));
	COLOR = vec4(min(scene, vec3(1.0)), 1.0);
}
