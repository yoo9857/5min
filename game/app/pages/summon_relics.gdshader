shader_type canvas_item;
render_mode unshaded;

uniform sampler2D glyphs : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 enamel : source_color = vec4(0.08,0.82,1.0,1.0);
uniform vec4 alloy : source_color = vec4(1.0,0.7,0.2,1.0);
uniform float gilt = 1.0;
uniform float height = 1.0;
uniform float width = 1.0;
uniform float age = -1.0;
uniform float etching = 1.0;
uniform bool plume;
varying vec2 pixel;
varying vec4 ink;

void vertex(){
	pixel = VERTEX;
	ink = COLOR;
}

void fragment(){
	vec4 tex = texture(TEXTURE, UV);
	vec3 rgb = tex.rgb;
	float tone = dot(rgb, vec3(0.30,0.56,0.14));
	float blue = smoothstep(0.03,0.28,max(rgb.b,rgb.g)-rgb.r)*smoothstep(0.18,0.49,rgb.g);
	float gold = smoothstep(0.04,0.30,rgb.r-rgb.b);
	vec3 metal = mix(alloy.rgb*0.13,alloy.rgb,smoothstep(0.06,0.78,tone));
	metal = mix(metal,vec3(1.0),smoothstep(0.65,1.0,tone));
	rgb = mix(rgb,metal,gold*(1.0-gilt));
	vec3 jewel = mix(enamel.rgb*min(1.18,tone*1.7),vec3(1.0),smoothstep(0.68,0.99,tone));
	rgb = mix(rgb,jewel,blue);
	float alpha = smoothstep(0.23,0.90,tex.a);
	float sx = min(UV.x,1.0-UV.x)*1024.0;
	float sy = UV.y*1536.0;
	float k = (sy-198.0)/997.0;
	float energy = 0.0;
	if (age>=0.0) {
		float wave = 0.5+0.5*cos(k*9.0-age*4.1);
		energy = wave*wave*wave;
	}
	if (etching>0.0 && sx>43.0 && sx<91.0 && k>0.0 && k<1.0) {
		// The inlay stays in the dark channel, between the original gold edges.
		float u = (sx-46.0)/42.0;
		float mask = smoothstep(0.0,0.12,u)*(1.0-smoothstep(0.88,1.0,u));
		mask *= smoothstep(0.0,0.035,k)*(1.0-smoothstep(0.965,1.0,k));
		vec2 point = vec2(68.0+50.0*u,194.0+824.0*k);
		vec4 rune = texture(glyphs,point/1254.0);
		float carve = smoothstep(0.23,0.89,rune.g)*rune.a;
		if (plume) {
			vec2 at = vec2(158.0+183.0*u,14.0+1224.0*k);
			vec4 quill = texture(glyphs,at/1254.0);
			float pen = smoothstep(0.38,1.0,quill.g)*quill.a;
			carve = max(pen,carve*0.32);
		}
		float core = carve*carve;
		vec3 emission = enamel.rgb*carve*(0.72+0.45*energy)+vec3(0.06+0.42*energy)*core*core;
		rgb = mix(rgb,vec3(0.035,0.055,0.12)+emission,mask*etching);
	}
	if (age>=0.0) {
		// Fold the top rail in toward the keystone, keeping the original rim on both sides.
		if (sy>82.0 && sy<117.0 && sx>174.0 && sx<461.0) {
			float y = abs(sy-101.0);
			float folds = abs(fract((sx+y*1.20-180.0)/21.0)-0.5);
			float mask = smoothstep(315.0,367.0,sx)*(1.0-smoothstep(431.0,460.0,sx));
			mask *= 1.0-smoothstep(10.0,15.0,y);
			float line = 1.0-smoothstep(0.045,0.19,folds);
			vec3 etch = mix(vec3(0.04,0.06,0.13),vec3(1.0,0.71,0.30),line);
			rgb = mix(rgb,etch,mask*(0.37+0.46*smoothstep(350.0,430.0,sx)));
		}
		if (sy>1265.0 && sx<320.0) {
			vec2 p = abs(vec2(min(pixel.x,width-pixel.x)-116.0, pixel.y-height+78.0));
			float diamond = p.x+p.y*0.76;
			float link = abs(p.x-24.0)+p.y*0.76;
			float knot = min(abs(diamond-28.0),abs(diamond-20.0));
			knot = min(knot,abs(link-20.0));
			float cut = 1.0-smoothstep(0.5,1.8,knot);
			float fleck = 1.0-smoothstep(0.0,8.0,diamond);
			rgb += vec3(0.92,0.63,0.31)*cut*(0.32-0.004*p.x);
			rgb += enamel.rgb*fleck*0.8;
		}
		float progress = (age-0.21)*2.40-pixel.y/height;
		alpha *= smoothstep(-0.085,0.07,progress);
		float gleam = 1.0-smoothstep(0.01,0.10,abs(progress));
		rgb += (gold+blue)*gleam*vec3(0.85,0.76,0.58) + blue*enamel.rgb*0.21*energy;
	}
	COLOR = vec4(rgb,alpha)*ink;
}
