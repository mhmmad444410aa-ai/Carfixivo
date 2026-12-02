extends RefCounted
# Native Android touch is routed exactly once; desktop mouse still uses
# Godot's GUI and unhandled mouse events. No mouse emulation needed.
var finger := -1
var target: Button
var on_ui := false
var old_modulate := Color.WHITE

func button_at(root: Control,pos: Vector2) -> Button:
    if not is_instance_valid(root): return null
    var buttons=root.find_children("*","Button",true,false)
    buttons.reverse()
    for item in buttons:
        var b=item as Button
        if b.is_visible_in_tree() and b.get_global_rect().has_point(pos):
            return b
    return null

func route(e: InputEvent,root: Control,viewport: Viewport,down: Callable,drag: Callable,up: Callable) -> void:
    if e is InputEventScreenTouch:
        viewport.set_input_as_handled()
        if e.pressed:
            if finger!=-1: return
            finger=e.index
            target=button_at(root,e.position)
            on_ui=target!=null
            if on_ui:
                old_modulate=target.modulate
                if not target.disabled: target.modulate=old_modulate.darkened(.22)
            else:
                down.call(e.position)
        elif e.index==finger:
            var b=target
            var ui=on_ui
            finger=-1
            target=null
            on_ui=false
            if ui:
                if is_instance_valid(b):
                    b.modulate=old_modulate
                    if not e.canceled and not b.disabled and b.is_visible_in_tree() and b.get_global_rect().has_point(e.position):
                        b.pressed.emit()
            else:
                up.call(Vector2(-10000,-10000) if e.canceled else e.position)
    elif e is InputEventScreenDrag:
        viewport.set_input_as_handled()
        if e.index!=finger: return
        if on_ui:
            if is_instance_valid(target):
                target.modulate=old_modulate.darkened(.22) if not target.disabled and target.get_global_rect().has_point(e.position) else old_modulate
        else:
            drag.call(e.position)

# Cancel on application focus loss without emitting a button press.
func cancel() -> void:
    if is_instance_valid(target):
        target.modulate=old_modulate
    finger=-1
    target=null
    on_ui=false
