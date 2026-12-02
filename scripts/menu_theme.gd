extends RefCounted
# Original depth skin; all game controls retain their existing size and signals.
const TONES={"blue":Color("#247ab0"),"green":Color("#177e78"),"red":Color("#ad4553"),"yellow":Color("#c49035")}
static func style(b: Button,tone: String,font_size: int=24) -> void:
    var base: Color=TONES.get(tone,TONES["blue"])
    for state in ["normal","hover","pressed","disabled","focus"]:
        var st=StyleBoxFlat.new()
        st.bg_color=base.lightened(.12) if state=="hover" else (base.darkened(.19) if state=="pressed" else (Color("#546474") if state=="disabled" else base))
        st.set_corner_radius_all(15)
        st.set_border_width_all(2)
        st.border_width_bottom=7 if state!="pressed" else 3
        st.border_color=base.darkened(.38)
        st.shadow_color=Color(0.04,0.09,0.15,.35)
        st.shadow_size=4 if state!="pressed" else 1
        st.shadow_offset=Vector2(0,3)
        for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
            st.set_content_margin(side,10.0 if side in [SIDE_TOP,SIDE_BOTTOM] else 15.0)
        b.add_theme_stylebox_override(state,st)
    b.add_theme_font_size_override("font_size",font_size)
    for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_disabled_color"]:
        b.add_theme_color_override(state,Color("#f6f9fc") if state!="font_disabled_color" else Color("#bdc8d0"))
    b.add_theme_color_override("font_outline_color",Color("#193448"))
    b.add_theme_constant_override("outline_size",1)
    b.focus_mode=Control.FOCUS_NONE
    b.mouse_filter=Control.MOUSE_FILTER_STOP
    b.add_theme_constant_override("icon_max_width",42)
    b.add_theme_constant_override("h_separation",12)
