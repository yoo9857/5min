// Order follows PassTerrain.SURFACES. Distance along and across the closest
// path is baked into UV. At forks the stone bed continues beneath the tracks.
uniform int pass_style = -1;

float frost_line(float d, float width) {
	return 1.0-smoothstep(width, width+0.036, abs(d));
}

vec3 pass_road(vec3 base, vec2 p, vec2 lane, float stable, float fine, float drift, float coarse) {
	float side = abs(lane.x);
	float wear = clamp(1.26-drift*0.78+0.42*(0.5-fine),0.22,1.0);
	float cut = stable*wear;
	float wobble = (fine-0.5)*0.083;
	if (pass_style == 0) {
		float runner = side-0.51+wobble+0.042*sin(lane.y*1.63);
		float tread = length(vec2((side-0.175+wobble)*0.89,
			(fract(lane.y*1.02+0.5*step(0.0,lane.x))-0.5)*0.56));
		vec3 packed_snow = mix(base, vec3(0.57,0.68,0.79),0.36);
		return packed_snow*(1.0 + cut*(0.29*frost_line(runner-0.092,0.018) -
			0.41*frost_line(runner,0.051) - 0.28*frost_line(tread,0.057)));
	}
	vec2 uv = p*vec2(0.85,1.12);
	if (pass_style == 1) {
		uv = p*vec2(0.46,1.48);
		base *= vec3(0.74,0.79,0.84);
	} else if (pass_style == 2 || pass_style == 6) {
		uv = mat2(vec2(1.0,0.45),vec2(-0.45,1.0))*p*(pass_style == 6 ? 1.52 : 1.17);
		base *= vec3(1.13,0.88,0.71);
	} else if (pass_style == 5) {
		float board = lane.y*1.99+0.029*coarse;
		float edge = abs(fract(board)-0.5);
		float pin = length(vec2(side-0.85,edge*0.52));
		float grain = sin(28.0*board+2.1*fine+sin(4.2*lane.x+8.2*floor(board)));
		float tint = 0.79+0.32*corner(vec2(floor(board),2.3))+0.085*grain;
		tint *= 1.0-0.62*smoothstep(0.399,0.49,edge)-0.56*frost_line(pin,0.021);
		float brace = frost_line(side-0.91,0.054);
		vec3 planks = base*vec3(1.05,0.66,0.48)*tint*(1.0-0.36*brace);
		return mix(base,planks,stable*(1.0-smoothstep(0.97,1.36,side+wobble)));
	} else if (pass_style == 4 || pass_style == 8) {
		vec2 g = mat2(vec2(0.52,-0.24),vec2(0.26,0.48))*p;
		float seam = abs(fract(g.x+0.42*abs(fract(g.y)-0.5)+wobble*0.17)-0.5);
		base = mix(base,vec3(0.063,0.43,0.58),0.4+0.18*coarse);
		base *= 0.82+0.35*corner(floor(g));
		base += vec3(0.31,0.49,0.65)*wear*frost_line(seam*2.0,0.009);
		if (pass_style == 8) {
			return base;
		}
		uv = p*vec2(0.43,0.8);
	} else {
		uv = mat2(vec2(0.70,-0.70),vec2(0.70,0.70))*p*(pass_style == 9 ? 0.70 : 0.98);
		base *= pass_style == 3 ? vec3(0.71,0.93,1.04) : vec3(0.57,0.63,0.86);
	}
	uv += vec2(wobble,0.052*coarse);
	uv.x += 0.5*mod(floor(uv.y),2.0);
	vec2 cell = fract(uv)-0.5;
	vec2 rim = abs(cell)-vec2(0.362,0.34);
	float d = length(max(rim,vec2(0.0))) + min(max(rim.x,rim.y),0.0) - 0.112;
	float grout = smoothstep(-0.032,0.008,d);
	float bevel = smoothstep(-0.12,-0.055,d)*(1.0-grout)*(-cell.y-cell.x*0.48);
	base *= 1.0 + wear*(corner(floor(uv))*0.29-0.145 - 0.53*grout+0.58*bevel);
	if (pass_style == 3 || pass_style == 4 || pass_style == 7 || pass_style == 9) {
		float band = side-0.96+wobble*0.25;
		float tooth = abs(fract(lane.y*0.65)-0.5);
		float inlay = frost_line(band,0.018);
		if (pass_style == 9) {
			inlay = max(inlay,frost_line(band+0.32*tooth+0.097,0.021));
		}
		base *= 1.0-0.41*frost_line(band,0.127)*cut;
		base = mix(base, vec3(0.93,0.54,0.16),inlay*cut*0.86);
	}
	return base;
}

vec3 pass_crossing(vec3 stone, vec2 delta, float grain) {
	float r = length(delta);
	vec2 q = abs(delta);
	float oct = max(max(q.x,q.y),dot(q,vec2(0.7071)));
	float seam = min(abs(oct-1.45),abs(oct-1.23));
	float radius = abs(r-1.055);
	float wear = 0.62+0.58*grain;
	bool sanctuary = pass_style==3 || pass_style==4 || pass_style>=7;
	vec3 inlay = sanctuary ? vec3(0.78,0.42,0.12) : vec3(0.53,0.39,0.26);
	vec3 bed = sanctuary ? vec3(0.086,0.14,0.28) : vec3(0.22,0.174,0.181);
	vec2 fold = vec2(max(q.x,q.y),min(q.x,q.y));
	vec2 diag = vec2(fold.x+fold.y,fold.x-fold.y)*0.7071;
	float ray = min(fold.x+fold.y*3.1,diag.x*1.18+diag.y*3.7);
	float star = frost_line(ray-0.91,0.049);
	if (pass_style == 1) {
		// Three staggered strokes in the same stone as the retaining wall.
		float stair = abs(q.x+0.36*floor((delta.y+0.59)/0.42)-0.71);
		star = max(frost_line(stair,0.038),frost_line(q.y-0.54,0.033))*step(r,0.92);
	} else if (pass_style == 2 || pass_style == 5) {
		// Cross braces and bolt heads on the timber platform.
		float bolts = length(q-vec2(0.69));
		star = frost_line(diag.y,0.073)*step(r,1.11);
		star = max(star,frost_line(bolts,0.096));
	} else if (pass_style == 6) {
		star = max(frost_line(q.x+q.y*0.74-0.62,0.037),frost_line(q.y-0.73,0.032)*step(q.x,0.32));
	} else if (pass_style == 7 || pass_style == 9) {
		float flower = pass_style == 7 ? length(fold-vec2(0.52,0.0)) : length(q-vec2(0.32));
		star = frost_line(flower-0.32,0.028);
		if (pass_style == 7) {
			star = max(star,frost_line(length(diag-vec2(0.52,0.0))-0.32,0.028));
		} else {
			star = max(star,frost_line(q.x+q.y-0.94,0.018));
		}
	} else if (pass_style == 8) {
		star = frost_line(max(q.x,q.y*0.55)+min(q.x,q.y)*0.64-0.67,0.036);
		inlay = vec3(0.39,0.92,1.0);
	}
	float score = min(fold.y,diag.y);
	vec3 field = mix(stone,bed*wear,0.69);
	field *= 1.0-0.44*frost_line(score,0.018)*smoothstep(1.0,1.14,r);
	field = mix(field,inlay*wear,0.82*max(frost_line(seam,0.021),frost_line(radius,0.012)));
	field = mix(field,inlay*wear,(sanctuary ? 0.8 : 0.46)*max(star,frost_line(r-0.24,0.047)));
	return mix(stone,field,1.0-smoothstep(1.45,1.58,oct));
}
