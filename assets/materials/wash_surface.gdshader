shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform bool foam = false;
uniform float seed = 1.0;
uniform float strength : hint_range(0.0,1.0) = 1.0;
uniform float density : hint_range(0.0,1.0) = 1.0;
uniform float shape_style : hint_range(0.0,1.0) = .5;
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
    float grain=noise2(UV*6.5+seed);
    float detail=noise2(UV*28.0+seed);
    vec2 warped=p+vec2(noise2(UV*5.0+seed)-.5,noise2(UV*5.0+seed+13.0)-.5)*.45;
    float angle=shape_style*6.283185;
    warped=mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)))*warped;
    if (foam) {
        float mask=(1.0-smoothstep(.58,.99,length(p)+(grain-.5)*.22));
        vec2 q=UV*13.0;
        vec2 cell=floor(q);
        vec2 offset=vec2(hash(cell),hash(cell+vec2(19.2,8.1)))*.25-.125;
        float bubble=length(fract(q)-.5+offset);
        float rim=(1.0-smoothstep(.37,.49,bubble))*smoothstep(.22,.35,bubble);
        float highlights=clamp(.48+rim*.53+detail*.15,0.0,1.0);
        vec3 pale=mix(vec3(.63,.82,.88),vec3(.98,1.0,1.0),highlights);
        ALBEDO=pale;
        ALPHA=mask*strength*smoothstep(0.0,.85,COLOR.a)*(.87+.13*grain);
    } else {
        vec2 smear=warped*vec2(mix(.95,.68,shape_style),mix(1.05,1.5,shape_style));
        float boundary=.65+(grain-.5)*.60;
        float core=1.0-smoothstep(boundary-.13,boundary+.04,length(smear));
        float flecks=smoothstep(.59,.80,noise2(UV*18.0+seed+5.0))*(1.0-smoothstep(.57,1.0,length(p)));
        float mask=max(core*.94,flecks*.70)*(1.0-smoothstep(.90,1.0,max(abs(p.x),abs(p.y))));
        vec3 mud=mix(vec3(.19,.105,.045),vec3(.59,.40,.23),grain);
        ALBEDO=mud*(.87+.22*detail);
        ALPHA=mask*strength*density*(.64+.36*detail);
    }
}
