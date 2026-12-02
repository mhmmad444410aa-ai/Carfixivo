extends Node3D
const UI=preload("res://scripts/menu_theme.gd")
const VEHICLES=["compact-car","coupe"]
var selected=0
var display_car: Node3D
var camera: Camera3D
var stage: Node3D
var garage_shell: Node3D
var key_light: DirectionalLight3D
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
    e.background_color=Color("#172c40")
    e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    e.ambient_light_color=Color("#e6f4ff")
    e.ambient_light_energy=.65
    env.environment=e
    add_child(env)
    var key=DirectionalLight3D.new()
    add_child(key)
    key.rotation_degrees=Vector3(-52,-28,0)
    key.light_energy=1.05
    key.shadow_enabled=true
    key.directional_shadow_max_distance=22.0
    key_light=key
    var platform=MeshInstance3D.new()
    var cylinder=CylinderMesh.new()
    cylinder.top_radius=2.8
    cylinder.bottom_radius=2.95
    cylinder.height=.22
    cylinder.radial_segments=64
    platform.mesh=cylinder
    var mat=StandardMaterial3D.new()
    mat.albedo_color=Color("#42576a")
    mat.roughness=.5
    platform.material_override=mat
    stage.add_child(platform)
    platform.position=Vector3(0,-.11,0)
    build_garage()
    build_upgrades()
    block(Vector3(0,-.28,0),Vector3(16,.18,15),Color("#82929c"))
    camera=Camera3D.new()
    add_child(camera)
    camera.projection=Camera3D.PROJECTION_ORTHOGONAL
    camera.position=Vector3(8,4.1,9)
    camera.look_at(Vector3(0,1.05,0))
    camera.size=6.1
    camera.h_offset=1.7
    camera.far=45.0
    camera.current=true
func garage_piece(pos: Vector3,size: Vector3,color: Color) -> MeshInstance3D:
    var n=block(pos,size,color)
    n.reparent(garage_shell)
    return n

func build_garage() -> void:
    garage_shell=Node3D.new()
    garage_shell.name="Real3DGarage"
    stage.add_child(garage_shell)
    # Open-front cutaway: rear walls cannot obscure the service vehicle.
    garage_piece(Vector3(0,2.1,-5.0),Vector3(14,4.2,.25),Color("#d9e4e7"))
    garage_piece(Vector3(-6.4,2.1,0),Vector3(.25,4.2,10),Color("#c5d5dd"))
    garage_piece(Vector3(0,.48,-4.84),Vector3(14,.82,.12),Color("#253d50"))
    garage_piece(Vector3(-6.24,.48,0),Vector3(.12,.82,10),Color("#253d50"))
    # Industrial roller door with actual slats and structural trim.
    garage_piece(Vector3(-1.2,1.94,-4.76),Vector3(4.4,3.52,.16),Color("#546a79"))
    for i in range(13):
        garage_piece(Vector3(-1.2,.34+float(i)*.25,-4.62),Vector3(4.12,.034,.07),Color("#95abb6"))
    for x in [-3.46,1.06]:
        garage_piece(Vector3(x,1.96,-4.50),Vector3(.16,3.72,.20),Color("#253b50"))
    # Tool cabinets, bench, shelves and stacked containers.
    garage_piece(Vector3(3.35,.62,-4.15),Vector3(2.3,1.23,.82),Color("#b84e35"))
    garage_piece(Vector3(3.35,1.29,-4.15),Vector3(2.48,.14,.94),Color("#283f50"))
    for i in range(4):
        var y=.28+float(i)*.25
        garage_piece(Vector3(3.35,y,-3.70),Vector3(2.05,.19,.07),Color("#d36b46"))
        garage_piece(Vector3(3.35,y,-3.64),Vector3(.56,.045,.07),Color("#dce6e7"))
    for y in [1.82,2.65]:
        garage_piece(Vector3(3.6,y,-4.48),Vector3(2.55,.11,.65),Color("#304c60"))
        for i in range(3):
            garage_piece(Vector3(2.8+float(i)*.71,y+.22,-4.48),Vector3(.43,.33,.42),[Color("#e7ae49"),Color("#4c929a"),Color("#c8d2d9")][i])
    for z in [-2.9,1.2]:
        garage_piece(Vector3(-5.9,.9,z),Vector3(.55,1.8,.55),Color("#344f62"))
        garage_piece(Vector3(-5.53,.9,z),Vector3(.13,1.8,.55),Color("#e6ae50"))
    # Service-bay lane markings, real meshes just above the floor.
    for x in [-3.20,3.20]:
        for i in range(5):
            garage_piece(Vector3(x,-.176,-2.5+float(i)*1.20),Vector3(.105,.012,.72),Color("#e9b54f"))
    for x in [-3.6,2.6]:
        var lamp=garage_piece(Vector3(x,3.75,-3.3),Vector3(2.25,.12,.38),Color("#edf8ff"))
        var light_mat=lamp.material_override as StandardMaterial3D
        light_mat.emission_enabled=true
        light_mat.emission=Color("#e4f5ff")
        light_mat.emission_energy_multiplier=.55

