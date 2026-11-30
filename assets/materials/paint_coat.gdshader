shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never;
uniform sampler2D eligible_mask : filter_nearest, repeat_enable;
uniform sampler2D coverage_a : filter_linear, repeat_disable;
uniform sampler2D coverage_b : filter_linear, repeat_disable;
uniform sampler2D original_texture : source_color, filter_linear, repeat_enable;
uniform vec4 original_tint : source_color = vec4(1.0);
uniform vec4 paint_color : source_color = vec4(.8,.1,.12,1.0);
uniform vec3 min_bound;
uniform vec3 size_bound;
uniform vec2 uv_scale = vec2(1.0);
uniform vec2 uv_offset = vec2(0.0);
varying vec3 local_pos;
void vertex() {
    local_pos=VERTEX;
    VERTEX+=NORMAL*.0035;
}
void fragment() {
    vec3 local=(local_pos-min_bound)/max(size_bound,vec3(.0001));
    vec2 tex=UV*uv_scale+uv_offset;
    vec2 stamp=clamp(local.zy,vec2(0.0),vec2(1.0));
    float cover=local.x>=.5?texture(coverage_b,stamp).r:texture(coverage_a,stamp).r;
    float allowed=texture(eligible_mask,tex).r;
    vec3 original=texture(original_texture,tex).rgb*original_tint.rgb;
    float shading=clamp(.78+.30*dot(original,vec3(.2126,.7152,.0722)),.75,1.08);
    ALBEDO=paint_color.rgb*shading;
    ROUGHNESS=.34;
    METALLIC=.12;
    ALPHA=allowed*cover;
}
