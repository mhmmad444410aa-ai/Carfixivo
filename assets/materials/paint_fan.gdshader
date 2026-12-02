shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform vec4 paint_color : source_color=vec4(.9,.2,.25,1.0);
void fragment() {
    float lateral=abs(UV.x-.5)*2.0;
    float edge=1.0-smoothstep(.47,1.0,lateral);
    float grain=.80+.15*sin(UV.x*102.0+UV.y*35.0-TIME*26.0)+.05*sin(UV.x*173.0-UV.y*58.0+TIME*31.0);
    float core=1.0-smoothstep(.05,.60,lateral);
    ALBEDO=mix(paint_color.rgb,vec3(1.0),.20+core*.26);
    ALPHA=edge*grain*(.62+core*.27);
}
