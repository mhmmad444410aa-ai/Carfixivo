extends Node3D
const UI=preload("res://scripts/menu_theme.gd")
var menu_root: Control
var router=preload("res://scripts/touch_router.gd").new()
var page=0
var buttons: Array[Button]=[]
var balance: Label
var description: Label
var page_label: Label
var message: Label
var action: Button
var previous: Button
var following: Button

func _ready() -> void:
    page=mini(4,floori(float(Career.mission_index)/8.0))
    var layer=CanvasLayer.new()
    add_child(layer)
    menu_root=Control.new()
    layer.add_child(menu_root)
    menu_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    menu_root.mouse_filter=Control.MOUSE_FILTER_IGNORE
    var backdrop=ColorRect.new()
    menu_root.add_child(backdrop)
    backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    backdrop.color=Color("#172c40")
    backdrop.mouse_filter=Control.MOUSE_FILTER_IGNORE
    text_label("WORKSHOP CAREER",Vector2(40,22),Vector2(820,56),42)
    balance=text_label("",Vector2(850,25),Vector2(380,48),28)
    var shop=make_button("Shop","Shop",Vector2(1020,92),Vector2(220,62),"green")
    shop.pressed.connect(func():get_tree().change_scene_to_file("res://scenes/UpgradeShop.tscn"))
    var home=make_button("Home","Home",Vector2(40,92),Vector2(200,62),"yellow")
    home.pressed.connect(func():get_tree().change_scene_to_file("res://scenes/MainMenu.tscn"))
    previous=make_button("Previous","Previous",Vector2(270,92),Vector2(195,62),"blue")
    previous.pressed.connect(func():page-=1;refresh())
    page_label=text_label("",Vector2(480,102),Vector2(310,48),24)
    page_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    following=make_button("Next","Next",Vector2(805,92),Vector2(195,62),"blue")
    following.pressed.connect(func():page+=1;refresh())
    for i in range(8):
        var x=40+float(i%2)*610
        var y=179+floorf(float(i)/2.0)*82
        var b=make_button("Mission"+str(i),"",Vector2(x,y),Vector2(590,70),"blue")
        b.pressed.connect(func():select_order(page*8+i))
        buttons.append(b)
    description=text_label("",Vector2(40,520),Vector2(1160,54),23)
    action=make_button("Continue","",Vector2(780,585),Vector2(460,82),"green")
    action.pressed.connect(continue_order)
    message=text_label("",Vector2(40,590),Vector2(700,70),21)
    refresh()

func text_label(value: String,pos: Vector2,size: Vector2,fs: int) -> Label:
    var l=Label.new()
    menu_root.add_child(l)
    l.position=pos
    l.size=size
    l.text=value
    l.add_theme_font_size_override("font_size",fs)
    l.add_theme_color_override("font_color",Color("#e8f2fa"))
    l.mouse_filter=Control.MOUSE_FILTER_IGNORE
    return l

func make_button(id: String,value: String,pos: Vector2,size: Vector2,tone: String) -> Button:
    var b=Button.new()
    b.name=id
    menu_root.add_child(b)
    b.position=pos
    b.size=size
    b.text=value
    UI.style(b,tone,24)
    return b

func refresh() -> void:
    balance.text="COINS  %d  |  %d / 40"%[Career.coins,Career.mission_index]
    page_label.text="ORDERS %02d - %02d"%[page*8+1,page*8+8]
    previous.disabled=page==0
    following.disabled=page==4
    for i in range(buttons.size()):
        var id=page*8+i
        var order=Career.mission(id)
        var state="DONE" if id<Career.mission_index else ("READY" if id==Career.mission_index else "LOCKED")
        buttons[i].text="%02d   %s   |   %d tasks   |   %s"%[id+1,Career.VEHICLES[int(order["vehicle"])],order["services"].size(),state]
        buttons[i].disabled=id!=Career.mission_index
    action.disabled=Career.mission_index>=Career.COUNT
    if action.disabled:
        description.text="All 40 orders completed!"
        action.text="Career complete"
        return
    var order=Career.mission(Career.mission_index)
    var names=PackedStringArray()
    for service in order["services"]: names.append(Career.LABELS[service])
    description.text="ORDER %02d  •  %s  •  Reward %d coins"%[Career.mission_index+1," + ".join(names),order["reward"]]
    action.text="Continue: "+Career.LABELS[Career.current_service()] if Career.active else "Accept order"
    message.text=Career.last_error if Career.last_error!="" else ("Task %d / %d"%[Career.step_index+1,order["services"].size()] if Career.active else "Complete the required services to earn coins.")

func select_order(id: int) -> void:
    if id!=Career.mission_index: return
    if not Career.active: Career.start(id)
    refresh()

func continue_order() -> void:
    if not Career.active and not Career.start(Career.mission_index):
        refresh()
        return
    if not Career.launch_current(get_tree()): refresh()

func _input(e: InputEvent) -> void:
    if e is InputEventScreenTouch or e is InputEventScreenDrag:
        router.route(e,menu_root,get_viewport(),ignore_touch,ignore_touch,ignore_touch)

func ignore_touch(_p: Vector2) -> void:
    pass

func _notification(what: int) -> void:
    if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
        router.cancel()
