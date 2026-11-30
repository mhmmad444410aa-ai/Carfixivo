shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never;
uniform sampler2D eligible_mask : filter_nearest, repeat_enable;
uniform sampler2D coverage_a : filter_linear, repeat_disable;
uniform sampler2D coverage_b : filter_linear, repeat_disable;
uniform sampler2D original_texture : source_color, filter_linear, repeat_enable;
uniform vec4 original_tint : source_color = vec4(1.0);
uniform vec4 paint_color : source_color = vec4(.8,.1,.12,1.0);
uniform int finish_type=0;
uniform bool has_prior=false;
uniform vec4 prior_color : source_color=vec4(1.0);
uniform int prior_finish=0;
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
    float facing=clamp(abs(dot(normalize(NORMAL),normalize(VIEW))),0.0,1.0);
    vec3 fresh=paint_color.rgb;
    vec3 previous=prior_color.rgb;
    if (finish_type==3) fresh=mix(fresh,fresh.bgr*.72+vec3(.20),pow(1.0-facing,2.0)*.48);
    if (prior_finish==3) previous=mix(previous,previous.bgr*.72+vec3(.20),pow(1.0-facing,2.0)*.48);
    float rough=finish_type==1?.72:(finish_type==2?.25:(finish_type==3?.20:.16));
    float old_rough=prior_finish==1?.72:(prior_finish==2?.25:(prior_finish==3?.20:.16));
    float metal=finish_type==2?.58:(finish_type==3?.26:.10);
    float old_metal=prior_finish==2?.58:(prior_finish==3?.26:.10);
    ALBEDO=(has_prior?mix(previous,fresh,cover):fresh)*shading;
    ROUGHNESS=has_prior?mix(old_rough,rough,cover):rough;
    METALLIC=has_prior?mix(old_metal,metal,cover):metal;
    SPECULAR=.65;
    ALPHA=allowed*(has_prior?1.0:cover);
}
