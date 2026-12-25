shader_type canvas_item;
render_mode unshaded;

uniform vec2 source_size;
uniform int sections;
uniform int locked;
uniform vec4 rails[14];
uniform vec4 flex[14];
uniform vec4 pins[12];
uniform float time_s;
varying float glint;
uniform vec4 source_light;
uniform vec4 lamp_color : source_color;
uniform vec2 melt = vec2(-1.,-.5);

// The mesh follows the centerline of each lock, braid, sash or cape.
// Proximal joints remain fixed. The spring stores both bend and pitch.
void vertex(){
	vec2 p = UV * source_size;
	vec2 pad = min(p,source_size-p);
	float mobile = smoothstep(0.,16.,min(pad.x,pad.y));
	for(int i=0; i<locked; i++) {
		vec4 pin = pins[i];
		mobile *= smoothstep(.77,1.08,length((p-pin.xy)/pin.zw));
	}
	vec3 offset = vec3(0);
	float shine = 0.;
	float influence = 0.;
	for(int i=0; i<sections; i++) {
		vec4 bone = rails[i];
		vec4 k = flex[i];
		vec2 v = bone.zw-bone.xy;
		float len = max(1.,length(v));
		vec2 axis = v/len;
		vec2 cross_axis = vec2(-axis.y,axis.x);
		vec2 rel = p-bone.xy;
		float u = clamp(dot(rel,axis)/len,0.,1.);
		vec2 error = rel-u*v;
		float within = dot(error,error)/(k.x*k.x);
		if(within<1. && u>0.) {
			float blend = 1. - smoothstep(.045,1.,within);
			float weight = blend*smoothstep(.02,1.,u);
			influence += weight;
			float t = time_s*7.8-u*3.5+float(i)*.62;
			float edge = dot(rel,cross_axis)/k.x;
			float tip = mix(k.y,k.z,u);
			float sail = (tip+.16*k.w*sin(t+edge*1.4))*weight;
			float depth = k.w*weight*(.69*sin(t*.85)+.27*cos(t*1.21-edge));
			float short_side = (sail*sail+depth*depth)/(2.*max(12.,len*u));
			offset.xy += cross_axis*(sail-depth*edge*.24)-axis*short_side;
			offset.z += depth;
			shine += .048*depth*edge/k.x + .018*weight*cos(t-1.4*edge);
		}
	}
	offset *= inversesqrt(1.0+.50*influence*influence);
	vec2 perspective = (p-source_size*.5)*offset.z/(source_size.y*3.8);
	VERTEX = UV-.5 + mobile*(offset.xy+perspective)/source_size;
	glint = shine*mobile;
}

void fragment(){
	vec3 base = COLOR.rgb;
	float luma = dot(base,vec3(.24,.66,.1));
	vec2 slope = vec2(dFdx(luma),dFdy(luma));
	float trim = clamp(length(slope)*6.,0.,1.);
	float opening = source_light.w;
	vec2 p = UV * source_size;
	vec2 to_source = source_light.xy-p;
	float size = max(1.,source_light.z);
	float attenuation = size*size/(size*size+dot(to_source,to_source));
	float incidence = clamp(dot(slope*6.,to_source/max(1.,length(to_source)))+.27,0.,1.);
	float breath = .68+.2*cos(4.71*time_s)+.12*sin(7.8*time_s);
	float falloff = attenuation*opening*breath;
	vec3 bounce = lamp_color.rgb*(.11+.30*incidence+.17*trim)*falloff;
	float facet = smoothstep(.32,.92,luma)*trim*clamp(32.*abs(glint),0.,1.);
	COLOR.rgb = base*(1.+glint)+bounce+vec3(.11,.085,.067)*facet;
	COLOR.a *= smoothstep(melt.x,melt.y,UV.x);
}
