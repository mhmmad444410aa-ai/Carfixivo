shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform float floor_y = 0.0;
varying vec3 world_position;
varying vec3 world_normal;
void vertex() {
    world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
    float height = world_position.y - floor_y;
    if (abs(world_normal.y) > 0.78 && height < 0.18) {
        vec2 cell = world_position.xz / 1.15;
        vec2 edge = min(fract(cell), 1.0-fract(cell));
        float seam = 1.0-smoothstep(0.009,0.025,min(edge.x,edge.y));
        float checker = mod(floor(cell.x)+floor(cell.y),2.0);
        vec3 tile = mix(vec3(0.36,0.47,0.55),vec3(0.44,0.55,0.63),checker);
        ALBEDO = mix(tile,vec3(0.22,0.30,0.37),seam);
        ROUGHNESS = 0.48;
        METALLIC = 0.06;
    } else {
        vec3 col = vec3(0.77,0.83,0.86);
        if (height < 0.85) { col = vec3(0.16,0.31,0.43); }
        else if (height < 1.0) { col = vec3(0.93,0.63,0.10); }
        else if (height < 1.12) { col = vec3(0.17,0.38,0.56); }
        float line = 1.0-smoothstep(0.009,0.024,min(fract((world_position.x+world_position.z)*0.8),1.0-fract((world_position.x+world_position.z)*0.8)));
        ALBEDO = mix(col,col*0.81,line);
        ROUGHNESS = 0.67;
        METALLIC = 0.05;
    }
}
