extends RefCounted
static func style(b: Button,tone: String,font_size: int=24) -> void:
    var tex=load("res://assets/ui/kenney/"+tone+".png") as Texture2D
    assert(tex!=null,"Licensed button texture missing")
    for state in ["normal","hover","pressed","disabled","focus"]:
        var st=StyleBoxTexture.new()
        st.texture=tex
        var edge=minf(18.0,minf(tex.get_width(),tex.get_height())*.25)
        for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
            st.set_texture_margin(side,edge)
            st.set_content_margin(side,10.0 if side in [SIDE_TOP,SIDE_BOTTOM] else 14.0)
        st.modulate_color=Color.WHITE if state=="normal" else (Color("#e0efff") if state=="hover" else (Color("#b6c5d0") if state=="disabled" else Color("#c6d2df")))
        b.add_theme_stylebox_override(state,st)
    b.add_theme_font_size_override("font_size",font_size)
    for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_disabled_color"]:
        b.add_theme_color_override(state,Color("#172d43") if tone=="yellow" else Color.WHITE)
    b.add_theme_color_override("font_outline_color",Color("#172d43"))
    b.add_theme_constant_override("outline_size",0 if tone=="yellow" else 3)
    b.focus_mode=Control.FOCUS_NONE
    b.mouse_filter=Control.MOUSE_FILTER_STOP
    b.add_theme_constant_override("icon_max_width",42)
    b.add_theme_constant_override("h_separation",12)
