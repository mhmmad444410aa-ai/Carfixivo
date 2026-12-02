extends Node3D
const UI=preload("res://scripts/menu_theme.gd")
const VEHICLES=["compact-car","coupe"]
var selected=0
var display_car: Node3D
var camera: Camera3D
var stage: Node3D
var menu_root: Control
var info: Label
var loading_label: Label
var pending=""
var actions: Array[Button]=[]
var click_sound: AudioStreamPlayer
var touch_router=preload("res://scripts/touch_router.gd").new()
func prefs_path() -> String:
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--vehicle-store="): return arg.trim_prefix("--vehicle-store=")
    return "user://carfixivo_vehicle.cfg"
func _ready() -> void:
    var prefs=ConfigFile.new()
    if prefs.load(prefs_path())==OK:
        selected=clampi(int(prefs.get_value("garage","vehicle",0)),0,1)
    build_showroom()
    build_hud()
    build_click()
    show_car()
    set_process(false)
func block(pos: Vector3,size: Vector3,color: Color) -> MeshInstance3D:
    var n=MeshInstance3D.new()
    var m=BoxMesh.new()
    m.size=size
    n.mesh=m
    var mat=StandardMaterial3D.new()
    mat.albedo_color=color
    mat.roughness=.58
    n.material_override=mat
    stage.add_child(n)
    n.position=pos
    return n
func build_showroom() -> void:
    stage=Node3D.new()
    add_child(stage)
    var env=WorldEnvironment.new()
    var e=Environment.new()
    e.background_mode=Environment.BG_COLOR
    e.background_color=Color("#82b6d3")
    e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    e.ambient_light_color=Color("#e6f4ff")
    e.ambient_light_energy=.75
    env.environment=e
    add_child(env)
    var key=DirectionalLight3D.new()
    add_child(key)
    key.rotation_degrees=Vector3(-52,-28,0)
    key.light_energy=.75
    key.shadow_enabled=false
    var platform=MeshInstance3D.new()
    var cylinder=CylinderMesh.new()
    cylinder.top_radius=2.8
    cylinder.bottom_radius=2.95
    cylinder.height=.22
    cylinder.radial_segments=64
    platform.mesh=cylinder
    var mat=StandardMaterial3D.new()
    mat.albedo_color=Color("#365a79")
    mat.roughness=.5
    platform.material_override=mat
    stage.add_child(platform)
    platform.position=Vector3(0,-.11,0)
    block(Vector3(0,-.28,0),Vector3(16,.18,15),Color("#afcedb"))
    camera=Camera3D.new()
    add_child(camera)
    camera.projection=Camera3D.PROJECTION_ORTHOGONAL
    camera.position=Vector3(8,4.1,9)
    camera.look_at(Vector3(0,1.05,0))
    camera.size=6.1
    camera.h_offset=1.7
    camera.current=true
func show_car() -> void:
    if is_instance_valid(display_car):
        stage.remove_child(display_car)
        display_car.queue_free()
    var packed=load("res://assets/models/"+VEHICLES[selected]+".glb") as PackedScene
    if packed==null:
        push_error("Display vehicle missing")
        return
    display_car=packed.instantiate()
    stage.add_child(display_car)
    var b=vehicle_bounds()
    display_car.scale*=4.5/maxf(.01,maxf(b.size.x,maxf(b.size.y,b.size.z)))
    b=vehicle_bounds()
    display_car.position+=Vector3(-b.get_center().x,-b.position.y+.025,-b.get_center().z)
    preload("res://scripts/vehicle_materials.gd").apply_saved(display_car,selected)
    info.text=["COMPACT • 01","SPORT COUPE • 02"][selected]
func vehicle_bounds() -> AABB:
    var b=AABB()
    var first=true
    for n in display_car.find_children("*","MeshInstance3D",true,false):
        if n.mesh==null: continue
        var a: AABB=n.global_transform*n.get_aabb()
        b=a if first else b.merge(a)
        first=false
    return b
func label(parent: Control,txt: String,pos: Vector2,size: Vector2,fs: int,color: Color) -> Label:
    var l=Label.new()
    parent.add_child(l)
    l.position=pos
    l.size=size
    l.text=txt
    l.add_theme_font_size_override("font_size",fs)
    l.add_theme_color_override("font_color",color)
    l.add_theme_color_override("font_outline_color",Color("#193852"))
    l.add_theme_constant_override("outline_size",4)
    l.mouse_filter=Control.MOUSE_FILTER_IGNORE
    return l