func upgrade_group(id: String) -> Node3D:
    var group=Node3D.new()
    group.name="Upgrade_"+id
    garage_shell.add_child(group)
    return group

func upgrade_mesh(group: Node3D,mesh: Mesh,pos: Vector3,color: Color) -> MeshInstance3D:
    var node=MeshInstance3D.new()
    node.mesh=mesh
    var mat=StandardMaterial3D.new()
    mat.albedo_color=color
    mat.roughness=.48
    node.material_override=mat
    group.add_child(node)
    node.position=pos
    return node

func upgrade_box(group: Node3D,pos: Vector3,size: Vector3,color: Color) -> MeshInstance3D:
    var mesh=BoxMesh.new()
    mesh.size=size
    return upgrade_mesh(group,mesh,pos,color)

func build_upgrades() -> void:
    if "lights" in Career.owned:
        var group=upgrade_group("lights")
        key_light.light_energy=1.28
        for x in [-4.0,0.0,4.0]:
            var lamp=upgrade_box(group,Vector3(x,3.55,-4.35),Vector3(2.15,.12,.25),Color("#f0ffff"))
            var mat=lamp.material_override as StandardMaterial3D
            mat.emission_enabled=true
            mat.emission=Color("#d7f7ff")
            mat.emission_energy_multiplier=1.5
    if "cabinet" in Career.owned:
        var group=upgrade_group("cabinet")
        upgrade_box(group,Vector3(-4.8,.62,-3.25),Vector3(1.48,1.24,.75),Color("#167c81"))
        upgrade_box(group,Vector3(-4.8,1.28,-3.25),Vector3(1.6,.12,.82),Color("#243e50"))
        for i in range(4):
            var y=.24+float(i)*.26
            upgrade_box(group,Vector3(-4.8,y,-2.84),Vector3(1.34,.20,.08),Color("#40b0ad"))
            upgrade_box(group,Vector3(-4.8,y,-2.77),Vector3(.45,.045,.07),Color("#e4edf0"))
    if "lift" in Career.owned:
        var group=upgrade_group("lift")
        for x in [-3.9,3.9]:
            upgrade_box(group,Vector3(x,1.35,-1.25),Vector3(.22,2.7,.30),Color("#2382b3"))
            upgrade_box(group,Vector3(x,.10,-1.25),Vector3(.68,.20,.72),Color("#243e50"))
            var inward=-signf(x)
            upgrade_box(group,Vector3(x+inward*.40,.17,-1.25),Vector3(.8,.12,.15),Color("#efb83d"))
    if "compressor" in Career.owned:
        var group=upgrade_group("compressor")
        var tank=CylinderMesh.new()
        tank.top_radius=.34
        tank.bottom_radius=.34
        tank.height=1.12
        tank.radial_segments=24
        var vessel=upgrade_mesh(group,tank,Vector3(-4.85,.43,.40),Color("#c34d36"))
        vessel.rotation_degrees.z=90
        upgrade_box(group,Vector3(-4.85,.87,.40),Vector3(.46,.32,.45),Color("#263c50"))
        var gauge=CylinderMesh.new()
        gauge.top_radius=.105
        gauge.bottom_radius=.105
        gauge.height=.075
        var dial=upgrade_mesh(group,gauge,Vector3(-4.45,.90,.66),Color("#ecf6fa"))
        dial.rotation_degrees.x=90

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
    label(menu_root,"CARFIXIVO",Vector2(146,23),Vector2(560,64),48,Color("#fff5d8"))
    label(menu_root,"YOUR 3D AUTO WORKSHOP",Vector2(150,88),Vector2(530,36),22,Color("#d8eff7"))
    info=label(menu_root,"",Vector2(120,610),Vector2(590,58),30,Color.WHITE)
    var panel=Panel.new()
    panel.name="ServiceRailBackdrop"
    menu_root.add_child(panel)
    panel.position=Vector2(878,95)
    panel.size=Vector2(374,550)
    panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
    var skin=StyleBoxFlat.new()
    skin.bg_color=Color(0.10,0.17,0.24,0.94)
    skin.set_corner_radius_all(26)
    skin.set_border_width_all(2)
    skin.border_color=Color("#55768c")
    skin.shadow_color=Color(0,0,0,.35)
    skin.shadow_size=8
    panel.add_theme_stylebox_override("panel",skin)
    var career_button=Button.new()
    career_button.name="Career"
    menu_root.add_child(career_button)
    career_button.position=Vector2(898,22)
    career_button.size=Vector2(210,64)
    career_button.text="Career • %d"%Career.coins
    UI.style(career_button,"yellow",24)
    career_button.pressed.connect(func():open_scene("res://scenes/CareerBoard.tscn"))
    actions.append(career_button)
    var shop=Button.new()
    shop.name="Shop"
    menu_root.add_child(shop)
    shop.position=Vector2(1118,22)
    shop.size=Vector2(114,64)
    shop.text="Shop"
    UI.style(shop,"green",23)
    shop.pressed.connect(func():open_scene("res://scenes/UpgradeShop.tscn"))
    actions.append(shop)
    label(menu_root,"CHOOSE A SERVICE",Vector2(900,108),Vector2(340,40),22,Color("#c9e4f1"))
    var rail=VBoxContainer.new()
    menu_root.add_child(rail)
    rail.position=Vector2(898,157)
    rail.size=Vector2(334,450)
    rail.mouse_filter=Control.MOUSE_FILTER_IGNORE
    rail.add_theme_constant_override("separation",10)
    make_button(rail,"Repair","Repair tyres","wrench","blue","res://scenes/RepairBay.tscn")
    make_button(rail,"Wash","Wash car","water","green","res://scenes/WashBay.tscn")
    make_button(rail,"Paint","Paint car","paint","red","res://scenes/PaintBay.tscn")
    make_button(rail,"Polish","Scratch & polish","inspect","green","res://scenes/PolishBay.tscn")
    make_button(rail,"Garage","Change car","car","yellow","")
    loading_label=label(menu_root,"",Vector2(900,574),Vector2(334,55),20,Color.WHITE)
    loading_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
func make_button(rail: VBoxContainer,id: String,txt: String,icon: String,tone: String,path: String) -> void:
    var b=Button.new()
    b.name=id
    rail.add_child(b)
    b.text=txt
    b.custom_minimum_size=Vector2(334,72)
    b.icon=load("res://assets/ui/"+icon+".svg")
    b.expand_icon=true
    b.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
    UI.style(b,tone,25)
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
