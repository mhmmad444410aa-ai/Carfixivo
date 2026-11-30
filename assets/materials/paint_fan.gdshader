shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform vec4 paint_color : source_color=vec4(.9,.2,.25,1.0);
void fragment() {
    float edge=1.0-smoothstep(.38,1.0,abs(UV.x-.5)*2.0);
    float grain=.7+.3*sin(UV.x*86.0+UV.y*26.0-TIME*22.0);
    ALBEDO=mix(paint_color.rgb,vec3(1.0),.28);
    ALPHA=edge*grain*.67;
}
