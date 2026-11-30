shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform bool foam = false;
uniform float seed = 1.0;
uniform float strength : hint_range(0.0,1.0) = 1.0;
float hash(vec2 p) {
    return fract(sin(dot(p,vec2(127.1,311.7))+seed*13.17)*43758.5453);
}
float noise2(vec2 p) {
    vec2 i=floor(p);
    vec2 f=fract(p);
    vec2 u=f*f*(3.0-2.0*f);
    return mix(mix(hash(i),hash(i+vec2(1,0)),u.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),u.x),u.y);
}
void fragment() {
    vec2 p=UV*2.0-1.0;
    float grain=noise2(UV*9.0+seed);
    float detail=noise2(UV*32.0+seed);
    float radius=length(p);
    float boundary=(foam?0.97:0.81)+(grain-.5)*.42;
    float mask=1.0-smoothstep(boundary-.12,boundary+.015,radius);
    if (foam) {
        vec2 q=UV*11.0;
        vec2 cell=floor(q);
        vec2 offset=vec2(hash(cell),hash(cell+vec2(19.2,8.1)))*.24-.12;
        float bubble=length(fract(q)-.5+offset);
        float rim=(1.0-smoothstep(.36,.47,bubble))*smoothstep(.23,.36,bubble);
        vec3 pale=mix(vec3(.70,.87,.92),vec3(.98,1.0,1.0),clamp(.48+rim*.54+detail*.14,0.0,1.0));
        ALBEDO=pale;
        ALPHA=mask*strength*(.78+.18*grain);
    } else {
        vec3 mud=mix(vec3(.30,.17,.08),vec3(.63,.43,.23),grain);
        ALBEDO=mud*(.87+.22*detail);
        ALPHA=mask*strength*(.72+.26*detail);
    }
}
