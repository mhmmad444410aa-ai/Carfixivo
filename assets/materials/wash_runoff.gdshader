shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform float strength = 0.0;
uniform float seed = 0.0;
uniform float age = 0.0;
uniform float birth = 0.0;
void fragment() {
    vec2 p=UV;
    float shift=fract(seed*.127);
    float lanes=p.x*5.0+shift;
    float x=abs(fract(lanes)-.5);
    float tail=fract(p.y-age*.78+floor(lanes)*.317);
    float rivulet=(1.0-smoothstep(.055,.19,x))*smoothstep(.08,.42,tail)*(1.0-smoothstep(.84,1.0,tail));
    float glint=(1.0-smoothstep(.015,.085,x))*smoothstep(.68,.86,tail);
    float border=smoothstep(0.0,.16,p.x)*smoothstep(0.0,.16,1.0-p.x)*smoothstep(0.0,.15,p.y)*smoothstep(0.0,.15,1.0-p.y);
    ALBEDO=mix(vec3(.30,.68,.86),vec3(.92,.99,1.0),glint);
    ALPHA=max(rivulet*.68,glint*.94)*border*COLOR.a*strength;
}
