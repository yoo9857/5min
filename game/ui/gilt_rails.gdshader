shader_type canvas_item;
render_mode unshaded;

uniform vec4 accent : source_color = vec4(0.4,0.94,0.91,1.);

void fragment(){
    vec4 ink = COLOR;
    float crystal = smoothstep(.03,.16,min(ink.g,ink.b)-ink.r);
    float luma = dot(ink.rgb,vec3(.22,.68,.10));
    crystal *= smoothstep(.13,.26,luma);
    float phase = fract(TIME * .22) * 1.9 - .33;
    float y = abs(SCREEN_UV.y - .5) * 2.;
    float ray = 1.-smoothstep(.0,.12,abs(y-phase));
    float light = smoothstep(.28,.77,luma);
    vec3 gem = accent.rgb * (luma*1.15+.15+ray*.28);
    gem += vec3(.6)*smoothstep(.71,.98,luma);
    COLOR.rgb = mix(ink.rgb,gem,crystal);
    COLOR.rgb += vec3(.22,.2,.15)*ray*light;
}
