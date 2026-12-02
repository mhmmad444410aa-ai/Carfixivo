shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
varying vec3 world_pos;
void vertex() {
    world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
void fragment() {
    vec2 cell=world_pos.xz/0.76;
    vec2 edge=min(fract(cell),1.0-fract(cell));
    float grout=1.0-smoothstep(0.009,0.023,min(edge.x,edge.y));
    float stagger=mod(floor(cell.x)+floor(cell.y),2.0);
    vec3 tone=mix(vec3(0.35,0.43,0.48),vec3(0.39,0.47,0.51),stagger);
    float grain=sin(world_pos.x*84.0+sin(world_pos.z*54.0))*sin(world_pos.z*67.0)*0.006;
    ALBEDO=mix(tone+grain,vec3(0.23,0.31,0.36),grout*0.68);
    ROUGHNESS=0.64;
    METALLIC=0.02;
}
