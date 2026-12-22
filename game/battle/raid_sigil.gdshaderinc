// 세 색 채널에는 각각 바깥 룬·갈고리·용의 눈 선화가 들어 있다. 색과 선을 긋는 시각은 아래에서 계산한다.
uniform sampler2D sigil : filter_linear_mipmap, repeat_disable;

// 서로 마주 보는 두 꼭짓점에서 출발해 실제 변의 길이를 따라간다.
// x = 선의 피복률, y = 두 붓끝의 밝기, z = 여운.
vec3 trace_kite(vec2 p, float radius_k, float phase_k) {
	float across = abs(p.x)+abs(p.y);
	float edge = abs(across-radius_k);
	float aa = clamp(fwidth(across)*0.62,0.004,0.019);
	float pen = clamp(phase_k,0.0,1.0)*2.0;
	vec2 head = radius_k*vec2(1.0-abs(1.0-pen),pen-1.0);
	vec2 v = p.x < 0.0 ? -p : p;
	float along = 1.0+(v.y-v.x*sign(v.y))*0.5/radius_k+0.5*sign(v.y);
	float drawn = smoothstep(0.0,0.042,pen-along+0.026);
	float stroke = 1.0-smoothstep(0.006,0.014+aa,edge);
	float parallel = 1.0-smoothstep(0.002,0.009+aa,abs(across-radius_k+0.058));
	float tip_dist = min(length(p-head),length(p+head));
	float hot = exp2(-tip_dist*24.0)*smoothstep(-0.045,0.0,phase_k)*(1.0-smoothstep(0.997,1.058,phase_k));
	return vec3(max(stroke,0.61*parallel)*drawn,hot,exp2(-edge*26.0)*drawn);
}

vec4 impact_sigil(vec2 q, float clock_sec, float charge_k, float hand) {
	q.x *= hand;
	float dist = length(q);
	float seal = smoothstep(0.895,1.0,charge_k);
	float pulse = 0.5+0.5*cos(6.3*clock_sec-5.1*dist);
	// 위쪽에서 시작해 대칭으로 이어 쓴 두 줄은 실제 경계 바로 안에서 만난다.
	float angle = atan(q.x,-q.y+0.00001);
	float sweep_u = abs(angle)/PI;
	float u = min(charge_k/0.94,1.0);
	float rim = 1.0-smoothstep(0.001,0.013,abs(dist-0.99));
	float path = 1.0-smoothstep(0.004,0.015,abs(dist-0.955));
	float trail = smoothstep(-0.006,0.008,u-sweep_u);
	float pen = length(vec2(abs(q.x),q.y)-0.955*vec2(sin(PI*u),-cos(PI*u)));
	float spark = exp2(-pen*30.0)*(1.0-seal);
	// 2개의 마름모와 8개의 봉우리. 원 위의 등속 각도가 아니라 변을 따라 일정한 속도로 간다.
	vec3 first = trace_kite(q,0.858,(charge_k-0.10)/0.49);
	vec3 second = trace_kite(0.70710678*vec2(q.x+q.y,q.y-q.x),0.793,(charge_k-0.27)/0.46);
	vec2 uv = q*0.5+0.5;
	vec3 lines = texture(sigil,uv).rgb;
	vec3 haze = textureLod(sigil,uv,3.65).rgb;
	// 룬이 양방향으로 이어진 뒤 비늘을 타고 네 갈래 불꽃이 안으로 말려든다.
	float crown = 0.042+0.59*sweep_u+0.12*(0.90-dist);
	float claw = 0.24+0.84*(0.82-dist)+0.075*(1.0-cos(4.0*angle));
	float eye = dist > 0.37 ? 0.52+0.26*(1.0-sweep_u) : 0.66+0.20*(1.0-abs(q.x)*2.55)+q.y*0.16;
	vec3 time_in = vec3(charge_k)-vec3(crown,claw,eye);
	vec3 etched = smoothstep(vec3(-0.012),vec3(0.015),time_in);
	vec3 trail_ink = etched*lines;
	float ink = max(trail_ink.r,max(trail_ink.g,trail_ink.b));
	float glow = dot(haze,etched);
	float head = dot(lines,exp2(-abs(time_in)*63.0));
	float tip = 2.7*spark+1.93*(first.y+second.y)+0.82*head;
	float hot = max(max(first.x,second.x),max(ink,path*trail));
	float halo = 0.96*glow+0.29*(first.z+second.z)+0.38*trail*exp2(-abs(dist-0.955)*31.0);
	// 정중앙 동공은 마지막에 아래로 그어 봉인한다.
	float pupil = (1.0-smoothstep(0.007,0.031,abs(q.x)+abs(q.y)*0.20))
		*(1.0-smoothstep(0.092,0.132,abs(q.y)))*smoothstep(0.85,0.94,charge_k-0.32*q.y);
	float wave = exp2(-abs(dist-(charge_k-0.85)*7.6)*12.0)*smoothstep(0.85,0.9,charge_k);
	vec3 base = vec3(0.032,0.00075,0.0025)+vec3(0.061,0.0009,0.0023)*dist*dist;
	vec3 mist = vec3(0.42,0.004,0.002)*(0.86+0.24*pulse)*halo;
	vec3 ember = mix(vec3(0.80,0.006,0.008),vec3(1.68,0.151,0.073),hot*hot);
	vec3 col = base+mist+ember*hot*(0.76+0.12*pulse+0.29*seal);
	col += vec3(1.62,0.54,0.16)*(tip+1.2*pupil+wave*(0.09+0.54*hot));
	col += vec3(0.97,0.013,0.009)*rim;
	float veil = (1.0-smoothstep(0.94,1.0,dist))*(0.43+0.15*smoothstep(0.0,0.65,charge_k));
	veil = mix(veil,0.86,smoothstep(0.56,0.88,charge_k)*(1.0-smoothstep(0.25,0.57,dist)));
	float opacity = max(max(veil,rim),max(smoothstep(0.08,0.84,hot),min(tip,1.0)));
	return vec4(col,opacity);
}
