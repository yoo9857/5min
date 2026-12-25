shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://core/screen_color.gdshaderinc"
uniform sampler2D lattice : filter_linear, repeat_enable;
uniform vec3 state;
varying float life;

void vertex() {
	life = 0.0;
	if (COLOR.b > 0.5) {
		float seed = COLOR.r;
		float age = fract(state.x*(0.38+0.29*COLOR.g)+seed);
		// Narrow sparks drift on the updraft from each pool. Time is the paused battle clock.
		float turn = seed*23.1+age*(4.3+2.0*COLOR.g);
		vec2 velocity = normalize(vec2(cos(turn)*0.36,1.0));
		vec2 offset = velocity*UV2.y*1.63 + vec2(velocity.y,-velocity.x)*UV2.x;
		offset *= (0.18+0.27*seed)*(1.0-0.48*age);
		VERTEX += vec3(0.23*sin(turn)+age*0.43, age*(2.0+2.96*COLOR.g),0.37*cos(turn));
		VERTEX += INV_VIEW_MATRIX[0].xyz*offset.x+INV_VIEW_MATRIX[1].xyz*offset.y;
		life = smoothstep(0.0,0.19,age)*(1.0-smoothstep(0.48,1.0,age))*(1.0-state.z);
	} else if (COLOR.b > 0.1) {
		life = 0.88+0.12*sin(3.6*state.x+VERTEX.z*3.2)+0.26*state.y;
		VERTEX += mat3(INV_VIEW_MATRIX)*vec3(UV2,0.14);
	} else {
		// 먼 연기는 바위 판(raid_crags)과 같은 기울기로 눕힌다: 똑바로 세우면 누운 바위 판을 가로질러 만나는 선이 네모나게 잘려 보인다
		float lift = smoothstep(10.0,14.0,max(abs(VERTEX.x), VERTEX.z));
		vec3 lean = normalize(mix(vec3(0.0,1.0,0.0), INV_VIEW_MATRIX[1].xyz, (0.16 + lift * 0.54) * (1.0 - COLOR.g)));
		VERTEX += INV_VIEW_MATRIX[0].xyz * UV2.x + lean * UV2.y;
	}
}

void fragment() {
	if (COLOR.b > 0.5) {
		float radius = length(UV-0.5);
		float kernel = 1.0-smoothstep(0.026,0.144,radius);
		float hot = 1.0-smoothstep(0.0,0.47,radius);
		ALBEDO = mix(vec3(1.2,0.12,0.005),vec3(2.3,1.22,0.22),kernel);
		ALPHA = (0.30*hot*hot+0.66*kernel)*life*(0.8+state.y*0.19);
	} else if (COLOR.b > 0.1) {
		float r = length(UV-0.5);
		float halo = 1.0-smoothstep(0.05,0.48,r);
		ALBEDO = vec3(1.22,0.22,0.018);
		ALPHA = life*0.30*halo*halo;
	} else {
		float close = COLOR.g;
		float seed = COLOR.r;
		float y = 1.0 - UV.y;
		vec2 p = UV * vec2(4.1,6.2) + seed * 51.0;
		p.y += state.x * (0.41 + close * 0.31);
		p.x += sin(p.y*1.21) * 0.22;
		float a = texture(lattice,p / 256.).r;
		float radius = abs(UV.x-0.5 + (a-0.5) * 0.12 - (seed-0.5) * y * 0.24);
		if (radius >= 0.41) { discard; }
		float b = textureLod(lattice,(p*2.7 + a * 0.33) / 256.,0.).r;
		float c = textureLod(lattice,(p*6.2 + b * 0.43) / 256.,0.).r;
		float smoke = 0.53*a + 0.30*b + 0.17*c;
		float mask = (1.0-smoothstep(0.12 + y * 0.09, 0.41, radius)) * (1.0 - smoothstep(0.22, 1.0, y));
		float hot = smoothstep(0.32,0.78,smoke) * (1.0 - y) * (1.0 - state.z);
		ALBEDO = mix(vec3(0.049,0.02,0.042), vec3(0.52,0.078,0.017), hot * (0.77+state.y*0.23));
		float burn = 0.0;
		if (close > 0.5) {
			float spark = textureLod(lattice, (p*14.0 + vec2(0.0,state.x*11.0))/256.0, 0.0).r;
			burn = smoothstep(0.916,0.988,spark);
		}
		ALBEDO += burn * vec3(3.6,1.20,0.07);
		ALPHA = mask * min(1.0, burn + smoothstep(0.29,0.64,smoke) * mix(0.81,0.55,close)) * smoothstep(0.,0.09,y);
	}
	ALBEDO = TO_SCREEN(ALBEDO);
}