func build_hud() -> void:
    var layer=CanvasLayer.new()
    add_child(layer)
    menu_root=Control.new()
    layer.add_child(menu_root)
    menu_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    menu_root.mouse_filter=Control.MOUSE_FILTER_IGNORE
    var emblem=TextureRect.new()
    menu_root.add_child(emblem)
    emblem.texture=load("res://assets/ui/preview_icon.svg")
    emblem.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
    emblem.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    emblem.position=Vector2(28,23)
    emblem.size=Vector2(100,100)
    emblem.mouse_filter=Control.MOUSE_FILTER_IGNORE
    label(menu_root,"CARFIXIVO",Vector2(146,23),Vector2(560,64),50,Color("#fff5d8"))
    label(menu_root,"KIDS CAR GARAGE",Vector2(150,88),Vector2(480,36),24,Color("#ffffff"))
    info=label(menu_root,"",Vector2(120,570),Vector2(590,58),30,Color.WHITE)
    var rail=VBoxContainer.new()
    menu_root.add_child(rail)
    rail.position=Vector2(902,125)
    rail.size=Vector2(334,450)
    rail.mouse_filter=Control.MOUSE_FILTER_IGNORE
    rail.add_theme_constant_override("separation",15)
    make_button(rail,"Repair","Repair tyres","wrench","blue","res://scenes/RepairBay.tscn")
    make_button(rail,"Wash","Wash car","water","green","res://scenes/WashBay.tscn")
    make_button(rail,"Paint","Paint car","paint","red","res://scenes/PaintBay.tscn")
    make_button(rail,"Garage","Change car","car","yellow","")
    loading_label=label(menu_root,"",Vector2(900,590),Vector2(334,75),22,Color.WHITE)
    loading_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
func make_button(rail: VBoxContainer,id: String,txt: String,icon: String,tone: String,path: String) -> void:
    var b=Button.new()
    b.name=id
    rail.add_child(b)
    b.text=txt
    b.custom_minimum_size=Vector2(334,88)
    b.icon=load("res://assets/ui/"+icon+".svg")
    b.expand_icon=true
    b.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
    UI.style(b,tone,27)
    b.pressed.connect(func():
        click_sound.play()
        if path=="": change_car()
        else: open_scene(path))
    actions.append(b)
func change_car() -> void:
    var next=(selected+1)%VEHICLES.size()
    var cfg=ConfigFile.new()
    cfg.set_value("garage","vehicle",next)
    if cfg.save(prefs_path())!=OK:
        loading_label.text="Could not save selection"
        return
    selected=next
    loading_label.text=""
    show_car()
func open_scene(path: String) -> void:
    if pending!="": return
    pending=path
    loading_label.text="Loading workshop..."
    for b in actions: b.disabled=true
    # Let the pressed state and loading text render before resource loading.
    await get_tree().process_frame
    await get_tree().process_frame
    var err=ResourceLoader.load_threaded_request(path)
    if err!=OK:
        loading_failed()
        return
    set_process(true)
func loading_failed() -> void:
    pending=""
    loading_label.text="Try again"
    for b in actions: b.disabled=false
    set_process(false)
func _process(_delta: float) -> void:
    if pending=="": return
    var state=ResourceLoader.load_threaded_get_status(pending)
    if state==ResourceLoader.THREAD_LOAD_LOADED:
        var scene=ResourceLoader.load_threaded_get(pending) as PackedScene
        set_process(false)
        if scene==null or get_tree().change_scene_to_packed(scene)!=OK: loading_failed()
    elif state==ResourceLoader.THREAD_LOAD_FAILED or state==ResourceLoader.THREAD_LOAD_INVALID_RESOURCE: loading_failed()
func build_click() -> void:
    var raw=PackedByteArray()
    raw.resize(2205*2)
    for i in range(2205):
        var t=float(i)/22050.0
        raw.encode_s16(i*2,roundi(sin(TAU*660.0*t)*exp(-t*65.0)*3200))
    var audio=AudioStreamWAV.new()
    audio.format=AudioStreamWAV.FORMAT_16_BITS
    audio.mix_rate=22050
    audio.data=raw
    click_sound=AudioStreamPlayer.new()
    click_sound.stream=audio
    add_child(click_sound)

func _input(e: InputEvent) -> void:
    if e is InputEventScreenTouch or e is InputEventScreenDrag:
        touch_router.route(e,menu_root,get_viewport(),ignore_touch,ignore_touch,ignore_touch)

func ignore_touch(_p: Vector2) -> void:
    pass

func _notification(what: int) -> void:
    if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
        if touch_router!=null: touch_router.cancel()
