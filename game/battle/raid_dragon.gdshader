shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://core/screen_color.gdshaderinc"

// 잿불룡의 온몸 자세 컷 한 칸을 카메라에 평행한 판에 그린다 (RaidDragon). 판은 발 기준점이 원점이고 단위는 컷 px.
uniform sampler2D sheet : source_color, filter_linear, repeat_disable;
uniform sampler2D roar_sheet : source_color, filter_linear, repeat_disable;
uniform vec4 roar_uv;
uniform float roar;
uniform float fold;
uniform vec4 cell; // 묶음 안의 칸: 시작 uv, 크기 uv
uniform vec4 clip = vec4(0.0, 0.0, 1.0, 1.0); // 여백을 자르고 남은 그림: 시작 uv, 끝 uv. 밖은 옆 컷이라 가린다
uniform vec4 frame; // 컷 한 픽셀의 월드 거리 (가로, 세로), 시각, 카메라 쪽으로 당기는 거리
uniform vec4 shape; // 좌우 뒤집기, 가로 늘이기, 세로 늘이기, 기울기
uniform vec2 shoulders;
uniform vec3 settle;
uniform vec4 flap; // 양쪽 날개 높이 차, 날개 끝의 컷 사이 이동량, 어깨 관절의 반폭
uniform vec4 drift; // 자세가 바뀌는 동안의 어긋남 (px), 숨 진폭, 날개 떨림 진폭
uniform vec4 spots; // 가슴 역린 · 입 안 (발 기준점에서의 px)
uniform vec3 phase : source_color = vec3(0.24, 1.0, 0.85);
uniform vec4 pulse; // 역린, 입, 피격, 진정
uniform vec2 entry; // 등장 장면: 흰 번쩍임, 어둡게 (0 = 그대로)

varying vec2 px;

uniform float progress = 1.0;
uniform sampler2D past_sheet : source_color, filter_linear, repeat_disable;
uniform vec4 past_cell;
uniform vec4 past_clip = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 past_shape;
uniform vec4 past_drift;
uniform vec4 past_flap;
uniform vec3 past_settle;
uniform vec2 past_shoulders;
uniform vec4 past_spots;
uniform vec2 past_motion;

varying vec2 prior_uv;

vec2 pose(vec2 local, float time_at, float joint_fold, float joint_roar, float chest_x,
		vec4 joint_shape, vec4 joint_drift, vec2 joint_shoulders, vec3 joint_settle, vec4 joint_flap) {
	vec2 p = local;
	float up = clamp(-p.y / 440.0, 0.0, 1.0);
	float wing = clamp(abs(p.x) / 420.0, 0.0, 1.0);
	// 숨은 발에서 멀수록, 떨림은 날개 끝일수록 크다.
	p.y -= joint_drift.z * sin(time_at * 3.4) * pow(up, 1.3);
	p.y += joint_drift.w * sin(time_at * 5.6 - wing * 3.4) * pow(wing, 1.6);
	if (joint_fold > 0.0) {
		float side = sign(p.x);
		float reach = max(0.0,abs(p.x)-96.0);
		float joint = smoothstep(83.0,210.0,abs(p.x))*smoothstep(58.0,175.0,-p.y);
		float swing = joint_fold * joint;
		p.x -= side * reach * 0.26 * swing;
		p.y += (0.20 * reach - 24.0) * swing;
	}
	// 목과 어깨부터 들어 올리고 발은 고정한다.
	if (joint_roar > 0.0) {
		float span = p.x - chest_x;
		float shoulder = smoothstep(75.0, 194.0, abs(span))*smoothstep(90.0, 204.0, -p.y);
		float neck = (1.0-smoothstep(49.0,122.0,abs(span)))*smoothstep(94.0,172.0,-p.y);
		p.y -= joint_roar*(15.0*neck + shoulder*(19.0 + 4.0*sin(time_at*9.5 - wing*3.4)));
		p.x += joint_roar*shoulder*span*0.094;
	}
	p.x -= joint_shape.w * p.y;
	p.x *= joint_shape.x * joint_shape.y;
	p.y *= joint_shape.z;
	p += joint_drift.xy;
	float upper = smoothstep(0.0,87.0,-local.y)*(1.0-smoothstep(305.0,470.0,-local.y));
	float sail = smoothstep(98.0,202.0,abs(local.x))*smoothstep(75.0,203.0,-local.y);
	float tip = smoothstep(143.0,378.0,abs(local.x))*smoothstep(58.0,198.0,-local.y);
	p += joint_shoulders*upper - sail*(joint_settle.xy*upper+vec2(0.0,local.y*joint_settle.z));
	float follow = local.x*joint_shape.x < 0.0 ? joint_flap.x : joint_flap.y;
	float reach = smoothstep(joint_flap.w,218.0,abs(local.x));
	float flex = clamp((-local.y-12.0)/(follow>0.0 ? 370.0 : 155.0),0.0,1.0);
	p.y += joint_flap.z*tip + follow*reach*flex;
	return p;
}

