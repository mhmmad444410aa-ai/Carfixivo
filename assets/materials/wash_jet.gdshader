shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
void fragment() {
    float lateral=abs(UV.x-.5)*2.0;
    float envelope=1.0-smoothstep(.65,1.0,lateral);
    float streak=pow(.5+.5*sin(UV.x*79.0+UV.y*13.0+sin(TIME*19.0)*1.2),4.0);
    float pulses=.86+.14*sin(UV.y*42.0-TIME*42.0+UV.x*15.0);
    float core=1.0-smoothstep(.10,.55,lateral);
    ALBEDO=mix(vec3(.22,.67,.92),vec3(.92,1.0,1.0),clamp(core*.78+streak*.4,0.0,1.0));
    ALPHA=envelope*(.42+.34*core+.24*streak)*pulses*(1.0-smoothstep(.93,1.0,UV.y)*.25);
}
