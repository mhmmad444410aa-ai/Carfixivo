extends Node3D
const UI=preload("res://scripts/menu_theme.gd")
var menu_root: Control
var router=preload("res://scripts/touch_router.gd").new()
var buttons: Dictionary={}
var balance: Label
var message: Label

func _ready() -> void:
    var layer=CanvasLayer.new()
    add_child(layer)
    menu_root=Control.new()
    layer.add_child(menu_root)
    menu_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    menu_root.mouse_filter=Control.MOUSE_FILTER_IGNORE
    var background=ColorRect.new()
    menu_root.add_child(background)
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    background.color=Color("#172c40")
    background.mouse_filter=Control.MOUSE_FILTER_IGNORE
    label("UPGRADE YOUR GARAGE",Vector2(36,22),Vector2(820,54),39)
    balance=label("",Vector2(910,28),Vector2(340,46),29)
    var home=button("Home","Home",Vector2(40,94),Vector2(220,58),"yellow")
    home.pressed.connect(func():get_tree().change_scene_to_file("res://scenes/MainMenu.tscn"))
    var orders=button("Career","Orders",Vector2(274,94),Vector2(220,58),"blue")
    orders.pressed.connect(func():get_tree().change_scene_to_file("res://scenes/CareerBoard.tscn"))
    label("Permanent upgrades • Earn coins by completing orders",Vector2(514,100),Vector2(740,45),22)
    var index=0
    for id in Career.UPGRADES:
        var item: Dictionary=Career.UPGRADES[id]
        var pos=Vector2(40+float(index%2)*610,176+floorf(float(index)/2.0)*227)
        var panel=Panel.new()
        menu_root.add_child(panel)
        panel.position=pos
        panel.size=Vector2(590,209)
        panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
        var style=StyleBoxFlat.new()
        style.bg_color=Color("#24455c")
        style.set_corner_radius_all(18)
        style.set_border_width_all(2)
        style.border_color=Color("#466a80")
        panel.add_theme_stylebox_override("panel",style)
        label(item["title"],pos+Vector2(18,10),Vector2(550,46),28)
        var detail=label(item["detail"],pos+Vector2(18,61),Vector2(550,58),21)
        detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
        var buy=button("Buy_"+id,"",pos+Vector2(18,132),Vector2(554,60),"green")
        buy.pressed.connect(func():purchase(id))
        buttons[id]=buy
        index+=1
    message=label("Upgrades appear in your 3D showroom.",Vector2(40,642),Vector2(1190,48),23)
    refresh()

func label(value: String,pos: Vector2,size: Vector2,fs: int) -> Label:
    var n=Label.new()
    menu_root.add_child(n)
    n.position=pos
    n.size=size
    n.text=value
    n.add_theme_font_size_override("font_size",fs)
    n.add_theme_color_override("font_color",Color("#e8f2fa"))
    n.mouse_filter=Control.MOUSE_FILTER_IGNORE
    return n

func button(id: String,value: String,pos: Vector2,size: Vector2,tone: String) -> Button:
    var b=Button.new()
    b.name=id
    menu_root.add_child(b)
    b.position=pos
    b.size=size
    b.text=value
    UI.style(b,tone,24)
    return b

func refresh() -> void:
    balance.text="COINS  %d"%Career.coins
    for id in buttons:
        var b: Button=buttons[id]
        var price=int(Career.UPGRADES[id]["price"])
        b.disabled=id in Career.owned or Career.coins<price
        b.text="INSTALLED" if id in Career.owned else ("BUY • %d coins"%price if Career.coins>=price else "NEED %d MORE COINS"%(price-Career.coins))

func purchase(id: String) -> void:
    if Career.purchase(id):
        message.text="Installed: "+str(Career.UPGRADES[id]["title"])
    else:
        message.text=Career.last_error if Career.last_error!="" else "Upgrade is already installed or unavailable."
    refresh()

func _input(e: InputEvent) -> void:
    if e is InputEventScreenTouch or e is InputEventScreenDrag:
        router.route(e,menu_root,get_viewport(),ignore_touch,ignore_touch,ignore_touch)

func ignore_touch(_p: Vector2) -> void:
    pass

func _notification(what: int) -> void:
    if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
        router.cancel()