void vertex() {
	px = VERTEX.xy;
	vec2 p = pose(px,frame.z,fold,roar,spots.x,shape,drift,shoulders,settle,flap);
	prior_uv = vec2(0.0);
	if (progress < 1.0) {
		vec2 before = UV2 * vec2(864.0,480.0) - vec2(432.0,478.0);
		vec2 origin = pose(before,past_motion.x,past_motion.y,0.0,past_spots.x,
				past_shape,past_drift,past_shoulders,past_settle,past_flap);
		// 팔꿈치부터 꺾이고 날개 끝이 뒤따른다. 땅에 닿은 발톱은 들리지 않는다.
		float flight = 4.0*progress*(1.0-progress);
		float wing = smoothstep(120.0,340.0,abs(px.x))*smoothstep(70.0,225.0,-px.y);
		float paw = smoothstep(106.0,137.0,abs(px.x))*(1.0-smoothstep(149.0,211.0,abs(px.x)));
		float lift = smoothstep(6.0,44.0,-mix(before.y,px.y,progress));
		p = mix(origin,p,progress-0.105*wing*flight);
		p.y -= flight * lift * (7.0+15.0*wing+6.0*paw*(1.0-smoothstep(44.0,148.0,-px.y)));
		prior_uv = past_cell.xy + UV2 * past_cell.zw;
	}
	vec3 eye = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	eye -= normalize(eye) * frame.w;
	eye.xy += p * vec2(frame.x, -frame.y);
	POSITION = PROJECTION_MATRIX * vec4(eye, 1.0);
	MODELVIEW_MATRIX = mat4(1.0);
	VERTEX = eye;
	UV = cell.xy + UV * cell.zw;
}

float spot(vec2 p, vec2 radius) {
	vec2 q = p / radius;
	return max(0.0, 1.0 - dot(q, q));
}

float inside(vec2 at, vec4 box) {
	vec2 hold = step(box.xy, at) * step(at, box.zw);
	return hold.x * hold.y;
}

void fragment() {
	vec4 s = LINEAR4(texture(sheet, UV));
	s.a *= inside(UV, clip);
	if (progress < 1.0) {
		vec4 prev = LINEAR4(texture(past_sheet, prior_uv));
		prev.a *= inside(prior_uv, past_clip);
		// 뿔, 눈, 위턱, 가슴의 앞뒤가 바뀌는 시점이 다르다.
		float sail = smoothstep(115.0,270.0,abs(px.x));
		float height = clamp((px.y-spots.w)/125.0,-1.0,1.0);
		float face = 1.0-smoothstep(44.0,82.0,length((px-spots.zw+vec2(0.0,22.0))*vec2(1.0,0.69)));
		float center = mix(0.48 + height*0.115 + px.x*0.00068,0.57,sail);
		center = mix(center,0.50,face);
		float span = mix(mix(0.138,0.32,sail),0.125,face);
		float t = smoothstep(center-span,center+span,progress);
		float opacity = mix(prev.a,s.a,t);
		if (opacity < 0.5) { discard; }
		s = vec4(mix(prev.rgb*prev.a,s.rgb*s.a,t)/opacity,opacity);
	} else if (s.a < 0.5) { discard; }
	vec3 c = s.rgb;
	vec2 heart = px - spots.xy;
	float halo = spot(heart, vec2(46.0, 42.0));
	c += LINEAR4(phase) * pulse.x * (spot(heart, vec2(13.5, 17.0)) * 2.2 + halo * halo);
	float hit_power = pulse.z;
	float hit_radius = 12.0 + 81.0 * (1.0 - hit_power * hit_power);
	float ridge = 1.0 - smoothstep(1.5, 10.0, abs(length(heart*vec2(.84,1.12)) - hit_radius));
	float facets = smoothstep(.11,.54,s.r)*(.26+.74*s.g);
	c += vec3(1.15, .46, .095)*ridge*hit_power*facets;
	c += vec3(.94, .29, .065)*spot(heart,vec2(69.,62.))*hit_power*hit_power;
	vec2 mouth = spots.zw;
	if (roar > 0.0) {
		// Register recover's fangs under the ready snout. Pivot the lower jaw at the gum line.
		vec2 jaw = px - (spots.zw + vec2(1.5,6.0));
		if (abs(jaw.x) < 35.0 && jaw.y > -15.0 && jaw.y < 47.0) {
			float hinge = mix(0.23, 0.70, roar);
			vec2 source = vec2(jaw.x*1.04, jaw.y < 0.0 ? jaw.y : jaw.y/hinge);
			float mask = smoothstep(-14.0,-6.0,source.y)*(1.0-smoothstep(60.0,66.0,source.y));
			float lip = 30.0 - 9.0*smoothstep(24.0,54.0,source.y);
			mask *= 1.0-smoothstep(lip-4.0,lip+4.0,abs(source.x));
			vec2 jaw_uv = roar_uv.xy + (vec2(434.0,306.0)+source)*roar_uv.zw;
			c = mix(c,LINEAR4(texture(roar_sheet,jaw_uv)).rgb,mask*smoothstep(0.0,0.28,roar));
		}
		mouth.y += 24.0*roar;
	}
	float throat = spot(px - mouth, vec2(32.0, 28.0));
	// 불빛이 아래턱과 가까운 앞발 비늘에 반사된다. 밝은 곳과 그늘의 명암은 남긴다.
	float heat = spot(px-mouth-vec2(0.0,22.0), vec2(154.0,100.0));
	float flutter = 0.84 + 0.09*sin(frame.z*17.0) + 0.07*sin(frame.z*29.0);
	c += vec3(0.58,0.235,0.023) * heat * heat * pulse.y * flutter * (0.15 + c.r);
	c += vec3(1.05, 0.29, 0.017) * throat * throat * pulse.y;
	c = mix(c, vec3(dot(c, vec3(0.3, 0.6, 0.1))) * vec3(1.07, 0.97, 0.94), pulse.w * 0.54);
	c += pulse.z * pulse.z * vec3(0.098, 0.043, 0.017);
	ALBEDO = mix(c * (1.0 - entry.y), vec3(1.0), entry.x);
	ALBEDO = TO_SCREEN(ALBEDO);
}
